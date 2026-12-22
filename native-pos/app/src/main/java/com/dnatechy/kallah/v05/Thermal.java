package com.dnatechy.kallah.v05;

import android.bluetooth.*;
import android.content.Context;
import android.graphics.*;
import android.text.*;
import java.io.*;
import java.net.*;
import java.util.UUID;
import java.util.concurrent.*;

final class Thermal {
    static final String PERMISSION="android.permission.BLUETOOTH_CONNECT";
    static BluetoothAdapter adapter(Context context){
        BluetoothManager manager=context.getSystemService(BluetoothManager.class);
        return manager==null?null:manager.getAdapter();
    }
    static boolean local(String ip){
        if(!ip.matches("[0-9]{1,3}([.][0-9]{1,3}){3}"))return false;
        String[] p=ip.split("[.]");
        for(String part:p)if(Integer.parseInt(part)>255||part.length()>1&&part.startsWith("0"))return false;
        int second=Integer.parseInt(p[1]);
        return p[0].equals("10")||p[0].equals("192")&&second==168||p[0].equals("172")&&second>=16&&second<=31;
    }
    private static final ExecutorService queue=Executors.newSingleThreadExecutor();
    private static final ScheduledExecutorService timers=Executors.newSingleThreadScheduledExecutor();
    private static ScheduledFuture<?> timeout(Closeable link){
        return timers.schedule(()->{try{link.close();}catch(IOException ignored){}},30,TimeUnit.SECONDS);
    }
    static void send(MainActivity app,String destination,String receipt,int width){
        queue.execute(()->{
            boolean success=false;
            try {
                if(local(destination)){
                    try(Socket link=new Socket()){
                        ScheduledFuture<?> timer=timeout(link);
                        try{
                            link.connect(new InetSocketAddress(destination,9100),3500);
                            render(link.getOutputStream(),receipt,width);
                        }finally{timer.cancel(false);}
                    }
                }else if(destination.startsWith("usb:")){app.usb.send(destination,receipt,width);
                }else if(destination.startsWith("bt:")){
                    if(android.os.Build.VERSION.SDK_INT>=31&&app.checkSelfPermission(android.Manifest.permission.BLUETOOTH_CONNECT)!=android.content.pm.PackageManager.PERMISSION_GRANTED)
                        throw new SecurityException("Printer access denied");
                    BluetoothDevice device=adapter(app).getRemoteDevice(destination.substring(3));
                    if(device.getBondState()!=BluetoothDevice.BOND_BONDED)throw new IOException("Pair first");
                    UUID serial=UUID.fromString("00001101-0000-1000-8000-00805F9B34FB");
                    try(BluetoothSocket link=device.createRfcommSocketToServiceRecord(serial)){
                        ScheduledFuture<?> timer=timeout(link);
                        try{link.connect();render(link.getOutputStream(),receipt,width);}
                        finally{timer.cancel(false);}
                    }
                }else throw new IOException("No printer selected");
                success=true;
            }catch(SecurityException denied){
                app.runOnUiThread(()->{if(!app.isDestroyed())app.ui.say("Check printer permission in Settings before retrying.");});
                return;
            }catch(Exception ignored){}
            final String message=success?"Sent to printer":"Check USB permission, pairing or network. Review before reprinting.";
            app.runOnUiThread(()->{if(!app.isDestroyed())app.ui.say(message);});
        });
    }
    // Render the Android text layout in small ESC/POS raster bands for Indian scripts.
    static void render(OutputStream out,String receipt,int width)throws IOException{
        String safe=receipt.replaceAll("[\\p{Cntrl}&&[^\\n]]","");
        TextPaint pen=new TextPaint(Paint.ANTI_ALIAS_FLAG);
        pen.setColor(Color.BLACK);pen.setTextSize(23);pen.setTypeface(Typeface.create("sans-serif-medium",Typeface.NORMAL));
        StaticLayout layout=StaticLayout.Builder.obtain(safe,0,safe.length(),pen,width-14)
            .setLineSpacing(3,1).setIncludePad(true).build();
        Bitmap image=Bitmap.createBitmap(width,64,Bitmap.Config.ARGB_8888);
        Canvas canvas=new Canvas(image);
        int[] pixels=new int[width*64];
        out.write(new byte[]{27,64});
        try{
            for(int top=0;top<layout.getHeight();top+=64){
                int rows=Math.min(64,layout.getHeight()-top),bytes=width/8;
                image.eraseColor(Color.WHITE);
                canvas.save();canvas.translate(7,-top);layout.draw(canvas);canvas.restore();
                image.getPixels(pixels,0,width,0,0,width,rows);
                byte[] band=new byte[8+bytes*rows];
                band[0]=29;band[1]=118;band[2]=48;band[4]=(byte)bytes;band[6]=(byte)rows;
                for(int i=0;i<rows*width;i++)if((pixels[i]&255)<155)band[8+i/8]|=(byte)(128>>(i%8));
                out.write(band);
            }
            out.write(new byte[]{10,10,10});out.flush();
        }finally{image.recycle();}
    }
}
