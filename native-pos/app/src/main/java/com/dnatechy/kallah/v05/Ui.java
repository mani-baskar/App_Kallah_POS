package com.dnatechy.kallah.v05;

import android.graphics.*;
import android.graphics.drawable.GradientDrawable;
import android.text.*;
import android.view.*;
import android.widget.*;
import android.app.*;
import android.content.*;
import java.util.*;

final class Ui {
    static final int INK=0xff152f39, MUTED=0xff536878, GREEN=0xff006856, LIGHT=0xffe0f4eb, PAPER=0xfff4f7f8, WHITE=Color.WHITE, RED=0xffa73b27;
    final Activity a;
    final LinearLayout root,body;
    final ScrollView scroller;
    Ui(Activity a){
        this.a=a;
        root=col();root.setBackgroundColor(PAPER);
        root.setOnApplyWindowInsetsListener((v,w)->{
            v.setPadding(w.getSystemWindowInsetLeft(),w.getSystemWindowInsetTop(),w.getSystemWindowInsetRight(),w.getSystemWindowInsetBottom());
            return w;
        });
        scroller=new ScrollView(a);scroller.setFillViewport(true);
        body=col();pad(body,18,12);
        scroller.addView(body,new ScrollView.LayoutParams(-1,-2));
        a.setContentView(root);
    }
    int dp(int d){return Math.round(a.getResources().getDisplayMetrics().density*d);}
    void pad(View v,int x,int y){v.setPadding(dp(x),dp(y),dp(x),dp(y));}
    LinearLayout col(){LinearLayout v=new LinearLayout(a);v.setOrientation(LinearLayout.VERTICAL);return v;}
    LinearLayout row(){LinearLayout v=col();v.setOrientation(LinearLayout.HORIZONTAL);v.setGravity(Gravity.CENTER_VERTICAL);return v;}
    GradientDrawable bg(int color,int radius){
        GradientDrawable d=new GradientDrawable();d.setColor(color);d.setCornerRadius(dp(radius));return d;
    }
    void reset(){
        root.removeAllViews();body.removeAllViews();
        root.addView(scroller,new LinearLayout.LayoutParams(-1,0,1));
        scroller.scrollTo(0,0);
    }
    <T extends View> T add(LinearLayout box,T child,int top){
        LinearLayout.LayoutParams p=new LinearLayout.LayoutParams(-1,-2);p.topMargin=dp(top);
        box.addView(child,p);return child;
    }
    void flex(LinearLayout row,View v){
        LinearLayout.LayoutParams p=new LinearLayout.LayoutParams(0,-2,1);p.setMargins(dp(3),0,dp(3),0);
        row.addView(v,p);
    }
    LinearLayout card(LinearLayout box){LinearLayout v=add(box,col(),12);pad(v,16,14);v.setBackground(bg(WHITE,16));return v;}
    TextView text(String s,int size,int color,boolean bold){
        TextView t=new TextView(a);t.setText(s);t.setTextSize(size);t.setTextColor(color);
        t.setTypeface(Typeface.create("sans-serif"+(bold?"-medium":""),Typeface.NORMAL));
        t.setLineSpacing(dp(2),1);return t;
    }
    TextView title(LinearLayout v,String s){return add(v,text(s,21,INK,true),12);}
    TextView note(LinearLayout v,String s){return add(v,text(s,14,MUTED,false),6);}
    TextView button(String label,boolean primary,Runnable action){
        TextView t=text(label,15,primary?WHITE:GREEN,true);t.setGravity(Gravity.CENTER);pad(t,10,12);
        t.setMinHeight(dp(48));t.setBackground(bg(primary?GREEN:LIGHT,12));
        t.setOnClickListener(x->action.run());t.setFocusable(true);
        android.util.TypedValue tv=new android.util.TypedValue();
        if(a.getTheme().resolveAttribute(android.R.attr.selectableItemBackground,tv,true))t.setForeground(a.getDrawable(tv.resourceId));
        return t;
    }
    TextView go(LinearLayout parent,String label,boolean primary,Runnable r){return add(parent,button(label,primary,r),10);}
    EditText field(LinearLayout box,String label,int type,int max){
        EditText e=new EditText(a);e.setHint(label);e.setContentDescription(label);e.setSingleLine(true);
        e.setInputType(type);e.setTextSize(16);e.setTextColor(INK);e.setHintTextColor(MUTED);e.setBackground(bg(WHITE,12));
        ((GradientDrawable)e.getBackground()).setStroke(dp(1),0xffcbd9dc);pad(e,14,14);
        e.setFilters(new InputFilter[]{new InputFilter.LengthFilter(max)});return add(box,e,10);
    }
    EditText field(String hint){return field(body,hint,InputType.TYPE_CLASS_TEXT,75);}
    void item(LinearLayout parent,String label,String detail,Runnable action){
        LinearLayout card=card(parent);add(card,text(label,17,INK,true),0);if(!detail.isEmpty())note(card,detail);
        if(action!=null){card.setOnClickListener(v->action.run());card.setFocusable(true);}
    }
    void say(String msg){Toast.makeText(a,msg==null?"Please try again":msg,Toast.LENGTH_LONG).show();}
    void ask(String title,String message,String positive,Runnable action){
        new AlertDialog.Builder(a).setTitle(title).setMessage(message).setNegativeButton("Cancel",null)
            .setPositiveButton(positive,(d,i)->action.run()).show();
    }
    void share(String text){a.startActivity(Intent.createChooser(new Intent(Intent.ACTION_SEND).setType("text/plain")
        .putExtra(Intent.EXTRA_TEXT,text),"Share receipt"));}
}
