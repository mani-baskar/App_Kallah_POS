package com.dnatechy.kallah.v05;

import android.widget.*;
import java.net.*;
import java.io.*;
import java.nio.charset.StandardCharsets;
import org.json.*;
import static com.dnatechy.kallah.v05.core.Json.*;
import static com.dnatechy.kallah.v05.Shop.*;

final class Receipts {
    final Shop s;
    Receipts(Shop shop){s=shop;}
    static String lines(JSONObject e){
        StringBuilder b=new StringBuilder();
        JSONArray list=e.optJSONArray("lines");
        if(list!=null)for(int i=0;i<list.length();i++){
            JSONObject line=list.optJSONObject(i);
            b.append(line.optString("name")).append("  × ").append(line.optInt("qty"));
            if(!e.optString("kind").equals("kot"))b.append("   ").append(money(line.optLong("price")*line.optInt("qty")));
            if(!line.optString("batch").isEmpty())b.append("  #").append(line.optString("batch"));
            b.append('\n');
        }
        return b.toString().trim();
    }
    static String text(Shop s,JSONObject e){
        String kind=e.optString("kind");
        return (s.app.preview?"DEMO • ":"DEV • ")+s.app.profile.optString("shop")+"\n"+
            kind.toUpperCase(java.util.Locale.ROOT)+" #"+e.optString("id").substring(0,8)+"\n"+date(e)+"\n"+
            e.optString("name")+"\n\n"+lines(e)+(kind.equals("kot")?"":"\n\n"+e.optString("mode")+"    "+money(e.optLong("amount")));
    }
    String key(){return "printer-"+s.app.profile.optString("branch");}
    void setup(){
        s.u.reset();s.u.title(s.body,"Wi-Fi receipt printer");
        s.u.note(s.body,"Use a local ESC/POS printer on the same network. Port 9100, Latin text.");
        EditText ip=s.u.field("Printer IPv4 address");ip.setText(s.app.vault.get(key()));
        s.u.go(s.body,"Save printer",true,()->{
            if(!valid(entry(ip))){ip.setError("Use a private IPv4 address");return;}
            s.app.vault.put(key(),entry(ip));s.app.show("settings");
        });
        s.u.go(s.body,"Back",false,()->s.app.show("settings"));
    }
    static boolean valid(String ip){
        if(!ip.matches("[0-9]{1,3}([.][0-9]{1,3}){3}"))return false;
        String[] p=ip.split("[.]");
        for(String part:p)if(Integer.parseInt(part)>255)return false;
        int second=Integer.parseInt(p[1]);
        return p[0].equals("10")||p[0].equals("192")&&second==168||p[0].equals("172")&&second>=16&&second<=31;
    }
    void print(String receipt){
        String ip=s.app.vault.get(key());
        if(!valid(ip)){setup();return;}
        new Thread(()->{
            try(Socket sock=new Socket()){
                sock.connect(new InetSocketAddress(ip,9100),3000);
                OutputStream out=sock.getOutputStream();
                out.write(new byte[]{27,64});
                out.write((receipt.replace("₹","Rs. ").replace("×","x").replace("•","-").replaceAll("[\\p{Cntrl}&&[^\\n]]","")+"\n\n\n").getBytes(StandardCharsets.US_ASCII));
                out.flush();s.app.runOnUiThread(()->s.u.say("Sent to printer"));
            }catch(Exception ex){s.app.runOnUiThread(()->s.u.say("Printer unreachable. Check Wi-Fi and IP."));}
        }).start();
    }
}
