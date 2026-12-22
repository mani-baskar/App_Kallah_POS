package com.dnatechy.kallah.v05.core;

import android.content.Context;
import android.content.SharedPreferences;
import android.security.keystore.KeyGenParameterSpec;
import android.security.keystore.KeyProperties;
import android.util.Base64;
import java.security.KeyStore;
import java.security.SecureRandom;
import java.util.UUID;
import javax.crypto.Cipher;
import javax.crypto.KeyGenerator;
import javax.crypto.SecretKey;
import javax.crypto.spec.GCMParameterSpec;
import java.nio.charset.StandardCharsets;

public final class Vault {
    private final SharedPreferences prefs;
    private final SecretKey key;
    public Vault(Context context) throws Exception {
        prefs=context.getSharedPreferences("dev-v05",0);
        String alias="kallah.v05.local";
        KeyStore ks=KeyStore.getInstance("AndroidKeyStore");
        ks.load(null);
        if(!ks.containsAlias(alias)){
            KeyGenerator g=KeyGenerator.getInstance("AES","AndroidKeyStore");
            g.init(new KeyGenParameterSpec.Builder(alias,KeyProperties.PURPOSE_ENCRYPT|KeyProperties.PURPOSE_DECRYPT)
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM).setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE).build());
            g.generateKey();
        }
        key=(SecretKey)ks.getKey(alias,null);
        if(get("install").isEmpty()) put("install",UUID.randomUUID().toString());
        if(get("db").isEmpty()){
            byte[] b=new byte[32]; new SecureRandom().nextBytes(b);
            put("db",Base64.encodeToString(b,Base64.NO_WRAP));
        }
    }
    public String get(String name) {
        String value=prefs.getString(name,"");
        if(value.isEmpty()) return "";
        try {
            String[] parts=value.split(":");
            Cipher c=Cipher.getInstance("AES/GCM/NoPadding");
            c.init(Cipher.DECRYPT_MODE,key,new GCMParameterSpec(128,Base64.decode(parts[0],2)));
            c.updateAAD(name.getBytes(StandardCharsets.UTF_8));
            return new String(c.doFinal(Base64.decode(parts[1],2)),StandardCharsets.UTF_8);
        } catch(Exception e){ throw new IllegalStateException("Device key unavailable. Preserve app data.",e); }
    }
    public void put(String name,String value){
        try {
            Cipher c=Cipher.getInstance("AES/GCM/NoPadding");
            c.init(Cipher.ENCRYPT_MODE,key);
            c.updateAAD(name.getBytes(StandardCharsets.UTF_8));
            String sealed=Base64.encodeToString(c.getIV(),2)+":"+Base64.encodeToString(c.doFinal(value.getBytes(StandardCharsets.UTF_8)),2);
            if(!prefs.edit().putString(name,sealed).commit()) throw new IllegalStateException();
        } catch(Exception e){ throw new IllegalStateException("Could not save secure settings",e); }
    }
    public void clear(String name){prefs.edit().remove(name).commit();}
}
