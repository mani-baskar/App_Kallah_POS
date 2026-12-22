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
        for(JSONObject e:list)billCard(e);
    }
    void billCard(JSONObject e){
        boolean returned=s.db.has(e.optString("id"),"return");
        s.u.item(s.body,e.optString("name")+"   "+money(e.optLong("amount")),
            date(e)+"  •  "+(returned?"Returned":e.optString("mode")),()->view(e));
    }
    void view(JSONObject e){
        String receipt=Receipts.text(s,e);
        AlertDialog.Builder d=new AlertDialog.Builder(s.app).setMessage(receipt).setPositiveButton("Share",(v,i)->s.u.share(receipt))
            .setNeutralButton("Print",(v,i)->new Receipts(s).print(receipt));
        if(Arrays.asList("sale","settle").contains(e.optString("kind"))&&!s.db.has(e.optString("id"),"return"))
            d.setNegativeButton("Return",(v,i)->s.u.ask("Return entire bill?","Restore quantities to their original items and reverse net sales.","Return",()->transition(e,"return","Full return")));
        d.show();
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
            if(s.save(next,false)){
                s.app.show(kind.equals("return")?"return":s.app.page);
                if(kind.equals("settle")){new Receipts(s).auto(next);view(next);}
            }
        }catch(Exception ex){s.u.say(ex.getMessage());}
    }
}
