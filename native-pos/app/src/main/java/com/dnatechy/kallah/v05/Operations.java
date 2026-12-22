package com.dnatechy.kallah.v05;

import android.app.AlertDialog;
import android.widget.*;
import org.json.*;
import java.util.*;
import java.time.LocalDate;
import static com.dnatechy.kallah.v05.Shop.*;
import static com.dnatechy.kallah.v05.core.Json.*;

final class Operations {
    final Shop s;
    final Ui u;
    final LinearLayout b;
    Operations(Shop shop){s=shop;u=s.u;b=s.body;}
    void render(String key){
        u.title(b,label(key));
        switch(key){
            case "sync":
                u.note(b,s.app.preview?"Demo data is stored only on this device.":s.app.status);
                if(!s.app.preview){
                    u.note(b,s.db.pending()+" changes waiting to upload");
                    u.go(b,"Sync now",true,s.app::refresh);
                }
                u.note(b,"Keep the app open to sync. Do not clear storage while changes are pending.");
                for(JSONObject e:s.db.rows("review"))
                    u.item(b,"Review  ·  "+e.optString("name"),date(e)+"   "+money(e.optLong("amount")),()->new Tickets(s).view(e));
                break;
            case "tables": tables();break;
            case "categories":case "low":case "inventory":case "stock":inventory(key);break;
            case "ledger":ledger();break;
            case "dues":case "payment":dues(key.equals("payment"));break;
            case "purchases":case "po":
                u.go(b,"Prepare order or receive stock",true,()->s.app.show("purchase"));
                List<JSONObject> rows=s.db.rows(key.equals("po")?"po":"purchase");
                if(rows.isEmpty())u.note(b,"No documents yet.");
                for(JSONObject e:rows)new Tickets(s).billCard(e);
                break;
            case "expense":case "cash":case "maintenance":case "attendance":journal(key);break;
            default:throw new IllegalArgumentException("Unknown operation");
        }
    }
    private void tables(){
        Map<String,List<JSONObject>> groups=new TreeMap<>(String.CASE_INSENSITIVE_ORDER);
        for(JSONObject e:s.db.rows("open"))groups.computeIfAbsent(e.optString("name"),k->new ArrayList<>()).add(e);
        u.go(b,"New table order",true,()->s.app.show("bill"));
        if(groups.isEmpty())u.note(b,"No open tables. Enter the table number on a new bill and send a KOT.");
        for(Map.Entry<String,List<JSONObject>> group:groups.entrySet()){
            long sum=0;int ready=0;
            for(JSONObject e:group.getValue()){sum+=e.optLong("amount");if(s.db.has(e.optString("id"),"ready"))ready++;}
            u.item(b,group.getKey()+"   "+money(sum),ready+" ready / "+group.getValue().size()+" tickets",()->s.app.show("orders"));
        }
    }
    private void inventory(String key){
        Map<String,Integer> counts=new TreeMap<>(String.CASE_INSENSITIVE_ORDER);
        int shown=0;
        Catalog catalog=new Catalog(s);
        for(JSONObject e:s.db.rows("product")){
            String cat=e.optString("category");if(cat.isEmpty())cat="Uncategorised";
            if(key.equals("categories")){
                String line=cat+"   /   "+e.optString("unit","pc");
                counts.put(line,counts.getOrDefault(line,0)+1);continue;
            }
            if(!e.optBoolean("track"))continue;
            int q=s.db.quantity(e.optString("id"));
            if(key.equals("low")&&q>e.optInt("minimum"))continue;
            shown++;
            boolean adjust=key.equals("stock");
            u.item(b,e.optString("name"),catalog.detail(e)+(adjust?"\nTap to receive or remove units":""),
                adjust?()->adjust(e):null);
        }
        counts.forEach((name,count)->u.item(b,name,count+" items",null));
        if(shown==0&&counts.isEmpty())u.note(b,key.equals("low")?"No items at their reorder level.":"No tracked items to display.");
    }
    private void adjust(JSONObject item){
        LinearLayout fields=u.col();u.pad(fields,18,8);
        EditText qty=u.field(fields,"Quantity",2,7);
        EditText reason=u.field(fields,"Reason",1,75);
        new AlertDialog.Builder(s.app).setTitle(item.optString("name")).setView(fields)
            .setPositiveButton("Add",(d,i)->adjust(item,qty,reason,1))
            .setNeutralButton("Remove",(d,i)->adjust(item,qty,reason,-1))
            .setNegativeButton("Cancel",null).show();
    }
    private void adjust(JSONObject item,EditText qty,EditText reason,int sign){
        try{
            int q=Integer.parseInt(entry(qty));
            if(q<1||q>1000000||entry(reason).isEmpty())throw new IllegalArgumentException("Enter quantity and reason");
            JSONObject line=obj("name",item.optString("name"),"id",item.optString("id"),"track",true,"qty",q);
            if(s.save(event("stock",entry(reason),0).put("direction",sign).put("lines",new JSONArray().put(line)),false))
                s.app.show("stock");
        }catch(Exception ex){u.say(ex.getMessage());}
    }
    private void ledger(){
        List<JSONObject> all=new ArrayList<>();
        for(String k:new String[]{"stock","sale","settle","purchase","return","product"})all.addAll(s.db.rows(k,150));
        all.sort((a,c)->Long.compare(c.optLong("time"),a.optLong("time")));
        u.note(b,"Latest 150 documents per activity. Opening quantities are included.");
        for(JSONObject e:all){
            String k=e.optString("kind");
            if(k.equals("product")){
                if(e.optBoolean("track"))u.item(b,e.optString("name"),"Opening   +"+e.optInt("stock")+"  ·  "+date(e),null);
                continue;
            }
            int sign=k.equals("sale")||k.equals("settle")?-1:e.optInt("direction",1);
            JSONArray lines=e.optJSONArray("lines");
            if(lines==null)continue;
            for(int i=0;i<lines.length();i++){
                JSONObject l=lines.optJSONObject(i);if(!l.optBoolean("track",true))continue;
                u.item(b,l.optString("name")+"   "+(sign==1?"+":"−")+l.optInt("qty"),k+"  ·  "+date(e)+"  ·  "+e.optString("name"),null);
            }
        }
    }
    long outstanding(JSONObject e){
        if(s.db.has(e.optString("id"),"return"))return 0;
        return e.optLong("amount")-e.optLong("paid",e.optLong("amount"))-s.db.collected(e.optString("id"));
    }
    void dues(boolean history){
        if(history){
            u.go(b,"Settle an outstanding bill",true,()->s.app.show("dues"));
            for(JSONObject e:s.db.rows("payment"))
                u.item(b,e.optString("name")+"   "+money(e.optLong("amount")),date(e)+"  ·  "+e.optString("mode")+"  "+e.optString("note"),null);
            return;
        }
        for(String kind:new String[]{"sale","purchase"}){
            boolean supplier=kind.equals("purchase");
            if(supplier&&s.app.access.level<2)continue;
            u.title(b,supplier?"Supplier payables":"Customer receivables");
            long sum=0;
            for(JSONObject e:s.db.rows(kind)){
                long due=outstanding(e);if(due<=0)continue;
                sum+=due;
                long days=Math.max(0,(System.currentTimeMillis()-e.optLong("time"))/86400000);
                u.item(b,e.optString("name")+"   "+money(due),date(e)+"   ·   "+days+" days outstanding",()->{
                    String text=s.app.profile.optString("shop")+"\nBill #"+e.optString("id").substring(0,8)+"  "+date(e)+"\nOutstanding "+money(due);
                    new AlertDialog.Builder(s.app).setTitle(e.optString("name")).setMessage(text)
                        .setPositiveButton(supplier?"Pay supplier":"Collect",(d,i)->payment(e,due,supplier))
                        .setNeutralButton("Share reminder",(d,i)->u.share(text)).setNegativeButton("Close",null).show();
                });
            }
            u.note(b,"Total   "+money(sum));
        }
    }
    private void payment(JSONObject bill,long due,boolean supplier){
        LinearLayout fields=u.col();u.pad(fields,18,8);
        EditText value=u.field(fields,"Amount in ₹",8194,12);
        value.setText(java.math.BigDecimal.valueOf(due,2).toPlainString());
        String[] methods={"Cash","UPI","Card","Bank"};
        Spinner method=new Spinner(s.app);
        method.setAdapter(new ArrayAdapter<String>(s.app,android.R.layout.simple_spinner_dropdown_item,methods));u.add(fields,method,8);
        new AlertDialog.Builder(s.app).setTitle("Balance "+money(due)).setView(fields)
            .setPositiveButton("Record",(d,i)->{
                try{
                    long p=paise(entry(value));
                    if(p<=0||p>due||outstanding(bill)!=due)throw new IllegalArgumentException("Check the current balance");
                    JSONObject e=event("payment",bill.optString("name"),p).put("invoice",bill.optString("id"))
                        .put("before",due).put("supplier",supplier).put("mode",method.getSelectedItem().toString());
                    if(s.save(e,false))s.app.show("dues");
                }catch(Exception ex){u.say(ex.getMessage());}
            }).setNegativeButton("Cancel",null).show();
    }
    private void journal(String key){
        boolean duty=key.equals("attendance");
        boolean cash=key.equals("cash");
        String[] modes=duty?new String[]{"Clock in","Clock out"}:cash?new String[]{"Cash in","Cash out","Count"}:
            key.equals("expense")?new String[]{"Rent","Utilities","Wages","Travel","Supplies","Other"}:
            new String[]{"Repair","Service","Warranty","AMC"};
        Spinner method=new Spinner(s.app);
        method.setAdapter(new ArrayAdapter<String>(s.app,android.R.layout.simple_spinner_dropdown_item,modes));
        u.add(b,method,12);
        EditText name=u.field(duty?"Staff name":key.equals("maintenance")?"Asset name":"Description");
        EditText value=duty?null:u.field(b,"Amount in ₹",8194,12);
        EditText note=u.field("Notes (optional)");
        u.go(b,"Save entry",true,()->{
            try{
                long amount=duty?0:paise(entry(value));
                if(key.equals("expense")&&amount==0)throw new IllegalArgumentException("Enter a positive amount");
                JSONObject e=event(key,entry(name),amount).put("note",entry(note)).put("mode",method.getSelectedItem().toString());
                if(s.save(e,false))s.app.show(key);
            }catch(Exception ex){u.say(ex.getMessage());}
        });
        for(JSONObject e:s.db.rows(key,100))u.item(b,e.optString("name")+(duty?"":"   "+money(e.optLong("amount"))),
            e.optString("mode")+"   "+date(e)+"\n"+e.optString("note"),null);
    }
}
