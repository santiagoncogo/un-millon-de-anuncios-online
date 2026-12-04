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
        void openSaved(String url);
        void visited(String url,String language);
        void visible(String url);
        boolean canArchive(String url,String language);
        void notices();
        void storage();
        default void logout(){}
        boolean connected();
        boolean awaitingReveal();
    }
    WebView live;
    WebView saved;
    private final Context context;
    private final Host host;
    private final File directory;
    private final Handler main=new Handler(Looper.getMainLooper());
    private static final Set<String> ACCOUNT=new HashSet<>(Arrays.asList("login","registro","perfil","mi-cuenta","publicar","favoritos","mensajes","checkout","carrito","wp-login.php","wp-admin","wp-json","recuperar-contrasena","editar-anuncio","panel","dashboard","restablecer-contrasena"));
    private String location=PublicStore.SITE+"/", language="es", savedUrl="";
    private boolean failed,disposed;
    private long navigation;
    private String readyUrl="";
    private boolean readinessPending;
    // No bridge is exposed to WordPress. Only the document's visual readiness is queried.
    static final String VISIBLE_DOCUMENT = """
        (() => {
            if(document.readyState!=='complete'||!document.body)return false;
            if(document.fonts&&document.fonts.status==='loading')return false;
            return Array.from(document.images).filter(image=>{
                const box=image.getBoundingClientRect();
                return box.width>0&&box.height>0&&box.bottom>0&&box.right>0
                    &&box.top<innerHeight&&box.left<innerWidth;
            }).every(image=>image.complete);
        })()
        """;
    MobilePages(Context context,Host host){
        this.host=host;this.context=context;
        directory=new File(context.getFilesDir(),"mobile-public-pages");
        if(!directory.exists())directory.mkdirs();
    }
    void initLive(){
        if(live!=null)return;
        live=new WebView(context);
        live.setContentDescription("Web móvil");
        WebSettings settings=live.getSettings();settings.setJavaScriptEnabled(true);settings.setDomStorageEnabled(true);
        settings.setUseWideViewPort(true);settings.setLoadWithOverviewMode(true);
        settings.setAllowContentAccess(false);settings.setAllowFileAccess(false);
        settings.setMixedContentMode(WebSettings.MIXED_CONTENT_NEVER_ALLOW);
        live.setWebChromeClient(new WebChromeClient());
        live.setWebViewClient(new WebViewClient(){
            @Override public boolean shouldOverrideUrlLoading(WebView v,WebResourceRequest r){
                if(!r.isForMainFrame())return false;
                Uri u=r.getUrl();
                if("uma-offline".equals(u.getScheme())){
                    if(r.hasGesture() && PublicStore.siteUrl(v.getUrl()) && "storage".equals(u.getHost()))host.storage();
                    return true;
                }
                if("uma-notices".equals(u.getScheme())){
                    if(r.hasGesture() && PublicStore.siteUrl(v.getUrl()))host.notices();
                    return true;
                }
                if(PublicStore.siteUrl(u.toString())){
                    if(r.hasGesture()&&"/wp-login.php".equals(u.getPath())&&"logout".equals(u.getQueryParameter("action"))
                        &&u.getQueryParameter("_wpnonce")!=null)host.logout();
                    return false;
                }
                if(r.hasGesture() || (r.isRedirect() && "https".equals(u.getScheme())))host.external(u);
                return true;
            }
            @Override public void onPageStarted(WebView v,String url,android.graphics.Bitmap icon){
                if(!PublicStore.siteUrl(url)){v.stopLoading();return;}
                navigation++;readyUrl="";readinessPending=false;
                location=url;failed=false;String l=Uri.parse(url).getQueryParameter("mv_lang");
                if(l!=null && PublicStore.LANGS.contains(l))language=l;
            }
            @Override public void onReceivedError(WebView v,WebResourceRequest r,WebResourceError e){
                if(r.isForMainFrame()&&!failed){failed=true;host.unavailable(r.getUrl().toString());}
            }
            @Override public void onPageCommitVisible(WebView v,String url){
                awaitVisible(url);
            }
            @Override public void onReceivedHttpError(WebView v,WebResourceRequest r,WebResourceResponse e){
                if(r.isForMainFrame()&&!failed && e.getStatusCode()>=500){failed=true;host.unavailable(r.getUrl().toString());}
            }
            @Override public void onPageFinished(WebView v,String url){
                if(disposed || failed || !PublicStore.siteUrl(url) || !url.equals(v.getUrl()))return;

                host.visited(url,language);
                awaitVisible(url);
                v.evaluateJavascript("(()=>{const menu=document.querySelector('.uma523-more-menu');if(menu&&!menu.querySelector('[data-uma-storage]')){const a=document.createElement('a');a.dataset.umaStorage='1';a.href='uma-offline://storage';a.textContent='Almacenamiento y funcionamiento offline';menu.append(a)}})()",null);
                // Android WebView does not implement Web Push. Keep the site's own control and native consent.
                v.evaluateJavascript("(function(){var b=document.getElementById('uma2320-push-enable');if(b&&!b.dataset.umaAndroid){b.dataset.umaAndroid='1';b.addEventListener('click',function(e){if(e.isTrusted){e.preventDefault();e.stopImmediatePropagation();location.href='uma-notices://settings';}},true);}})()",null);
                captureLater(url,language);
            }
        });
    }
    boolean readyForCurrent(){return live!=null&&!failed&&!readyUrl.isEmpty()&&readyUrl.equals(live.getUrl());}
    private void awaitVisible(String url){
        if(disposed||failed||readinessPending||live==null||!PublicStore.siteUrl(url)||!url.equals(live.getUrl())||readyForCurrent())return;
        // Ordinary navigation is already visible and must not be displaced while the user types.
        if(!host.awaitingReveal()){host.visible(url);return;}
        readinessPending=true;
        final long request=navigation;
        final Runnable timeout=()->{
            if(disposed||failed||request!=navigation||readyForCurrent()||!url.equals(live.getUrl()))return;
            failed=true;readinessPending=false;live.stopLoading();host.unavailable(url);
        };
        // A stalled image, font or compositor must not keep a hidden WebView polling forever.
        main.postDelayed(timeout,60000);
        main.post(new Runnable(){
            @Override public void run(){
                if(disposed||failed||request!=navigation||!url.equals(live.getUrl()))return;
                live.evaluateJavascript(VISIBLE_DOCUMENT,result->{
                    if(disposed||failed||request!=navigation||!url.equals(live.getUrl()))return;
                    if(!"true".equals(result)){main.postDelayed(this,120);return;}
                    live.postVisualStateCallback(request,new WebView.VisualStateCallback(){
                        @Override public void onComplete(long id){
                            if(disposed||failed||id!=navigation||!url.equals(live.getUrl()))return;
                            main.removeCallbacks(timeout);readyUrl=url;readinessPending=false;host.visible(url);
                        }
                    });
                });
            }
        });
    }
    boolean savedVisible(){return saved!=null && saved.getVisibility()==View.VISIBLE;}
    void hideSaved(){if(saved!=null)saved.setVisibility(View.GONE);}
    private void ensureSaved(){
        if(saved!=null)return;
        saved=new WebView(context);saved.setContentDescription("Página móvil sin conexión");
        WebSettings offline=saved.getSettings();
        offline.setJavaScriptEnabled(false);offline.setAllowFileAccess(true);offline.setAllowContentAccess(false);
        offline.setBlockNetworkLoads(true);offline.setUseWideViewPort(true);offline.setLoadWithOverviewMode(true);
        saved.setWebViewClient(new WebViewClient(){
            @Override public boolean shouldOverrideUrlLoading(WebView v,WebResourceRequest r){
                if(r.isForMainFrame() && publicPage(r.getUrl().toString())){
                    String u=r.getUrl().toString();
                    if(host.connected())open(u,language);else host.openSaved(u);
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
    void open(String url,String lang){if(PublicStore.siteUrl(url)){navigation++;readyUrl="";readinessPending=false;failed=false;language=lang;location=url;live.loadUrl(url);}}
    void cancelPending(){if(live!=null){navigation++;readyUrl="";readinessPending=false;failed=true;live.stopLoading();}}
    String current(){return location;}
    String home(String lang){return PublicStore.SITE+("/".equals(path(location)) && "es".equals(lang)?"/":"/?mv_lang="+lang);}
    boolean showSaved(String url,String lang){
        if(!cleanURL(url))return false;
        File f=archive(url,lang);if(!f.isFile())return false;
        ensureSaved();savedUrl=url;saved.loadUrl(Uri.fromFile(f).toString());return true;
    }
    String cachedLocation(){return savedUrl;}
    void captureLater(String url,String lang){
        main.postDelayed(()->capture(url,lang),900);
    }
    private void capture(String url,String lang){
        if(live==null || disposed || failed || !cleanURL(url) || !url.equals(live.getUrl()) || !host.canArchive(url,lang))return;
        String cookies=CookieManager.getInstance().getCookie(url);
        if(cookies!=null && (cookies.contains("wordpress_logged_in_") || cookies.contains("wp-postpass_")))return;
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
        if(live!=null && publicPage(live.getUrl()))live.evaluateJavascript("(function(){var s=document.getElementById('uma2320-push-status');if(s)s.textContent="+JSONObject.quote(message)+";})()",null);
    }
    void close(){disposed=true;main.removeCallbacksAndMessages(null);if(live!=null)live.destroy();if(saved!=null)saved.destroy();}
}
