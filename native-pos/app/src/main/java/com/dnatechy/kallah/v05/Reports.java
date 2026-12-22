package com.dnatechy.kallah.v05;

import android.widget.*;
import org.json.*;
import java.util.*;
import static com.dnatechy.kallah.v05.Shop.*;
import static com.dnatechy.kallah.v05.core.Json.*;
import static com.dnatechy.kallah.v05.Ui.*;

final class Reports {
    final Shop s;
    final Ui u;
    LinearLayout body;
    Reports(Shop s){this.s=s;u=s.u;}
    void trends(){
        if(!s.app.metricsOpen||s.app.access.level<2)return;
        LinearLayout header=u.add(s.body,u.row(),8);u.flex(header,u.text("KPI & Trends",22,INK,true));
        header.addView(u.button("Lock",false,()->s.app.show("home")));
        long today=midnight();
        LinearLayout total=u.card(s.body);total.setBackground(u.bg(HERO,18));
        u.add(total,u.text("NET SALES   /   TODAY",12,0xffffcabe,true),2);
        u.add(total,u.text(money(s.sales(today)),30,android.graphics.Color.WHITE,true),5);
        u.add(total,u.text("Expenses   "+money(s.db.total("expense",today)),15,android.graphics.Color.WHITE,false),8);
        u.title(s.body,"Last 7 days");
        long[] values=new long[7];String[] days=new String[7];long peak=1;
        Calendar cal=Calendar.getInstance();cal.setTimeInMillis(today);cal.add(Calendar.DAY_OF_MONTH,-6);
        java.text.SimpleDateFormat fmt=new java.text.SimpleDateFormat("EEE d",Locale.getDefault());
        long from=s.sales(cal.getTimeInMillis());
        for(int i=0;i<7;i++){
            days[i]=fmt.format(cal.getTime());cal.add(Calendar.DAY_OF_MONTH,1);
            long rest=s.sales(cal.getTimeInMillis());values[i]=from-rest;from=rest;
            peak=Math.max(peak,Math.abs(values[i]));
        }
        LinearLayout chart=u.card(s.body);
        for(int i=0;i<7;i++){
            LinearLayout row=u.add(chart,u.row(),9);
            u.flex(row,u.text(days[i],14,MUTED,false));row.addView(u.text(money(values[i]),15,INK,true));
            LinearLayout bar=u.add(chart,u.row(),3);bar.setBackground(u.bg(LIGHT,6));
            android.view.View fill=new android.view.View(s.app);fill.setBackground(u.bg(values[i]<0?RED:ACCENT,6));
            bar.setWeightSum(1f);bar.addView(fill,new LinearLayout.LayoutParams(0,u.dp(7),Math.abs(values[i])/(float)peak));
        }
        u.go(s.body,"View detailed reports",true,()->s.app.show("reports"));
        u.go(s.body,"Check overdue balances",false,()->s.app.show("dues"));
    }
    void render(){
        u.title(s.body,"Reports");
        LinearLayout filters=u.add(s.body,u.row(),10);
        body=u.add(s.body,u.col(),4);
        String[] ranges={"Today","7 days","Month","All"};
        for(int i=0;i<ranges.length;i++){
            int index=i;
            TextView t=u.button(ranges[i],false,()->show(filters,index,ranges[index]));
            t.setTextSize(13);u.pad(t,2,8);u.flex(filters,t);
        }
        show(filters,0,ranges[0]);
    }
    void show(LinearLayout filters,int index,String title){
        for(int i=0;i<filters.getChildCount();i++){
            TextView t=(TextView)filters.getChildAt(i);
            t.setBackground(u.bg(i==index?ACCENT:LIGHT,12));t.setTextColor(i==index?android.graphics.Color.WHITE:INK);
        }
        body.removeAllViews();
        Calendar day=Calendar.getInstance();day.setTimeInMillis(midnight());
        if(index==1)day.add(Calendar.DAY_OF_MONTH,-6);
        if(index==2)day.set(Calendar.DAY_OF_MONTH,1);
        long start=index==3?0:day.getTimeInMillis();
        long tax=0,discount=0,received=0,paid=0;
        int count=0;
        Map<String,Long> modes=new TreeMap<>(),items=new TreeMap<>(),costs=new TreeMap<>();
        List<JSONObject> book=new ArrayList<>();
        for(String kind:new String[]{"sale","settle","return","expense","payment","purchase","cash"}){
            for(JSONObject e:s.db.rows(kind)){
                if(e.optLong("time")<start)continue;
                book.add(e);
                long amount=e.optLong("amount"),part=e.optLong("paid",amount);
                String mode=e.optString("mode","Other");
                if(kind.equals("expense"))costs.merge(mode,amount,Long::sum);
                if(kind.equals("payment")){
                    if(e.optBoolean("supplier"))paid+=amount;
                    else {received+=amount;modes.merge(mode,amount,Long::sum);}
                }
                if(kind.equals("purchase"))paid+=part;
                if(kind.equals("sale")||kind.equals("settle")||kind.equals("return")){
                    int sign=kind.equals("return")?-1:1;
                    if(sign>0){
                        count++;received+=part;
                        JSONObject tender=e.optJSONObject("tender");
                        if(tender!=null){
                            for(String key:new String[]{"Cash","UPI","Card","Bank"})
                                if(tender.optLong(key)>0)modes.merge(key,tender.optLong(key),Long::sum);
                        }else if(part>0)modes.merge(mode,part,Long::sum);
                    }
                    discount+=sign*e.optLong("discount");tax+=sign*e.optLong("tax");
                    JSONArray lines=e.optJSONArray("lines");
                    for(int i=0;lines!=null&&i<lines.length();i++){
                        JSONObject line=lines.optJSONObject(i);
                        items.merge(line.optString("name")+"  /  "+line.optString("unit","pc"),sign*line.optLong("qty")*(1000L/line.optInt("scale",1)),Long::sum);
                    }
                }
            }
        }
        long net=s.sales(start);
        String report=s.app.profile.optString("shop")+"   /   "+title+"\n"+count+" bills   ·   Net sales "+money(net)
            +"\nReturns "+money(s.db.total("return",start))+"\nDiscounts "+money(discount)+"\nTax "+money(tax)
            +"\nReceipts before refunds "+money(received)+"\nStock received "+money(s.db.total("purchase",start))
            +"\nSupplier payments "+money(paid)+"\nExpenses "+money(s.db.total("expense",start));
        LinearLayout card=u.card(body);card.setBackground(u.bg(HERO,18));
        u.add(card,u.text("NET SALES    /    "+title.toUpperCase(Locale.ROOT),12,0xffffcabe,true),0);
        u.add(card,u.text(money(net),29,android.graphics.Color.WHITE,true),6);
        u.add(card,u.text(report.substring(report.indexOf('\n')+1),14,android.graphics.Color.WHITE,false),8);
        u.go(body,"Share summary",false,()->u.share(report));
        u.title(body,"Receipts before refunds");
        modes.forEach((name,n)->u.note(body,name+"     "+money(n)));
        u.title(body,"Expenses by category");
        costs.forEach((name,n)->u.note(body,name+"     "+money(n)));
        u.title(body,"Net units sold");
        List<String> names=new ArrayList<>(items.keySet());
        names.sort((a,b)->Long.compare(items.get(b),items.get(a)));
        for(int i=0;i<Math.min(20,names.size());i++)u.note(body,names.get(i)+"     "+Pricing.units(items.get(names.get(i)),1000));
        u.title(body,"Day book");
        book.sort((a,b)->Long.compare(b.optLong("time"),a.optLong("time")));
        u.go(body,"Export day book · CSV",false,()->{
            StringBuilder out=new StringBuilder("\ufeffDate,Type,ID,Party,Mode,Amount,Discount,Tax,Paid at entry\r\n");
            for(JSONObject e:book)Catalog.row(out,date(e),e.optString("kind"),e.optString("id"),
                e.optString("name"),e.optString("mode"),Catalog.rupees(e.optLong("amount")),
                Catalog.rupees(e.optLong("discount")),Catalog.rupees(e.optLong("tax")),
                e.has("paid")?Catalog.rupees(e.optLong("paid")):"");
            s.app.document("KALLAH-day-book-"+java.time.LocalDate.now(),out.toString());
        });
        for(int i=0;i<Math.min(100,book.size());i++){
            JSONObject e=book.get(i);
            u.item(body,e.optString("name")+"    "+money(e.optLong("amount")),
                label(e.optString("kind"))+"  ·  "+date(e)+"  ·  "+e.optString("mode"),()->new Tickets(s).view(e));
        }
        if(book.size()>100)u.note(body,"Showing 100 latest entries. Totals include the entire period.");
    }
}
