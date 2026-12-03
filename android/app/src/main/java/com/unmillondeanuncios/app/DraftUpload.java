package com.unmillondeanuncios.app;

import android.content.Context;
import org.json.JSONArray;
import org.json.JSONObject;
import org.jsoup.Jsoup;
import org.jsoup.nodes.Element;
import java.io.*;
import java.net.HttpURLConnection;
import java.nio.charset.StandardCharsets;
import java.util.UUID;
import javax.crypto.Cipher;
import javax.crypto.CipherInputStream;
import javax.crypto.SecretKey;
import javax.crypto.spec.GCMParameterSpec;

/** Replay a subscriber's explicitly queued form using the normal WordPress handler. */
final class DraftUpload {
    private static void text(OutputStream out,String s)throws IOException{out.write(s.getBytes(StandardCharsets.UTF_8));}
    private static void field(OutputStream out,String boundary,String name,String value)throws IOException{
        text(out,"--"+boundary+"\r\nContent-Disposition: form-data; name=\""+name+"\"\r\n\r\n"+value+"\r\n");
    }
    static void post(JSONObject draft,String cookie,String nonce,Context context,String scope,SecretKey mediaKey)throws Exception{
        String endpoint=PublicStore.SITE+"/wp-admin/admin-post.php";
        HttpURLConnection formRequest=PublicStore.connect(PublicStore.SITE+"/publicar/");
        Element form;
        try{
            formRequest.setRequestProperty("Cookie",cookie);
            if(formRequest.getResponseCode()!=200)throw new IOException("form");
            String page=new String(SectionCache.bytes(formRequest.getInputStream(),6_000_000),StandardCharsets.UTF_8);
            form=Jsoup.parse(page,PublicStore.SITE).selectFirst("form#mv-news-publish-form");
        }finally{formRequest.disconnect();}
        if(form==null||!endpoint.equals(form.absUrl("action"))||!"post".equalsIgnoreCase(form.attr("method")))throw new IOException("form");
        Element action=form.selectFirst("input[name=action]"),token=form.selectFirst("input[name=mv_news_nonce]");
        if(action==null||!"mv_news_publish".equals(action.val())||token==null||token.val().isEmpty())throw new IOException("session");
        JSONObject values=draft.getJSONObject("formFields");
        String boundary="UMA"+UUID.randomUUID().toString().replace("-","");
        String destination=PublicStore.SITE+"/wp-json/uma-offline/v1/submissions/"+UUID.fromString(draft.getString("id"));
        HttpURLConnection c=PublicStore.connect(destination);
        try{
            c.setRequestMethod("POST");c.setRequestProperty("Cookie",cookie);c.setRequestProperty("Referer",PublicStore.SITE+"/publicar/");
            c.setRequestProperty("X-WP-Nonce",nonce);
            c.setRequestProperty("Content-Type","multipart/form-data; boundary="+boundary);c.setDoOutput(true);
            c.setChunkedStreamingMode(65536);c.setReadTimeout(60000);
            try(OutputStream out=new BufferedOutputStream(c.getOutputStream())){
                field(out,boundary,"uma_android_request",draft.getString("id"));field(out,boundary,"uma_android_nonce",nonce);
                java.util.HashSet<String> emitted=new java.util.HashSet<>();
                for(Element input:form.select("input[name],select[name],textarea[name]")){
                    String k=input.attr("name");
                    if(!k.matches("[A-Za-z0-9_]{1,65}")||!emitted.add(k))continue;
                    if("hidden".equals(input.attr("type"))){
                        if(java.util.Arrays.asList("action","mv_news_nonce","_wp_http_referer","uma_original_language","mv_social_form").contains(k))
                            field(out,boundary,k,input.val());
                    }else if(values.has(k)&&!values.optString(k).isEmpty())field(out,boundary,k,values.getString(k));
                }
                JSONArray files=draft.getJSONArray("attachments");boolean first=true;
                File dir=new File(context.getFilesDir(),"draft-media-"+scope);
                for(int i=0;i<files.length();i++){
                    JSONObject f=files.getJSONObject(i);String mime=f.getString("type"),id=UUID.fromString(f.getString("id")).toString();
                    if(!mime.matches("(image|video)/[a-zA-Z0-9.+-]+"))throw new IOException("media type");
                    boolean image=mime.startsWith("image/");String name=image?(first?"featured_image":"gallery[]"):"videos[]";
                    if(image)first=false;
                    String ext=android.webkit.MimeTypeMap.getSingleton().getExtensionFromMimeType(mime);
                    if(ext==null||!ext.matches("[a-zA-Z0-9]{1,10}"))throw new IOException("extension");
                    text(out,"--"+boundary+"\r\nContent-Disposition: form-data; name=\""+name+"\"; filename=\""+id+"."+ext+"\"\r\nContent-Type: "+mime+"\r\n\r\n");
                    try(DataInputStream raw=new DataInputStream(new FileInputStream(new File(dir,id)))){
                        byte[] iv=new byte[12];raw.readFully(iv);Cipher cipher=Cipher.getInstance("AES/GCM/NoPadding");
                        cipher.init(Cipher.DECRYPT_MODE,mediaKey,new GCMParameterSpec(128,iv));
                        try(InputStream in=new CipherInputStream(raw,cipher)){byte[] buf=new byte[65536];int n;while((n=in.read(buf))!=-1)out.write(buf,0,n);}
                    }
                    text(out,"\r\n");
                }
                text(out,"--"+boundary+"--\r\n");
            }
            int status=c.getResponseCode();if(status<200||status>=300)throw new IOException("submission HTTP "+status);
        }finally{c.disconnect();}
    }
}
