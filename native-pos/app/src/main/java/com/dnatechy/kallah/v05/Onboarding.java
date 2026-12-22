package com.dnatechy.kallah.v05;

import android.widget.*;
import android.view.*;
import android.text.InputType;
import org.json.*;
import static com.dnatechy.kallah.v05.Ui.*;
import static com.dnatechy.kallah.v05.core.Json.*;
import com.dnatechy.kallah.v05.core.*;

final class Onboarding {
    private final MainActivity app;
    private final Ui ui;
    private final LinearLayout body;
    private boolean demo=false;
    Onboarding(MainActivity app){this.app=app;ui=app.ui;body=ui.body;}
    private void head(String step,String title,String message){
        ui.reset();
        LinearLayout brand=ui.add(body,ui.row(),18);
        ImageView icon=new ImageView(app);icon.setImageResource(R.mipmap.ic_launcher);
        brand.addView(icon,ui.dp(50),ui.dp(50));
        TextView name=ui.text("  KALLAH",24,ACCENT,true);ui.flex(brand,name);
        brand.addView(ui.text("V05  /  DEV",12,MUTED,true));
        ui.add(body,ui.text(step,13,ACCENT,true),30);
        ui.add(body,ui.text(title,29,INK,true),10);ui.note(body,message);
    }
    void phone(){
        if(app.inFlightNow())return;
        app.page="phone";app.token="";demo=false;
        head("01   /   SIGN IN","Welcome to KALLAH","Use your mobile number to set up a shop or join your existing business.");
        LinearLayout card=ui.card(body);
        ui.add(card,ui.text("Mobile number   •   India  +91",14,INK,true),0);
        EditText mobile=ui.field(card,"10-digit mobile number",InputType.TYPE_CLASS_PHONE,10);
        ui.go(card,"Continue   →",true,()->{
            String number=mobile.getText().toString().trim();
            if(!number.matches("[6-9][0-9]{9}")){mobile.setError("Enter your 10-digit number");return;}
            app.post("login/request",obj("protocol",4,"mobile",number,"installation",app.vault.get("install")),
                request->{
                    if(request.optInt("protocol")!=4){ui.say("DEV API update required. No shop was changed.");return;}
                    code(number,request);
                });
        });
        ui.note(card,"Use the code sent by SMS or supplied by your DEV Admin.");
        ui.go(body,"Explore a local demo",false,()->{if(!app.inFlightNow()){demo=true;choose();}});
        ui.note(body,"Demo data stays separate on this device.");
    }
    private void code(String phone,JSONObject r){
        app.page="code";
        boolean sms="sms".equals(r.optString("delivery"));int digits=sms?6:4;
        head("02   /   VERIFY","Enter the "+digits+"-digit code",(sms?"Check the SMS for +91 ••••••":"Get the code from DEV Admin for +91 ••••••")+phone.substring(6));
        LinearLayout card=ui.card(body);
        TextView id=ui.note(card,r.optString("request_id"));id.setTextIsSelectable(true);
        EditText otp=ui.field(card,sms?"000000":"0000",InputType.TYPE_CLASS_NUMBER|InputType.TYPE_NUMBER_VARIATION_PASSWORD,digits);
        otp.setGravity(Gravity.CENTER);otp.setLetterSpacing(.35f);otp.setTextSize(26);
        ui.go(card,"Verify and continue",true,()->{
            if(otp.length()!=digits){otp.setError("Enter all digits");return;}
            app.post("login/verify",obj("code",otp.getText().toString(),"request_id",r.optString("request_id"),
                "installation",app.vault.get("install"),"proof",r.optString("proof")),verified->{
                app.token=verified.optString("token");
                lookup();
            });
        });
        ui.note(card,"Staff joining a shop? Share the request ID with your owner before verifying. Keep the code private.");
        ui.note(card,"Valid for 5 minutes. Three attempts allowed.");
        ui.go(body,"Change number or request again",false,this::phone);
    }
    void resumeOwner(JSONObject saved){
        app.page="upgrade";
        head("ACCOUNT UPDATE","Resume your shop","Verify this device once to enable role-based access. Your bills and drafts remain on this device.");
        Runnable verify=()->app.post("business",obj("protocol",4),data->{
            if(!"owner".equals(data.optString("role"))||!saved.optString("branch").equals(data.optString("branch"))
                    ||!saved.optString("device").equals(data.optString("device"))||!saved.optString("owner").equals(data.optString("user"))){
                ui.say("Check the DEV API version and device registration.");return;
            }
            open(data);
        });
        ui.go(body,"Retry verification",true,verify);
        ui.go(body,"Sign in with a new code",false,this::phone);
        verify.run();
    }
    private void lookup(){
        app.page="lookup";head("03   /   BUSINESS","Find your shop","Returning devices will load the existing shop profile.");
        ui.go(body,"Check business",true,this::check);check();
    }
    private void check(){
        app.post("business",obj("protocol",4),data->{
            if(data.has("invite")){
                head("03   /   TEAM","Join "+data.optString("shop")+"?",
                    "Assigned role   •   "+new Access(data.optString("role")).title());
                ui.go(body,"Join shop",true,()->app.post("business",obj("protocol",4,"join",data.optString("invite")),this::open));
                ui.go(body,"Cancel",false,this::phone);
            }else if(data.optBoolean("new"))choose();
            else open(data);
        });
    }
    private void open(JSONObject response){
        if(response.optInt("protocol")!=4||!response.has("role")){
            ui.say("DEV server needs the V05 access update. Your data is preserved.");return;
        }
        try{response.put("token",app.token);app.open(response,false);}
        catch(Exception ex){ui.say("Could not open secure storage. Keep existing app data.");}
    }
    private void choose(){
        if(app.inFlightNow())return;
        app.page="choose";
        head(demo?"LOCAL PREVIEW":"03   /   BUSINESS","What do you run?","Choose your shop type to set up billing and quick access.");
        if(!demo)ui.go(body,"Joining a team? Check invitation",false,this::check);
        for(Business type:Business.values()){
            ui.item(body,type.title,type.description,()->{
                if(demo){app.open(obj("type",type.name(),"shop","Demo · "+type.title,"branch","0"),true);return;}
                head("BUSINESS SETUP",type.title,type.description);
                EditText name=ui.field("Business name");
                ui.go(body,"Open my shop",true,()->{
                    String shop=name.getText().toString().trim();
                    if(shop.length()<2){name.setError("Enter the business name");return;}
                    app.post("business",obj("type",type.name(),"shop",shop,"protocol",4),this::open);
                });
                ui.go(body,"Choose another business",false,this::choose);
            });
        }
    }
}
