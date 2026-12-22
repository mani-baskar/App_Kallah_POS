package com.dnatechy.kallah.v05;

import android.app.AlertDialog;
import android.graphics.Typeface;
import android.view.*;
import android.widget.*;
import android.text.*;
import java.util.*;
import static com.dnatechy.kallah.v05.Ui.*;

final class Navigation {
    private final MainActivity app;
    private final Ui u;
    private static final String[][] GROUPS={
        {"Dashboard","home","trends","alerts","sync","help"},
        {"Sales & billing","bill","sale","quote","return","dues","payment"},
        {"Orders & tables","orders","tables","kitchen","booking"},
        {"Inventory & stock","product","inventory","categories","low","expiry","stock","ledger"},
        {"Purchasing","purchase","po","purchases","supplier"},
        {"People","customer","staff","attendance","team"},
        {"Accounts & reports","cash","expense","reports"},
        {"Assets & maintenance","asset","maintenance"},
        {"Administration","branch","devices","journal","printer","settings"}
    };
    Navigation(MainActivity a){app=a;u=a.ui;}
    boolean visible(String id){
        if(!app.access.canOpen(id))return false;
        if(id.equals("expiry"))return app.business.batches();
        if(id.equals("tables")||id.equals("kitchen"))return app.business.dining();
        return true;
    }
    static String section(String key){
        for(String[] g:GROUPS)for(int i=1;i<g.length;i++)if(key.equals(g[i]))return g[0];
        return "KALLAH";
    }
    String title(String key){return key.equals("product")?app.business.catalog:Shop.label(key);}
    private TextView action(String label,Runnable task){
        TextView t=u.button(label,false,task);u.pad(t,10,8);
        t.setBackground(u.bg(WHITE,9));t.setTextSize(14);
        return t;
    }
    void frame(String next){
        LinearLayout head=u.col();
        head.setBackgroundColor(WHITE);u.pad(head,14,4);
        u.root.addView(head,0,new LinearLayout.LayoutParams(-1,-2));
        LinearLayout row=u.add(head,u.row(),0);
        TextView left=action(next.equals("home")?"☰":"‹",()->{
            if(next.equals("home"))menu();else app.goBack();
        });
        left.setTextSize(23);left.setMinWidth(u.dp(44));
        left.setContentDescription(next.equals("home")?"All modules":"Go back");
        row.addView(left);
        LinearLayout shop=u.col();u.flex(row,shop);
        TextView brand=u.add(shop,u.text(app.profile.optString("shop"),18,INK,true),0);
        brand.setSingleLine();brand.setEllipsize(TextUtils.TruncateAt.END);
        TextView subtitle=u.add(shop,u.text(app.business.title+"  ·  "+app.access.title(),12,MUTED,false),1);
        subtitle.setMaxLines(2);
        if(next.equals("home")){
            TextView bell=action("",()->app.show("alerts"));
            bell.setMinWidth(u.dp(42));bell.setMinHeight(u.dp(44));
            bell.setContentDescription("Shop alerts");u.glyph(bell,"alerts",ACCENT,true);
            row.addView(bell);
        }
        if(next.equals("bill"))row.addView(action("Printer",()->app.show("printer")));
        else if(app.preview)row.addView(action("Demo",()->app.show("settings")));
        else row.addView(action("Sync",app::refresh));
        LinearLayout trail=u.add(head,u.row(),2);
        TextView path=u.text(next.equals("home")?"Dashboard":section(next)+"  ›  "+title(next),13,ACCENT,true);
        u.flex(trail,path);
        path.setOnClickListener(v->menu());
        app.badge=u.text("",11,MUTED,true);app.badge.setMaxWidth(u.dp(120));
        app.badge.setMaxLines(2);app.badge.setEllipsize(TextUtils.TruncateAt.END);
        app.badge.setOnClickListener(v->app.show("sync"));
        trail.addView(app.badge);app.updateStatus();
        if(!next.equals("home")&&!next.equals("bill")){
            for(String[] group:GROUPS)if(group[0].equals(section(next))){
                HorizontalScrollView scroll=new HorizontalScrollView(app);
                LinearLayout tabs=u.row();scroll.addView(tabs);scroll.setHorizontalScrollBarEnabled(false);
                for(int i=1;i<group.length;i++){
                    String id=group[i];if(!visible(id))continue;
                    boolean selected=next.equals(id);
                    TextView tab=u.button(title(id),selected,()->{if(!selected)app.show(id);});
                    tab.setTextSize(13);u.pad(tab,12,6);tab.setSelected(selected);
                    LinearLayout.LayoutParams layout=new LinearLayout.LayoutParams(-2,-2);
                    layout.setMarginEnd(u.dp(5));tabs.addView(tab,layout);
                    if(selected)scroll.post(()->scroll.scrollTo(Math.max(0,tab.getLeft()-u.dp(12)),0));
                }
                if(tabs.getChildCount()>1)u.add(head,scroll,5);
            }
        }
        LinearLayout bar=u.row();u.pad(bar,3,6);bar.setBackgroundColor(WHITE);
        u.root.addView(bar,new LinearLayout.LayoutParams(-1,-2));
        String third=app.business.dining()?"orders":app.business==com.dnatechy.kallah.v05.core.Business.service?"booking":"product";
        String[] ids={"home","bill",third,"more"};
        String[] names={"Home","Bill",third.equals("product")?"Stock":third.equals("booking")?"Bookings":"Orders","More"};
        for(int i=0;i<ids.length;i++){
            String key=ids[i];
            boolean active=next.equals(key)||(i==3&&!Arrays.asList(ids).contains(next));
            TextView tab=u.button(names[i],active,()->{if(key.equals("more"))menu();else app.show(key);});
            tab.setTextSize(12);u.pad(tab,2,5);tab.setSelected(active);
            tab.setBackground(u.bg(active?LIGHT:WHITE,13));
            int tint=active&&PAPER!=0xFF171614?ACCENT:active?INK:MUTED;
            tab.setTextColor(tint);u.glyph(tab,key,tint,true);
            u.flex(bar,tab);
        }
    }
    void themes(){
        new AlertDialog.Builder(app).setTitle("Choose theme").setItems(Ui.THEMES,(d,index)->{
            app.getSharedPreferences("appearance",0).edit().putInt("theme",index).apply();
            Ui.theme(index);u.root.setBackgroundColor(PAPER);
            app.getWindow().setStatusBarColor(PAPER);
            app.getWindow().getDecorView().setSystemUiVisibility(index==4?0:View.SYSTEM_UI_FLAG_LIGHT_STATUS_BAR);
            app.show("settings");
        }).show();
    }
    String preference(){return "quick-"+(app.preview?"demo":app.profile.optString("branch"))+"-"+app.business.name()+"-"+app.access.role;}
    String[] quick(){
        String saved=app.vault.get(preference());
        return saved.isEmpty()?app.business.primary():saved.split(",");
    }
    void customise(){
        ArrayList<String> options=new ArrayList<>(),labels=new ArrayList<>();
        for(String[] group:GROUPS)for(int i=1;i<group.length;i++){
            String key=group[i];
            if(visible(key)&&!key.equals("home")){
                options.add(key);labels.add(title(key));
            }
        }
        LinkedHashSet<String> chosen=new LinkedHashSet<>(Arrays.asList(quick()));
        chosen.retainAll(options);
        boolean[] checked=new boolean[options.size()];
        for(int i=0;i<checked.length;i++)checked[i]=chosen.contains(options.get(i));
        new AlertDialog.Builder(app).setTitle("Quick access · up to 6")
            .setMultiChoiceItems(labels.toArray(new String[0]),checked,(d,i,on)->{
                if(on&&chosen.size()==6){
                    ((AlertDialog)d).getListView().setItemChecked(i,false);u.say("Remove another shortcut first");return;
                }
                if(on)chosen.add(options.get(i));else chosen.remove(options.get(i));
            }).setNegativeButton("Cancel",null).setNeutralButton("Reset",(d,i)->{
                app.vault.clear(preference());app.show("home");
            }).setPositiveButton("Save",(d,i)->{
                if(chosen.isEmpty()){u.say("Choose at least one shortcut");return;}
                app.vault.put(preference(),String.join(",",chosen));app.show("home");
            }).show();
    }
    void menu(){
        LinearLayout panel=u.col();u.pad(panel,16,16);panel.setBackgroundColor(PAPER);
        LinearLayout line=u.add(panel,u.row(),0);
        u.flex(line,u.text("All modules",22,INK,true));
        AlertDialog dialog=new AlertDialog.Builder(app).setView(panel).create();
        line.addView(action("Close",dialog::dismiss));
        EditText find=u.field(panel,"Find a screen",InputType.TYPE_CLASS_TEXT,60);
        ScrollView scroll=new ScrollView(app);
        panel.addView(scroll,new LinearLayout.LayoutParams(-1,0,1));
        LinearLayout list=u.col();scroll.addView(list);
        Runnable render=()->{
            list.removeAllViews();
            String term=Shop.entry(find).toLowerCase(Locale.ROOT);
            for(String[] group:GROUPS){
                boolean first=true;
                for(int i=1;i<group.length;i++){
                    String key=group[i],label=title(key);
                    if(!visible(key)||!(group[0]+" "+label+" "+key).toLowerCase(Locale.ROOT).contains(term))continue;
                    if(first){u.add(list,u.text(group[0].toUpperCase(Locale.ROOT),12,MUTED,true),16);first=false;}
                    boolean current=key.equals(app.page);
                    TextView item=u.go(list,label+(current?"     •  Here":""),current,()->{
                        dialog.dismiss();if(!current)app.show(key);
                    });
                    item.setGravity(Gravity.START|Gravity.CENTER_VERTICAL);
                }
            }
            if(list.getChildCount()==0)u.note(list,"No matching screens for your role.");
            scroll.scrollTo(0,0);
        };
        find.addTextChangedListener(new TextWatcher(){
            public void beforeTextChanged(CharSequence x,int a,int b,int c){}
            public void onTextChanged(CharSequence x,int a,int b,int c){}
            public void afterTextChanged(Editable x){render.run();}
        });
        render.run();dialog.show();
        Window w=dialog.getWindow();w.setGravity(Gravity.END);
        w.setLayout(Math.min(u.dp(394),app.getResources().getDisplayMetrics().widthPixels),-1);
        w.setSoftInputMode(WindowManager.LayoutParams.SOFT_INPUT_ADJUST_RESIZE);
    }
}
