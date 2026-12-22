package com.dnatechy.kallah.v05;

import java.time.LocalDate;
import java.io.*;
import java.util.*;
import android.widget.*;
import org.json.*;
import com.dnatechy.kallah.v05.core.*;
import static com.dnatechy.kallah.v05.Shop.*;
import static com.dnatechy.kallah.v05.core.Json.*;
import static com.dnatechy.kallah.v05.Ui.*;

final class Catalog {
    private final Shop s;
    Catalog(Shop shop){s=shop;}
    static boolean expired(JSONObject p){
        String d=p.optString("expiry");
        return !d.isEmpty()&&d.compareTo(LocalDate.now().toString())<0;
    }
    String detail(JSONObject p){
        String label=money(p.optLong("amount"))+" / "+p.optString("unit","pc");
        if(!p.optString("category").isEmpty())label+="  •  "+p.optString("category");
        if(p.optBoolean("track"))label+="  •  "+Pricing.units(s.db.quantity(p.optString("id")),p.optInt("scale",1))+" in stock";
        if(!p.optString("batch").isEmpty())label+="  •  Batch "+p.optString("batch");
        if(!p.optString("expiry").isEmpty())label+="  •  "+(expired(p)?"Expired ":"Expires ")+p.optString("expiry");
        if(p.optLong("mrp")>0)label+="  •  MRP "+money(p.optLong("mrp"));
        return label;
    }
    void render(boolean expiry){
        Ui u=s.u;LinearLayout b=s.body;
        u.title(b,expiry?"Batch expiry":s.type.catalog);
        if(s.app.access.canWrite("product"))u.go(b,"＋   Add item",true,this::create);
        if(!expiry&&s.app.access.canWrite("product")){
            LinearLayout actions=u.add(b,u.row(),8);
            u.flex(actions,u.button("Export",false,()->format(false)));
            u.flex(actions,u.button("Import",false,()->new android.app.AlertDialog.Builder(s.app)
                .setTitle("Import stock")
                .setMessage("Use Excel (.xlsx) or UTF-8 CSV with the template columns. Prices in rupees. Up to 3 decimals for kg, L or m. Track stock with 1 or 0. Dates use YYYY-MM-DD.")
                .setNeutralButton("Template",(d,i)->format(true))
                .setPositiveButton("Choose file",(d,i)->s.app.document("",null))
                .setNegativeButton("Cancel",null).show()));
        }
        java.util.List<JSONObject> items=s.db.rows("product");
        if(expiry)items.sort(java.util.Comparator.comparing(p->p.optString("expiry")));
        if(expiry)items.removeIf(p->p.optString("expiry").isEmpty());
        if(items.isEmpty()){
            u.note(b,expiry?"No dated batches yet.":"No products yet.");return;
        }
        EditText query=u.field("Search items, categories, batches or barcode");
        LinearLayout results=u.add(b,u.col(),2);
        Runnable filter=()->{
            results.removeAllViews();int count=0;
            String term=entry(query).toLowerCase(Locale.ROOT);
            for(JSONObject p:items){
                if(!term.isEmpty()&&!(p.optString("name")+" "+p.optString("category")+" "+p.optString("batch")
                    +" "+p.optString("barcode")).toLowerCase(Locale.ROOT).contains(term))continue;
                if(++count>75){u.note(results,"Showing 75 results. Refine your search.");break;}
                u.item(results,p.optString("name"),detail(p)+(expired(p)?"":"  ·  Add to bill"),()->{
                    if(expired(p)){u.say("Expired batch");return;}
                    s.app.nextProduct=p;
                    s.app.show("bill");
                });
            }
            if(count==0)u.note(results,"No matching items.");
        };
        query.addTextChangedListener(new android.text.TextWatcher(){
            public void beforeTextChanged(CharSequence t,int a,int b,int c){}
            public void onTextChanged(CharSequence t,int a,int b,int c){}
            public void afterTextChanged(android.text.Editable e){filter.run();}
        });
        filter.run();
    }
    void create(){
        if(!s.app.access.canWrite("product"))return;
        Ui u=s.u;LinearLayout b=s.body;u.reset();s.app.nav.frame("product");
        u.title(b,"New item");
        EditText name=u.field("Item name");
        EditText variant=u.field(s.type==Business.textiles?"Size and colour":"Variant (optional)");
        EditText barcode=u.field("Barcode or SKU (optional)");
        u.go(b,"Scan barcode",false,()->s.app.scan(barcode::setText));
        EditText category=u.field("Category");
        EditText unit=u.field("Unit (pc, kg, L, m, box)");
        if(s.type==Business.vegetable_market)unit.setText("kg");
        u.note(b,"Use kg, L or m for decimal quantities. Prices are per main unit.");
        EditText minimum=u.field(b,"Reorder at quantity",8194,12);
        EditText price=u.field(b,"Selling price ₹",8194,12);
        EditText mrp=s.type.stock?u.field(b,"MRP ₹ (optional)",8194,12):null;
        EditText batch=s.type.batches()?u.field("Batch number"):null;
        EditText expiry=s.type.batches()?u.field("Expiry YYYY-MM-DD"):null;
        EditText stock=u.field(b,"Opening quantity",8194,12);
        CheckBox track=new CheckBox(s.app);track.setText("Track stock on sales and returns");
        track.setChecked(s.type.stock);u.add(b,track,8);
        u.go(b,"Save item",true,()->{
            try{
                long rate=paise(entry(price));
                if(entry(name).isEmpty()||rate<=0)throw new IllegalArgumentException("Enter the item and selling price");
                String v=entry(variant),lot=batch==null?"":entry(batch),date=expiry==null?"":entry(expiry);
                if(s.type==Business.pharmacy&&(date.isEmpty()||lot.isEmpty()))throw new IllegalArgumentException("Batch and expiry are required for medicines");
                if(!date.isEmpty())date=LocalDate.parse(date).toString();
                long max=mrp==null||entry(mrp).isEmpty()?0:paise(entry(mrp));
                if(max>0&&max<rate)throw new IllegalArgumentException("Selling price exceeds MRP");
                int scale=Pricing.scale(entry(unit));
                JSONObject p=event("product",entry(name)+(v.isEmpty()?"":" · "+v),rate)
                    .put("category",entry(category)).put("unit",entry(unit).isEmpty()?"pc":entry(unit))
                    .put("scale",scale).put("minimum",Pricing.quantity(entry(minimum),scale,100000000))
                    .put("variant",v).put("barcode",entry(barcode)).put("mrp",max).put("batch",lot).put("expiry",date)
                    .put("track",track.isChecked()).put("stock",Pricing.quantity(entry(stock),scale,100000000));
                if(s.save(p,false))s.app.show("product");
            }catch(Exception ex){u.say(ex.getMessage());}
        });
        u.go(b,"Cancel",false,()->s.app.show("product"));
    }
    private static final String HEADER="Name,Price,Category,Unit,Barcode,Stock,Track,Minimum,MRP,Batch,Expiry";
    static void row(StringBuilder out,Object... cells){
        for(int i=0;i<cells.length;i++){
            String v=String.valueOf(cells[i]).replace('\r',' ').replace('\n',' ').replace('\t',' ').trim();
            if(cells[i] instanceof String&&!v.isEmpty()&&"=+-@".indexOf(v.charAt(0))>=0)v="'"+v;
            if(i>0)out.append(',');
            out.append('"').append(v.replace("\"","\"\"")).append('"');
        }
        out.append("\r\n");
    }
    static java.math.BigDecimal rupees(long amount){return java.math.BigDecimal.valueOf(amount,2);}
    private void format(boolean template){
        new android.app.AlertDialog.Builder(s.app).setTitle(template?"Stock template":"Local stock export")
            .setItems(new String[]{"Excel (.xlsx)","CSV (.csv)"},(d,i)->{
                StringBuilder out=new StringBuilder("\ufeff"+HEADER+"\r\n");
                if(!template)export(out);
                s.app.document((template?"KALLAH-template":"KALLAH-stock-"+LocalDate.now())+(i==0?".xlsx":""),out.toString());
            }).show();
    }
    void export(StringBuilder out){
        for(JSONObject p:s.db.rows("product"))
            row(out,p.optString("name"),rupees(p.optLong("amount")),p.optString("category"),
                p.optString("unit","pc"),p.optString("barcode"),Pricing.units(s.db.quantity(p.optString("id")),p.optInt("scale",1)),
                p.optBoolean("track")?1:0,Pricing.units(p.optInt("minimum"),p.optInt("scale",1)),rupees(p.optLong("mrp")),
                p.optString("batch"),p.optString("expiry"));

    }
    static List<String> cells(String line){
        List<String> fields=new ArrayList<>();StringBuilder cell=new StringBuilder();
        boolean quoted=false,ended=false;
        for(int i=0;i<line.length();i++){
            char ch=line.charAt(i);
            if(quoted){
                if(ch!='"')cell.append(ch);
                else if(i+1<line.length()&&line.charAt(i+1)=='"'){cell.append('"');i++;}
                else{quoted=false;ended=true;}
            }else if(ch==','){
                fields.add(cell.toString().trim());cell.setLength(0);ended=false;
            }else if(ended)throw new IllegalArgumentException();
            else if(ch=='"'&&cell.length()==0)quoted=true;
            else if(ch=='"'||Character.isISOControl(ch))throw new IllegalArgumentException();
            else cell.append(ch);
            if(cell.length()>100||fields.size()>10)throw new IllegalArgumentException();
        }
        if(quoted||fields.size()!=10)throw new IllegalArgumentException();
        fields.add(cell.toString().trim());
        return fields;
    }
    static List<JSONObject> read(InputStream stream,Business business)throws Exception{
        ByteArrayOutputStream bytes=new ByteArrayOutputStream();
        byte[] block=new byte[8192];
        for(int n;(n=stream.read(block))!=-1;){
            if(bytes.size()+n>1024*1024)throw new IllegalArgumentException("Stock file must be under 1 MB");
            bytes.write(block,0,n);
        }
        byte[] raw=bytes.toByteArray();
        String content=raw.length>=4&&raw[0]=='P'&&raw[1]=='K'?InventoryTools.readWorkbook(raw):java.nio.charset.StandardCharsets.UTF_8.newDecoder()
            .decode(java.nio.ByteBuffer.wrap(raw)).toString();
        BufferedReader reader=new BufferedReader(new StringReader(content));
        String first=reader.readLine();
        if(first==null||!HEADER.equalsIgnoreCase(first.replace("\ufeff","").trim()))
            throw new IllegalArgumentException("Use the column order in the product template");
        List<JSONObject> products=new ArrayList<>();int n=1;
        for(String line;(line=reader.readLine())!=null;){
            n++;if(line.trim().isEmpty())continue;
            if(products.size()>=500)throw new IllegalArgumentException("Import up to 500 items at a time");
            try{
                List<String> v=cells(line);
                long price=paise(v.get(1)),mrp=v.get(8).isEmpty()?0:paise(v.get(8));
                String date=v.get(10);
                if(!date.isEmpty())date=LocalDate.parse(date).toString();
                if(price==0||mrp>0&&mrp<price||!v.get(6).matches("[01]")||
                    business==Business.pharmacy&&(date.isEmpty()||v.get(9).isEmpty()))
                    throw new IllegalArgumentException();
                int scale=Pricing.scale(v.get(3));
                products.add(event("product",v.get(0),price).put("category",v.get(2))
                    .put("unit",v.get(3).isEmpty()?"pc":v.get(3)).put("barcode",v.get(4))
                    .put("scale",scale).put("stock",Pricing.quantity(v.get(5),scale,100000000)).put("track",v.get(6).equals("1")).put("minimum",Pricing.quantity(v.get(7),scale,100000000))
                    .put("mrp",mrp).put("batch",v.get(9)).put("expiry",date).put("variant",""));
            }catch(Exception ex){throw new IllegalArgumentException("Check stock row "+n+". No items imported.");}
        }
        if(products.isEmpty())throw new IllegalArgumentException("No products found");
        return products;
    }
    void confirm(List<JSONObject> items){
        StringBuilder names=new StringBuilder();
        for(int i=0;i<Math.min(3,items.size());i++){
            JSONObject item=items.get(i);
            names.append(item.optString("name")).append("  ").append(money(item.optLong("amount"))).append('\n');
        }
        s.u.ask("Add "+items.size()+" products?",names+"\nAdds new items to "+s.app.profile.optString("shop")+
            ". Duplicate rows cancel the import.","Import",()->{
            if(s.app.db!=s.db||!s.app.access.canWrite("product"))return;
            try{
                s.db.importProducts(items);
                if(s.app.sync!=null)s.app.sync.now();
                s.app.show("product");s.u.say(items.size()+" products imported");
            }catch(Exception ex){s.u.say(ex instanceof IllegalArgumentException?ex.getMessage():"Import failed. Check local storage.");}
        });
    }
}
