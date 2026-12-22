package com.dnatechy.kallah.v05;

import android.widget.LinearLayout;
import org.json.JSONObject;
import java.util.*;
import static com.dnatechy.kallah.v05.core.Json.*;
import static com.dnatechy.kallah.v05.Shop.*;
import static com.dnatechy.kallah.v05.Ui.*;

/** Daily cash view for this branch. A return alone does not prove a cash refund. */
final class Register {
    static long cash(JSONObject e){
        long part=e.optLong("paid",e.optLong("amount"));
        String mode=e.optString("mode");
        JSONObject tender=e.optJSONObject("tender");
        if(tender!=null)part=tender.optLong("Cash");
        else if(!mode.equals("Cash"))part=0;
        switch(e.optString("kind")){
            case "purchase":return -part;
            case "payment":return e.optBoolean("supplier")?-part:part;
            case "sale":case "settle":return part;
            case "expense":return "Cash".equals(e.optString("paidVia"))?-e.optLong("amount"):0;
            case "cash":
                switch(mode){
                    case "Cash in":case "Bank withdrawal":return e.optLong("amount");
                    case "Cash out":case "Cash refund":case "Bank deposit":return -e.optLong("amount");
                    default:return 0;
                }
            default:return 0;
        }
    }
    static void summary(Shop s){
        Ui u=s.u;
        long start=midnight();
        ArrayList<JSONObject> entries=new ArrayList<>();
        for(String k:new String[]{"sale","settle","purchase","payment","cash","expense"})
            for(JSONObject e:s.db.rows(k))if(e.optLong("time")>=start)entries.add(e);
        entries.sort(Comparator.comparingLong(e->e.optLong("time")));
        long in=0,out=0,opening=0,expected=0,difference=0;
        JSONObject count=null;int openings=0,unclassified=0;
        for(JSONObject e:entries){
            if("cash".equals(e.optString("kind"))){
                if(e.optString("mode").equals("Opening")){opening=e.optLong("amount");openings++;continue;}
                if(e.optString("mode").equals("Count")){
                    count=e;expected=opening+in-out;difference=e.optLong("amount")-expected;continue;
                }
            }
            if("expense".equals(e.optString("kind"))&&!e.has("paidVia"))unclassified++;
            long change=cash(e);if(change>0)in+=change;else out-=change;
        }
        LinearLayout summary=u.card(s.body);summary.setBackground(u.bg(HERO,18));
        u.add(summary,u.text("CASH IN DRAWER   /   TODAY",12,0xffffcabe,true),0);
        u.add(summary,u.text(money(opening+in-out),26,android.graphics.Color.WHITE,true),4);
        u.add(summary,u.text("Opening "+money(opening)+"\nIn "+money(in)+"   ·   Out "+money(out),14,android.graphics.Color.WHITE,false),6);
        if(count!=null)u.note(s.body,"Counted "+money(count.optLong("amount"))+" at "+date(count)+
            "\nExpected then "+money(expected)+"   ·   Difference "+money(difference));
        if(openings>1)u.note(s.body,"Several openings were recorded. Latest opening used. Check the branch ledger.");
        if(unclassified>0)u.note(s.body,unclassified+" older expenses excluded because the payment mode was missing.");
        u.note(s.body,"Opening is the start-of-day float. Count records the actual drawer. Enter cash refunds only when paid out.");
        u.go(s.body,"Day book",false,()->s.app.show("reports"));
    }
}
