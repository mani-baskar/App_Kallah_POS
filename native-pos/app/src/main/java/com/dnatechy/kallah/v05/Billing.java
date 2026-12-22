package com.dnatechy.kallah.v05;

import android.widget.*;
import android.text.*;
import android.view.*;
import android.app.AlertDialog;
import java.util.*;
import org.json.*;
import static com.dnatechy.kallah.v05.Shop.*;
import static com.dnatechy.kallah.v05.core.Json.*;
import static com.dnatechy.kallah.v05.Ui.*;

final class Billing {
    final Shop s;
    final Ui u;
    final LinearLayout body;
    final LinkedHashMap<String,JSONObject> cart=new LinkedHashMap<>();
    final List<JSONObject> products;
    private LinearLayout summary,results;
    private EditText ref;
    private String query="",partyId="",partyName="";
    private boolean purchase;
    Billing(Shop shop){s=shop;u=s.u;body=s.body;products=s.db.rows("product");}
    void render(boolean buying){
        purchase=buying;
        if(!buying){
            LinearLayout carts=u.add(body,u.row(),0);
            for(int i=0;i<4;i++){
                final int slot=i;
                u.flex(carts,u.button("Bill "+(i+1),i==s.app.cartSlot,()->{
                    if(s.app.cartSlot!=slot){s.app.cartSlot=slot;s.app.show("bill");}
                }));
            }
            s.db.selectCart(s.app.cartSlot);
        }else u.title(body,"Receive stock");
        if(products.isEmpty()){
            u.note(body,"Add a product before creating a bill.");
            if(s.app.access.canWrite("product"))u.go(body,"Add item",true,()->new Catalog(s).create());
            else u.note(body,"Ask your manager to add products, then sync.");
            return;
        }
        if(!buying){
            JSONObject saved=s.db.draft();
            JSONArray lines=saved.optJSONArray("lines");
            if(lines!=null)for(int i=0;i<lines.length();i++){
                JSONObject l=lines.optJSONObject(i);cart.put(l.optString("id"),l);
            }
        }
        ref=u.field(buying?"Supplier and bill no.":s.type.dining()?"Table number or takeaway name":"Customer / reference (optional)");
        if(!buying){
            JSONObject draft=s.db.draft();
            ref.setText(draft.optString("ref"));
            partyId=draft.optString("partyId");partyName=draft.optString("partyName");
            ref.addTextChangedListener(new TextWatcher(){
                public void beforeTextChanged(CharSequence t,int a,int b,int c){}
                public void onTextChanged(CharSequence t,int a,int b,int c){}
                public void afterTextChanged(Editable e){saveDraft();}
            });
        }
        TextView linked=u.go(body,partyText(),false,()->{});
        linked.setOnClickListener(v->chooseParty(linked));
        summary=u.add(body,u.col(),0);
        LinearLayout lookup=u.add(body,u.row(),8);
        LinearLayout holder=u.col();u.flex(lookup,holder);
        EditText search=u.field(holder,"Name or barcode",1,75);
        lookup.addView(u.button("Scan",false,()->s.app.scan(value->{
            search.setText(value);
            if(!purchase)search.onEditorAction(android.view.inputmethod.EditorInfo.IME_ACTION_DONE);
        })));
        results=u.add(body,u.col(),0);results.setPadding(0,0,0,u.dp(22));
        search.addTextChangedListener(new TextWatcher(){
            public void beforeTextChanged(CharSequence t,int a,int b,int c){}
            public void onTextChanged(CharSequence t,int a,int b,int c){}
            public void afterTextChanged(Editable e){query=e.toString().trim().toLowerCase(Locale.ROOT);list();}
        });
        search.setOnEditorActionListener((v,action,key)->{
            if(key!=null&&key.getAction()!=KeyEvent.ACTION_DOWN)return true;
            if(purchase||query.isEmpty())return false;
            JSONObject found=null;
            for(JSONObject p:products)if(query.equalsIgnoreCase(p.optString("barcode"))){
                if(found!=null){u.say("Select the correct batch below");return true;}
                found=p;
            }
            if(found==null)return false;
            if(Catalog.expired(found)){u.say("Expired batch");return true;}
            change(found,found.optInt("scale",1),found.optLong("amount"));search.setText("");return true;
        });
        list();
        draw();
        if(!purchase&&s.app.nextProduct!=null){
            JSONObject p=s.app.nextProduct;s.app.nextProduct=null;
            change(p,p.optInt("scale",1),p.optLong("amount"));
        }
    }
    private String partyText(){
        if(partyId.isEmpty())return purchase?"Select supplier":"Select customer";
        return partyName+"   ·   Change";
    }
    private void chooseParty(TextView button){
        List<JSONObject> parties=s.db.rows(purchase?"supplier":"customer");
        if(parties.isEmpty()){u.say(purchase?"Add a supplier under Purchasing":"Add a customer under People");return;}
        String[] labels=new String[parties.size()+1];labels[0]="No linked party";
        for(int i=0;i<parties.size();i++){
            JSONObject p=parties.get(i);
            labels[i+1]=p.optString("name")+"  "+p.optString("phone")+"  ·  #"+p.optString("id").substring(0,6);
        }
        new AlertDialog.Builder(s.app).setTitle(purchase?"Supplier":"Customer").setItems(labels,(d,i)->{
            if(s.db!=s.app.db)return;
            JSONObject party=i==0?null:parties.get(i-1);
            partyId=party==null?"":party.optString("id");
            partyName=party==null?"":party.optString("name");
            button.setText(partyText());saveDraft();
        }).show();
    }
    private void list(){
        results.removeAllViews();Catalog catalog=new Catalog(s);
        int count=0;
        for(JSONObject p:products){
            if(!query.isEmpty()&&!(p.optString("name")+" "+p.optString("barcode")+" "+p.optString("batch")+" "+p.optString("category")).toLowerCase(Locale.ROOT).contains(query))continue;
            if(++count>50){u.note(results,"Narrow your search to see more items.");break;}
            LinearLayout tile=u.card(results);u.pad(tile,12,10);
            LinearLayout top=u.add(tile,u.row(),0);
            u.flex(top,u.text(p.optString("name"),16,INK,true));
            TextView priceTag=u.text(money(p.optLong("amount"))+"  ＋",15,ACCENT,true);
            priceTag.setBackground(u.bg(LIGHT,10));u.pad(priceTag,9,7);top.addView(priceTag);
            String desc=catalog.detail(p);
            int slash=desc.indexOf(" / ");
            if(slash>=0)desc=desc.substring(slash+3);
            u.add(tile,u.text(desc,13,Catalog.expired(p)?RED:MUTED,false),1);
            tile.setFocusable(true);
            tile.setOnClickListener(view->{
                if(!purchase&&Catalog.expired(p)){u.say("This batch has expired.");return;}
                if(purchase){
                    EditText cost=new EditText(s.app);cost.setHint("Unit purchase cost ₹");cost.setInputType(8194);
                    new AlertDialog.Builder(s.app).setTitle(p.optString("name")).setView(cost)
                        .setPositiveButton("Add",(d,i)->{try{change(p,p.optInt("scale",1),paise(entry(cost)));}catch(Exception e){u.say(e.getMessage());}})
                        .setNegativeButton("Cancel",null).show();
                }else change(p,p.optInt("scale",1),p.optLong("amount"));
            });
        }
        if(count==0)u.note(results,"No matching products.");
    }
    private void change(JSONObject item,int step,long price){
        String id=item.optString("id");
        JSONObject old=cart.get(id);
        int qty=(old==null?0:old.optInt("qty"))+step;
        if(purchase&&old!=null&&old.optLong("price")!=price){
            u.say("Remove the existing line before changing its cost");return;
        }
        if(qty>1000000||cart.size()>=100&&old==null){u.say("Line limit reached");return;}
        if(qty<=0)cart.remove(id);
        else cart.put(id,obj("id",id,"qty",qty,"name",item.optString("name"),"price",price,
            "scale",item.optInt("scale",1),"unit",item.optString("unit","pc"),"track",item.optBoolean("track"),"batch",item.optString("batch"),"expiry",item.optString("expiry")));
        draw();
    }
    private JSONArray lines(){JSONArray list=new JSONArray();for(JSONObject line:cart.values())list.put(line);return list;}
    private long total(){
        long n=0;
        for(JSONObject l:cart.values()){
            n+=Pricing.lineTotal(l.optLong("price"),l.optLong("qty"),l.optInt("scale",1));
            if(n>100000000000L)return -1;
        }
        return n;
    }
    private void saveDraft(){
        if(!purchase)s.db.draft(obj("lines",lines(),"ref",entry(ref),"partyId",partyId,"partyName",partyName));
    }
    private void draw(){
        summary.removeAllViews();
        saveDraft();
        if(cart.isEmpty())return;
        LinearLayout card=u.card(summary);
        LinearLayout content=card;
        if(cart.size()>3){
            ScrollView lines=new ScrollView(s.app);lines.setNestedScrollingEnabled(true);
            card.addView(lines,new LinearLayout.LayoutParams(-1,u.dp(170)));content=u.col();lines.addView(content);
            lines.post(()->lines.fullScroll(View.FOCUS_DOWN));
            u.note(card,cart.size()+" lines   ·   Scroll to review");
        }
        for(JSONObject l:cart.values()){
            LinearLayout r=u.add(content,u.row(),5);long price=l.optLong("price");int qty=l.optInt("qty");
            int scale=l.optInt("scale",1);
            String unit=l.optString("unit","pc");
            TextView description=u.text(l.optString("name")+"\n"+Pricing.units(qty,scale)+" "+unit+" × "+money(price)
                +"   ·   "+money(Pricing.lineTotal(price,qty,scale)),14,INK,true);
            u.flex(r,description);
            description.setOnClickListener(v->{
                LinearLayout fields=u.col();u.pad(fields,18,8);
                EditText value=u.field(fields,"Quantity in "+unit,scale==1?2:8194,12);
                value.setText(Pricing.units(qty,scale));value.selectAll();
                CheckBox minor=new CheckBox(s.app);
                if(scale!=1){
                    minor.setText("Enter in "+Pricing.smaller(unit));u.add(fields,minor,8);
                    minor.setOnCheckedChangeListener((button,checked)->{
                        value.setText(checked?String.valueOf(qty):Pricing.units(qty,scale));value.selectAll();
                    });
                }
                AlertDialog dialog=new AlertDialog.Builder(s.app).setTitle(l.optString("name")).setView(fields)
                    .setPositiveButton("Update",null).setNegativeButton("Cancel",null).create();
                dialog.show();dialog.getButton(AlertDialog.BUTTON_POSITIVE).setOnClickListener(x->{
                    try{
                        if(entry(value).isEmpty())throw new IllegalArgumentException("Enter quantity, or 0 to remove");
                        int n=Pricing.quantity(entry(value),minor.isChecked()?1:scale,1000000);
                        change(l,n-qty,price);dialog.dismiss();
                    }catch(IllegalArgumentException ex){value.setError(ex.getMessage());}
                });
            });
            r.addView(u.button("−",false,()->change(l,-scale,price)));
            r.addView(u.button("＋",false,()->change(l,scale,price)));
        }
        long amount=total();
        if(amount<0){u.note(card,"Total too large. Reduce the quantity.");return;}
        u.go(card,(purchase?"Receive  ":"Collect  ")+money(amount),true,()->checkout(amount));
        if(!purchase){
            LinearLayout actions=u.add(card,u.row(),8);
            u.flex(actions,u.button(s.type.dining()?"Send KOT":"Save order",false,()->submit(s.type.dining()?"kot":"order","Open")));
            u.flex(actions,u.button("Quote",false,()->submit("quote","Estimate")));
        }else u.go(card,"Save purchase order without receiving",false,()->submit("po","Ordered"));
    }
    private void checkout(long amount){
        LinearLayout box=u.col();u.pad(box,20,12);
        TextView result=u.title(box,money(amount));
        EditText less=!purchase&&s.app.access.level>=1?u.field(box,"Discount in ₹",8194,12):null;
        EditText rate=!purchase?u.field(box,"Tax % added after discount",8194,6):null;
        EditText paid=s.app.access.level>=1?u.field(box,"Paid now in ₹ • blank for full",8194,12):null;
        Spinner mode=new Spinner(s.app);
        mode.setAdapter(new ArrayAdapter<String>(s.app,android.R.layout.simple_spinner_dropdown_item,new String[]{"Cash","UPI","Card","Bank"}));
        u.add(box,mode,12);
        CheckBox split=new CheckBox(s.app);split.setText("Split between two modes");u.add(box,split,6);
        LinearLayout extra=u.add(box,u.col(),0);
        EditText firstAmount=u.field(extra,"Amount via first mode ₹",8194,12);
        Spinner second=new Spinner(s.app);
        second.setAdapter(new ArrayAdapter<String>(s.app,android.R.layout.simple_spinner_dropdown_item,new String[]{"UPI","Cash","Card","Bank"}));
        u.add(extra,second,4);extra.setVisibility(View.GONE);
        split.setOnCheckedChangeListener((button,checked)->extra.setVisibility(checked?View.VISIBLE:View.GONE));
        Receipts printer=new Receipts(s);
        if(!purchase&&printer.canShowQR())u.go(box,"Show UPI QR",false,()->{
            try{
                Pricing p=price(amount,less,rate);
                long n=paid==null||entry(paid).isEmpty()?p.total:paise(entry(paid));
                if(n>p.total||n==0)throw new IllegalArgumentException("Check amount to collect");
                if(split.isChecked()){
                    long a=paise(entry(firstAmount));
                    String one=mode.getSelectedItem().toString(),two=second.getSelectedItem().toString();
                    if(a<=0||a>=n||one.equals(two)||(!one.equals("UPI")&&!two.equals("UPI")))
                        throw new IllegalArgumentException("Select UPI in one mode and check both amounts");
                    n=one.equals("UPI")?a:n-a;
                }else mode.setSelection(1);
                printer.showQR(n);
            }catch(Exception ex){u.say(ex.getMessage());}
        });
        u.note(box,"Records a payment only. For credit, enter the customer or supplier on the bill.");
        ScrollView scroll=new ScrollView(s.app);scroll.addView(box);
        AlertDialog dialog=new AlertDialog.Builder(s.app).setTitle(purchase?"Record receipt":"Payment").setView(scroll)
            .setPositiveButton("Save",null).setNegativeButton("Cancel",null).create();
        TextWatcher watcher=new TextWatcher(){
            public void beforeTextChanged(CharSequence t,int a,int b,int c){}
            public void onTextChanged(CharSequence t,int a,int b,int c){}
            public void afterTextChanged(Editable e){
                try{result.setText(money(price(amount,less,rate).total));}
                catch(Exception bad){result.setText("Check discount and tax");}
            }
        };
        if(less!=null)less.addTextChangedListener(watcher);
        if(rate!=null)rate.addTextChangedListener(watcher);
        dialog.show();
        dialog.getButton(AlertDialog.BUTTON_POSITIVE).setOnClickListener(v->{
            try{
                Pricing p=price(amount,less,rate);
                long received=paid==null||entry(paid).isEmpty()?p.total:paise(entry(paid));
                if(received>p.total)throw new IllegalArgumentException("Paid amount exceeds total");
                if(received<p.total&&entry(ref).isEmpty()&&partyId.isEmpty())throw new IllegalArgumentException("Add a party name before recording credit");
                String method=received==0?"Credit":mode.getSelectedItem().toString();
                JSONObject tender=null;
                if(split.isChecked()){
                    long a=paise(entry(firstAmount));
                    String other=second.getSelectedItem().toString();
                    if(a<=0||a>=received||method.equals(other))throw new IllegalArgumentException("Choose different modes and a valid first amount");
                    tender=obj(method,a,other,received-a);
                    method="Split";
                }
                dialog.dismiss();
                submit(purchase?"purchase":"sale",method,p,received,tender);
            }catch(Exception ex){u.say(ex.getMessage());}
        });
    }
    private Pricing price(long gross,EditText discount,EditText tax){
        long less=discount==null||entry(discount).isEmpty()?0:paise(entry(discount));
        long bps=tax==null||entry(tax).isEmpty()?0:paise(entry(tax));
        if(bps>10000)throw new IllegalArgumentException("Invalid tax rate");
        return new Pricing(gross,less,(int)bps);
    }
    private void submit(String kind,String mode){
        submit(kind,mode,new Pricing(total(),0,0),total(),null);
    }
    private void submit(String kind,String mode,Pricing price,long paid,JSONObject tender){
        if(cart.isEmpty())return;
        try{
            if(kind.equals("sale")||kind.equals("kot")||kind.equals("order"))
                Tickets.checkStock(s,lines());
            String note=entry(ref);
            if(note.isEmpty()&&!partyName.isEmpty())note=partyName;
            if(kind.equals("kot")&&note.isEmpty())note="Takeaway";
            String name=note.isEmpty()?purchase?"Purchase":"Counter":note;
            if(total()!=price.subtotal)throw new IllegalStateException("Cart changed. Review the bill.");
            JSONObject e=event(kind,name,price.total).put("mode",mode).put("lines",lines())
                .put("taxBps",price.rate).put("discount",price.discount).put("tax",price.tax).put("paid",paid);
            if(tender!=null)e.put("tender",tender);
            if(!partyId.isEmpty())e.put("partyId",partyId).put("partyName",partyName);
            if(s.save(e,!purchase)){
                cart.clear();
                s.app.show(kind.equals("kot")||kind.equals("order")?"orders":"home");
                if(kind.equals("sale"))new Receipts(s).auto(e);
                new Tickets(s).view(e);
            }
        }catch(Exception ex){u.say(ex.getMessage());}
    }
}
