package com.dnatechy.kallah.v05;

import android.app.AlertDialog;
import com.dnatechy.kallah.v05.core.*;
import java.util.*;
import org.json.*;
import static com.dnatechy.kallah.v05.Shop.*;
import static com.dnatechy.kallah.v05.core.Json.*;
import static com.dnatechy.kallah.v05.Ui.*;

final class Tickets {
    final Shop s;
    Tickets(Shop shop){s=shop;}
    List<JSONObject> bills(){return bills(0);}
    List<JSONObject> bills(int limit){
        List<JSONObject> all=s.db.rows("sale",limit);all.addAll(s.db.rows("settle",limit));
        all.sort((a,b)->Long.compare(b.optLong("time"),a.optLong("time")));return all;
    }
    static void checkStock(Shop s,JSONArray lines){
        for(int i=0;i<lines.length();i++){
            JSONObject p=lines.optJSONObject(i);
            if(Catalog.expired(p))throw new IllegalArgumentException(p.optString("name")+" has expired");
            if(p.optBoolean("track")&&s.db.quantity(p.optString("id"))<p.optInt("qty"))
                throw new IllegalArgumentException("Insufficient stock for "+p.optString("name"));
        }
    }
    void history(String key){
        s.u.title(s.body,label(key));
        List<JSONObject> list=key.equals("sale")?bills():s.db.rows(key);
        if(list.isEmpty())s.u.note(s.body,key.equals("return")?"Open a saved bill in Sales to issue a full return.":"No records yet.");
        if(list.isEmpty())return;
        android.widget.EditText query=s.u.field("Find a name, bill ID, item or payment mode");
        android.widget.LinearLayout rows=s.u.add(s.body,s.u.col(),4);
        Runnable filter=()->{
            rows.removeAllViews();
            String term=entry(query).toLowerCase(Locale.ROOT);
            int count=0;
            for(JSONObject e:list){
                if(!term.isEmpty()&&!(e.optString("name")+" "+e.optString("partyName")+" "+e.optString("id")+" "+e.optString("mode")
                    +" "+Receipts.lines(e)).toLowerCase(Locale.ROOT).contains(term))continue;
                if(++count>100){s.u.note(rows,"Showing 100 results. Refine your search.");break;}
                billCard(rows,e);
            }
            if(count==0)s.u.note(rows,"No matching documents.");
        };
        query.addTextChangedListener(new android.text.TextWatcher(){
            public void beforeTextChanged(CharSequence t,int a,int b,int c){}
            public void onTextChanged(CharSequence t,int a,int b,int c){}
            public void afterTextChanged(android.text.Editable value){filter.run();}
        });
        filter.run();
    }
    void billCard(JSONObject e){billCard(s.body,e);}
    void billCard(android.widget.LinearLayout rows,JSONObject e){
        boolean returned=s.db.has(e.optString("id"),"return")||s.db.has(e.optString("id"),"movement");
        s.u.item(rows,e.optString("name")+"   "+money(e.optLong("amount")),
            "#"+e.optString("id").substring(0,8)+"   ·   "+date(e)+"  •  "+(returned?"Returned":e.optString("kind").equals("po")&&s.db.has(e.optString("id"),"purchase")?"Received":e.optString("mode")),()->view(e));
    }
    void view(JSONObject e){
        String receipt=Receipts.text(s,e);
        AlertDialog.Builder d=new AlertDialog.Builder(s.app).setMessage(receipt).setPositiveButton("Share",(v,i)->s.u.share(receipt))
            .setNeutralButton("Print / PDF",(v,i)->new AlertDialog.Builder(s.app).setTitle("Receipt")
                .setItems(new String[]{"Thermal printer","Android print or Save as PDF"},(dlg,index)->{
                    if(index==0)new Receipts(s).print(receipt);else new Receipts(s).printDocument(receipt);
                }).show());
        if(s.app.access.canWrite("return")&&Arrays.asList("sale","settle").contains(e.optString("kind"))&&!s.db.has(e.optString("id"),"return"))
            d.setNegativeButton("Return",(v,i)->s.u.ask("Return entire bill?","Restore quantities to their original items and reverse net sales.","Return",()->transition(e,"return","Full return")));
        if(e.optString("kind").equals("po")&&!s.db.has(e.optString("id"),"purchase")&&s.app.access.canWrite("purchase"))
            d.setNegativeButton("Receive",(v,i)->new Documents(s).receive(e));
        if(e.optString("kind").equals("quote"))
            d.setNegativeButton("Use in bill",(v,i)->useQuote(e));
        d.show();
    }
    private void useQuote(JSONObject quote){
        if(s.db!=s.app.db||!s.app.access.canWrite("sale"))return;
        JSONArray lines=quote.optJSONArray("lines");
        if(lines==null||lines.length()==0)return;
        int previous=s.app.cartSlot;
        for(int i=0;i<4;i++){
            int slot=(previous+i)%4;
            s.db.selectCart(slot);
            JSONObject draft=s.db.draft();
            JSONArray saved=draft.optJSONArray("lines");
            if((saved==null||saved.length()==0)&&draft.optString("ref").isEmpty()&&draft.optString("partyId").isEmpty()){
                s.db.draft(obj("lines",lines,"ref",quote.optString("name"),"partyId",quote.optString("partyId"),"partyName",quote.optString("partyName")));
                s.app.cartSlot=slot;s.app.show("bill");s.u.say("Estimate copied. Review before payment.");return;
            }
        }
        s.db.selectCart(previous);s.u.say("All four bills have drafts. Finish one first.");
    }
    void openOrders(){
        boolean kitchen=s.app.page.equals("kitchen");
        s.u.title(s.body,kitchen?"Kitchen tickets":"Running orders");
        s.u.go(s.body,"＋  New order",true,()->s.app.show("bill"));
        List<JSONObject> orders=s.db.rows("open");
        if(orders.isEmpty())s.u.note(s.body,"No open tickets.");
        for(JSONObject e:orders){
            boolean ready=s.db.has(e.optString("id"),"ready");
            android.widget.LinearLayout card=s.u.card(s.body);
            s.u.add(card,s.u.text(e.optString("name")+"  ·  "+(ready?"Ready":"Open"),18,INK,true),0);
            s.u.note(card,Receipts.lines(e));
            s.u.go(card,"View / print",false,()->view(e));
            if(!ready&&s.type.dining())s.u.go(card,"Mark ready",false,()->transition(e,"ready","Ready"));
            if(!kitchen)s.u.go(card,"Settle   "+money(e.optLong("amount")),true,()->
                new AlertDialog.Builder(s.app).setTitle("Payment received by").setItems(new String[]{"Cash","UPI","Card"},
                    (v,i)->transition(e,"settle",new String[]{"Cash","UPI","Card"}[i])).show());
        }
    }
    private void transition(JSONObject e,String kind,String mode){
        try{
            String id=e.getString("id");
            if(s.db.has(id,"settle")||s.db.has(id,kind))throw new IllegalStateException("Ticket has changed. Refresh first.");
            if(kind.equals("settle"))checkStock(s,e.getJSONArray("lines"));
            JSONObject next=event(kind,e.getString("name"),e.getLong("amount")).put("lines",e.getJSONArray("lines")).put("ref",id).put("mode",mode);
            if(!e.optString("partyId").isEmpty())next.put("partyId",e.optString("partyId")).put("partyName",e.optString("partyName"));
            if(kind.equals("return")){
                next.put("discount",e.optLong("discount")).put("taxBps",e.optInt("taxBps")).put("tax",e.optLong("tax"));
                next.put("originalMode",e.optString("mode")).put("originalPaid",e.optLong("paid",e.optLong("amount")));
            }
            if(s.save(next,false)){
                s.app.show(kind.equals("return")?"return":s.app.page);
                if(kind.equals("settle")){new Receipts(s).auto(next);view(next);}
            }
        }catch(Exception ex){s.u.say(ex.getMessage());}
    }
}
