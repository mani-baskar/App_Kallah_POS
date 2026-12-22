package com.dnatechy.kallah.v05;

import android.app.AlertDialog;
import android.text.InputType;
import android.widget.*;
import org.json.*;
import static com.dnatechy.kallah.v05.Shop.entry;
import static com.dnatechy.kallah.v05.core.Json.obj;

final class Team {
    final Shop s;
    Team(Shop s){this.s=s;}
    void render(){
        if(s.app.access.level!=3)return;
        Ui u=s.u;LinearLayout b=s.body;
        u.title(b,"Team access");
        u.note(b,"Employee • Counter sales and orders\nSenior employee • Also returns, discounts and collections\nManager • Also inventory, purchases, cash, expenses and reports\nOwner • Also team and device controls");
        if(s.app.preview){u.note(b,"Invitations require a connected owner account.");return;}
        LinearLayout card=u.card(b);
        u.note(card,"Ask the employee to request a code on their own phone. Match their full request ID before they verify. Never ask for their code.");
        EditText phone=u.field(card,"Employee mobile",InputType.TYPE_CLASS_PHONE,10);
        EditText request=u.field(card,"Login request ID",InputType.TYPE_CLASS_TEXT,36);
        String[] titles={"Employee","Senior employee","Manager"};
        String[] roles={"employee","senior_employee","manager"};
        u.go(card,"Choose access",true,()->{
            String id=entry(request),mobile=entry(phone);
            if(!mobile.matches("[6-9][0-9]{9}")||!id.matches("[0-9a-fA-F-]{36}")){
                u.say("Check the mobile and request ID");return;
            }
            new AlertDialog.Builder(s.app).setTitle("Assign role").setItems(titles,(d,i)->
                u.ask("Invite "+titles[i]+"?",mobile+" will be able to join "+s.app.profile.optString("shop")+
                    ". Access is subject to the plan device limit.","Invite",()->
                    s.app.post("team",obj("request_id",id,"mobile",mobile,"role",roles[i]),r->{
                        u.say("Invite saved. The employee can now verify and join.");
                        if(s.app.page.equals("team"))s.app.show("team");
                    }))).show();
        });
        u.title(b,"Active staff");
        s.app.post("team",obj(),data->{
            if(!s.app.page.equals("team"))return;
            JSONArray list=data.optJSONArray("members");
            if(list==null||list.length()==0){u.note(b,"No linked staff.");return;}
            for(int i=0;i<list.length();i++){
                JSONObject row=list.optJSONObject(i);
                String label="•••• "+row.optString("suffix")+"   ·   "+new Access(row.optString("role")).title();
                u.item(b,label,"Disable access  ›",()->u.ask("Disable "+label+"?",
                    "Sync the employee’s devices first. Offline devices are locked when they reconnect or their session expires.",
                    "Disable",()->s.app.post("team",obj("disable",row.optLong("id")),r->s.app.show("team"))));
            }
        });
    }
}
