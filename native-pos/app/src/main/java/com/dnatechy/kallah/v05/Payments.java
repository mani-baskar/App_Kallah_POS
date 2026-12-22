package com.dnatechy.kallah.v05;

import android.app.AlertDialog;
import android.widget.*;
import org.json.*;
import java.util.*;
import static com.dnatechy.kallah.v05.core.Json.*;
import static com.dnatechy.kallah.v05.Shop.*;

/** Explicitly linked documents only. Never merge parties by name. */
final class Payments {
    final Shop s;
    Payments(Shop value){s=value;}
    void allocate(JSONObject party,boolean supplier){
        if(s.app.db!=s.db||!s.app.access.canWrite("payment")||supplier&&s.app.access.level<2)return;
        Ui u=s.u;
        Operations ops=new Operations(s);
        List<JSONObject> bills=new ArrayList<>();
        for(JSONObject e:s.db.rows(supplier?"purchase":"sale"))
            if(party.optString("id").equals(e.optString("partyId"))&&ops.outstanding(e)>0)bills.add(e);
        bills.sort(Comparator.comparingLong(e->e.optLong("time")));
        if(bills.isEmpty()){u.say("No outstanding bills");return;}
        LinearLayout fields=u.col();u.pad(fields,18,6);
        long sum=0;
        for(JSONObject e:bills)sum+=ops.outstanding(e);
        u.note(fields,bills.size()+" open bills  ·  "+money(sum)+" outstanding\nOldest first. Records payments only.");
        EditText value=u.field(fields,"Amount ₹",8194,12);
        Spinner method=new Spinner(s.app);
        method.setAdapter(new ArrayAdapter<String>(s.app,android.R.layout.simple_spinner_dropdown_item,new String[]{"Cash","UPI","Card","Bank"}));
        u.add(fields,method,8);
        AlertDialog dialog=new AlertDialog.Builder(s.app).setTitle(party.optString("name")).setView(fields)
            .setPositiveButton("Review",null).setNegativeButton("Cancel",null).create();
        dialog.show();
        dialog.getButton(AlertDialog.BUTTON_POSITIVE).setOnClickListener(v->{
            if(s.app.db!=s.db)return;
            try{
                long requested=paise(entry(value)),balance=requested;
                List<JSONObject> entries=new ArrayList<>();
                String batch=UUID.randomUUID().toString();
                StringBuilder review=new StringBuilder();
                for(JSONObject bill:bills){
                    if(balance<=0)break;
                    long due=ops.outstanding(bill),part=Math.min(due,balance);
                    if(part<=0)continue;
                    String id=bill.optString("id");
                    entries.add(event("payment",party.optString("name"),part)
                        .put("invoice",id).put("before",due).put("supplier",supplier)
                        .put("mode",method.getSelectedItem().toString()).put("batchId",batch));
                    review.append("#").append(id.substring(0,8)).append("   ").append(money(part)).append('\n');
                    balance-=part;
                }
                if(requested==0||balance>0){value.setError("Enter a positive amount within the balance");return;}
                if(entries.size()>20){value.setError("Split into groups of 20 bills or fewer");return;}
                u.ask((supplier?"Paid ":"Collected ")+money(requested)+"?",review.toString(),"Record",()->{
                    if(s.app.db!=s.db)return;
                    try{
                        s.db.recordPayments(entries);
                        if(s.app.sync!=null)s.app.sync.now();
                        dialog.dismiss();s.app.show("payment");
                    }catch(Exception ex){u.say("No payments recorded. Refresh and check balances.");}
                });
            }catch(Exception ex){u.say(ex.getMessage());}
        });
    }
}
