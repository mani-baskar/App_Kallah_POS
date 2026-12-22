package com.dnatechy.kallah.v05.core;

import java.util.concurrent.*;
import org.json.JSONObject;

public final class Sync {
    public interface Listener { void complete(String status,boolean changed,boolean denied); }
    private final Store store;
    private final String token;
    private final Listener listener;
    private final ScheduledExecutorService thread=Executors.newSingleThreadScheduledExecutor();
    private ScheduledFuture<?> task;
    private boolean foreground,urgent,requested,busy;
    private int failures;

    public Sync(Store db,String key,Listener ui){store=db; token=key; listener=ui;}
    public synchronized void resume(){foreground=true;now();}
    public synchronized void pause(){foreground=false;if(task!=null)task.cancel(false);}
    public synchronized void kitchen(boolean fast){urgent=fast;if(fast)now();}
    public synchronized void now(){
        if(!foreground||thread.isShutdown())return;
        if(busy){requested=true;return;}
        schedule(0);
    }
    private void schedule(int seconds){
        if(task!=null)task.cancel(false);
        task=thread.schedule(this::run,seconds,TimeUnit.SECONDS);
    }
    private synchronized boolean active(){return foreground&&!thread.isShutdown();}
    private void run(){
        synchronized(this){if(!active())return;busy=true;requested=false;}
        String status="Synced";
        boolean changed=false,denied=false,more=false;
        try {
            for(int i=0;i<8&&active();i++){
                JSONObject sent=store.page(false);
                JSONObject answer=Api.post("sync",sent,token);
                boolean downloads=answer.getBoolean("more");
                if(downloads&&answer.getLong("cursor")<=sent.getLong("cursor"))
                    throw new org.json.JSONException("No sync progress");
                changed|=store.receive(answer);
                more=downloads||store.pending()>0;
                if(!more)break;
            }
            failures=0;
            if(more)status="Syncing";
        }catch(Api.Rejected e){
            failures++;
            denied=e.status==401||e.status==403;
            status=e.getMessage();
            if(e.status==409&&active()){
                try {changed|=store.receive(Api.post("sync",store.page(true),token));}
                catch(Api.Rejected pull){
                    denied=pull.status==401||pull.status==403;
                    status=pull.getMessage();
                }
                catch(Exception ignored){status="Conflict • pending review";}
            }
        }catch(java.io.IOException e){failures++;status="Offline • saved locally";}
        catch(Exception e){failures++;status="Sync incomplete • retrying";}
        listener.complete(status,changed,denied);
        synchronized(this){
            busy=false;
            if(foreground&&!thread.isShutdown()&&!denied){
                int delay=failures>0?Math.min(120,3<<Math.min(failures,6)):urgent?4:30;
                schedule(requested||(failures==0&&more)?0:delay);
            }
        }
    }
    public synchronized void finish(){
        pause();
        thread.execute(store::close);
        thread.shutdown();
    }
}
