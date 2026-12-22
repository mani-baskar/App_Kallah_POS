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
            case "home":return "Quick access";
            case "alerts":return "Shop alerts";
            case "help":return "Help";
            case "journal":return "Activity log";
            case "trends":return "KPI & Trends";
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
            case "loyalty":return "Loyalty";
            case "feedback":return "Feedback";
            case "followup":return "Follow-up";
            case "vendorquote":return "Supplier quotation";
            case "leave":return "Leave";
            case "payroll":return "Payroll record";
            case "incentive":return "Incentive";
            case "assignment":return "Asset assignment";
            case "warranty":return "Warranty or AMC";
            case "lifecycle":return "Lifecycle update";
            case "team":return "Team access";
            case "tables":return "Tables & seating";
            case "printer":return "Receipt printer";
            case "sync":return "Sync centre";
            case "inventory":return "Stock balance";
            case "stock":return "Adjust stock";
            case "ledger":return "Stock ledger";
            case "categories":return "Categories & units";
            case "low":return "Reorder alerts";
            case "dues":return "Credit & dues";
            case "purchases":return "Goods received";
            case "po":return "Purchase orders";
            case "attendance":return "Attendance";
            case "maintenance":return "Maintenance";
            case "branch":return "Branch directory";
            default:return key;
        }
    }
    void render(String key){
        switch(key){
            case "home":dashboard();break;
            case "alerts":alerts();break;
            case "help":guide();break;
            case "journal":journal(body,Long.MAX_VALUE);break;
            case "bill":new Billing(this).render(false);break;
            case "purchase":new Billing(this).render(true);break;
            case "product":new Catalog(this).render(false);break;
            case "expiry":new Catalog(this).render(true);break;
            case "orders":case "kitchen":new Tickets(this).openOrders();break;
            case "sale":case "return":case "quote":new Tickets(this).history(key);break;
            case "reports":new Reports(this).render();break;
            case "trends":new Reports(this).trends();break;
            case "team":new Team(this).render();break;
            case "printer":new Receipts(this).setup();break;
            case "tables":case "sync":case "inventory":case "stock":case "ledger":
            case "low":case "categories":case "dues":case "purchases":case "attendance":
            case "maintenance":case "po":case "cash":case "expense":case "payment":
                new Operations(this).render(key);break;
            case "customer":case "supplier":case "staff":case "asset":new Operations(this).directory(key);break;
            case "devices":devices();break;
            case "settings":settings();break;
            case "branch":case "booking":register(key);break;
            default:throw new IllegalArgumentException("Unknown page");
        }
    }
    static String entry(EditText e){return e.getText().toString().trim();}
    static String date(JSONObject e){return DateFormat.getDateTimeInstance(DateFormat.MEDIUM,DateFormat.SHORT).format(new Date(e.optLong("time")));}
    static long midnight(){Calendar c=Calendar.getInstance();c.set(Calendar.HOUR_OF_DAY,0);c.set(Calendar.MINUTE,0);c.set(Calendar.SECOND,0);c.set(Calendar.MILLISECOND,0);return c.getTimeInMillis();}
    boolean save(JSONObject e,boolean clearCart){
        try {
            if(app.db!=db||app.access==null||!app.access.canWrite(e.optString("kind")))
                throw new IllegalStateException("Sign in with the correct role");
            db.save(e,clearCart);
            if(app.sync!=null)app.sync.now();
            app.updateStatus();return true;
        }catch(Exception ex){u.say("Not saved. "+ex.getMessage());return false;}
    }
    long sales(long from){return db.total("sale",from)+db.total("settle",from)-db.total("return",from);}
    void dashboard(){
        LinearLayout summary=u.card(body);summary.setBackground(u.bg(HERO,20));u.pad(summary,18,16);
        int open=db.rows("open").size();
        u.add(summary,u.text(type.dining()?"SERVICE   /   LIVE":"COUNTER   /   TODAY",12,0xffffcabe,true),0);
        int drafts=db.draftCount();
        u.add(summary,u.text(open+" open order"+(open==1?"":"s"),26,android.graphics.Color.WHITE,true),6);
        LinearLayout row0=u.add(summary,u.row(),8);
        u.flex(row0,u.text(drafts+" held bill"+(drafts==1?"":"s"),14,android.graphics.Color.WHITE,false));
        if(app.access.level>=2){
            TextView kpi=u.button("KPI & Trends  ›",false,app::unlockMetrics);
            u.pad(kpi,10,4);kpi.setTextSize(13);kpi.setMinHeight(u.dp(38));row0.addView(kpi);
        }
        summary.setOnClickListener(v->app.show("orders"));
        List<JSONObject> review=db.rows("review");
        if(!review.isEmpty()){
            u.title(body,"Check duplicate activity");
            u.note(body,"Another device changed this ticket. These entries are excluded from totals. Check any payments manually.");
            for(JSONObject e:review)u.item(body,e.optString("kind")+" / "+e.optString("name")+"   "+money(e.optLong("amount")),
                date(e)+" / "+e.optString("mode"),()->new AlertDialog.Builder(app).setTitle("Review only")
                .setMessage(Receipts.text(this,e)).setPositiveButton("Close",null).show());
        }
        LinearLayout tools=u.add(body,u.row(),16);
        u.flex(tools,u.text("Quick access",20,INK,true));
        tools.addView(u.button("Edit",false,app.nav::customise));
        LinkedHashSet<String> actions=new LinkedHashSet<>(Arrays.asList(app.nav.quick()));
        if(app.vault.get(app.nav.preference()).isEmpty())Collections.addAll(actions,"bill","product","orders","sale","customer","quote","booking");
        actions.removeIf(k->!app.nav.visible(k));
        String[] keys=new ArrayList<>(actions).subList(0,Math.min(6,actions.size())).toArray(new String[0]);
        int columns=app.getResources().getConfiguration().screenWidthDp>=600?3:2;
        for(int i=0;i<keys.length;i+=columns){
            LinearLayout row=u.add(body,u.row(),9);
            for(int j=i;j<Math.min(i+columns,keys.length);j++){
                String k=keys[j];
                TextView tile=u.shortcut(k,k.equals("product")?type.catalog:label(k),j==0,()->app.show(k));
                u.flex(row,tile);
            }
        }
        if(app.preview)u.note(body,"Sample items are ready. Try a bill, print or return on this device.");
        if(type.batches())u.go(body,"Review batches and expiry",false,()->app.show("expiry"));
        u.go(body,"Browse all modules   ›",false,app.nav::menu);
        u.title(body,"Recent bills");
        List<JSONObject> list=new Tickets(this).bills(4);
        if(list.isEmpty())u.note(body,"Your first bill will appear here.");
        for(int i=0;i<Math.min(list.size(),4);i++)new Tickets(this).billCard(list.get(i));
    }
    void register(String key){
        String title=label(key);u.title(body,title);
        EditText name=u.field("Name");
        EditText details=u.field(key.equals("booking")?"Date, time and contact":"Phone or notes (optional)");
        if(key.equals("branch"))u.note(body,"Directory only. This does not create or switch a server branch.");
        u.go(body,"Save entry",true,()->{
            try{
                JSONObject e=event(key,entry(name),0).put("note",entry(details));
                if(save(e,false))app.show(key);
            }catch(Exception ex){u.say(ex.getMessage());}
        });
        for(JSONObject e:db.rows(key))u.item(body,e.optString("name"),e.optString("note")+"  ·  "+date(e),null);
    }
    void settings(){
        u.title(body,"Shop settings");
        u.item(body,app.profile.optString("shop"),type.title+"  •  Branch "+app.profile.optString("branch"),null);
        u.go(body,"Help & shortcuts",false,()->app.show("help"));
        if(app.access.level==3)u.go(body,"Activity log",false,()->app.show("journal"));
        u.go(body,"Colour theme",false,app.nav::themes);
        u.go(body,"Dashboard shortcuts",false,app.nav::customise);
        if(app.access.level==3)u.go(body,"Team access",false,()->app.show("team"));
        if(app.access.level==3)u.go(body,"Manage devices",false,()->app.show("devices"));
        u.go(body,"Receipt printer",false,()->app.show("printer"));
        u.go(body,"Sync centre",false,()->app.show("sync"));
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
        u.note(body,"Owner devices only. For an employee, use Team access and their own phone number.");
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
    private void alerts(){
        u.title(body,"Shop alerts");
        u.note(body,"From this device  ·  "+java.time.LocalDate.now());
        LinearLayout list=u.add(body,u.col(),0);
        if(!app.preview){
            if(!db.rows("review",1).isEmpty())u.item(list,"Review sync conflicts","Compare payments and stock before making corrections.",()->app.show("sync"));
            long pending=db.pending();
            if(pending>0)u.item(list,pending+" waiting to sync","Check connection and retry.",()->app.show("sync"));
        }
        if(db.draftCount()>0)u.item(list,"Held bills","Review saved carts before closing.",()->app.show("bill"));
        int open=db.rows("open").size();
        if(open>0)u.item(list,open+" open orders","Check the order queue.",()->app.show("orders"));
        java.time.LocalDate today=java.time.LocalDate.now();
        if(app.nav.visible("low")||app.nav.visible("expiry")){
            int[] counts=db.stockAlerts(today.plusDays(7).toString());
            if(app.nav.visible("low")&&counts[0]>0)u.item(list,"Reorder stock",counts[0]+" at or below the reorder level",()->app.show("low"));
            if(app.nav.visible("expiry")&&counts[1]>0)u.item(list,"Check batch dates",counts[1]+" expired or expiring within 7 days with stock remaining",()->app.show("expiry"));
        }
        for(String kind:new String[]{"followup","warranty"}){
            if(!app.access.canWrite(kind))continue;
            boolean customer=kind.equals("followup");
            String key=customer?"customer":"asset";
            Map<String,JSONObject> parents=new HashMap<>();
            for(JSONObject row:db.rows(key))parents.put(row.optString("id"),row);
            Map<String,JSONObject> latest=new LinkedHashMap<>();
            for(JSONObject row:db.rows(kind)){
                String id=row.optString("linked");
                if(!latest.containsKey(id)||row.optLong("time")>latest.get(id).optLong("time"))latest.put(id,row);
            }
            for(JSONObject row:latest.values()){
                JSONObject parent=parents.get(row.optString("linked"));
                String due=row.optString("date");
                if(parent==null||due.isEmpty()||due.compareTo(today.toString())>0)continue;
                u.item(list,parent.optString("name"),(customer?"Follow-up due":"Check warranty")+"  ·  "+due,
                    ()->new Operations(this).profile(parent));
            }
        }
        if(list.getChildCount()==0)u.note(body,"Nothing needs attention right now.");
        u.go(body,"Refresh alerts",false,()->app.show("alerts"));
        u.go(body,"Help & shortcuts",false,()->app.show("help"));
    }
    private void journal(LinearLayout list,long before){
        if(app.access.level!=3||app.db!=db)return;
        if(before==Long.MAX_VALUE){
            u.title(list,"Activity log");
            u.note(list,"Newest records on this device first. Times come from the originating device.");
        }
        List<JSONObject> page=db.journal(before);
        if(page.isEmpty())u.note(list,"No records yet.");
        for(int i=0;i<Math.min(40,page.size());i++){
            JSONObject entry=page.get(i),e=entry.optJSONObject("record");
            int state=entry.optInt("state");
            String status=state==2?"Review":app.preview?"Demo":state==1?"Pending":"Synced";
            String id=e.optString("id");
            u.item(list,label(e.optString("kind"))+"  ·  "+e.optString("name"),
                date(e)+"  ·  "+status+"  ·  #"+id.substring(0,Math.min(8,id.length())),state==2?()->app.show("sync"):null);
        }
        if(page.size()>40){
            LinearLayout more=u.add(list,u.col(),0);
            u.go(more,"Older records",false,()->{
                list.removeView(more);journal(list,page.get(39).optLong("seq"));
            });
        }
    }
    private void guide(){
        u.title(body,"Help & shortcuts");
        u.note(body,type.title+"  ·  "+app.access.title()+"  ·  Tap a topic to open it.");
        String[][] topics={
            {"bill","Make a sale","Search or scan an item. Set the quantity, check the total and select a payment method. Confirm funds before closing the bill."},
            {"orders","Resume an order","Open the order, check its items and settle it once."},
            {"return","Return a bill","Choose the original sale. Check stock and arrange the actual refund separately."},
            {"low","Reorder items","Check tracked stock against its minimum before ordering."},
            {"po","Receive stock","Open a purchase order and confirm its complete receipt once. Record the supplier payment separately."},
            {"dues","Collect a balance","Choose a customer and review open invoices before saving a payment."},
            {"printer","Print a receipt","Choose a connection and paper width. Use a test print before serving a customer."},
            {"sync","Check offline changes",app.preview?"Demo data stays on this device. Leave the demo from Settings to sign in.":"Review pending and conflicting entries. Keep app data intact until changes are reconciled."},
            {"team","Grant staff access","Match the phone number and request ID before selecting a role."},
            {"settings","Change appearance","Choose a theme and customise dashboard shortcuts."}
        };
        for(String[] topic:topics)if(app.nav.visible(topic[0]))u.item(body,topic[1],topic[2],()->app.show(topic[0]));
    }
}
