package com.dnatechy.kallah.v05.core;

import java.net.URL;
import javax.net.ssl.HttpsURLConnection;
import java.io.*;
import java.nio.charset.StandardCharsets;
import org.json.*;

public final class Api {
    private static final String BASE="https://api.kallah.in/dev/api/v1/v05/";
    public static final class Rejected extends IOException {
        public final int status;
        public Rejected(int status,String msg){ super(msg); this.status=status; }
    }
    public static JSONObject post(String path,JSONObject body,String token) throws Exception {
        HttpsURLConnection h=(HttpsURLConnection)new URL(BASE+path).openConnection();
        try {
            h.setRequestMethod("POST");
            h.setInstanceFollowRedirects(false);
            h.setConnectTimeout(6500); h.setReadTimeout(12000);
            h.setRequestProperty("Content-Type","application/json; charset=UTF-8");
            h.setRequestProperty("X-Kallah-Env","dev");
            if(!token.isEmpty()) h.setRequestProperty("Authorization","Bearer "+token);
            h.setDoOutput(true);
            try(OutputStream out=h.getOutputStream()){out.write(body.toString().getBytes(StandardCharsets.UTF_8));}
            int code=h.getResponseCode();
            InputStream in=code==200?h.getInputStream():h.getErrorStream();
            if(in==null) throw new IOException("DEV API unavailable");
            StringBuilder s=new StringBuilder();
            try(Reader rd=new InputStreamReader(in,StandardCharsets.UTF_8)){
                char[] buf=new char[4096]; int n;
                while((n=rd.read(buf))!=-1){
                    s.append(buf,0,n);
                    if(s.length()>4000000)throw new IOException("Sync page too large");
                }
            }
            JSONObject result;
            try {result=new JSONObject(s.toString());}
            catch(JSONException e){throw new IOException("DEV endpoint unavailable ("+code+")");}
            if(code!=200||!result.optBoolean("success")){
                JSONObject error=result.optJSONObject("error");
                throw new Rejected(code,error==null?"DEV request failed":error.optString("message","Try again"));
            }
            return result.getJSONObject("data");
        } finally {h.disconnect();}
    }
}
