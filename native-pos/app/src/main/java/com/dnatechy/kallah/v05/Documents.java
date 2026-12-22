package com.dnatechy.kallah.v05;

import org.json.*;
import static com.dnatechy.kallah.v05.core.Json.*;

/** Keep order and receipt separate. Only receipt changes stock. */
final class Documents {
    private final Shop s;
    Documents(Shop shop){s=shop;}
    void receive(JSONObject order){
        if(s.db!=s.app.db||!s.app.access.canWrite("purchase")||!"po".equals(order.optString("kind")))return;
        String id=order.optString("id");
        if(s.db.has(id,"purchase")){s.u.say("Order already received");return;}
        s.u.ask("Receive complete order?",order.optString("name")+"\n"+Receipts.lines(order)
            +"\n\n"+money(order.optLong("amount"))+" will be added to supplier dues. Record payment separately.",
            "Receive",()->{
                if(s.db!=s.app.db)return;
                try{
                    JSONObject receipt=event("purchase",order.getString("name"),order.getLong("amount"))
                        .put("lines",order.getJSONArray("lines")).put("ref",id)
                        .put("mode","Credit").put("paid",0);
                    if(order.has("partyId"))receipt.put("partyId",order.getString("partyId")).put("partyName",order.optString("partyName"));
                    if(s.save(receipt,false))s.app.show("purchases");
                }catch(Exception ex){s.u.say("Check the purchase order");}
            });
    }
}
