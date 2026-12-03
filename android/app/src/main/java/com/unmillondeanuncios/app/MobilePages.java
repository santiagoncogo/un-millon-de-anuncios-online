package com.unmillondeanuncios.app;

import android.content.Context;
import android.net.Uri;
import android.os.Handler;
import android.os.Looper;
import android.view.View;
import android.webkit.*;
import org.json.JSONObject;
import java.io.File;
import java.util.Arrays;
import java.util.Comparator;
import java.util.Set;
import java.util.HashSet;

/** The published mobile document and its inert offline copies have no Android JavaScript bridge. */
final class MobilePages {
    interface Host {
        void external(Uri uri);
        void unavailable(String url);
        void visited(String url,String language);
        boolean canArchive(String url,String language);
        void notices();
        boolean connected();
    }
    final WebView live, saved;
    private final Host host;
    private final File directory;
    private final Handler main=new Handler(Looper.getMainLooper());
    private static final Set<String> ACCOUNT=new HashSet<>(Arrays.asList("login","registro","perfil","mi-cuenta","publicar","favoritos","mensajes","checkout","carrito","wp-login.php","wp-admin","wp-json","recuperar-contrasena","editar-anuncio","panel","dashboard","restablecer-contrasena"));
    private String location=PublicStore.SITE+"/", language="es", savedUrl="";
    private boolean failed,disposed;
    MobilePages(Context context,Host host){
        this.host=host;
        directory=new File(context.getCacheDir(),"mobile-public-pages");
        if(!directory.exists())directory.mkdirs();
        live=new WebView(context);saved=new WebView(context);
        live.setContentDescription("Web móvil");saved.setContentDescription("Página móvil sin conexión");
        WebSettings settings=live.getSettings();settings.setJavaScriptEnabled(true);settings.setDomStorageEnabled(true);
        settings.setUseWideViewPort(true);settings.setLoadWithOverviewMode(true);
        settings.setAllowContentAccess(false);settings.setAllowFileAccess(false);
        settings.setMixedContentMode(WebSettings.MIXED_CONTENT_NEVER_ALLOW);
        live.setWebChromeClient(new WebChromeClient());
        live.setWebViewClient(new WebViewClient(){
            @Override public boolean shouldOverrideUrlLoading(WebView v,WebResourceRequest r){
                if(!r.isForMainFrame())return false;
                Uri u=r.getUrl();
                if("uma-notices".equals(u.getScheme())){
                    if(r.hasGesture() && PublicStore.siteUrl(v.getUrl()))host.notices();
                    return true;
                }
                if(publicPage(u.toString()))return false;
                if(r.hasGesture() || PublicStore.siteUrl(u.toString()))host.external(u);
                return true;
            }
            @Override public void onPageStarted(WebView v,String url,android.graphics.Bitmap icon){
                if(!publicPage(url)){v.stopLoading();return;}
                location=url;failed=false;String l=Uri.parse(url).getQueryParameter("mv_lang");
                if(l!=null && PublicStore.LANGS.contains(l))language=l;
            }
            @Override public void onReceivedError(WebView v,WebResourceRequest r,WebResourceError e){
                if(r.isForMainFrame()){failed=true;host.unavailable(r.getUrl().toString());}
            }
            @Override public void onReceivedHttpError(WebView v,WebResourceRequest r,WebResourceResponse e){
                if(r.isForMainFrame() && e.getStatusCode()>=500){failed=true;host.unavailable(r.getUrl().toString());}
            }
            @Override public void onPageFinished(WebView v,String url){
                if(disposed || failed || !publicPage(url) || !url.equals(v.getUrl()))return;
                host.visited(url,language);
                // Android WebView does not implement Web Push. Keep the site's own control and native consent.
                v.evaluateJavascript("(function(){var b=document.getElementById('uma2320-push-enable');if(b&&!b.dataset.umaAndroid){b.dataset.umaAndroid='1';b.addEventListener('click',function(e){if(e.isTrusted){e.preventDefault();e.stopImmediatePropagation();location.href='uma-notices://settings';}},true);}})()",null);
                captureLater(url,language);
            }
        });
        WebSettings offline=saved.getSettings();
        offline.setJavaScriptEnabled(false);offline.setAllowFileAccess(true);offline.setAllowContentAccess(false);
        offline.setBlockNetworkLoads(true);offline.setUseWideViewPort(true);offline.setLoadWithOverviewMode(true);
        saved.setWebViewClient(new WebViewClient(){
            @Override public boolean shouldOverrideUrlLoading(WebView v,WebResourceRequest r){
                if(r.isForMainFrame() && publicPage(r.getUrl().toString())){
                    String u=r.getUrl().toString();
                    if(host.connected())open(u,language);else host.unavailable(u);
                }
                return true;
            }
        });
    }
    static boolean publicPage(String value){
        if(!PublicStore.siteUrl(value))return false;
        Uri u=Uri.parse(value);
        if(u.getQueryParameter("action")!=null || u.getQueryParameter("redirect_to")!=null || u.getQueryParameter("rest_route")!=null)return false;
        for(String segment:u.getPathSegments())if(ACCOUNT.contains(segment.toLowerCase(java.util.Locale.ROOT)))return false;
        return true;
    }
    static String path(String url){
        String path=Uri.parse(url).getPath();return path==null||path.isEmpty()?"/":path.replaceFirst("(?<=.)/+$","");
    }
    private File archive(String url,String lang){
        return new File(directory,PublicStore.key(lang+" "+path(url))+".mht");
    }
    private boolean cleanURL(String url){
        if(!publicPage(url))return false;
        for(String k:Uri.parse(url).getQueryParameterNames())if(!k.equals("mv_lang"))return false;
        return true;
    }
    void open(String url,String lang){if(publicPage(url)){language=lang;location=url;live.loadUrl(url);}}
    String current(){return location;}
    String home(String lang){return PublicStore.SITE+("/".equals(path(location)) && "es".equals(lang)?"/":"/?mv_lang="+lang);}
    boolean showSaved(String url,String lang){
        if(!cleanURL(url))return false;
        File f=archive(url,lang);if(!f.isFile())return false;
        savedUrl=url;saved.loadUrl(Uri.fromFile(f).toString());return true;
    }
    String cachedLocation(){return savedUrl;}
    void captureLater(String url,String lang){
        main.postDelayed(()->capture(url,lang),900);
    }
    private void capture(String url,String lang){
        if(disposed || failed || !cleanURL(url) || !url.equals(live.getUrl()) || !host.canArchive(url,lang))return;
        File target=archive(url,lang);
        if(target.isFile() && System.currentTimeMillis()-target.lastModified()<15*60*1000)return;
        live.evaluateJavascript("!!document.body && !document.body.classList.contains('logged-in') && !document.querySelector('input[type=password],input[type=file]') && !Array.from(document.querySelectorAll('input:not([type=hidden]),textarea')).some(e=>e.value && e.value!==e.defaultValue)",clear->{
            if(!"true".equals(clear)||disposed||!url.equals(live.getUrl()))return;
            try{
                File part=File.createTempFile("capture-",".partial",directory);
                live.saveWebArchive(part.getAbsolutePath(),false,result->{
                    if(result!=null && !disposed && !failed && url.equals(live.getUrl()) && part.length()>0 && part.length()<=32L*1024*1024){
                        try{android.system.Os.rename(part.getAbsolutePath(),target.getAbsolutePath());trim(lang);}catch(Exception ignored){}
                    }
                    if(part.exists())part.delete();
                });
            }catch(java.io.IOException ignored){}
        });
    }
    private void trim(String lang){
        File[] files=directory.listFiles((d,n)->n.endsWith(".mht"));if(files==null)return;
        Arrays.sort(files,Comparator.comparingLong(File::lastModified).reversed());
        File home=archive(PublicStore.SITE+"/",lang);long bytes=0;int pages=0;
        for(File f:files){if(f.equals(home))continue;bytes+=f.length();if(++pages>10 || bytes>80L*1024*1024)f.delete();}
    }
    void pushState(String message){
        if(publicPage(live.getUrl()))live.evaluateJavascript("(function(){var s=document.getElementById('uma2320-push-status');if(s)s.textContent="+JSONObject.quote(message)+";})()",null);
    }
    void close(){disposed=true;main.removeCallbacksAndMessages(null);live.destroy();saved.destroy();}
}
