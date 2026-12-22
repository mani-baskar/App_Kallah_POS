package com.dnatechy.kallah.v05;

import android.app.*;
import android.os.Bundle;
import android.view.*;
import android.widget.*;
import android.net.*;
import android.graphics.Color;
import com.dnatechy.kallah.v05.core.*;
import org.json.*;
import java.util.concurrent.*;
import java.util.function.Consumer;
import static com.dnatechy.kallah.v05.Ui.*;
import static com.dnatechy.kallah.v05.core.Json.*;

public final class MainActivity extends Activity {
    Ui ui;
    Vault vault;
    Store db;
    Sync sync;
    Business business;
    JSONObject profile;
    String token="",page="home",status="Checking connection";
    TextView badge;
    private final ExecutorService io=Executors.newSingleThreadExecutor();
    private boolean inFlight,active;
    boolean preview;
    private final ConnectivityManager.NetworkCallback network=new ConnectivityManager.NetworkCallback(){
        @Override public void onAvailable(Network n){runOnUiThread(()->{if(sync!=null)sync.now();});}
    };
    @Override protected void onCreate(Bundle b){
        super.onCreate(b);
        getWindow().setStatusBarColor(PAPER);
        getWindow().getDecorView().setSystemUiVisibility(View.SYSTEM_UI_FLAG_LIGHT_STATUS_BAR);
        ui=new Ui(this);
        getSystemService(ConnectivityManager.class).registerDefaultNetworkCallback(network);
        try{
            vault=new Vault(this);
            String stored=vault.get("account");
            if(stored.isEmpty())new Onboarding(this).phone();
            else open(Store.parse(stored),false);
        }catch(Exception ex){
            ui.reset();ui.title(ui.body,"Device storage unavailable");
            ui.note(ui.body,"Keep app data intact. Reopen the app or contact support for recovery.");
        }
    }
    @Override protected void onResume(){super.onResume();active=true;if(sync!=null)sync.resume();}
    @Override protected void onPause(){active=false;if(sync!=null)sync.pause();super.onPause();}
    @Override protected void onDestroy(){
        getSystemService(ConnectivityManager.class).unregisterNetworkCallback(network);
        closeStore();io.shutdownNow();super.onDestroy();
    }
    @Override public void onRequestPermissionsResult(int code,String[] permissions,int[] results){
        super.onRequestPermissionsResult(code,permissions,results);
        if(code==502&&db!=null&&page.equals("printer")){
            if(results.length>0&&results[0]==0)new Receipts(new Shop(this)).chooseBluetooth();
            else ui.say("Bluetooth is optional. LAN printing still works.");
        }
    }
    @Override public void onBackPressed(){
        if(db!=null&&!page.equals("home"))show("home");
        else if(preview){closeStore();new Onboarding(this).phone();}
        else if(db==null&&!page.equals("phone")&&!inFlight)new Onboarding(this).phone();
        else moveTaskToBack(true);
    }
    void closeStore(){
        if(sync!=null)sync.finish();else if(db!=null)db.close();
        sync=null;db=null;preview=false;token="";badge=null;
    }
    boolean inFlightNow(){return inFlight;}
    void post(String path,JSONObject data,Consumer<JSONObject> result){
        if(inFlight)return;
        inFlight=true;
        String auth=token;
        ProgressBar loading=new ProgressBar(this,null,android.R.attr.progressBarStyleHorizontal);
        loading.setIndeterminate(true);ui.root.addView(loading,0);
        io.execute(()->{
            try{
                JSONObject response=Api.post(path,data,auth);
                runOnUiThread(()->{
                    inFlight=false;ui.root.removeView(loading);
                    if(!isDestroyed()&&token.equals(auth))result.accept(response);
                });
            }catch(Exception ex){
                runOnUiThread(()->{
                    inFlight=false;ui.root.removeView(loading);
                    if(!isDestroyed())ui.say(ex instanceof Api.Rejected?ex.getMessage():"DEV API unreachable. Check the connection and deployment.");
                });
            }
        });
    }
    void open(JSONObject data,boolean demo){
        profile=data;preview=demo;
        token=demo?"":data.optString("token");
        business=Business.valueOf(data.optString("type"));
        String branch=data.optString("branch");
        db=new Store(this,vault,demo?"0"+business.ordinal():branch);
        if(!demo){
            status="Checking connection";
            vault.put("account",data.toString());
            final Store current=db;
            sync=new Sync(db,token,(label,changed,denied)->runOnUiThread(()->{
                if(isDestroyed()||db!=current)return;
                if(denied){
                    closeStore();vault.clear("account");new Onboarding(this).phone();ui.say(label);return;
                }
                status=label;
                if(changed&&(page.equals("kitchen")||page.equals("orders")||page.equals("home")))show(page);
                else updateStatus();
            }));
            if(active)sync.resume();
        }
        show("home");
    }
    void updateStatus(){
        if(badge==null||db==null)return;
        badge.setText(preview?"Local preview  •  No sync":status+"  •  "+db.pending()+" pending");
    }
    void show(String next){
        boolean changed=!page.equals(next);
        page=next;ui.reset();
        if(sync!=null&&changed)sync.kitchen(next.equals("orders")||next.equals("kitchen"));
        LinearLayout top=ui.row();ui.pad(top,12,8);top.setBackgroundColor(WHITE);
        ui.root.addView(top,0,new LinearLayout.LayoutParams(-1,-2));
        LinearLayout identity=ui.col();ui.flex(top,identity);
        ui.add(identity,ui.text(profile.optString("shop"),18,INK,true),0);
        ui.add(identity,ui.text(business.title+"  /  Owner  •  DEV",12,MUTED,false),2);
        if(next.equals("bill"))top.addView(ui.button("Printer",false,()->new Receipts(new Shop(this)).setup()));
        else top.addView(ui.button("Sync",false,()->{if(sync!=null){status="Checking";updateStatus();sync.now();}else ui.say("Preview stays on this device");}));
        top.addView(ui.button("☰",false,this::menu));
        badge=ui.add(ui.body,ui.text("",13,GREEN,true),0);updateStatus();
        LinearLayout nav=ui.row();ui.pad(nav,8,8);nav.setBackgroundColor(WHITE);
        ui.root.addView(nav,new LinearLayout.LayoutParams(-1,-2));
        for(String key:new String[]{"home","bill",business.dining()?"orders":"product","reports"})
            ui.flex(nav,ui.button(key.equals("product")?"Stock":Shop.label(key),key.equals(page),()->show(key)));
        new Shop(this).render(next);
    }
    void menu(){
        java.util.ArrayList<String> keys=new java.util.ArrayList<>(java.util.Arrays.asList("home","bill","product","sale","orders","quote","customer","payment","expense","cash","reports","devices","settings"));
        if(business.dining())keys.add(3,"kitchen");
        if(business.stock){keys.add(4,"purchase");keys.add(5,"supplier");}
        if(business.batches())keys.add(4,"expiry");
        keys.addAll(java.util.Arrays.asList("booking","staff","asset","return"));
        String[] labels=new String[keys.size()];
        for(int i=0;i<labels.length;i++)labels[i]=keys.get(i).equals("product")?business.catalog:Shop.label(keys.get(i));
        AlertDialog d=new AlertDialog.Builder(this).setTitle("KALLAH  /  "+business.title)
            .setItems(labels,(v,i)->show(keys.get(i))).create();
        d.show();d.getWindow().setGravity(Gravity.END);
        d.getWindow().setLayout(Math.min(ui.dp(350),(int)(getResources().getDisplayMetrics().widthPixels*.87)),-1);
    }
}
