package com.unmillondeanuncios.app;

import android.content.Context;
import android.net.Uri;
import android.webkit.*;
import org.json.JSONObject;
import java.io.*;
import java.util.Collections;

/** The bridge exists only in a WebView that can load packaged assets. WordPress runs in a different WebView. */
final class OfflinePortal {
    private static final String ORIGIN="uma-offline.invalid";
    interface Host{
        JSONObject state(); void visible(); void guide(); void visit(String url); void retry(); void syncAccount(); void language(String lang);
        void wifi(boolean only); void night(boolean enabled); void clean(); void notices(); void attach(String id); void catalog();
    }
    final WebView view;
    private final AccountStore account;
    private final SectionCache cache;
    private final Host host;
    private volatile String location=PublicStore.SITE+"/";
    private boolean loaded;
    OfflinePortal(Context ctx,AccountStore account,SectionCache cache,Host host){
        this.account=account;this.cache=cache;this.host=host;
        view=new WebView(ctx);view.setContentDescription("WordPress sin conexión");
        WebSettings settings=view.getSettings();settings.setJavaScriptEnabled(true);settings.setAllowFileAccess(false);
        settings.setAllowContentAccess(false);settings.setDomStorageEnabled(false);settings.setMixedContentMode(WebSettings.MIXED_CONTENT_NEVER_ALLOW);
        CookieManager.getInstance().setAcceptThirdPartyCookies(view,false);
        view.setWebViewClient(new WebViewClient(){
            @Override public boolean shouldOverrideUrlLoading(WebView v,WebResourceRequest r){return true;}
            @Override public WebResourceResponse shouldInterceptRequest(WebView v,WebResourceRequest r){
                Uri u=r.getUrl();String path=u.getPath();
                if("https".equals(u.getScheme())&&ORIGIN.equals(u.getHost())&&"GET".equals(r.getMethod())&&path!=null&&path.startsWith("/design/")){
                    try{return new WebResourceResponse(path.endsWith(".css")?"text/css":"image/webp",path.endsWith(".css")?"UTF-8":null,200,"OK",Collections.singletonMap("Cache-Control","no-store"),cache.assets.open(path.substring(8)));}
                    catch(IOException missing){return new WebResourceResponse("text/plain","UTF-8",404,"Unavailable",Collections.emptyMap(),new ByteArrayInputStream(new byte[0]));}
                }
                if("https".equals(u.getScheme())&&ORIGIN.equals(u.getHost())&&"GET".equals(r.getMethod())&&path!=null &&
                    path.matches("/(index\\.html|wordpress\\.css|offline\\.css|offline\\.js|form\\.json|bundle\\.json|img/[a-f0-9]{24}\\.webp|logo\\.png)")){
                    String mime=path.endsWith("html")?"text/html":path.endsWith("css")?"text/css":path.endsWith("js")?"application/javascript":path.endsWith("json")?"application/json":path.endsWith("png")?"image/png":"image/webp";
                    try{return new WebResourceResponse(mime,mime.startsWith("image")?null:"UTF-8",ctx.getAssets().open(path.equals("/logo.png")?"ui/logo.png":"offline"+path));}catch(IOException ignored){}
                }
                return new WebResourceResponse("text/plain","UTF-8",404,"Unavailable",Collections.emptyMap(),new ByteArrayInputStream(new byte[0]));
            }
        });
        view.addJavascriptInterface(new Actions(),"Device");
    }
    void open(String url){location=url;if(!loaded){loaded=true;view.loadUrl("https://"+ORIGIN+"/index.html");}else update(true);}
    void update(boolean route){if(loaded)view.evaluateJavascript(route?"window.routeFromDevice?.()":"window.connectionChanged?.()",null);}
    void refreshedNotices(){if(loaded)view.evaluateJavascript("window.noticesUpdated?.()",null);}
    void refreshedAccount(){if(loaded)view.evaluateJavascript("window.accountChanged?.()",null);}
    // This queues a final flush; Android cannot guarantee delivery if the process is killed first.
    void flushDraft(){if(loaded)view.evaluateJavascript("window.flushDraft?.()",null);}
    void hide(){flushDraft();view.setVisibility(android.view.View.GONE);}
    void close(){view.removeJavascriptInterface("Device");view.destroy();}
    private final class Actions{
        @JavascriptInterface public void rendered(){view.post(host::visible);}
        @JavascriptInterface public void guide(){view.post(host::guide);}
        @JavascriptInterface public String url(){return location;}
        @JavascriptInterface public void remember(String u){if(PublicStore.siteUrl(u))location=u;}
        @JavascriptInterface public String state(){return host.state().toString();}
        @JavascriptInterface public String personal(){return account.view().toString();}
        @JavascriptInterface public String page(String p,String lang){return cache.get(p,lang);}
        @JavascriptInterface public String images(String urls){
            JSONObject found=new JSONObject();
            try{
                org.json.JSONArray requested=new org.json.JSONArray(urls);
                for(int i=0;i<Math.min(256,requested.length());i++){
                    String url=requested.optString(i);
                    String path=cache.assets.image(url);
                    if(!path.isEmpty())found.put(url,path);
                }
            }catch(org.json.JSONException ignored){}
            return found.toString();
        }
        @JavascriptInterface public String style(String path,String lang){String s=cache.assets.style(path,lang);return s.isEmpty()?cache.assets.style("/",lang):s;}
        @JavascriptInterface public String packaged(String section){
            if(section==null||!section.matches("[a-z][a-z0-9-]{0,64}"))return "";
            try{return new String(SectionCache.bytes(view.getContext().getAssets().open("offline/pages/"+section+".html"),900000),java.nio.charset.StandardCharsets.UTF_8);}
            catch(IOException unavailable){return "";}
        }
        @JavascriptInterface public String saveDraft(String s,String identity){return account.saveDraft(s,identity==null?"":identity);}
        @JavascriptInterface public String enqueue(String id,String identity){
            String state=account.enqueue(id,identity==null?"":identity);if("queued".equals(state))view.post(host::retry);return state;
        }
        @JavascriptInterface public void attach(String id,String identity){view.post(()->{if(account.matchesEditor(identity))host.attach(id);});}
        @JavascriptInterface public void read(String id){account.markRead(id);view.post(host::syncAccount);}
        @JavascriptInterface public void syncReads(){view.post(host::syncAccount);}
        @JavascriptInterface public void notices(){view.post(host::notices);}
        @JavascriptInterface public void sync(){view.post(host::retry);}
        @JavascriptInterface public void language(String lang){view.post(()->host.language(PublicStore.language(lang)));}
        @JavascriptInterface public void wifi(boolean only){host.wifi(only);}
        @JavascriptInterface public void night(boolean enabled){host.night(enabled);}
        @JavascriptInterface public void clean(){view.post(host::clean);}
        @JavascriptInterface public void catalog(){view.post(host::catalog);}
        @JavascriptInterface public void visit(String url){if(PublicStore.siteUrl(url))view.post(()->host.visit(url));}
    }
}
