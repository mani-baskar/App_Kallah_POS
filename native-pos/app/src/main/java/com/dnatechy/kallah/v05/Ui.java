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
    static final String[] THEMES={"Coral Red","Sunrise","Ocean","Orchid","Midnight Gold","Mocha Latte","Silver Mist","Sakura Rose"};
    private static final int[][] PALETTES={
        {0xFFD83731, 0xFF292125, 0xFF75696B, 0xFFFFFAF8, 0xFFFFECE7, 0xffffffff},
        {0xFFC45113, 0xFF302318, 0xFF746457, 0xFFFFFBF4, 0xFFFFEED6, 0xffffffff},
        {0xFF225DBC, 0xFF192941, 0xFF657284, 0xFFF9FBFF, 0xFFE7F0FF, 0xffffffff},
        {0xFF7938B1, 0xFF30253C, 0xFF75687D, 0xFFFDFAFF, 0xFFF4EAFC, 0xffffffff},
        {0xFF8F6F34, 0xFFF4EFE5, 0xFFB7AD9D, 0xFF171614, 0xFF3A3020, 0xFF2B2822},
        {0xFF76533A, 0xFF34271F, 0xFF78685D, 0xFFFBF6EF, 0xFFEADBC8, 0xFFFFFCF8},
        {0xFF536D86, 0xFF293744, 0xFF687987, 0xFFF4F6F8, 0xFFDCE5ED, 0xffffffff},
        {0xFFB05272, 0xFF3E2932, 0xFF826D76, 0xFFFFF6F8, 0xFFF5DCE4, 0xFFFFFCFD}
    };
    static int ACCENT,INK,MUTED,PAPER,LIGHT,WHITE;
    static final int HERO=0xff26242b, RED=0xffa73b27;
    static void theme(int index){
        int[] palette=PALETTES[index>=0&&index<PALETTES.length?index:0];
        ACCENT=palette[0];INK=palette[1];MUTED=palette[2];PAPER=palette[3];LIGHT=palette[4];WHITE=palette[5];
    }
    static { theme(0); }
    final Activity a;
    final LinearLayout root,body;
    final ScrollView scroller;
    Ui(Activity a){
        this.a=a;
        theme(a.getSharedPreferences("appearance",0).getInt("theme",0));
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
    LinearLayout card(LinearLayout box){LinearLayout v=add(box,col(),10);pad(v,14,12);
        GradientDrawable edge=bg(WHITE,16);edge.setStroke(dp(1),0x1975696b);
        v.setBackground(edge);return v;}
    TextView text(String s,int size,int color,boolean bold){
        TextView t=new TextView(a);t.setText(s);t.setTextSize(size);t.setTextColor(color);
        t.setTypeface(Typeface.create("sans-serif"+(bold?"-medium":""),Typeface.NORMAL));
        t.setLineSpacing(dp(2),1);return t;
    }
    TextView title(LinearLayout v,String s){return add(v,text(s,21,INK,true),12);}
    TextView note(LinearLayout v,String s){return add(v,text(s,14,MUTED,false),6);}
    TextView button(String label,boolean primary,Runnable action){
        TextView t=text(label,15,primary?Color.WHITE:(PAPER==0xFF171614?INK:ACCENT),true);t.setGravity(Gravity.CENTER);pad(t,10,12);
        t.setMinHeight(dp(48));t.setBackground(bg(primary?ACCENT:LIGHT,12));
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
        LinearLayout card=card(parent);
        LinearLayout row=add(card,row(),0);flex(row,text(label,16,INK,true));
        if(action!=null)row.addView(text("›",20,MUTED,true));
        if(!detail.isEmpty())note(card,detail);
        if(action!=null){card.setOnClickListener(v->action.run());card.setFocusable(true);}
    }
    void say(String msg){Toast.makeText(a,msg==null?"Please try again":msg,Toast.LENGTH_LONG).show();}
    void ask(String title,String message,String positive,Runnable action){
        new AlertDialog.Builder(a).setTitle(title).setMessage(message).setNegativeButton("Cancel",null)
            .setPositiveButton(positive,(d,i)->action.run()).show();
    }
    void share(String text){a.startActivity(Intent.createChooser(new Intent(Intent.ACTION_SEND).setType("text/plain")
        .putExtra(Intent.EXTRA_TEXT,text),"Share receipt"));}
    private final Map<String,Bitmap> glyphs=new HashMap<>();
    void glyph(TextView target,String id,int tint,boolean above){
        int size=dp(above?21:23);String key=id+"-"+tint+"-"+size;
        Bitmap bitmap=glyphs.get(key);
        if(bitmap==null){
            bitmap=Bitmap.createBitmap(size,size,Bitmap.Config.ARGB_8888);
            Canvas c=new Canvas(bitmap);c.scale(size/24f,size/24f);
            Paint pen=new Paint(Paint.ANTI_ALIAS_FLAG);
            pen.setStyle(Paint.Style.STROKE);pen.setColor(tint);pen.setStrokeWidth(1.8f);
            pen.setStrokeCap(Paint.Cap.ROUND);pen.setStrokeJoin(Paint.Join.ROUND);
            Path path=new Path();
            switch(id){
                case "alerts":
                    path.moveTo(4,17);path.lineTo(20,17);path.lineTo(18,14);path.lineTo(18,10);
                    path.cubicTo(18,1,6,1,6,10);path.lineTo(6,14);path.close();
                    c.drawLine(12,2,12,4,pen);path.moveTo(10,20);path.quadTo(12,22,14,20);break;
                case "help":
                    c.drawCircle(12,12,10,pen);path.moveTo(9,9);path.cubicTo(9,4,18,6,14,11);
                    path.lineTo(12,13);path.lineTo(12,14);c.drawPoint(12,17,pen);break;
                case "home":
                    path.moveTo(3,10);path.lineTo(12,3);path.lineTo(21,10);path.lineTo(21,21);
                    path.lineTo(15,21);path.lineTo(15,14);path.lineTo(9,14);path.lineTo(9,21);path.lineTo(3,21);path.close();break;
                case "bill":case "quote":
                    c.drawRoundRect(4,2.5f,20,21.5f,3,3,pen);c.drawLine(8,8,16,8,pen);
                    c.drawLine(8,12,16,12,pen);c.drawLine(8,16,12,16,pen);break;
                case "orders":case "booking":case "purchase":
                    path.moveTo(5,7);path.lineTo(19,7);path.lineTo(21,21);path.lineTo(3,21);path.close();
                    path.moveTo(8,10);path.lineTo(8,7);path.cubicTo(8,1,16,1,16,7);path.lineTo(16,10);break;
                case "kitchen":
                    c.drawLine(2,19,22,19,pen);c.drawLine(12,4,12,7,pen);
                    path.moveTo(3,16);path.cubicTo(3,4,21,4,21,16);path.close();break;
                case "customer":case "staff":case "supplier":
                    c.drawCircle(12,7,4,pen);path.moveTo(4,21);path.cubicTo(4,11,20,11,20,21);break;
                case "sale":case "reports":case "trends":
                    c.drawLine(4,20,20,20,pen);c.drawLine(6,16,6,12,pen);c.drawLine(12,16,12,7,pen);c.drawLine(18,16,18,3,pen);break;
                case "cash":case "expense":case "dues":
                    c.drawRoundRect(3,6,21,20,3,3,pen);c.drawRoundRect(14,11,21,15,2,2,pen);
                    path.moveTo(4,6);path.lineTo(15,3);path.lineTo(16,6);break;
                case "expiry":case "low":
                    c.drawCircle(12,12,9,pen);c.drawLine(12,7,12,12,pen);c.drawLine(12,12,16,14,pen);break;
                case "product":case "stock":case "inventory":
                    path.moveTo(3,7);path.lineTo(12,2.5f);path.lineTo(21,7);path.lineTo(21,17);path.lineTo(12,21.5f);
                    path.lineTo(3,17);path.close();path.moveTo(3,7);path.lineTo(12,12);path.lineTo(21,7);path.moveTo(12,12);path.lineTo(12,21);break;
                default:
                    for(int i=0;i<4;i++){int x=3+i%2*11,y=3+i/2*11;c.drawRoundRect(x,y,x+7,y+7,1.5f,1.5f,pen);}
            }
            c.drawPath(path,pen);glyphs.put(key,bitmap);
        }
        android.graphics.drawable.BitmapDrawable icon=new android.graphics.drawable.BitmapDrawable(a.getResources(),bitmap);
        icon.setBounds(0,0,size,size);target.setCompoundDrawablePadding(dp(above?3:10));
        target.setCompoundDrawablesRelative(above?null:icon,above?icon:null,null,null);
    }
    TextView shortcut(String key,String title,boolean primary,Runnable action){
        TextView tile=button(title,primary,action);tile.setGravity(Gravity.CENTER_VERTICAL|Gravity.START);
        tile.setMinHeight(dp(62));tile.setTextSize(15);pad(tile,12,10);
        if(!primary){
            GradientDrawable outline=bg(WHITE,14);outline.setStroke(dp(1),0x2575696b);
            tile.setBackground(outline);tile.setTextColor(INK);
        }
        glyph(tile,key,primary?Color.WHITE:ACCENT,false);
        return tile;
    }
}
