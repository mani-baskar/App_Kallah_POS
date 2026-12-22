package com.dnatechy.kallah.v05;

import android.widget.*;
import android.bluetooth.*;
import java.util.*;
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
        String details="";
        String party=e.optString("partyName");
        if(!party.isEmpty()&&!party.equals(e.optString("name")))details+="\nParty   "+party;
        if(e.optLong("discount")>0)details+="\nDiscount   −"+money(e.optLong("discount"));
        if(e.optLong("taxBps")>0)details+="\nTax   "+money(e.optLong("tax"));
        if(e.has("paid")&&e.optLong("paid")<e.optLong("amount")){
            long first=e.optLong("paid"),amount=e.optLong("amount");
            details+="\nPaid at issue   "+money(first);
            if(s.app.access.canWrite("payment")){
                long later=s.db.collected(e.optString("id"));
                if(later>0)details+="\nPaid later   "+money(later);
                details+=s.db.has(e.optString("id"),"return")?"\nReturned":
                    "\nBalance   "+money(Math.max(0,amount-first-later));
            }else details+="\nDue at issue   "+money(amount-first);
        }
        return (s.app.preview?"DEMO • ":"DEV • ")+s.app.profile.optString("shop")+"\n"+
            kind.toUpperCase(java.util.Locale.ROOT)+" #"+e.optString("id").substring(0,8)+"\n"+date(e)+"\n"+
            e.optString("name")+"\n\n"+lines(e)+details+(kind.equals("kot")?"":"\n\n"+e.optString("mode")+"    "+money(e.optLong("amount")));
    }
    String key(){return "printer-"+(s.app.preview?"demo-"+s.type.name():s.app.profile.optString("branch"));}
    private String pref(String name){return s.app.vault.get(key()+name);}
    private void save(String address,String label){
        s.app.vault.put(key(),address);s.app.vault.put(key()+"-label",label);s.app.show("printer");
    }
    void setup(){
        s.u.title(s.body,"Receipt printer");
        s.u.note(s.body,pref("").isEmpty()?"Select an ESC/POS printer.":("Selected  •  "+pref("-label")));
        LinearLayout sizes=s.u.add(s.body,s.u.row(),14);
        for(String width:new String[]{"384","576"}){
            s.u.flex(sizes,s.u.button(width.equals("384")?"2 inch":"3 inch",width.equals(""+dots()),()->{
                s.app.vault.put(key()+"-width",width);s.app.show("printer");
            }));
        }
        CheckBox auto=new CheckBox(s.app);
        auto.setText("Auto-print sales after saving");auto.setChecked(pref("-auto").equals("1"));
        s.u.add(s.body,auto,12);
        auto.setOnCheckedChangeListener((v,checked)->s.app.vault.put(key()+"-auto",checked?"1":"0"));
        if(!pref("").isEmpty())s.u.go(s.body,"Test print",true,()->print("KALLAH  /  DEV\nPrinter test   "+dots()+" dots\nவணக்கம்  •  Tea  ₹10.00"));
        s.u.title(s.body,"Bluetooth");
        s.u.note(s.body,"Pair your printer in Android settings first. Choose a paired Classic serial printer.");
        s.u.go(s.body,"Paired printers",false,this::chooseBluetooth);
        s.u.title(s.body,"Wi-Fi / LAN");
        s.u.note(s.body,"Local ESC/POS printer on port 9100.");
        EditText ip=s.u.field("Printer IPv4 address");if(Thermal.local(pref("")))ip.setText(pref(""));
        s.u.go(s.body,"Use network printer",false,()->{
            if(!Thermal.local(entry(ip))){ip.setError("Use a private IPv4 address");return;}
            save(entry(ip),entry(ip));
        });
        s.u.go(s.body,"Back",false,s.app::goBack);
    }
    void chooseBluetooth(){
        if(android.os.Build.VERSION.SDK_INT>=31&&s.app.checkSelfPermission(Thermal.PERMISSION)!=0){
            s.app.requestPermissions(new String[]{Thermal.PERMISSION},502);
            return;
        }
        try{
            BluetoothAdapter adapter=Thermal.adapter(s.app);
            if(adapter==null||!adapter.isEnabled()){s.u.say("Enable Bluetooth in Android settings");return;}
            List<BluetoothDevice> devices=new ArrayList<>(adapter.getBondedDevices());
            String[] labels=new String[devices.size()];
            for(int i=0;i<devices.size();i++){
                BluetoothDevice d=devices.get(i);labels[i]=d.getName()+"  /  "+d.getAddress();
            }
            if(labels.length==0){s.u.say("Pair a printer first");return;}
            new android.app.AlertDialog.Builder(s.app).setTitle("Select receipt printer")
                .setItems(labels,(d,i)->save("bt:"+devices.get(i).getAddress(),labels[i])).show();
        }catch(SecurityException ex){s.u.say("Allow Nearby devices to use Bluetooth printing.");}
    }
    int dots(){return pref("-width").equals("576")?576:384;}
    void auto(JSONObject e){
        if(pref("-auto").equals("1")&&!pref("").isEmpty())print(text(s,e));
    }
    void print(String receipt){
        if(pref("").isEmpty()){s.app.show("printer");return;}
        Thermal.send(s.app,pref(""),receipt,dots());
    }
}
