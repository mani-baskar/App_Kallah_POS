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
            b.append(line.optString("name")).append("  × ").append(Pricing.units(line.optInt("qty"),line.optInt("scale",1))).append(" ").append(line.optString("unit"));
            if(!e.optString("kind").equals("kot"))b.append("   ").append(money(Pricing.lineTotal(line.optLong("price"),line.optInt("qty"),line.optInt("scale",1))));
            if(!line.optString("batch").isEmpty())b.append("  #").append(line.optString("batch"));
            b.append('\n');
        }
        return b.toString().trim();
    }
    static String text(Shop s,JSONObject e){
        String kind=e.optString("kind");
        String details="";
        Receipts prefs=new Receipts(s);
        String head=prefs.pref("-header"),foot=prefs.pref("-footer");
        JSONObject parts=e.optJSONObject("tender");
        if(parts!=null)for(String method:new String[]{"Cash","UPI","Card","Bank"})
            if(parts.optLong(method)>0)details+="\n"+method+"   "+money(parts.optLong(method));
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
        return (s.app.preview?"":"DEV • ")+s.app.profile.optString("shop")+"\n"+
            (head.isEmpty()?"":head+"\n")+kind.toUpperCase(java.util.Locale.ROOT)+" #"+e.optString("id").substring(0,8)+"\n"+date(e)+"\n"+
            e.optString("name")+"\n\n"+lines(e)+details+(kind.equals("kot")?"":"\n\n"+e.optString("mode")+"    "+money(e.optLong("amount")))+(foot.isEmpty()?"":"\n\n"+foot);
    }
    String key(){return "printer-"+(s.app.preview?"demo-"+s.type.name():s.app.profile.optString("branch"));}
    private String pref(String name){return s.app.vault.get(key()+name);}
    void save(String address,String label){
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
        s.u.title(s.body,"USB / OTG");
        s.u.go(s.body,"Choose USB printer",false,()->s.app.usb.choose(this));
        s.u.title(s.body,"Wi-Fi / LAN");
        s.u.note(s.body,"Local ESC/POS printer on port 9100.");
        EditText ip=s.u.field("Printer IPv4 address");if(Thermal.local(pref("")))ip.setText(pref(""));
        s.u.go(s.body,"Use network printer",false,()->{
            if(!Thermal.local(entry(ip))){ip.setError("Use a private IPv4 address");return;}
            save(entry(ip),entry(ip));
        });
        receiptProfile();
        s.u.go(s.body,"Back",false,s.app::goBack);
    }
    void chooseBluetooth(){
        if(android.os.Build.VERSION.SDK_INT>=31&&s.app.checkSelfPermission(Thermal.PERMISSION)!=android.content.pm.PackageManager.PERMISSION_GRANTED){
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
    private String addressKey(){return key()+"-upi";}
    void receiptProfile(){
        if(s.app.access.level!=3)return;
        s.u.title(s.body,"Receipt details");
        EditText header=s.u.field("Address or shop contact");
        header.setText(pref("-header"));
        EditText footer=s.u.field("Footer or return policy");
        footer.setText(pref("-footer"));
        EditText address=s.u.field("Merchant UPI ID (this device)");
        address.setText(pref("-upi"));
        s.u.note(s.body,"Check the merchant name and ID in your payment app. A QR code does not verify a payment. Leave UPI blank to disable.");
        s.u.go(s.body,"Save receipt details",true,()->{
            if(s.app.db!=s.db||s.app.access.level!=3)return;
            String id=entry(address);
            if(!id.isEmpty()&&!id.matches("[a-zA-Z0-9._-]{2,64}@[a-zA-Z0-9._-]{2,32}")){
                address.setError("Check the UPI ID");return;
            }
            s.app.vault.put(addressKey(),id);
            s.app.vault.put(key()+"-header",entry(header));
            s.app.vault.put(key()+"-footer",entry(footer));
            s.u.say("Receipt details saved on this device");
        });
    }
    boolean canShowQR(){return !s.app.preview&&!pref("-upi").isEmpty();}
    void showQR(long value){
        if(s.app.db!=s.db||!canShowQR()||value<=0)return;
        String upi=pref("-upi");
        String payee=s.app.profile.optString("shop");
        String uri=new android.net.Uri.Builder().scheme("upi").authority("pay")
            .appendQueryParameter("pa",upi).appendQueryParameter("pn",payee)
            .appendQueryParameter("am",java.math.BigDecimal.valueOf(value,2).toPlainString())
            .appendQueryParameter("cu","INR").build().toString();
        try{
            int side=Math.min(s.u.dp(280),s.app.getResources().getDisplayMetrics().widthPixels-s.u.dp(68));
            com.google.zxing.common.BitMatrix bits=new com.google.zxing.qrcode.QRCodeWriter().encode(
                uri,com.google.zxing.BarcodeFormat.QR_CODE,side,side);
            int[] pixels=new int[side*side];
            for(int y=0;y<side;y++)for(int x=0;x<side;x++)pixels[y*side+x]=bits.get(x,y)?0xff000000:0xffffffff;
            ImageView qr=new ImageView(s.app);
            qr.setImageBitmap(android.graphics.Bitmap.createBitmap(pixels,side,side,android.graphics.Bitmap.Config.ARGB_8888));
            qr.setContentDescription("UPI payment to "+upi+" for "+money(value));
            new android.app.AlertDialog.Builder(s.app).setTitle("Collect "+money(value)).setMessage(payee+"\n"+upi+
                "\nConfirm the credit separately before saving.").setView(qr).setPositiveButton("Close",null).show();
        }catch(Exception ex){s.u.say("Could not create QR code");}
    }
    void printDocument(String receipt){
        android.print.PrintManager printer=s.app.getSystemService(android.print.PrintManager.class);
        if(printer==null){s.u.say("Android print service unavailable");return;}
        printer.print("KALLAH receipt",new android.print.PrintDocumentAdapter(){
            android.print.PrintAttributes attrs;
            android.text.StaticLayout layout;
            int pageHeight,pageCount;
            @Override public void onLayout(android.print.PrintAttributes old,android.print.PrintAttributes current,
                android.os.CancellationSignal cancel,LayoutResultCallback result,android.os.Bundle extras){
                if(cancel.isCanceled()){result.onLayoutCancelled();return;}
                attrs=current;
                android.print.pdf.PrintedPdfDocument pdf=new android.print.pdf.PrintedPdfDocument(s.app,current);
                try{
                    android.graphics.Rect rect=pdf.getPageContentRect();
                    android.text.TextPaint paint=new android.text.TextPaint(android.graphics.Paint.ANTI_ALIAS_FLAG);
                    paint.setTextSize(11);paint.setColor(android.graphics.Color.BLACK);
                    layout=android.text.StaticLayout.Builder.obtain(receipt,0,receipt.length(),paint,Math.max(1,rect.width()-24))
                        .setLineSpacing(3,1).build();
                    pageHeight=rect.height()-28;
                    int start=0;pageCount=0;
                    while(start<layout.getLineCount()){
                        int next=nextLine(start);
                        if(next<=start)throw new IllegalArgumentException();
                        start=next;pageCount++;
                    }
                    result.onLayoutFinished(new android.print.PrintDocumentInfo.Builder("KALLAH-receipt.pdf")
                        .setPageCount(pageCount).setContentType(android.print.PrintDocumentInfo.CONTENT_TYPE_DOCUMENT).build(),true);
                }catch(Exception e){result.onLayoutFailed("Check paper dimensions");}finally{pdf.close();}
            }
            private int nextLine(int start){
                int i=start;
                while(i<layout.getLineCount()&&layout.getLineBottom(i)-layout.getLineTop(start)<=pageHeight)i++;
                return i;
            }
            @Override public void onWrite(android.print.PageRange[] pages,android.os.ParcelFileDescriptor file,
                android.os.CancellationSignal cancel,WriteResultCallback result){
                android.print.pdf.PrintedPdfDocument pdf=new android.print.pdf.PrintedPdfDocument(s.app,attrs);
                try(
                    java.io.OutputStream stream=new android.os.ParcelFileDescriptor.AutoCloseOutputStream(file)){
                    List<android.print.PageRange> written=new ArrayList<>();
                    int start=0;
                    for(int page=0;page<pageCount;page++){
                        if(cancel.isCanceled()||s.app.db!=s.db){result.onWriteCancelled();return;}
                        int end=nextLine(start);boolean selected=false;
                        for(android.print.PageRange range:pages)if(page>=range.getStart()&&page<=range.getEnd())selected=true;
                        if(selected){
                            android.graphics.pdf.PdfDocument.Page sheet=pdf.startPage(page);
                            android.graphics.Canvas canvas=sheet.getCanvas();
                            canvas.translate(12,14);
                            canvas.clipRect(0,0,pdf.getPageContentRect().width()-24,layout.getLineBottom(end-1)-layout.getLineTop(start));
                            canvas.translate(0,-layout.getLineTop(start));layout.draw(canvas);
                            pdf.finishPage(sheet);written.add(new android.print.PageRange(page,page));
                        }
                        start=end;
                    }
                    pdf.writeTo(stream);result.onWriteFinished(written.toArray(new android.print.PageRange[0]));
                }catch(Exception e){result.onWriteFailed("Unable to create receipt");}finally{pdf.close();}
            }
        },null);
    }
}
