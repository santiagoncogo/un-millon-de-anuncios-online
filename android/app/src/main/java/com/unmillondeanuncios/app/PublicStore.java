package com.unmillondeanuncios.app;

import android.content.Context;
import android.content.SharedPreferences;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.net.Uri;
import android.util.AtomicFile;

import org.json.JSONArray;
import org.json.JSONException;
import org.json.JSONObject;
import org.jsoup.Jsoup;
import org.jsoup.nodes.Element;

import java.io.*;
import java.net.*;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.*;

/** Only anonymous, public content enters this store. Account actions run in the browser. */
final class PublicStore {
    static final String SITE = "https://unmillondeanuncios.online";
    static final Set<String> LANGS = Collections.unmodifiableSet(new HashSet<>(
            Arrays.asList("es", "fr", "en", "pt", "zh", "ar")));
    private static final int PAGE_SIZE = 24;
    private final SharedPreferences prefs;
    final File photos;

    PublicStore(Context context) {
        prefs = context.getSharedPreferences("public-content", Context.MODE_PRIVATE);
        photos = new File(context.getCacheDir(), "public-thumbnails");
        if (!photos.isDirectory()) photos.mkdirs();
    }

    static boolean siteUrl(String value) {
        try {
            URI uri = new URI(value);
            return "https".equals(uri.getScheme()) && "unmillondeanuncios.online".equalsIgnoreCase(uri.getHost())
                    && uri.getRawUserInfo() == null && (uri.getPort() == -1 || uri.getPort() == 443);
        } catch (Exception e) { return false; }
    }

    static String language(String value) { return LANGS.contains(value) ? value : "es"; }
    private static String text(String value, int limit) {
        String plain = Jsoup.parseBodyFragment(value).text();
        return plain.substring(0, Math.min(plain.length(), limit));
    }
    private static byte[] bytes(InputStream in, int max) throws IOException {
        try (InputStream src=in; ByteArrayOutputStream out=new ByteArrayOutputStream()) {
            byte[] buffer = new byte[16384];
            int n;
            while ((n=src.read(buffer)) != -1) {
                if (out.size() + n > max) throw new IOException("oversize");
                out.write(buffer, 0, n);
            }
            return out.toByteArray();
        }
    }
    static HttpURLConnection connect(String url) throws IOException {
        if (!siteUrl(url)) throw new IOException("origin");
        HttpURLConnection c = (HttpURLConnection)new URL(url).openConnection();
        c.setConnectTimeout(8000); c.setReadTimeout(12000); c.setInstanceFollowRedirects(false);
        c.setUseCaches(false); c.setRequestProperty("User-Agent", "UMA-Android/1.0");
        return c;
    }
    private static byte[] get(String url,String type,int max) throws IOException {
        HttpURLConnection c=connect(url);
        try {
            c.setRequestProperty("Accept", type.equals("image/") ? "image/*" : type);
            if (c.getResponseCode()!=200 || c.getContentType()==null ||
                    !c.getContentType().toLowerCase(Locale.ROOT).startsWith(type)) throw new IOException("response");
            return bytes(c.getInputStream(),max);
        } finally { c.disconnect(); }
    }
    static String key(String value) {
        try {
            byte[] digest=MessageDigest.getInstance("SHA-256").digest(value.getBytes(StandardCharsets.UTF_8));
            char[] hex=new char[digest.length*2];
            String digits="0123456789abcdef";
            for(int i=0;i<digest.length;i++){
                hex[2*i]=digits.charAt((digest[i]&255)>>>4);
                hex[2*i+1]=digits.charAt(digest[i]&15);
            }
            return new String(hex);
        } catch (Exception e) { throw new IllegalStateException(e); }
    }
    private static JSONObject emptyFeed() {
        JSONObject result=new JSONObject();
        try {result.put("items",new JSONArray());result.put("page",0);result.put("more",false);}
        catch(JSONException e){throw new IllegalStateException(e);} return result;
    }
    JSONObject feed(String lang) {
        try {return new JSONObject(prefs.getString("feed-"+lang,""));}
        catch(JSONException e){return emptyFeed();}
    }
    JSONArray recent() {
        try {return new JSONArray(prefs.getString("recent","[]"));} catch(JSONException e){return new JSONArray();}
    }
    private JSONObject card(JSONObject source,String lang) throws JSONException {
        String url=source.optString("url");
        if (!"publish".equals(source.optString("status")) || !siteUrl(url) || source.optLong("id")<=0) return null;
        JSONObject result=new JSONObject();
        result.put("id",String.valueOf(source.getLong("id")));result.put("url",url);result.put("lang",lang);
        result.put("title",text(source.optString("title"),220));
        result.put("body",text(source.optString("description"),10000));
        result.put("excerpt",text(source.optString("excerpt"),400));
        JSONObject loc=source.optJSONObject("location");
        result.put("place",loc==null?"":text(loc.optString("city"),100));
        JSONArray cats=source.optJSONArray("categories");
        JSONArray tags=new JSONArray();
        if(cats!=null) for(int i=0;i<cats.length();i++){
            JSONObject c=cats.optJSONObject(i);if(c!=null && !c.optString("name").isEmpty()) tags.put(text(c.optString("name"),100));
        }
        result.put("categories",tags);
        result.put("price",Math.max(0,source.optDouble("price",0)));result.put("currency",text(source.optString("currency"),12));
        JSONArray imgs=source.optJSONArray("images");
        JSONObject first=imgs==null?null:imgs.optJSONObject(0);String image=first==null?"":first.optString("url");
        if(siteUrl(image) && Uri.parse(image).getPath().startsWith("/wp-content/uploads/")){
            result.put("image",image);result.put("thumb",key(image));
        }
        return result;
    }
    JSONObject sync(String lang,boolean append) throws Exception {
        JSONObject old=feed(lang);int page=append ? old.optInt("page")+1 : 1;
        JSONObject data=new JSONObject(new String(get(SITE+"/wp-json/uma/v1/listings?per_page="+PAGE_SIZE+
                "&page="+page+"&lang="+lang+"&mv_lang="+lang,"application/json",4*1024*1024),StandardCharsets.UTF_8));
        if(!data.optBoolean("success"))throw new IOException("catalog");
        JSONObject payload=data.getJSONObject("data");JSONArray items=payload.getJSONArray("items");
        LinkedHashMap<String,JSONObject> merged=new LinkedHashMap<>();
        if(append){JSONArray prior=old.getJSONArray("items");for(int i=0;i<prior.length();i++){
            JSONObject item=prior.getJSONObject(i);merged.put(item.getString("id"),item);}}
        for(int i=0;i<items.length();i++){JSONObject item=card(items.getJSONObject(i),lang);
            if(item!=null)merged.put(item.getString("id"),item);}
        JSONObject out=new JSONObject().put("items",new JSONArray(merged.values())).put("page",page)
                .put("more",payload.getJSONObject("pagination").optBoolean("has_next")).put("updated",System.currentTimeMillis());
        prefs.edit().putString("feed-"+lang,out.toString()).apply();
        return out;
    }
    JSONObject openItem(String id,String lang) throws JSONException {
        JSONArray[] lists={feed(lang).getJSONArray("items"),recent()};
        for(JSONArray list:lists) for(int i=0;i<list.length();i++){
            JSONObject x=list.getJSONObject(i);
            if(id.equals(x.optString("id"))&&lang.equals(x.optString("lang"))){remember(x);return x;}
        }
        throw new JSONException("missing");
    }
    JSONObject listed(String url,String lang){
        String sought=MobilePages.path(url);
        for(JSONArray list:Arrays.asList(feed(lang).optJSONArray("items"),recent())){
            if(list==null)continue;
            for(int i=0;i<list.length();i++){
                JSONObject item=list.optJSONObject(i);
                if(item!=null && lang.equals(item.optString("lang")) && sought.equals(MobilePages.path(item.optString("url"))))return item;
            }
        }
        return null;
    }
    boolean archivable(String url,String lang){
        if(!MobilePages.publicPage(url))return false;
        String p=MobilePages.path(url);
        return Arrays.asList("/","/categorias","/directorios","/planes","/planes-publicacion","/espacios-publicitarios").contains(p) || listed(url,lang)!=null;
    }
    void visitUrl(String url,String lang) throws JSONException {
        if(!MobilePages.publicPage(url))return;
        JSONObject item=listed(url,lang);if(item!=null)remember(item);
    }
    private void remember(JSONObject item) throws JSONException {
        JSONArray old=recent(),out=new JSONArray().put(item);
        for(int i=0;i<old.length() && out.length()<10;i++){
            JSONObject x=old.getJSONObject(i);
            if(!x.optString("id").equals(item.optString("id"))||!x.optString("lang").equals(item.optString("lang")))out.put(x);
        }
        prefs.edit().putString("recent",out.toString()).apply();
    }
    JSONObject readPlans(String lang) throws Exception {
        JSONObject fresh;
        try {
            String url=SITE+"/planes/?mv_lang="+lang;
            org.jsoup.nodes.Document d=Jsoup.parse(new String(get(url,"text/html",3*1024*1024),StandardCharsets.UTF_8));
            Element main=d.selectFirst("main, #primary, article.page");
            if(main==null)throw new IOException("page");
            main.select("script,style,nav,form,header,footer,aside,noscript").remove();
            fresh=new JSONObject().put("id","plans").put("lang",lang).put("url",url)
                    .put("title",d.title()).put("body",text(main.text(),14000));
            if(fresh.getString("body").isEmpty()) throw new IOException("empty page");
        } catch(Exception failure){return openItem("plans",lang);}
        remember(fresh);return fresh;
    }
    void downloadPhoto(JSONObject item) {
        String image=item.optString("image"),id=item.optString("thumb");
        if(image.isEmpty()||!id.equals(key(image)))return;
        File target=new File(photos,id+".webp");
        if(target.isFile() && System.currentTimeMillis()-target.lastModified()<86400000L)return;
        try {
            byte[] raw=get(image,"image/",4*1024*1024);
            BitmapFactory.Options opt=new BitmapFactory.Options();opt.inJustDecodeBounds=true;
            BitmapFactory.decodeByteArray(raw,0,raw.length,opt);
            if(opt.outWidth<1 || opt.outHeight<1 || opt.outWidth>20000 || opt.outHeight>20000)return;
            opt.inJustDecodeBounds=false;opt.inSampleSize=1;
            while(Math.max(opt.outWidth,opt.outHeight)/opt.inSampleSize>720)opt.inSampleSize*=2;
            Bitmap bmp=BitmapFactory.decodeByteArray(raw,0,raw.length,opt);if(bmp==null)return;
            AtomicFile af=new AtomicFile(target);FileOutputStream out=af.startWrite();
            try {if(!bmp.compress(Bitmap.CompressFormat.WEBP,82,out))throw new IOException("compression");af.finishWrite(out);}
            catch(Exception e){af.failWrite(out);}finally{bmp.recycle();}
        } catch(Exception ignored){/* Retain the last usable image. */}
    }
    void trimPhotos() {
        File[] all=photos.listFiles((d,n)->n.endsWith(".webp"));if(all==null||all.length<=140)return;
        Set<String> keep=new HashSet<>();JSONArray history=recent();
        for(int i=0;i<history.length();i++){JSONObject x=history.optJSONObject(i);if(x!=null)keep.add(x.optString("thumb")+".webp");}
        Arrays.sort(all,Comparator.comparingLong(File::lastModified));int remaining=all.length;
        for(File f:all){if(remaining<=120)break;if(!keep.contains(f.getName())&&f.delete())remaining--;}
    }
}
