package com.dnatechy.kallah.v05;

import android.widget.*;
import android.text.*;
import android.view.*;
import android.app.AlertDialog;
import java.util.*;
import org.json.*;
import static com.dnatechy.kallah.v05.Shop.*;
import static com.dnatechy.kallah.v05.core.Json.*;
import static com.dnatechy.kallah.v05.Ui.*;

final class Billing {
    final Shop s;
    final Ui u;
    final LinearLayout body;
    final LinkedHashMap<String,JSONObject> cart=new LinkedHashMap<>();
    final List<JSONObject> products;
    private LinearLayout summary,results;
    private EditText ref;
    private String query="";
    private boolean purchase;
    Billing(Shop shop){s=shop;u=s.u;body=s.body;products=s.db.rows("product");}
    void render(boolean buying){
        purchase=buying;
        u.title(body,buying?"Receive stock":"New bill");
        if(products.isEmpty()){
            u.note(body,"Add a product before creating a bill.");
            u.go(body,"Add item",true,()->new Catalog(s).create());return;
        }
        if(!buying){
            JSONObject saved=s.db.draft();
            JSONArray lines=saved.optJSONArray("lines");
            if(lines!=null)for(int i=0;i<lines.length();i++){
                JSONObject l=lines.optJSONObject(i);cart.put(l.optString("id"),l);
            }
        }
        ref=u.field(buying?"Supplier and bill no.":s.type.dining()?"Table number or takeaway name":"Customer / reference (optional)");
        if(!buying){
            ref.setText(s.db.draft().optString("ref"));
            ref.addTextChangedListener(new TextWatcher(){
                public void beforeTextChanged(CharSequence t,int a,int b,int c){}
                public void onTextChanged(CharSequence t,int a,int b,int c){}
                public void afterTextChanged(Editable e){saveDraft();}
            });
        }
        summary=u.add(body,u.col(),0);
        EditText search=u.field("Find by name, variant or barcode");
        results=u.add(body,u.col(),0);results.setPadding(0,0,0,u.dp(22));
        search.addTextChangedListener(new TextWatcher(){
            public void beforeTextChanged(CharSequence t,int a,int b,int c){}
            public void onTextChanged(CharSequence t,int a,int b,int c){}
            public void afterTextChanged(Editable e){query=e.toString().trim().toLowerCase(Locale.ROOT);list();}
        });
        list();draw();
    }
    private void list(){
        results.removeAllViews();Catalog catalog=new Catalog(s);
        int count=0;
        for(JSONObject p:products){
            if(!query.isEmpty()&&!(p.optString("name")+" "+p.optString("barcode")+" "+p.optString("batch")).toLowerCase(Locale.ROOT).contains(query))continue;
            if(++count>50){u.note(results,"Narrow your search to see more items.");break;}
            u.item(results,"＋  "+p.optString("name"),catalog.detail(p),()->{
                if(!purchase&&Catalog.expired(p)){u.say("This batch has expired.");return;}
                if(purchase){
                    EditText cost=new EditText(s.app);cost.setHint("Unit purchase cost ₹");cost.setInputType(8194);
                    new AlertDialog.Builder(s.app).setTitle(p.optString("name")).setView(cost)
                        .setPositiveButton("Add",(d,i)->{try{change(p,1,paise(entry(cost)));}catch(Exception e){u.say(e.getMessage());}})
                        .setNegativeButton("Cancel",null).show();
                }else change(p,1,p.optLong("amount"));
            });
        }
        if(count==0)u.note(results,"No matching products.");
    }
    private void change(JSONObject item,int step,long price){
        String id=item.optString("id");
        JSONObject old=cart.get(id);
        int qty=(old==null?0:old.optInt("qty"))+step;
        if(qty>1000000||cart.size()>=100&&old==null){u.say("Line limit reached");return;}
        if(qty<=0)cart.remove(id);
        else cart.put(id,obj("id",id,"qty",qty,"name",item.optString("name"),"price",price,
            "track",item.optBoolean("track"),"batch",item.optString("batch"),"expiry",item.optString("expiry")));
        draw();
    }
    private JSONArray lines(){JSONArray list=new JSONArray();for(JSONObject line:cart.values())list.put(line);return list;}
    private long total(){
        long n=0;
        for(JSONObject l:cart.values()){
            n+=l.optLong("price")*l.optLong("qty");
            if(n>100000000000L)return -1;
        }
        return n;
    }
    private void saveDraft(){
        if(!purchase)s.db.draft(obj("lines",lines(),"ref",entry(ref)));
    }
    private void draw(){
        summary.removeAllViews();
        saveDraft();
        if(cart.isEmpty()){u.note(summary,"Tap an item to add it.");return;}
        LinearLayout card=u.card(summary);
        for(JSONObject l:cart.values()){
            LinearLayout r=u.add(card,u.row(),5);long price=l.optLong("price");int qty=l.optInt("qty");
            u.flex(r,u.text(l.optString("name")+"\n"+qty+" × "+money(price),15,INK,true));
            r.addView(u.button("−",false,()->change(l,-1,price)));
            r.addView(u.button("＋",false,()->change(l,1,price)));
        }
        long amount=total();
        if(amount<0){u.note(card,"Total too large. Reduce the quantity.");return;}
        u.go(card,(purchase?"Receive  ":"Collect  ")+money(amount),true,()->{
            if(purchase){submit("purchase","Supplier");return;}
            new AlertDialog.Builder(s.app).setTitle("Collect "+money(amount))
                .setItems(new String[]{"Cash","UPI","Card"},(d,i)->submit("sale",new String[]{"Cash","UPI","Card"}[i])).show();
        });
        if(!purchase){
            LinearLayout actions=u.add(card,u.row(),8);
            u.flex(actions,u.button(s.type.dining()?"Send KOT":"Save order",false,()->submit(s.type.dining()?"kot":"order","Open")));
            u.flex(actions,u.button("Quote",false,()->submit("quote","Estimate")));
        }
    }
    private void submit(String kind,String mode){
        if(cart.isEmpty())return;
        try{
            if(kind.equals("sale")||kind.equals("kot")||kind.equals("order"))
                Tickets.checkStock(s,lines());
            String note=entry(ref);
            if(kind.equals("kot")&&note.isEmpty())note="Takeaway";
            String name=note.isEmpty()?purchase?"Purchase":"Counter":note;
            JSONObject e=event(kind,name,total()).put("mode",mode).put("lines",lines());
            if(s.save(e,!purchase)){
                cart.clear();
                s.app.show(kind.equals("kot")||kind.equals("order")?"orders":"home");
                if(kind.equals("sale"))new Receipts(s).auto(e);
                new Tickets(s).view(e);
            }
        }catch(Exception ex){u.say(ex.getMessage());}
    }
}
