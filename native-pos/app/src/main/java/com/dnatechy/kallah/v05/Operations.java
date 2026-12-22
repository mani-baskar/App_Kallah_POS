package com.dnatechy.kallah.v05;

import android.app.AlertDialog;
import android.widget.*;
import org.json.*;
import java.util.*;
import java.time.LocalDate;
import static com.dnatechy.kallah.v05.Shop.*;
import static com.dnatechy.kallah.v05.core.Json.*;

final class Operations {
    final Shop s;
    final Ui u;
    final LinearLayout b;
    Operations(Shop shop){s=shop;u=s.u;b=s.body;}
    void render(String key){
        u.title(b,label(key));
        switch(key){
            case "sync":
                u.note(b,s.app.preview?"Demo data is stored only on this device.":s.app.status);
                if(!s.app.preview){
                    u.note(b,s.db.pending()+" changes waiting to upload");
                    u.go(b,"Sync now",true,s.app::refresh);
                }
                u.note(b,"Keep the app open to sync. Do not clear storage while changes are pending.");
                for(JSONObject e:s.db.rows("review"))
                    u.item(b,"Review  ·  "+e.optString("name"),date(e)+"   "+money(e.optLong("amount")),()->new Tickets(s).view(e));
                break;
            case "tables": tables();break;
            case "categories":case "low":case "inventory":case "stock":inventory(key);break;
            case "ledger":ledger();break;
            case "dues":case "payment":dues(key.equals("payment"));break;
            case "purchases":case "po":
                u.go(b,"Prepare order or receive stock",true,()->s.app.show("purchase"));
                List<JSONObject> rows=s.db.rows(key.equals("po")?"po":"purchase");
                if(rows.isEmpty())u.note(b,"No documents yet.");
                for(JSONObject e:rows)new Tickets(s).billCard(e);
                break;
            case "expense":case "cash":case "maintenance":case "attendance":journal(key);break;
            default:throw new IllegalArgumentException("Unknown operation");
        }
    }
    private void tables(){
        Map<String,List<JSONObject>> groups=new TreeMap<>(String.CASE_INSENSITIVE_ORDER);
        for(JSONObject e:s.db.rows("open"))groups.computeIfAbsent(e.optString("name"),k->new ArrayList<>()).add(e);
        u.go(b,"New table order",true,()->s.app.show("bill"));
        if(groups.isEmpty())u.note(b,"No open tables. Enter the table number on a new bill and send a KOT.");
        for(Map.Entry<String,List<JSONObject>> group:groups.entrySet()){
            long sum=0;int ready=0;
            for(JSONObject e:group.getValue()){sum+=e.optLong("amount");if(s.db.has(e.optString("id"),"ready"))ready++;}
            u.item(b,group.getKey()+"   "+money(sum),ready+" ready / "+group.getValue().size()+" tickets",()->s.app.show("orders"));
        }
    }
    private void inventory(String key){
        Map<String,Integer> counts=new TreeMap<>(String.CASE_INSENSITIVE_ORDER);
        int shown=0;
        Catalog catalog=new Catalog(s);
        for(JSONObject e:s.db.rows("product")){
            String cat=e.optString("category");if(cat.isEmpty())cat="Uncategorised";
            if(key.equals("categories")){
                String line=cat+"   /   "+e.optString("unit","pc");
                counts.put(line,counts.getOrDefault(line,0)+1);continue;
            }
            if(!e.optBoolean("track"))continue;
            long q=s.db.quantity(e.optString("id"));
            if(key.equals("low")&&q>e.optInt("minimum"))continue;
            shown++;
            boolean adjust=key.equals("stock");
            u.item(b,e.optString("name"),catalog.detail(e)+(adjust?"\nTap to receive or remove units":""),
                adjust?()->adjust(e):null);
        }
        counts.forEach((name,count)->u.item(b,name,count+" items",null));
        if(shown==0&&counts.isEmpty())u.note(b,key.equals("low")?"No items at their reorder level.":"No tracked items to display.");
    }
    private void adjust(JSONObject item){
        LinearLayout fields=u.col();u.pad(fields,18,8);
        EditText qty=u.field(fields,"Quantity in "+item.optString("unit","pc"),8194,12);
        EditText reason=u.field(fields,"Reason",1,75);
        new AlertDialog.Builder(s.app).setTitle(item.optString("name")).setView(fields)
            .setPositiveButton("Add",(d,i)->adjust(item,qty,reason,1))
            .setNeutralButton("Remove",(d,i)->adjust(item,qty,reason,-1))
            .setNegativeButton("Cancel",null).show();
    }
    private void adjust(JSONObject item,EditText qty,EditText reason,int sign){
        try{
            int q=Pricing.quantity(entry(qty),item.optInt("scale",1),1000000);
            if(q<1||q>1000000||entry(reason).isEmpty())throw new IllegalArgumentException("Enter quantity and reason");
            JSONObject line=obj("name",item.optString("name"),"id",item.optString("id"),"track",true,"qty",q,"scale",item.optInt("scale",1),"unit",item.optString("unit","pc"));
            if(s.save(event("stock",entry(reason),0).put("direction",sign).put("lines",new JSONArray().put(line)),false))
                s.app.show("stock");
        }catch(Exception ex){u.say(ex.getMessage());}
    }
    private void ledger(){
        List<JSONObject> all=new ArrayList<>();
        for(String k:new String[]{"stock","sale","settle","purchase","return","product"})all.addAll(s.db.rows(k,150));
        all.sort((a,c)->Long.compare(c.optLong("time"),a.optLong("time")));
        u.note(b,"Latest 150 documents per activity. Opening quantities are included.");
        for(JSONObject e:all){
            String k=e.optString("kind");
            if(k.equals("product")){
                if(e.optBoolean("track"))u.item(b,e.optString("name"),"Opening   +"+Pricing.units(e.optInt("stock"),e.optInt("scale",1))+"  ·  "+date(e),null);
                continue;
            }
            int sign=k.equals("sale")||k.equals("settle")?-1:e.optInt("direction",1);
            JSONArray lines=e.optJSONArray("lines");
            if(lines==null)continue;
            for(int i=0;i<lines.length();i++){
                JSONObject l=lines.optJSONObject(i);if(!l.optBoolean("track",true))continue;
                u.item(b,l.optString("name")+"   "+(sign==1?"+":"−")+Pricing.units(l.optInt("qty"),l.optInt("scale",1))+" "+l.optString("unit"),k+"  ·  "+date(e)+"  ·  "+e.optString("name"),null);
            }
        }
    }
    long outstanding(JSONObject e){
        if(s.db.has(e.optString("id"),"return"))return 0;
        return e.optLong("amount")-e.optLong("paid",e.optLong("amount"))-s.db.collected(e.optString("id"));
    }
    void dues(boolean history){
        if(history){
            u.go(b,"Settle an outstanding bill",true,()->s.app.show("dues"));
            for(JSONObject e:s.db.rows("payment"))
                u.item(b,e.optString("name")+"   "+money(e.optLong("amount")),date(e)+"  ·  "+e.optString("mode")+"  "+e.optString("note"),null);
            return;
        }
        for(String kind:new String[]{"sale","purchase"}){
            boolean supplier=kind.equals("purchase");
            if(supplier&&s.app.access.level<2)continue;
            u.title(b,supplier?"Supplier payables":"Customer receivables");
            long sum=0;
            for(JSONObject e:s.db.rows(kind)){
                long due=outstanding(e);if(due<=0)continue;
                sum+=due;
                long days=Math.max(0,(System.currentTimeMillis()-e.optLong("time"))/86400000);
                u.item(b,e.optString("partyName",e.optString("name"))+"   "+money(due),date(e)+"   ·   "+days+" days outstanding",()->{
                    String text=s.app.profile.optString("shop")+"\nBill #"+e.optString("id").substring(0,8)+"  "+date(e)+"\nOutstanding "+money(due);
                    new AlertDialog.Builder(s.app).setTitle(e.optString("name")).setMessage(text)
                        .setPositiveButton(supplier?"Pay supplier":"Collect",(d,i)->payment(e,due,supplier))
                        .setNeutralButton("Share reminder",(d,i)->u.share(text)).setNegativeButton("Close",null).show();
                });
            }
            u.note(b,"Total   "+money(sum));
        }
    }
    private void payment(JSONObject bill,long due,boolean supplier){
        LinearLayout fields=u.col();u.pad(fields,18,8);
        EditText value=u.field(fields,"Amount in ₹",8194,12);
        value.setText(java.math.BigDecimal.valueOf(due,2).toPlainString());
        String[] methods={"Cash","UPI","Card","Bank"};
        Spinner method=new Spinner(s.app);
        method.setAdapter(new ArrayAdapter<String>(s.app,android.R.layout.simple_spinner_dropdown_item,methods));u.add(fields,method,8);
        new AlertDialog.Builder(s.app).setTitle("Balance "+money(due)).setView(fields)
            .setPositiveButton("Record",(d,i)->{
                try{
                    long p=paise(entry(value));
                    if(p<=0||p>due||outstanding(bill)!=due)throw new IllegalArgumentException("Check the current balance");
                    JSONObject e=event("payment",bill.optString("name"),p).put("invoice",bill.optString("id"))
                        .put("before",due).put("supplier",supplier).put("mode",method.getSelectedItem().toString());
                    if(s.save(e,false))s.app.show("dues");
                }catch(Exception ex){u.say(ex.getMessage());}
            }).setNegativeButton("Cancel",null).show();
    }
    private void journal(String key){
        boolean duty=key.equals("attendance");
        boolean cash=key.equals("cash");
        if(cash)Register.summary(s);
        String[] modes=duty?new String[]{"Clock in","Clock out"}:cash?new String[]{"Cash in","Cash out","Opening","Count","Cash refund","Bank deposit","Bank withdrawal"}:
            key.equals("expense")?new String[]{"Rent","Utilities","Wages","Travel","Supplies","Other"}:
            new String[]{"Repair","Service","Warranty","AMC"};
        Spinner method=new Spinner(s.app);
        method.setAdapter(new ArrayAdapter<String>(s.app,android.R.layout.simple_spinner_dropdown_item,modes));
        u.add(b,method,12);
        Spinner expenseMode=new Spinner(s.app);
        if(key.equals("expense")){
            u.note(b,"Paid via");
            expenseMode.setAdapter(new ArrayAdapter<String>(s.app,android.R.layout.simple_spinner_dropdown_item,
                new String[]{"Cash","UPI","Bank","Card"}));u.add(b,expenseMode,6);
        }
        EditText name=u.field(duty?"Staff name":key.equals("maintenance")?"Asset name":"Description");
        EditText value=duty?null:u.field(b,"Amount in ₹",8194,12);
        EditText note=u.field("Notes (optional)");
        u.go(b,"Save entry",true,()->{
            try{
                long amount=duty?0:paise(entry(value));
                if(key.equals("expense")&&amount==0)throw new IllegalArgumentException("Enter a positive amount");
                JSONObject e=event(key,entry(name),amount).put("note",entry(note)).put("mode",method.getSelectedItem().toString());
                if(key.equals("expense"))e.put("paidVia",expenseMode.getSelectedItem().toString());
                if(cash&&"Opening".equals(e.optString("mode"))){
                    for(JSONObject prior:s.db.rows("cash"))
                        if(prior.optLong("time")>=midnight()&&"Opening".equals(prior.optString("mode")))
                            throw new IllegalArgumentException("Opening already entered today");
                }
                if(s.save(e,false))s.app.show(key);
            }catch(Exception ex){u.say(ex.getMessage());}
        });
        for(JSONObject e:s.db.rows(key,100))u.item(b,e.optString("name")+(duty?"":"   "+money(e.optLong("amount"))),
            e.optString("mode")+"   "+date(e)+"\n"+e.optString("note"),null);
    }
    private static final Map<String,String[]> ACTIVITIES=new HashMap<>();
    static {
        ACTIVITIES.put("customer",new String[]{"feedback","followup"});
        ACTIVITIES.put("supplier",new String[]{"vendorquote"});
        ACTIVITIES.put("staff",new String[]{"leave","payroll","incentive"});
        ACTIVITIES.put("asset",new String[]{"assignment","warranty","lifecycle"});
    }
    void directory(String key){
        boolean party=key.equals("customer")||key.equals("supplier");
        String category=key.equals("asset")?"Serial or asset code":key.equals("staff")?"Designation":
            key.equals("customer")?"Customer group":"Supply category";
        u.title(b,label(key));
        u.go(b,"＋  New "+(key.equals("staff")?"employee":key),true,()->{
            LinearLayout fields=u.col();u.pad(fields,18,6);
            EditText name=u.field(fields,"Name",1,75);
            EditText phone=party||key.equals("staff")?u.field(fields,"Mobile (optional)",3,10):null;
            EditText group=u.field(fields,category,1,45);
            EditText cost=key.equals("asset")?u.field(fields,"Acquisition cost ₹",8194,12):null;
            EditText note=u.field(fields,"Notes",1,120);
            ScrollView scroll=new ScrollView(s.app);scroll.addView(fields);
            AlertDialog dialog=new AlertDialog.Builder(s.app).setTitle("Add to "+label(key)).setView(scroll)
                .setNegativeButton("Cancel",null).setPositiveButton("Save",null).create();
            dialog.show();dialog.getButton(AlertDialog.BUTTON_POSITIVE).setOnClickListener(v->{
                try{
                    String mobile=phone==null?"":entry(phone);
                    if(!mobile.isEmpty()&&!mobile.matches("[6-9][0-9]{9}"))throw new IllegalArgumentException("Check the mobile number");
                    JSONObject record=event(key,entry(name),cost==null?0:paise(entry(cost)))
                        .put("phone",mobile).put("group",entry(group)).put("note",entry(note));
                    if(s.save(record,false)){dialog.dismiss();s.app.show(key);}
                }catch(Exception ex){u.say(ex.getMessage());}
            });
        });
        if(key.equals("staff"))u.note(b,"Employee records are separate from login rights. Use Team access for invitations.");
        if(party)u.note(b,"Select a party on a bill to link it to this directory. Older free-text bills remain separate.");
        List<JSONObject> all=s.db.rows(key);
        if(all.isEmpty()){u.note(b,"No entries yet.");return;}
        EditText find=u.field(party?"Name, mobile, group or ID":"Name, "+category.toLowerCase(Locale.ROOT)+" or ID");
        LinearLayout results=u.add(b,u.col(),0);
        Runnable filter=()->{
            results.removeAllViews();int shown=0;
            String term=entry(find).toLowerCase(Locale.ROOT);
            for(JSONObject e:all){
                String detail=("#"+e.optString("id").substring(0,6)+"   "+e.optString("phone")+"   "+e.optString("group")).trim();
                if(!(e.optString("name")+" "+detail).toLowerCase(Locale.ROOT).contains(term))continue;
                if(++shown>75){u.note(results,"Refine your search for more results.");break;}
                u.item(results,e.optString("name"),detail,()->profile(e));
            }
            if(shown==0)u.note(results,"No matching entries.");
        };
        find.addTextChangedListener(new android.text.TextWatcher(){
            public void beforeTextChanged(CharSequence v,int a,int b,int c){}
            public void onTextChanged(CharSequence v,int a,int b,int c){}
            public void afterTextChanged(android.text.Editable e){filter.run();}
        });
        filter.run();
    }
    private void profile(JSONObject record){
        if(s.app.db!=s.db)return;
        String key=record.optString("kind"),id=record.optString("id");
        LinearLayout panel=u.col();u.pad(panel,18,16);panel.setBackgroundColor(Ui.PAPER);
        ScrollView scroll=new ScrollView(s.app);scroll.addView(panel);
        AlertDialog dialog=new AlertDialog.Builder(s.app).setView(scroll).setPositiveButton("Close",null).create();
        u.note(panel,label(key)+"  /  #"+id.substring(0,6));u.title(panel,record.optString("name"));
        String details=(record.optString("group")+"   "+record.optString("phone")+"\n"+record.optString("note")).trim();
        if(!details.isEmpty())u.note(panel,details);
        if(key.equals("asset"))u.note(panel,"Acquisition cost   "+money(record.optLong("amount")));
        List<JSONObject> history=new ArrayList<>();
        for(String kind:ACTIVITIES.get(key)){
            if(!s.app.access.canWrite(kind))continue;
            u.go(panel,"＋  "+label(kind),false,()->{dialog.dismiss();activity(record,kind);});
            for(JSONObject e:s.db.rows(kind))if(id.equals(e.optString("linked")))history.add(e);
        }
        if(key.equals("customer")&&s.app.access.canWrite("loyalty")){
            long points=0;
            for(JSONObject e:s.db.rows("loyalty"))if(id.equals(e.optString("linked"))){
                points+=e.optLong("points");history.add(e);
            }
            long available=points;
            u.go(panel,"Loyalty   ·   "+points+" points",false,()->{dialog.dismiss();points(record,available);});
        }
        if(key.equals("customer")||key.equals("supplier")){
            boolean supplier=key.equals("supplier");
            List<JSONObject> docs=supplier?s.db.rows("purchase"):new Tickets(s).bills();
            long total=0,due=0;int count=0;
            for(JSONObject doc:docs){
                if(!id.equals(doc.optString("partyId")))continue;
                count++;history.add(doc);
                if(!s.db.has(doc.optString("id"),"return")&&!s.db.has(doc.optString("id"),"movement"))
                    total+=doc.optLong("amount");
                if(s.app.access.canWrite("payment"))due+=outstanding(doc);
            }
            u.title(panel,count+" linked bills");
            if(s.app.access.canWrite("payment")){
                String summary=record.optString("name")+"\n"+count+" documents   ·   Net "+money(total)
                    +"\n"+(supplier?"Payable ":"Receivable ")+money(due);
                u.note(panel,summary);
                u.go(panel,"Share account summary",false,()->u.share(s.app.profile.optString("shop")+"\n"+summary));
                if(due>0)u.go(panel,supplier?"Pay across bills":"Collect across bills",true,()->{
                    dialog.dismiss();new Payments(s).allocate(record,supplier);
                });
                if(due>0)u.go(panel,"Open credit & dues",true,()->{dialog.dismiss();s.app.show("dues");});
            }
        }
        history.sort((a,c)->Long.compare(c.optLong("time"),a.optLong("time")));
        u.title(panel,"Activity");
        if(history.isEmpty())u.note(panel,"No activity yet.");
        for(JSONObject e:history){
            String kind=e.optString("kind");
            if(e.has("lines")){new Tickets(s).billCard(panel,e);continue;}
            String when=e.optString("date");
            String text=label(kind)+(e.optLong("amount")>0?"   "+money(e.optLong("amount")):"")
                +(e.has("stars")?"   "+e.optInt("stars")+" / 5":"");
            if(e.has("points"))text+="   "+e.optLong("points")+" pts";
            if(!when.isEmpty())text+="   ·   "+when;
            if((kind.equals("warranty")||kind.equals("followup"))&&when.compareTo(LocalDate.now().toString())<=0)
                text+=kind.equals("warranty")?"   ·   Check renewal":"   ·   Follow-up due";
            u.item(panel,text,e.optString("name")+"\n"+date(e),null);
        }
        dialog.show();
    }
    private void points(JSONObject parent,long before){
        LinearLayout fields=u.col();u.pad(fields,18,8);
        EditText qty=u.field(fields,"Whole points",2,6),reason=u.field(fields,"Reason",1,80);
        new AlertDialog.Builder(s.app).setTitle(before+" points available").setView(fields)
            .setPositiveButton("Add",(d,i)->pointsEntry(parent,before,qty,reason,1))
            .setNeutralButton("Redeem",(d,i)->pointsEntry(parent,before,qty,reason,-1))
            .setNegativeButton("Cancel",null).show();
    }
    private void pointsEntry(JSONObject parent,long before,EditText qty,EditText reason,int sign){
        try{
            int n=Pricing.quantity(entry(qty),1,999999);
            if(n<1||before+n*sign<0)throw new IllegalArgumentException("Check points and available balance");
            JSONObject e=event("loyalty",entry(reason),0).put("linked",parent.optString("id"))
                .put("before",before).put("points",n*sign);
            if(s.save(e,false))profile(parent);
        }catch(Exception ex){u.say(ex.getMessage());}
    }
    private void activity(JSONObject parent,String key){
        LinearLayout fields=u.col();u.pad(fields,18,10);
        u.note(fields,parent.optString("name")+"   ·   #"+parent.optString("id").substring(0,6));
        if(key.equals("payroll")||key.equals("incentive"))u.note(fields,"Record only. No payout or expense is created.");
        EditText note=u.field(fields,key.equals("assignment")?"Assigned to":key.equals("lifecycle")?"Status and reason":
            key.equals("vendorquote")?"Item and terms":"Description",1,120);
        EditText when=Arrays.asList("warranty","followup","leave","payroll").contains(key)?
            u.field(fields,key.equals("warranty")?"Expiry YYYY-MM-DD":"Date YYYY-MM-DD",1,10):null;
        EditText amount=Arrays.asList("payroll","incentive","vendorquote").contains(key)?u.field(fields,"Amount ₹",8194,12):null;
        EditText stars=key.equals("feedback")?u.field(fields,"Rating 1 to 5",2,1):null;
        ScrollView scroll=new ScrollView(s.app);scroll.addView(fields);
        AlertDialog dialog=new AlertDialog.Builder(s.app).setTitle(label(key)).setView(scroll)
            .setPositiveButton("Save",null).setNegativeButton("Cancel",null).create();
        dialog.show();dialog.getButton(AlertDialog.BUTTON_POSITIVE).setOnClickListener(v->{
            try{
                long value=amount==null?0:paise(entry(amount));
                if(amount!=null&&value==0)throw new IllegalArgumentException("Enter a positive amount");
                if(stars!=null&&!entry(stars).matches("[1-5]"))throw new IllegalArgumentException("Choose a rating from 1 to 5");
                JSONObject e=event(key,entry(note),value).put("linked",parent.optString("id"));
                if(stars!=null)e.put("stars",Integer.parseInt(entry(stars)));
                if(when!=null){
                    LocalDate date=LocalDate.parse(entry(when));
                    if(date.getYear()<1)throw new IllegalArgumentException("Enter a valid year");
                    e.put("date",date.toString());
                }
                if(s.save(e,false)){dialog.dismiss();profile(parent);}
            }catch(java.time.format.DateTimeParseException ex){u.say("Use YYYY-MM-DD");}
            catch(Exception ex){u.say(ex.getMessage());}
        });
    }
}
