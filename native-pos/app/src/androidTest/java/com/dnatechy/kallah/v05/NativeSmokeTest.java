package com.dnatechy.kallah.v05;

import android.widget.*;
import android.view.View;
import android.view.ViewGroup;
import androidx.test.core.app.ActivityScenario;
import androidx.test.ext.junit.runners.AndroidJUnit4;
import org.junit.Test;
import org.junit.runner.RunWith;
import org.json.*;
import com.dnatechy.kallah.v05.core.*;
import static com.dnatechy.kallah.v05.core.Json.*;
import static org.junit.Assert.*;

/** Debug-only QA package, ephemeral emulator. Never signs in or connects to a live branch. */
@RunWith(AndroidJUnit4.class)
public class NativeSmokeTest {
    private void demo(MainActivity a,String type){
        assertTrue(a.getPackageName().endsWith(".qa"));
        if(a.db!=null)a.closeStore();
        a.open(obj("type",type,"shop","QA "+type,"branch","0"),true);
        assertNotNull(a.db);assertTrue(a.preview);assertNull(a.sync);
    }
    private View named(View view,String text){
        if(view instanceof TextView&&((TextView)view).getText().toString().equals(text))return view;
        if(view instanceof ViewGroup){
            ViewGroup group=(ViewGroup)view;
            for(int i=0;i<group.getChildCount();i++){View hit=named(group.getChildAt(i),text);if(hit!=null)return hit;}
        }
        return null;
    }
    @Test public void previewAndNavigate(){
        try(ActivityScenario<MainActivity> screen=ActivityScenario.launch(MainActivity.class)){
            screen.onActivity(a->{
                assertTrue(named(a.ui.root,"Explore a local demo").performClick());
                View option=named(a.ui.root,"Restaurant");
                assertNotNull(option);
                while(!option.isClickable()&&option.getParent() instanceof View)option=(View)option.getParent();
                assertTrue(option.performClick());
                assertEquals("home",a.page);
                assertTrue(named(a.ui.root,"New bill").performClick());assertEquals("bill",a.page);
                a.goBack();assertEquals("home",a.page);
            });
            for(String key:("orders tables kitchen product inventory categories low stock ledger purchase po purchases "+
                "customer supplier staff team attendance cash expense maintenance asset dues payment reports trends "+
                "branch devices booking printer settings sale return quote sync alerts help journal home").split(" ")){
                screen.onActivity(a->{a.show(key);assertEquals(key,a.page);assertTrue(a.ui.body.getChildCount()>0);});
            }
        }
    }
    @Test public void encryptedTransactionsAndRestart(){
        try(ActivityScenario<MainActivity> screen=ActivityScenario.launch(MainActivity.class)){
            screen.onActivity(a->{
                demo(a,"vegetable_market");JSONObject product=null;
                for(JSONObject candidate:a.db.rows("product"))
                    if("Tomato".equals(candidate.optString("name")))product=candidate;
                assertNotNull(product);
                String id=product.optString("id");
                assertEquals(1000,product.optInt("scale"));
                long before=a.db.quantity(id);
                long price=product.optLong("amount"),amount=Pricing.lineTotal(price,250,1000);
                JSONObject line=obj("id",id,"name",product.optString("name"),"track",true,"scale",1000,"qty",250,"price",price);
                JSONArray lines=new JSONArray().put(line);
                a.db.selectCart(2);a.db.draft(obj("lines",lines,"ref","Test draft"));
                a.db.selectCart(0);
                try{
                    JSONObject e=event("sale","QA",amount).put("lines",lines).put("paid",amount).put("mode","Split")
                        .put("tender",obj("UPI",amount-1,"Cash",1));
                    a.db.save(e,true);assertEquals(before-250,a.db.quantity(id));
                    a.db.save(e,true);assertEquals(before-250,a.db.quantity(id));
                    a.db.save(event("return","QA",amount).put("lines",lines).put("ref",e.getString("id")),false);
                    assertEquals(before,a.db.quantity(id));
                    long pending=a.db.pending();
                    try{a.db.importProducts(java.util.Arrays.asList(product));fail("duplicate accepted");}
                    catch(IllegalArgumentException expected){assertEquals(pending,a.db.pending());}
                    demo(a,"vegetable_market");assertEquals(before,a.db.quantity(id));
                    a.db.selectCart(2);assertEquals("Test draft",a.db.draft().optString("ref"));
                    assertEquals(pending,a.db.pending());
                }catch(Exception failure){throw new AssertionError(failure);}
            });
        }
    }
    @Test public void roleAndMoney(){
        assertFalse(new Access("employee").canOpen("team"));
        assertFalse(new Access("manager").canWrite("payroll"));
        assertTrue(new Access("owner").canOpen("team"));
        assertFalse(new Access("manager").canOpen("journal"));
        assertTrue(new Access("employee").canOpen("alerts"));
        assertEquals(1138,Pricing.lineTotal(4550,Pricing.quantity("0.25",1000,1000000),1000));
        assertEquals("0.25",Pricing.units(250,1000));
        assertEquals(1062,new Pricing(1000,100,1800).total);
    }
    @Test public void cashAndAtomicAllocation(){
        try(ActivityScenario<MainActivity> screen=ActivityScenario.launch(MainActivity.class)){
            screen.onActivity(a->{
                demo(a,"retail");
                try{
                    JSONObject sale=event("sale","Demo",5000).put("paid",1000).put("mode","Split")
                        .put("tender",obj("Cash",750,"UPI",250)).put("lines",new JSONArray());
                    assertEquals(750,Register.cash(sale));
                    a.db.save(sale,false);
                    String id=sale.getString("id");
                    JSONObject pay=event("payment","Demo",1000).put("before",4000).put("supplier",false).put("invoice",id);
                    JSONObject stale=event("payment","Demo",3000).put("before",4000).put("supplier",false).put("invoice",id);
                    try{a.db.recordPayments(java.util.Arrays.asList(pay,stale));fail("stale payment");}
                    catch(IllegalStateException expected){assertEquals(0,a.db.collected(id));}
                    stale.put("before",3000);
                    a.db.recordPayments(java.util.Arrays.asList(pay,stale));
                    assertEquals(4000,a.db.collected(id));
                    assertEquals(0,new Operations(new Shop(a)).outstanding(sale));
                    JSONObject item=a.db.rows("product").get(0);
                    String sku=item.getString("id");
                    long start=a.db.quantity(sku);
                    JSONObject receipt=event("purchase","PO",500).put("ref",java.util.UUID.randomUUID().toString())
                        .put("lines",new JSONArray().put(obj("id",sku,"name","Test","price",250,"qty",2,"track",true)));
                    a.db.save(receipt,false);assertEquals(start+2,a.db.quantity(sku));
                    a.db.receive(obj("events",new JSONArray(),"ack",new JSONArray(),"cursor",0,
                        "review",new JSONArray().put(receipt.getString("id"))));
                    assertEquals(start,a.db.quantity(sku));
                }catch(Exception failure){throw new AssertionError(failure);}
            });
        }
    }
    @Test public void allProfiles(){
        try(ActivityScenario<MainActivity> screen=ActivityScenario.launch(MainActivity.class)){
            for(Business type:Business.values())screen.onActivity(a->{
                demo(a,type.name());assertFalse(a.db.rows("product").isEmpty());
                for(String route:type.primary())assertTrue(route,a.nav.visible(route));
                if(type.batches()){a.show("expiry");assertEquals("expiry",a.page);}
                if(type==Business.pharmacy)assertFalse(a.nav.visible("kitchen"));
            });
        }
    }
    @Test public void excelRoundTrip()throws Exception{
        StringBuilder csv=new StringBuilder("Name,Price,Category,Unit,Barcode,Stock,Track,Minimum,MRP,Batch,Expiry\r\n");
        Catalog.row(csv,"தக்காளி, A & B",45.50,"Produce","kg","001",1.25,1,0.5,50,"","");
        java.io.ByteArrayOutputStream bytes=new java.io.ByteArrayOutputStream();
        InventoryTools.workbook(bytes,csv.toString());
        JSONObject item=Catalog.read(new java.io.ByteArrayInputStream(bytes.toByteArray()),Business.vegetable_market).get(0);
        assertEquals("தக்காளி, A & B",item.getString("name"));
        assertEquals("001",item.getString("barcode"));
        assertEquals(1250,item.getInt("stock"));assertEquals(500,item.getInt("minimum"));
        assertEquals(4550,item.getInt("amount"));
    }
}
