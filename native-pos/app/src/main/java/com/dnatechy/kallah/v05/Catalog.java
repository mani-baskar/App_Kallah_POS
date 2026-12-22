package com.dnatechy.kallah.v05;

import java.time.LocalDate;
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
        String label=money(p.optLong("amount"));
        if(p.optBoolean("track"))label+="  •  "+s.db.quantity(p.optString("id"))+" in stock";
        if(!p.optString("batch").isEmpty())label+="  •  Batch "+p.optString("batch");
        if(!p.optString("expiry").isEmpty())label+="  •  "+(expired(p)?"Expired ":"Expires ")+p.optString("expiry");
        if(p.optLong("mrp")>0)label+="  •  MRP "+money(p.optLong("mrp"));
        return label;
    }
    void render(boolean expiry){
        Ui u=s.u;LinearLayout b=s.body;
        u.title(b,expiry?"Batch expiry":s.type.catalog);
        u.go(b,"＋   Add item",true,this::create);
        java.util.List<JSONObject> items=s.db.rows("product");
        if(expiry)items.sort(java.util.Comparator.comparing(p->p.optString("expiry")));
        int count=0;
        for(JSONObject p:items){
            if(expiry&&p.optString("expiry").isEmpty())continue;
            count++;
            u.item(b,p.optString("name"),detail(p),()->s.app.show("bill"));
        }
        if(count==0)u.note(b,expiry?"No dated batches yet.":"Create your first item to start billing.");
    }
    void create(){
        Ui u=s.u;LinearLayout b=s.body;u.reset();
        u.title(b,"New item");
        EditText name=u.field("Item name");
        EditText variant=u.field(s.type==Business.textiles?"Size and colour":"Variant (optional)");
        EditText barcode=u.field("Barcode or SKU (optional)");
        EditText price=u.field(b,"Selling price ₹",8194,12);
        EditText mrp=s.type.stock?u.field(b,"MRP ₹ (optional)",8194,12):null;
        EditText batch=s.type.batches()?u.field("Batch number"):null;
        EditText expiry=s.type.batches()?u.field("Expiry YYYY-MM-DD"):null;
        EditText stock=u.field(b,"Opening quantity",2,8);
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
                JSONObject p=event("product",entry(name)+(v.isEmpty()?"":" · "+v),rate)
                    .put("variant",v).put("barcode",entry(barcode)).put("mrp",max).put("batch",lot).put("expiry",date)
                    .put("track",track.isChecked()).put("stock",entry(stock).isEmpty()?0:Integer.parseInt(entry(stock)));
                if(s.save(p,false))s.app.show("product");
            }catch(Exception ex){u.say(ex.getMessage());}
        });
        u.go(b,"Cancel",false,()->s.app.show("product"));
    }
}
