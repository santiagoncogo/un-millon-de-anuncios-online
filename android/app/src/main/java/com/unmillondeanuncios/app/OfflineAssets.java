package com.unmillondeanuncios.app;

import android.content.Context;
import android.content.SharedPreferences;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.util.AtomicFile;
import org.jsoup.nodes.Document;
import org.jsoup.nodes.Element;
import java.io.*;
import java.net.*;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.*;
import java.util.concurrent.*;
import java.util.regex.*;

/** Anonymous WordPress assets. Only styles and decoded raster images enter the local portal. */
final class OfflineAssets {
    private static final Pattern RASTER=Pattern.compile("(?i).*\\.(?:webp|png|jpe?g|gif|avif)$");
    private static final Pattern CSS_URL=Pattern.compile("(?is)url\\(\\s*(['\"]?)([^)'\"\\r\\n]+)\\1\\s*\\)");
    private static final Pattern IMPORT=Pattern.compile("(?is)@import\\s+[^;{}]+;");
    private final File dir;
    private final SharedPreferences meta;
    OfflineAssets(Context ctx){
        dir=new File(ctx.getFilesDir(),"wp-design-v1");dir.mkdirs();
        meta=ctx.getSharedPreferences("wp-design-v1",Context.MODE_PRIVATE);
    }
    private static boolean allowed(String url,boolean css){
        if(!PublicStore.siteUrl(url))return false;
        String p=android.net.Uri.parse(url).getPath();
        return p!=null&&(p.startsWith("/wp-content/")||p.startsWith("/wp-includes/"))
            &&(css?p.toLowerCase(Locale.ROOT).endsWith(".css"):RASTER.matcher(p).matches());
    }
    private File file(String name){return new File(dir,name);}
    InputStream open(String name)throws IOException{
        if(!name.matches("[a-f0-9]{64}\\.(css|webp)"))throw new FileNotFoundException();
        return new AtomicFile(file(name)).openRead();
    }
    String image(String url){
        if(!allowed(url,false))return "";
        String name=PublicStore.key(url)+".webp";
        return file(name).isFile()?"design/"+name:"";
    }
    String style(String path,String lang){
        String name=meta.getString("style-"+PublicStore.key(path+" "+PublicStore.language(lang)),"");
        return !name.isEmpty()&&file(name).isFile()?"design/"+name:"";
    }
    private static void write(File dest,byte[] data)throws IOException{
        AtomicFile target=new AtomicFile(dest);FileOutputStream stream=target.startWrite();
        try{stream.write(data);target.finishWrite(stream);}catch(IOException e){target.failWrite(stream);throw e;}
    }
    private static byte[] webp(byte[] raw)throws IOException{
        BitmapFactory.Options o=new BitmapFactory.Options();o.inJustDecodeBounds=true;
        BitmapFactory.decodeByteArray(raw,0,raw.length,o);
        if(o.outWidth<1||o.outHeight<1||(long)o.outWidth*o.outHeight>48000000)throw new IOException("image dimensions");
        o.inJustDecodeBounds=false;o.inSampleSize=1;
        while(Math.max(o.outWidth,o.outHeight)/o.inSampleSize>1600)o.inSampleSize*=2;
        Bitmap image=BitmapFactory.decodeByteArray(raw,0,raw.length,o);
        if(image==null)throw new IOException("image");
        try(ByteArrayOutputStream out=new ByteArrayOutputStream()){
            if(!image.compress(Bitmap.CompressFormat.WEBP,82,out))throw new IOException("image");
            return out.toByteArray();
        }finally{image.recycle();}
    }
    private boolean fetch(String url,boolean css,String revision)throws IOException{
        String id=PublicStore.key(url);File dest=file(id+(css?".source":".webp"));
        if(revision.equals(meta.getString("rev-"+id,""))&&dest.isFile())return true;
        HttpURLConnection c=PublicStore.connect(url);
        try{
            if(dest.isFile()){
                String tag=meta.getString("tag-"+id,"");
                if(!tag.isEmpty())c.setRequestProperty("If-None-Match",tag);
                long stamp=meta.getLong("time-"+id,0);if(stamp>0)c.setIfModifiedSince(stamp);
            }
            int status=c.getResponseCode();
            if(status==304&&dest.isFile()){meta.edit().putString("rev-"+id,revision).apply();return true;}
            if(status!=200)return false;
            String mime=c.getContentType();
            if(mime==null||!(css?mime.startsWith("text/css"):mime.startsWith("image/")))return false;
            byte[] body=SectionCache.bytes(c.getInputStream(),css?2500000:8000000);
            if(css&&body.length==0)return false;
            write(dest,css?body:webp(body));
            meta.edit().putString("rev-"+id,revision).putString("tag-"+id,c.getHeaderField("ETag")).putLong("time-"+id,c.getLastModified()).apply();
            return true;
        }finally{c.disconnect();}
    }
    private boolean download(Set<String> urls,boolean css,String revision)throws IOException{
        ExecutorService pool=Executors.newFixedThreadPool(4);
        boolean complete=true;
        try{
            List<Callable<Boolean>> tasks=new ArrayList<>();
            for(String url:urls)tasks.add(()->fetch(url,css,revision));
            for(Future<Boolean> f:pool.invokeAll(tasks))try{complete &= f.get();}catch(ExecutionException e){complete=false;}
        }catch(InterruptedException e){Thread.currentThread().interrupt();throw new InterruptedIOException();}
        finally{pool.shutdownNow();}
        return complete;
    }
    private String rewrite(String css,String source,Set<String> photos){
        // External imports and fonts cannot execute or fetch from the private portal.
        Matcher m=CSS_URL.matcher(IMPORT.matcher(css).replaceAll(""));StringBuffer out=new StringBuffer();
        while(m.find()){
            String replacement="none";
            try{
                String u=new URL(new URL(source),m.group(2)).toString();
                if(allowed(u,false)&&photos.size()<240){photos.add(u);replacement="url("+PublicStore.key(u)+".webp)";}
            }catch(MalformedURLException ignored){}
            m.appendReplacement(out,Matcher.quoteReplacement(replacement));
        }
        return m.appendTail(out).toString();
    }
    String prepare(Document doc,String revision)throws IOException{
        if(doc.body().hasClass("logged-in")||doc.selectFirst("#wpadminbar")!=null)return "";
        Set<String> sheets=new LinkedHashSet<>(),photos=new LinkedHashSet<>();
        for(Element e:doc.select("link[rel~=^(?i:stylesheet)$][href]")){
            String u=e.absUrl("href");if(allowed(u,true))sheets.add(u);
        }
        if(sheets.size()>64)return "";
        boolean cssReady=download(sheets,true,revision);
        StringBuilder joined=new StringBuilder();
        for(Element e:doc.select("link[href],style")){
            String content,base=doc.location();
            if(e.tagName().equals("link")){
                base=e.absUrl("href");if(!sheets.contains(base)||!e.attr("rel").equalsIgnoreCase("stylesheet"))continue;
                File cached=file(PublicStore.key(base)+".source");if(!cached.isFile())continue;
                content=new String(new AtomicFile(cached).readFully(),StandardCharsets.UTF_8);
            }else content=e.data();
            String media=e.attr("media");
            if(!media.isEmpty()&&!media.matches("[a-zA-Z0-9 .,():/%_-]+"))continue;
            if(!media.isEmpty())joined.append("@media ").append(media).append("{\n");
            joined.append(rewrite(content,base,photos)).append('\n');
            if(!media.isEmpty())joined.append("}\n");
            if(joined.length()>6500000)throw new IOException("style budget");
        }
        for(Element img:doc.select("header img,main img,#primary img")){
            String u=img.hasAttr("data-src")?img.absUrl("data-src"):img.absUrl("src");
            if(allowed(u,false)&&photos.size()<240)photos.add(u);
        }
        boolean imagesReady=download(photos,false,revision);
        if(cssReady && imagesReady && joined.length()>0){
            String style=joined.toString(),name=PublicStore.key(style)+".css";
            if(!file(name).isFile())write(file(name),style.getBytes(StandardCharsets.UTF_8));
            return name;
        }
        return "";
    }
    void activate(String path,String lang,String name){
        meta.edit().putString("style-"+PublicStore.key(path+" "+PublicStore.language(lang)),name).apply();
        trim();
    }
    private void trim(){
        File[] files=dir.listFiles();if(files==null)return;
        Set<?> active=new HashSet<>(meta.getAll().values());
        long size=0;for(File f:files)size+=f.length();
        if(size<=150L*1024*1024)return;
        Arrays.sort(files,Comparator.comparingLong(File::lastModified));
        for(File f:files){
            if(size<=120L*1024*1024)break;
            if(active.contains(f.getName())||!f.getName().matches("[a-f0-9]{64}\\.(css|source|webp)"))continue;
            long length=f.length();if(f.delete())size-=length;
        }
    }
}
