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
    // One user-selected document at a time. Drop the selection on account change.
    private Store documentStore;
    private String output;
    void document(String name,String csv){
        if(db==null||access.level<2||documentStore!=null)return;
        boolean read=csv==null;
        android.content.Intent picker=new android.content.Intent(read?
            android.content.Intent.ACTION_OPEN_DOCUMENT:android.content.Intent.ACTION_CREATE_DOCUMENT)
            .addCategory(android.content.Intent.CATEGORY_OPENABLE).setType(read?"*/*":"text/csv");
        if(!read)picker.putExtra(android.content.Intent.EXTRA_TITLE,name+".csv");
        documentStore=db;output=csv;
        try{startActivityForResult(picker,503);}
        catch(android.content.ActivityNotFoundException ex){
            documentStore=null;output=null;ui.say("Install a document picker");
        }
    }
    @Override protected void onActivityResult(int code,int result,android.content.Intent intent){
        super.onActivityResult(code,result,intent);
        if(code!=503)return;
        Store store=documentStore;String csv=output;
        documentStore=null;output=null;checkExpiry();
        if(result!=RESULT_OK||intent==null||intent.getData()==null)return;
        if(store==null||db!=store||access.level<2){ui.say("Choose the file again");return;}
        Uri uri=intent.getData();
        if(!"content".equals(uri.getScheme())){ui.say("Choose a document provider");return;}
        Business type=business;
        io.execute(()->{
            try{
                if(csv==null){
                    java.util.List<JSONObject> items;
                    try(java.io.InputStream in=getContentResolver().openInputStream(uri)){
                        items=Catalog.read(in,type);
                    }
                    runOnUiThread(()->{
                        checkExpiry();
                        if(db==store&&!isDestroyed()&&!isFinishing()&&access.canWrite("product"))
                            new Catalog(new Shop(this)).confirm(items);
                    });
                }else{
                    try(java.io.OutputStream out=getContentResolver().openOutputStream(uri,"wt")){
                        out.write(csv.getBytes(java.nio.charset.StandardCharsets.UTF_8));
                    }
                    runOnUiThread(()->{if(db==store)ui.say("CSV saved");});
                }
            }catch(Exception ex){
                runOnUiThread(()->{if(db==store)ui.say(ex instanceof IllegalArgumentException?
                    ex.getMessage():"File unavailable. Choose a UTF-8 CSV or another location.");});
            }
        });
    }
    Access access;
    Navigation nav;
    final java.util.ArrayDeque<String> history=new java.util.ArrayDeque<>();
    JSONObject nextProduct;
    int cartSlot;
    long expires;
    final android.os.Handler clock=new android.os.Handler(android.os.Looper.getMainLooper());
    final Runnable expiry=this::checkExpiry;
    private void checkExpiry(){
        if(db!=null&&!preview&&expires>0&&System.currentTimeMillis()/1000>=expires)lock();
    }
    private void lock(){
        closeStore();vault.clear("account");recreate();
        ui.say("Sign in again. Local records remain on this device.");
    }
    void refresh(){
        if(sync==null){ui.say("Demo stays on this device");return;}
        status="Checking";updateStatus();sync.now();
    }
    void goBack(){
        if(db==null)return;
        display(history.isEmpty()?"home":history.pop());
    }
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
        ui=new Ui(this);
        getWindow().setStatusBarColor(PAPER);
        getWindow().getDecorView().setSystemUiVisibility(PAPER==0xFF171614?0:View.SYSTEM_UI_FLAG_LIGHT_STATUS_BAR);
        getSystemService(ConnectivityManager.class).registerDefaultNetworkCallback(network);
        try{
            vault=new Vault(this);
            String stored=vault.get("account");
            if(stored.isEmpty())new Onboarding(this).phone();
            else {
                JSONObject saved=Store.parse(stored);
                if(saved.optInt("protocol")==3)open(saved,false);
                else if(saved.has("owner")&&!saved.optString("token").isEmpty()){
                    // DEV.2 owners keep their branch DB and outbox during conversion.
                    token=saved.optString("token");
                    new Onboarding(this).resumeOwner(saved);
                }else new Onboarding(this).phone();
            }
        }catch(Exception ex){
            ui.reset();ui.title(ui.body,"Device storage unavailable");
            ui.note(ui.body,"Keep app data intact. Reopen the app or contact support for recovery.");
        }
    }
    @Override protected void onResume(){super.onResume();active=true;checkExpiry();if(sync!=null)sync.resume();}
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
        if(db!=null&&!page.equals("home"))goBack();
        else if(preview){closeStore();new Onboarding(this).phone();}
        else if(db==null&&!page.equals("phone")&&!inFlight)new Onboarding(this).phone();
        else moveTaskToBack(true);
    }
    void closeStore(){
        if(sync!=null)sync.finish();else if(db!=null)db.close();
        documentStore=null;output=null;clock.removeCallbacks(expiry);history.clear();cartSlot=0;nextProduct=null;expires=0;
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
                    if(!isDestroyed()&&!isFinishing()&&token.equals(auth))result.accept(response);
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
        access=new Access(demo?"owner":data.optString("role",""));
        profile=data;preview=demo;nav=new Navigation(this);
        expires=demo?0:data.optLong("expires");
        if(!demo&&(data.optInt("protocol")!=3||expires<=System.currentTimeMillis()/1000)){
            lock();return;
        }
        token=demo?"":data.optString("token");
        business=Business.valueOf(data.optString("type"));
        String branch=data.optString("branch");
        String scope=demo?"0"+business.ordinal():branch;
        if(access.level<3)scope+="_"+data.optString("user")+"_"+access.level;
        db=new Store(this,vault,scope,access.role);
        if(!demo){
            clock.postDelayed(expiry,Math.max(1,expires*1000L-System.currentTimeMillis()));
            status="Checking connection";
            vault.put("account",data.toString());
            final Store current=db;
            sync=new Sync(db,token,(label,changed,denied)->runOnUiThread(()->{
                if(isDestroyed()||db!=current)return;
                if(denied){
                    closeStore();vault.clear("account");recreate();ui.say(label);return;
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
        if(db==null||!nav.visible(next)){ui.say("This page is unavailable for your role");return;}
        if(next.equals("home"))history.clear();
        else if(!page.equals(next)){
            if(history.size()>=16)history.removeLast();
            history.push(page);
        }
        display(next);
    }
    private void display(String next){
        if(db==null)return;
        if(!nav.visible(next)){show("home");return;}
        boolean changed=!page.equals(next);
        page=next;ui.reset();
        if(sync!=null&&changed)sync.kitchen(next.equals("orders")||next.equals("kitchen"));
        nav.frame(next);
        new Shop(this).render(next);
    }
}
