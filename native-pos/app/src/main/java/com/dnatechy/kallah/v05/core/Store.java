package com.dnatechy.kallah.v05.core;

import android.content.Context;
import android.database.Cursor;
import net.zetetic.database.sqlcipher.SQLiteDatabase;
import org.json.*;
import java.util.*;
import java.io.File;

public final class Store {
    private final SQLiteDatabase db;
    private final String role;
    private String slot="cart";
    public Store(Context context,Vault vault,String branch,String role){
        this.role=role;
        System.loadLibrary("sqlcipher");
        if(!branch.matches("[0-9]+(_[0-9]+_[012])?"))throw new IllegalArgumentException("Invalid branch");
        File f=context.getDatabasePath("kallah-v05-"+branch+".db");
        f.getParentFile().mkdirs();
        db=SQLiteDatabase.openOrCreateDatabase(f,vault.get("db"),null,
            damaged->{throw new IllegalStateException("Database needs recovery. Keep original data.");});
        db.beginTransaction();
        try {
            db.execSQL("CREATE TABLE IF NOT EXISTS syn_queue(seq INTEGER PRIMARY KEY AUTOINCREMENT,record_uid TEXT UNIQUE NOT NULL,kind TEXT NOT NULL,parent TEXT NOT NULL,amount INTEGER NOT NULL,created_at_ms INTEGER NOT NULL,event_body TEXT NOT NULL,pending INTEGER NOT NULL)");
            db.execSQL("CREATE INDEX IF NOT EXISTS by_state ON syn_queue(pending,seq)");
            db.execSQL("CREATE INDEX IF NOT EXISTS by_kind ON syn_queue(kind,seq)");
            db.execSQL("CREATE INDEX IF NOT EXISTS by_parent ON syn_queue(parent,kind)");
            db.execSQL("CREATE TABLE IF NOT EXISTS syn_replica_checkpoints(stream_key TEXT PRIMARY KEY,applied_seq INTEGER NOT NULL)");
            db.execSQL("INSERT OR IGNORE INTO syn_replica_checkpoints VALUES('business',0)");
            db.execSQL("CREATE TABLE IF NOT EXISTS mst_items(item_uid TEXT PRIMARY KEY,item_name TEXT,barcode TEXT,stock INTEGER,selling_price_paise INTEGER,details TEXT)");
            db.execSQL("CREATE TABLE IF NOT EXISTS pos_sales(sale_uid TEXT PRIMARY KEY,created_at_ms INTEGER,total_paise INTEGER,payment TEXT)");
            db.execSQL("CREATE TABLE IF NOT EXISTS pos_sale_lines(sale_uid TEXT,line_no INTEGER,item_uid TEXT,item_name_snapshot TEXT,qty INTEGER,unit_price_paise INTEGER,PRIMARY KEY(sale_uid,line_no))");
            db.execSQL("CREATE TABLE IF NOT EXISTS local_drafts(slot TEXT PRIMARY KEY,body TEXT)");
            db.setTransactionSuccessful();
        } finally {db.endTransaction();}
    }
    public synchronized void close(){db.close();}
    private long num(String sql,String...args){
        try(Cursor c=db.rawQuery(sql,args)){return c.moveToFirst()?c.getLong(0):0;}
    }
    // Page by sequence so new arrivals never move older records between pages.
    public synchronized List<JSONObject> journal(long before){
        if(!"owner".equals(role))throw new SecurityException("Owner access required");
        ArrayList<JSONObject> out=new ArrayList<>();
        try(Cursor c=db.rawQuery("SELECT seq,event_body,pending FROM syn_queue WHERE seq<? ORDER BY seq DESC LIMIT 41",new String[]{Long.toString(before)})){
            while(c.moveToNext())out.add(Json.obj("seq",c.getLong(0),"record",parse(c.getString(1)),"state",c.getInt(2)));
        }
        return out;
    }
    public synchronized int[] stockAlerts(String through){
        int[] counts={0,0};
        try(Cursor c=db.rawQuery("SELECT stock,details FROM mst_items",new String[0])){
            while(c.moveToNext()){
                JSONObject product=parse(c.getString(1));
                if(!product.optBoolean("track"))continue;
                long quantity=c.getLong(0);
                if(quantity<=product.optLong("minimum"))counts[0]++;
                String expiry=product.optString("expiry");
                if(quantity>0&&!expiry.isEmpty()&&expiry.compareTo(through)<=0)counts[1]++;
            }
        }
        return counts;
    }
    public synchronized long pending(){return num("SELECT COUNT(*) FROM syn_queue WHERE pending=1");}
    public synchronized long total(String kind,long since){
        return num("SELECT SUM(amount) FROM syn_queue WHERE kind=? AND created_at_ms>=?",kind,""+since);
    }
    public synchronized long collected(String uid){
        return num("SELECT COALESCE(SUM(amount),0) FROM syn_queue WHERE kind='payment' AND parent=?",uid);
    }
    public synchronized long quantity(String uid){
        return num("SELECT stock FROM mst_items WHERE item_uid=?",uid);
    }
    public synchronized boolean has(String ref,String kind){
        return num("SELECT COUNT(*) FROM syn_queue WHERE parent=? AND kind=?",ref,kind)>0;
    }
    public List<JSONObject> rows(String kind){return rows(kind,0);}
    public synchronized List<JSONObject> rows(String kind,int limit){
        ArrayList<JSONObject> out=new ArrayList<>();
        String sql="SELECT event_body FROM syn_queue WHERE kind=? ORDER BY seq DESC";
        if(kind.equals("open"))sql="SELECT e.event_body FROM syn_queue e WHERE e.kind IN ('order','kot') AND NOT EXISTS(SELECT 1 FROM syn_queue s WHERE s.parent=e.record_uid AND s.kind='settle') ORDER BY e.seq";
        if(limit>0)sql=sql.replace("ORDER BY seq DESC","ORDER BY created_at_ms DESC,seq DESC")+" LIMIT "+limit;
        try(Cursor c=db.rawQuery(sql,kind.equals("open")?new String[0]:new String[]{kind})){
            while(c.moveToNext()) out.add(parse(c.getString(0)));
        }
        return out;
    }
    public static JSONObject parse(String s){
        try{return new JSONObject(s);}catch(JSONException e){throw new IllegalStateException("Invalid local record",e);}
    }
    public synchronized int draftCount(){
        int count=0;
        try(Cursor c=db.rawQuery("SELECT body FROM local_drafts WHERE slot LIKE 'cart%'",new String[0])){
            while(c.moveToNext()){
                JSONArray lines=parse(c.getString(0)).optJSONArray("lines");
                if(lines!=null&&lines.length()>0)count++;
            }
        }
        return count;
    }
    public synchronized void selectCart(int number){
        if(number<0||number>3)throw new IllegalArgumentException("Unknown cart");
        slot=number==0?"cart":"cart"+number;
    }
    public synchronized JSONObject draft(){
        try(Cursor c=db.rawQuery("SELECT body FROM local_drafts WHERE slot=?",new String[]{slot})){
            return c.moveToFirst()?parse(c.getString(0)):new JSONObject();
        }
    }
    public synchronized void draft(JSONObject value){
        db.execSQL("INSERT OR REPLACE INTO local_drafts VALUES(?,?)",new Object[]{slot,value.toString()});
    }
    private void apply(JSONObject e,boolean local) throws JSONException {
        String id=e.getString("id"),kind=e.getString("kind"),ref=e.optString("ref");
        if(kind.equals("payment"))ref=e.optString("invoice");
        long amount=e.getLong("amount"),time=e.getLong("time");
        if(num("SELECT COUNT(*) FROM syn_queue WHERE record_uid=?",id)>0)return;
        if(local&&kind.equals("loyalty")){
            long points=0;
            for(JSONObject x:rows("loyalty"))if(e.getString("linked").equals(x.optString("linked")))points+=x.optLong("points");
            if(points!=e.getLong("before")||points+e.getLong("points")<0)
                throw new IllegalStateException("Refresh loyalty balance");
        }
        if(local&&kind.equals("payment")&&!ref.isEmpty()){
            try(Cursor c=db.rawQuery("SELECT event_body FROM syn_queue WHERE record_uid=? AND kind IN ('sale','purchase')",new String[]{ref})){
                if(!c.moveToFirst()||has(ref,"return"))throw new IllegalStateException("Invoice no longer available");
                JSONObject invoice=parse(c.getString(0));
                long due=invoice.getLong("amount")-invoice.getLong("paid")-collected(ref);
                if(e.getLong("before")!=due||amount<=0||amount>due)throw new IllegalStateException("Check balance again");
            }
        }
        if(local&&!kind.equals("payment")&&!ref.isEmpty()&&(has(ref,kind)||(kind.equals("ready")&&has(ref,"settle"))))
            throw new IllegalStateException("Already processed");
        db.execSQL("INSERT INTO syn_queue(record_uid,kind,parent,amount,created_at_ms,event_body,pending) VALUES(?,?,?,?,?,?,?)",
            new Object[]{id,kind,ref,amount,time,e.toString(),local?1:0});
        if(kind.equals("product")){
            db.execSQL("INSERT INTO mst_items VALUES(?,?,?,?,?,?)",new Object[]{id,e.getString("name"),
                e.optString("barcode"),e.getInt("stock"),amount,e.toString()});
        }
        boolean sale=kind.equals("sale")||kind.equals("settle");
        if(sale) db.execSQL("INSERT INTO pos_sales VALUES(?,?,?,?)",new Object[]{id,time,amount,e.optString("mode")});
        if(kind.equals("stock")||kind.equals("movement")){
            JSONArray lines=e.getJSONArray("lines");
            for(int i=0;i<lines.length();i++){
                JSONObject line=lines.getJSONObject(i);
                int delta=line.getInt("qty")*e.getInt("direction");
                String uid=line.getString("id");
                if(local&&quantity(uid)+delta<0)throw new IllegalStateException("Insufficient stock");
                if(line.optBoolean("track",true))
                    db.execSQL("UPDATE mst_items SET stock=stock+? WHERE item_uid=?",new Object[]{delta,uid});
            }
        }
        if(sale||kind.equals("return")||kind.equals("purchase")){
            JSONArray lines=e.getJSONArray("lines");
            for(int i=0;i<lines.length();i++){
                JSONObject line=lines.getJSONObject(i);
                String uid=line.getString("id");
                int q=line.getInt("qty");
                if(line.optBoolean("track",true)){
                    // A peer may have updated stock since the cashier opened the payment dialog.
                    if(local&&sale&&quantity(uid)<q)
                        throw new IllegalStateException("Insufficient stock for "+line.getString("name"));
                    db.execSQL("UPDATE mst_items SET stock=stock+? WHERE item_uid=?",new Object[]{sale?-q:q,uid});
                }
                if(sale)db.execSQL("INSERT INTO pos_sale_lines VALUES(?,?,?,?,?,?)",new Object[]{id,i,uid,line.getString("name"),q,line.getLong("price")});
            }
        }
    }
    public synchronized void recordPayments(List<JSONObject> entries)throws JSONException{
        if("employee".equals(role)||entries.isEmpty()||entries.size()>20)throw new IllegalArgumentException();
        db.beginTransaction();
        try{
            for(JSONObject entry:entries){
                if(!entry.getString("kind").equals("payment")||!entry.has("invoice")
                    ||("senior_employee".equals(role)&&entry.optBoolean("supplier")))throw new IllegalArgumentException();
                apply(entry,true);
            }
            db.setTransactionSuccessful();
        }finally{db.endTransaction();}
    }
    public synchronized void importProducts(List<JSONObject> items)throws JSONException{
        if(!"manager".equals(role)&&!"owner".equals(role))throw new IllegalStateException("Manager access required");
        db.beginTransaction();
        try{
            Set<String> keys=new HashSet<>();
            for(JSONObject item:rows("product"))keys.add(itemKey(item));
            for(JSONObject item:items){
                if(!"product".equals(item.getString("kind"))||!keys.add(itemKey(item)))
                    throw new IllegalArgumentException("Duplicate product or barcode in this batch. Nothing was imported.");
                apply(item,true);
            }
            db.setTransactionSuccessful();
        }finally{db.endTransaction();}
    }
    private static String itemKey(JSONObject p){
        String code=p.optString("barcode").trim();
        return ((code.isEmpty()?"name:"+p.optString("name").trim():"sku:"+code)
            +"\n"+p.optString("batch").trim()).toLowerCase(Locale.ROOT);
    }
    public synchronized void save(JSONObject e,boolean clearCart)throws JSONException{
        if(e.toString().getBytes(java.nio.charset.StandardCharsets.UTF_8).length>9400)
            throw new IllegalArgumentException("Split this bill into smaller bills");
        db.beginTransaction();
        try{
            apply(e,true);
            if(clearCart)db.execSQL("DELETE FROM local_drafts WHERE slot=?",new Object[]{slot});
            db.setTransactionSuccessful();
        }finally{db.endTransaction();}
    }
    public synchronized JSONObject page(boolean pullOnly)throws JSONException{
        JSONArray items=new JSONArray();
        int bytes=0;
        if(!pullOnly)try(Cursor c=db.rawQuery("SELECT seq,event_body FROM syn_queue WHERE pending=1 ORDER BY seq LIMIT 20",new String[0])){
            while(c.moveToNext()){
                String raw=c.getString(1); bytes+=raw.getBytes(java.nio.charset.StandardCharsets.UTF_8).length;
                if(bytes>230000&&items.length()>0)break;
                items.put(new JSONObject().put("seq",c.getLong(0)).put("event",parse(raw)));
            }
        }
        return new JSONObject().put("protocol",4).put("role",role).put("cursor",num("SELECT applied_seq FROM syn_replica_checkpoints WHERE stream_key='business'")).put("items",items);
    }
    // Undo provisional projections once. Keep the immutable event in the review list.
    private void review(String uid)throws JSONException{
        JSONObject e;
        try(Cursor c=db.rawQuery("SELECT event_body FROM syn_queue WHERE record_uid=? AND pending=1",new String[]{uid})){
            if(!c.moveToFirst())return;
            e=parse(c.getString(0));
        }
        String kind=e.getString("kind");
        boolean sale=kind.equals("settle");
        if(!sale&&!kind.equals("loyalty")&&!kind.equals("purchase")&&!kind.equals("payment")&&!kind.equals("ready")&&!kind.equals("return"))throw new JSONException("Invalid review");
        if(sale||kind.equals("return")||kind.equals("purchase")){
            JSONArray lines=e.getJSONArray("lines");
            for(int i=0;i<lines.length();i++){
                JSONObject line=lines.getJSONObject(i);
                int q=line.getInt("qty");
                if(line.optBoolean("track",true))
                    db.execSQL("UPDATE mst_items SET stock=stock+? WHERE item_uid=?",new Object[]{sale?q:-q,line.getString("id")});
            }
            if(sale){
                db.execSQL("DELETE FROM pos_sale_lines WHERE sale_uid=?",new Object[]{uid});
                db.execSQL("DELETE FROM pos_sales WHERE sale_uid=?",new Object[]{uid});
            }
        }
        db.execSQL("UPDATE syn_queue SET kind='review',pending=2 WHERE record_uid=?",new Object[]{uid});
    }
    public synchronized boolean receive(JSONObject page)throws JSONException{
        db.beginTransaction();
        try{
            JSONArray events=page.getJSONArray("events"),ack=page.getJSONArray("ack");
            long cursor=page.getLong("cursor");
            if(cursor<num("SELECT applied_seq FROM syn_replica_checkpoints WHERE stream_key='business'"))throw new JSONException("Stale page");
            JSONArray review=page.getJSONArray("review");
            for(int i=0;i<review.length();i++)review(review.getString(i));
            for(int i=0;i<events.length();i++)apply(events.getJSONObject(i),false);
            for(int i=0;i<ack.length();i++)db.execSQL("UPDATE syn_queue SET pending=0 WHERE record_uid=?",new Object[]{ack.getString(i)});
            db.execSQL("UPDATE syn_replica_checkpoints SET applied_seq=? WHERE stream_key='business'",new Object[]{cursor});
            db.setTransactionSuccessful();
            return events.length()>0||review.length()>0;
        }finally{db.endTransaction();}
    }
}
