package com.unmillondeanuncios.app;

import android.content.Context;
import android.content.SharedPreferences;
import android.util.AtomicFile;
import org.jsoup.Jsoup;
import org.jsoup.nodes.Document;
import org.jsoup.nodes.Element;
import org.jsoup.nodes.Attribute;
import org.jsoup.safety.Cleaner;
import org.jsoup.safety.Safelist;
import java.io.*;
import java.net.HttpURLConnection;
import java.nio.charset.StandardCharsets;
import java.util.Arrays;
import java.util.List;

/** Only public, anonymous GET responses are eligible. Account and transaction pages never enter this cache. */
final class SectionCache {
    static final List<String> PATHS=Arrays.asList("/","/planes-publicacion/","/directorios/","/comunidad-whatsapp/","/transporte/","/empleos/","/categorias/","/contacto/");
    final File dir;
    final SharedPreferences meta;
    final OfflineAssets assets;
    SectionCache(Context ctx){dir=new File(ctx.getFilesDir(),"wp-public-sections");dir.mkdirs();meta=ctx.getSharedPreferences("wp-public-sections",Context.MODE_PRIVATE);assets=new OfflineAssets(ctx);}
    private static String id(String path,String lang){return PublicStore.key(path+" "+PublicStore.language(lang));}
    String get(String path,String lang){
        if(!PATHS.contains(path))return "";
        try{return new String(new AtomicFile(new File(dir,id(path,lang))).readFully(),StandardCharsets.UTF_8);}
        catch(IOException ignored){return "";}
    }
    static byte[] bytes(InputStream stream,int limit)throws IOException{
        try(InputStream in=stream;ByteArrayOutputStream out=new ByteArrayOutputStream()){
            byte[] b=new byte[32768];int n;
            while((n=in.read(b))!=-1){if(out.size()+n>limit)throw new IOException("size");out.write(b,0,n);}
            return out.toByteArray();
        }
    }
    static String extract(String page,String url){
        return extract(Jsoup.parse(page,url));
    }
    private static String extract(Document doc){
        if(doc.body().hasClass("logged-in") || doc.selectFirst("#wpadminbar")!=null)return "";
        Element main=doc.selectFirst("main#main, main, #primary");
        if(main==null)return "";
        main=main.clone();
        main.select("script,style,iframe,form,object,embed,template,svg,meta,link,input,textarea,select,.uma519-desktop").remove();
        for(Element link:main.select("a[href]")){
            String dest=link.absUrl("href");link.removeAttr("href");
            if(PublicStore.siteUrl(dest))link.attr("href","#").attr("data-link",dest);
        }
        for(Element img:main.select("img")){String src=img.hasAttr("data-src")?img.absUrl("data-src"):img.absUrl("src");String alt=img.attr("alt");img.clearAttributes();img.attr("alt",alt);if(PublicStore.siteUrl(src))img.attr("data-original",src);}
        Safelist allow=new Safelist().addTags("main","section","article","header","footer","div","p","span","strong","b","small","a","ul","li","ol","h1","h2","h3","h4","h5","h6","img","i","em","br","table","thead","tr","th","td","tbody","details","summary","figure","figcaption","nav","time","button","label")
            .addAttributes(":all","class","id","aria-label","role").addAttributes("a","href","data-link").addAttributes("img","data-original","alt");
        Document shell=Document.createShell(doc.location());shell.body().appendChild(main);
        return new Cleaner(allow).clean(shell).body().html();
    }
    void sync(String lang,boolean force)throws IOException {
        synchronized(SectionCache.class){refresh(lang,force);}
    }
    private void refresh(String lang,boolean force)throws IOException {
        String code=PublicStore.language(lang);long now=System.currentTimeMillis();
        String revision="",activeTheme="";
        HttpURLConnection manifest=PublicStore.connect(PublicStore.SITE+"/wp-json/uma-offline/v1/version?check="+(force?now:now/60000L));
        try{
            if(manifest.getResponseCode()==200){
                org.json.JSONObject record=new org.json.JSONObject(new String(bytes(manifest.getInputStream(),8192),StandardCharsets.UTF_8));
                if(record.optString("revision").matches("[a-f0-9]{64}")){
                    revision=record.getString("revision");
                    if(record.optString("theme").matches("[0-9]+(?:\\.[0-9]+)+"))activeTheme=record.optString("theme");
                    meta.edit().putLong("availableProbe",record.optLong("probe")).apply();
                }
            }
        }catch(Exception ignored){}finally{manifest.disconnect();}
        boolean changed=!revision.isEmpty()&&!revision.equals(meta.getString("revision-"+code,""));
        boolean designPending=!meta.getBoolean("design-ready-"+code,false);
        long retryAfter=designPending?15*60000L:6*3600000L;
        if(!force && !changed && now-meta.getLong("checked-"+code,0)<retryAfter)return;
        boolean all=true,designComplete=true;
        for(String path:PATHS){
            if(Thread.currentThread().isInterrupted())throw new InterruptedIOException();
            String key=id(path,code),url=PublicStore.SITE+path+"?mv_lang="+code+(revision.isEmpty()?"":"&uma_content="+revision);
            HttpURLConnection c=PublicStore.connect(url);
            try{
                String etag=meta.getString("etag-"+key,"");if(!force&&!designPending&&!changed&&!etag.isEmpty())c.setRequestProperty("If-None-Match",etag);
                long modified=meta.getLong("modified-"+key,0);if(!force&&!designPending&&!changed&&modified>0)c.setIfModifiedSince(modified);
                int status=c.getResponseCode();if(status==304)continue;
                if(status!=200 || c.getContentType()==null||!c.getContentType().contains("text/html")){all=false;continue;}
                String raw=new String(bytes(c.getInputStream(),6_000_000),StandardCharsets.UTF_8);
                Document document=Jsoup.parse(raw,url);
                String page=extract(document);
                if(page.isEmpty()||page.length()>800_000){all=false;continue;}
                String generation=revision+"-"+now/(6*3600000L);
                String preparedStyle;
                try{
                    preparedStyle=assets.prepare(document,generation);
                    if(preparedStyle.isEmpty()){designComplete=false;continue;}
                }catch(IOException incomplete){designComplete=false;continue;}
                String hash=PublicStore.key(page);
                if(!hash.equals(meta.getString("hash-"+key,""))){
                    AtomicFile file=new AtomicFile(new File(dir,key));FileOutputStream out=file.startWrite();
                    try{out.write(page.getBytes(StandardCharsets.UTF_8));file.finishWrite(out);}catch(IOException e){file.failWrite(out);throw e;}
                }
                // Publish the matching stylesheet only after the HTML write has succeeded.
                assets.activate(path,code,preparedStyle);
                meta.edit().putString("hash-"+key,hash).putString("etag-"+key,c.getHeaderField("ETag")).putLong("modified-"+key,c.getLastModified()).putLong("updated-"+key,now).apply();
            }catch(IOException e){all=false;}finally{c.disconnect();}
        }
        meta.edit().putBoolean("design-ready-"+code,all&&designComplete).apply();
        if(all&&designComplete){
            HttpURLConnection c=PublicStore.connect(PublicStore.SITE+"/wp-content/themes/uma2268/style.css?ver="+activeTheme);
            try{
                c.setRequestProperty("Range","bytes=0-4095");
                int status=c.getResponseCode();
                if(status==200||status==206){
                    byte[] first=new byte[4096];int n=0;
                    try(InputStream in=c.getInputStream()){while(n<first.length){int count=in.read(first,n,first.length-n);if(count<0)break;n+=count;}}
                    java.util.regex.Matcher version=java.util.regex.Pattern.compile("(?im)^Version:\\s*([0-9]+(?:\\.[0-9]+)+)").matcher(new String(first,0,n,StandardCharsets.UTF_8));
                    if(version.find())meta.edit().putString("theme",version.group(1)).apply();
                }
            }finally{c.disconnect();}
            SharedPreferences.Editor update=meta.edit().putLong("checked-"+code,now);
            if(!activeTheme.isEmpty())update.putString("theme",activeTheme);
            if(!revision.isEmpty())update.putString("revision-"+code,revision).putLong("probe-"+code,meta.getLong("availableProbe",0));
            update.apply();
        }
    }
}
