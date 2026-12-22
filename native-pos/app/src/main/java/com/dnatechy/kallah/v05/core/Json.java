package com.dnatechy.kallah.v05.core;

import org.json.*;
import java.util.UUID;
import java.math.BigDecimal;
import java.text.NumberFormat;
import java.util.Locale;

public final class Json {
    public static JSONObject obj(Object... pairs){
        JSONObject result=new JSONObject();
        try { for(int i=0;i<pairs.length;i+=2)result.put((String)pairs[i],pairs[i+1]); }
        catch(JSONException e){throw new IllegalArgumentException(e);}
        return result;
    }
    public static JSONObject event(String kind,String name,long amount){
        if(name.isEmpty()||name.length()>150)throw new IllegalArgumentException("Enter a shorter, non-empty name");
        return obj("id",UUID.randomUUID().toString(),"kind",kind,"name",name,"amount",amount,"time",System.currentTimeMillis());
    }
    public static String money(long paise){
        NumberFormat n=NumberFormat.getNumberInstance(new Locale("en","IN"));
        n.setMinimumFractionDigits(paise%100==0?0:2);
        return "₹"+n.format(BigDecimal.valueOf(paise,2));
    }
    public static long paise(String value){
        try {
            long p=new BigDecimal(value.trim()).movePointRight(2).longValueExact();
            if(p>=0&&p<=100000000000L)return p;
        } catch(RuntimeException ignored){}
        throw new IllegalArgumentException("Enter an amount in rupees with up to two decimals");
    }
}
