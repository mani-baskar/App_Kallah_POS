package com.dnatechy.kallah.v05;

import android.app.AlertDialog;
import android.text.InputType;
import android.widget.*;
import com.dnatechy.kallah.v05.core.*;
import java.util.*;
import java.text.DateFormat;
import org.json.*;
import static com.dnatechy.kallah.v05.Ui.*;
import static com.dnatechy.kallah.v05.core.Json.*;

final class Shop {
    final MainActivity app;
    final Store db;
    final Business type;
    final Ui u;
    final LinearLayout body;
    Shop(MainActivity a){app=a;db=a.db;type=a.business;u=a.ui;body=u.body;}
    static String label(String key){
        switch(key){
            case "bill":return "New bill";
            case "home":return "Home";
            case "kitchen":return "Kitchen";
            case "orders":return "Orders";
            case "sale":return "Sales";
            case "product":return "Products";
            case "purchase":return "Purchase";
            case "reports":return "Reports";
            case "expiry":return "Expiry";
            case "return":return "Returns";
            case "quote":return "Quotations";
            case "customer":return "Customers";
            case "supplier":return "Suppliers";
            case "payment":return "Collections";
            case "cash":return "Cash entries";
            case "expense":return "Expenses";
            case "booking":return "Bookings";
            case "staff":return "Employees";
            case "asset":return "Assets";
            case "devices":return "Devices";
            case "settings":return "Settings";
            default:return key;
        }
    }
    void render(String key){
        switch(key){
            case "home":dashboard();break;
            case "bill":new Billing(this).render(false);break;
            case "purchase":new Billing(this).render(true);break;
            case "product":new Catalog(this).render(false);break;
            case "expiry":new Catalog(this).render(true);break;
            case "orders":case "kitchen":new Tickets(this).openOrders();break;
            case "sale":case "return":case "quote":new Tickets(this).history(key);break;
            case "reports":reports();break;
            case "devices":devices();break;
            case "settings":settings();break;
            default:register(key);
        }
    }
    static String entry(EditText e){return e.getText().toString().trim();}
    static String date(JSONObject e){return DateFormat.getDateTimeInstance(DateFormat.MEDIUM,DateFormat.SHORT).format(new Date(e.optLong("time")));}
    static long midnight(){Calendar c=Calendar.getInstance();c.set(Calendar.HOUR_OF_DAY,0);c.set(Calendar.MINUTE,0);c.set(Calendar.SECOND,0);c.set(Calendar.MILLISECOND,0);return c.getTimeInMillis();}
    boolean save(JSONObject e,boolean clearCart){
        try {
            db.save(e,clearCart);
            if(app.sync!=null)app.sync.now();
            app.updateStatus();return true;
        }catch(Exception ex){u.say("Not saved. "+ex.getMessage());return false;}
    }
    long sales(long from){return db.total("sale",from)+db.total("settle",from)-db.total("return",from);}
    void dashboard(){
        LinearLayout summary=u.card(body);summary.setBackground(u.bg(INK,20));u.pad(summary,20,20);
        u.add(summary,u.text("TODAY   /   NET SALES",13,0xffa3d9cc,true),0);
        u.add(summary,u.text(money(sales(midnight())),32,WHITE,true),8);
        u.add(summary,u.text(db.rows("open").size()+" open orders     •     "+money(db.total("expense",midnight()))+" expenses",14,WHITE,false),10);
        List<JSONObject> review=db.rows("review");
        if(!review.isEmpty()){
            u.title(body,"Check duplicate activity");
            u.note(body,"Another device changed this ticket. These entries are excluded from totals. Check any payments manually.");
            for(JSONObject e:review)u.item(body,e.optString("kind")+" / "+e.optString("name")+"   "+money(e.optLong("amount")),
                date(e)+" / "+e.optString("mode"),()->new AlertDialog.Builder(app).setTitle("Review only")
                .setMessage(Receipts.text(this,e)).setPositiveButton("Close",null).show());
        }
        u.title(body,"Quick access");
        String[] keys=type.primary();
        for(int i=0;i<keys.length;i+=2){
            LinearLayout row=u.add(body,u.row(),9);
            for(int j=i;j<i+2;j++){
                String k=keys[j];
                TextView tile=u.button(k.equals("product")?type.catalog:label(k),j==0,()->app.show(k));
                tile.setMinHeight(u.dp(70));u.flex(row,tile);
            }
        }
        if(!type.stock&&type.dining())u.note(body,"Menu stock is off. Enable tracking per item in "+type.catalog+".");
        if(type.batches())u.go(body,"Review batches and expiry",false,()->app.show("expiry"));
        u.title(body,"Recent bills");
        List<JSONObject> list=new Tickets(this).bills(4);
        if(list.isEmpty())u.note(body,"Your first bill will appear here.");
        for(int i=0;i<Math.min(list.size(),4);i++)new Tickets(this).billCard(list.get(i));
    }
    void reports(){
        u.title(body,"Sales report");
        for(long start:new long[]{midnight(),0}){
            LinearLayout card=u.card(body);
            u.add(card,u.text(start==0?"All time":"Today",17,GREEN,true),0);
            u.title(card,money(sales(start))+" net sales");
            for(String k:new String[]{"sale","settle","return","purchase","expense","payment"}){
                String t=k.equals("settle")?"Settled orders":k.equals("sale")?"Counter sales":label(k);
                u.note(card,t+"    "+money(db.total(k,start)));
            }
        }
        u.go(body,"Share daily summary",false,()->u.share(app.profile.optString("shop")+"\n"+DateFormat.getDateInstance().format(new Date())+"\nNet sales "+money(sales(midnight()))+"\nExpenses "+money(db.total("expense",midnight()))));
    }
    void register(String key){
        String title=label(key);u.title(body,title);
        boolean moneyField=Arrays.asList("expense","cash","payment","asset").contains(key);
        EditText name=u.field(moneyField?"Description or party name":"Name");
        EditText details=u.field(key.equals("booking")?"Date, time and contact":"Phone or notes (optional)");
        EditText amount=moneyField?u.field(body,"Amount in ₹",8194,12):null;
        u.go(body,"Save entry",true,()->{
            try{
                long p=amount==null?0:paise(entry(amount));
                if(amount!=null&&p==0)throw new IllegalArgumentException("Enter a positive amount");
                JSONObject e=event(key,entry(name),p).put("note",entry(details));
                if(save(e,false))app.show(key);
            }catch(Exception ex){u.say(ex.getMessage());}
        });
        for(JSONObject e:db.rows(key))u.item(body,e.optString("name")+(moneyField?"   "+money(e.optLong("amount")):""),e.optString("note")+"  ·  "+date(e),null);
    }
    void settings(){
        u.title(body,"Shop settings");
        u.item(body,app.profile.optString("shop"),type.title+"  •  Branch "+app.profile.optString("branch"),null);
        u.go(body,"Manage devices",false,()->app.show("devices"));
        u.go(body,"Receipt printer",false,()->new Receipts(this).setup());
        u.note(body,"KALLAH POS  •  V05 DEV\nOnly this shop's Android V05 devices share these records.");
        u.go(body,app.preview?"Leave local demo":"Lock and sign in again",false,()->{
            if(app.inFlightNow()){u.say("Wait for the current request");return;}
            if(!app.preview)app.vault.clear("account");
            app.closeStore();new Onboarding(app).phone();
        });
    }
    void devices(){
        u.title(body,"Linked devices");
        if(app.preview){u.note(body,"Local preview is isolated. Device linking requires DEV sign-in.");return;}
        u.note(body,"To add a device, sign in there with the same owner number and approve its own DEV Admin code. Linked devices have owner access.");
        u.note(body,"This installation  •  "+app.vault.get("install").substring(0,8));
        app.post("devices",obj(),data->{
            if(!app.page.equals("devices"))return;
            JSONArray list=data.optJSONArray("devices");if(list==null)return;
            for(int i=0;i<list.length();i++){
                JSONObject row=list.optJSONObject(i);
                if(row.optBoolean("current"))u.item(body,row.optString("label"),"This device",null);
                else u.item(body,row.optString("label"),"Remove access  ›",()->u.ask("Remove device?","Sync that device first. Unsent bills will stay on it.","Remove",()->
                    app.post("devices",obj("remove",row.optLong("id")),r->app.show("devices"))));
            }
        });
    }
}
