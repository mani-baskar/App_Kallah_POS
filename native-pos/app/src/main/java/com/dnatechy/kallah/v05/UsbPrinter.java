package com.dnatechy.kallah.v05;

import android.app.AlertDialog;
import android.app.PendingIntent;
import android.content.*;
import android.hardware.usb.*;
import android.os.Build;
import java.io.*;
import java.util.*;

/** Android USB host. Select only class-7 printers with a bulk output endpoint. */
final class UsbPrinter {
    private final MainActivity app;
    private final UsbManager manager;
    private BroadcastReceiver receiver;
    UsbPrinter(MainActivity activity){app=activity;manager=app.getSystemService(UsbManager.class);}
    private static UsbEndpoint output(UsbInterface port){
        if(port.getInterfaceClass()!=UsbConstants.USB_CLASS_PRINTER)return null;
        for(int i=0;i<port.getEndpointCount();i++){
            UsbEndpoint e=port.getEndpoint(i);
            if(e.getDirection()==UsbConstants.USB_DIR_OUT&&e.getType()==UsbConstants.USB_ENDPOINT_XFER_BULK)return e;
        }
        return null;
    }
    private static UsbInterface port(UsbDevice device){
        for(int i=0;i<device.getInterfaceCount();i++)if(output(device.getInterface(i))!=null)return device.getInterface(i);
        return null;
    }
    private static String key(UsbDevice d){return "usb:"+d.getVendorId()+":"+d.getProductId()+":"+d.getDeviceName();}
    void clear(){
        if(receiver!=null){app.unregisterReceiver(receiver);receiver=null;}
    }
    void choose(Receipts printer){
        if(manager==null){app.ui.say("USB host is unavailable");return;}
        ArrayList<UsbDevice> list=new ArrayList<>();ArrayList<String> labels=new ArrayList<>();
        for(UsbDevice d:manager.getDeviceList().values())if(port(d)!=null){
            list.add(d);labels.add((d.getProductName()==null?"USB printer":d.getProductName())+"  ·  "+d.getDeviceName());
        }
        if(list.isEmpty()){app.ui.say("Connect an ESC/POS USB printer using OTG");return;}
        new AlertDialog.Builder(app).setTitle("USB printer").setItems(labels.toArray(new String[0]),(dialog,i)->{
            UsbDevice device=list.get(i);
            Runnable select=()->{
                if(app.db!=printer.s.db||!app.page.equals("printer"))return;
                if(manager.hasPermission(device))printer.save(key(device),labels.get(i));
                else app.ui.say("USB access was not granted");
            };
            if(manager.hasPermission(device)){select.run();return;}
            clear();
            String action=app.getPackageName()+".USB_PERMISSION."+UUID.randomUUID();
            receiver=new BroadcastReceiver(){
                @Override public void onReceive(Context context,Intent result){
                    if(action.equals(result.getAction())){clear();select.run();}
                }
            };
            try{
                if(Build.VERSION.SDK_INT>=33)app.registerReceiver(receiver,new IntentFilter(action),Context.RECEIVER_NOT_EXPORTED);
                else app.registerReceiver(receiver,new IntentFilter(action));
                manager.requestPermission(device,PendingIntent.getBroadcast(app,0,new Intent(action).setPackage(app.getPackageName()),
                    PendingIntent.FLAG_IMMUTABLE|PendingIntent.FLAG_ONE_SHOT));
            }catch(RuntimeException ex){
                try{clear();}catch(IllegalArgumentException ignored){receiver=null;}
                app.ui.say("Reconnect the printer and choose it again");
            }
        }).show();
    }
    void send(String destination,String receipt,int width)throws IOException{
        if(manager==null)throw new IOException("USB unavailable");
        for(UsbDevice d:manager.getDeviceList().values()){
            if(!key(d).equals(destination)||!manager.hasPermission(d))continue;
            UsbInterface port=port(d);
            if(port==null)continue;
            UsbEndpoint ep=output(port);
            UsbDeviceConnection link=manager.openDevice(d);
            if(link==null)throw new IOException("Could not open USB");
            try{
                if(!link.claimInterface(port,true))throw new IOException("USB in use");
                try{
                    Thermal.render(new OutputStream(){
                        @Override public void write(int b)throws IOException{write(new byte[]{(byte)b},0,1);}
                        @Override public void write(byte[] data,int offset,int length)throws IOException{
                            while(length>0){
                                int n=link.bulkTransfer(ep,data,offset,Math.min(length,8192),4000);
                                if(n<=0)throw new IOException("USB write failed");
                                length-=n;offset+=n;
                            }
                        }
                    },receipt,width);
                }finally{link.releaseInterface(port);}
            }finally{link.close();}
            return;
        }
        throw new IOException("Select printer again");
    }
}
