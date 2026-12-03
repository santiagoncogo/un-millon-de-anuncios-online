package com.unmillondeanuncios.app;

import android.Manifest;
import android.content.*;
import android.content.pm.PackageManager;
import android.net.*;
import android.os.*;
import android.view.*;
import android.webkit.*;
import android.widget.*;
import android.app.AlertDialog;
import androidx.activity.ComponentActivity;
import androidx.activity.OnBackPressedCallback;
import org.json.*;
import java.io.*;
import java.util.*;
import java.util.concurrent.*;

public final class MainActivity extends ComponentActivity {
    private static final String HOST="appassets.androidplatform.net";
    private final ExecutorService data=Executors.newSingleThreadExecutor(), images=Executors.newSingleThreadExecutor();
    private final Set<String> busy=ConcurrentHashMap.newKeySet();
    private WebView web;
    private MobilePages pages;
    private FrameLayout viewport;
    private LinearLayout offlineBar;
    private Button catalogButton;
    private String offlineUrl,requestedPage;
    private boolean networkFallback;
    private PublicStore store;
    private ConnectivityManager network;
    private volatile String lang;
    private volatile boolean ready,active,siteReachable=true;
    private volatile boolean validated;
    private volatile Network defaultNetwork;
    private final Handler main=new Handler(Looper.getMainLooper());
    private final Runnable verifyNetwork=new Runnable(){
        @Override public void run(){
            if(!active)return;
            Network current=network.getActiveNetwork();
            NetworkCapabilities c=network.getNetworkCapabilities(current);
            updateConnection(current,c!=null && c.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED));
            main.postDelayed(this,8000);
        }
    };
    private String notificationUrl;
    private final SharedPreferences.OnSharedPreferenceChangeListener noticeListener=(p,k)->status();
    private final ConnectivityManager.NetworkCallback connectivity=new ConnectivityManager.NetworkCallback(){
        @Override public void onCapabilitiesChanged(Network n, NetworkCapabilities c){
            updateConnection(n,c.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED));
        }
        @Override public void onLost(Network n){
            if(defaultNetwork==null || n.equals(defaultNetwork)){
                updateConnection(null,false);
            }
        }
    };
    @Override public void onCreate(Bundle state){
        super.onCreate(state);
        store=new PublicStore(this);lang=PublicStore.language(getPreferences(MODE_PRIVATE).getString("language","es"));
        network=getSystemService(ConnectivityManager.class);
        defaultNetwork=network.getActiveNetwork();
        NetworkCapabilities initial=network.getNetworkCapabilities(defaultNetwork);
        validated=initial!=null && initial.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED);
        Avisos.channel(this);Avisos.prefs(this).registerOnSharedPreferenceChangeListener(noticeListener);
        LinearLayout layout=new LinearLayout(this);layout.setOrientation(LinearLayout.VERTICAL);
        offlineBar=new LinearLayout(this);offlineBar.setGravity(Gravity.CENTER_VERTICAL);
        catalogButton=new Button(this);catalogButton.setAllCaps(false);
        catalogButton.setOnClickListener(v->{if(web.getVisibility()==View.VISIBLE){displayOffline(offlineUrl);}else{localCatalog();}});
        Button retry=new Button(this);retry.setAllCaps(false);retry.setText("↻");retry.setContentDescription("Volver a comprobar la conexión");
        retry.setOnClickListener(v->{if(online())openSite(offlineUrl);else status();});
        offlineBar.addView(catalogButton,new LinearLayout.LayoutParams(0,-2,1));offlineBar.addView(retry);
        layout.addView(offlineBar);viewport=new FrameLayout(this);layout.addView(viewport,new LinearLayout.LayoutParams(-1,0,1));
        web=new WebView(this);web.setContentDescription("Catálogo descargado");viewport.addView(web);
        pages=new MobilePages(this,new MobilePages.Host(){
            @Override public void external(Uri u){openExternal(u);}
            @Override public void unavailable(String u){displayOffline(u);}
            @Override public boolean connected(){return online() && !networkFallback;}
            @Override public void visited(String u,String code){
                if(!lang.equals(code)){lang=code;getPreferences(MODE_PRIVATE).edit().putString("language",lang).apply();event("language",obj("lang",lang));snapshot(lang);refresh(false,false);}
                data.execute(()->{try{store.visitUrl(u,code);event("feed",obj("lang",code,"feed",store.feed(code),"recent",store.recent()));}catch(Exception ignored){}});
            }
            @Override public boolean canArchive(String u,String code){return store.archivable(u,code);}
            @Override public void notices(){noticeDialog();}
        });
        viewport.addView(pages.live);viewport.addView(pages.saved);pages.saved.setVisibility(View.GONE);
        offlineBar.setVisibility(View.GONE);setContentView(layout);
        if(Build.VERSION.SDK_INT>=30){
            getWindow().setDecorFitsSystemWindows(false);
            layout.setOnApplyWindowInsetsListener((v,i)->{
                android.graphics.Insets s=i.getInsets(WindowInsets.Type.systemBars()|WindowInsets.Type.ime()|WindowInsets.Type.displayCutout());
                v.setPadding(s.left,s.top,s.right,s.bottom);return i;
            });
            getWindow().getInsetsController().setSystemBarsAppearance(WindowInsetsController.APPEARANCE_LIGHT_STATUS_BARS|WindowInsetsController.APPEARANCE_LIGHT_NAVIGATION_BARS,WindowInsetsController.APPEARANCE_LIGHT_STATUS_BARS|WindowInsetsController.APPEARANCE_LIGHT_NAVIGATION_BARS);
        }
        WebSettings s=web.getSettings();s.setJavaScriptEnabled(true);s.setAllowFileAccess(false);s.setAllowContentAccess(false);
        s.setMixedContentMode(WebSettings.MIXED_CONTENT_NEVER_ALLOW);s.setJavaScriptCanOpenWindowsAutomatically(false);
        CookieManager.getInstance().setAcceptCookie(false);
        web.setWebViewClient(new WebViewClient(){
            @Override public boolean shouldOverrideUrlLoading(WebView v,WebResourceRequest r){return true;}
            @Override public WebResourceResponse shouldInterceptRequest(WebView v,WebResourceRequest r){
                Uri u=r.getUrl();String path=u.getPath();
                try {
                    if("https".equals(u.getScheme()) && HOST.equals(u.getHost()) && path!=null && "GET".equals(r.getMethod())){
                        if(path.matches("/ui/(index\\.html|style\\.css|app\\.js|logo\\.png|banner\\.webp)")){
                            String mime=path.endsWith("html")?"text/html":path.endsWith("css")?"text/css":path.endsWith("js")?"application/javascript":path.endsWith("png")?"image/png":"image/webp";
                            return new WebResourceResponse(mime,mime.startsWith("image")?null:"utf-8",getAssets().open(path.substring(1)));
                        }
                        if(path.matches("/thumb/[0-9a-f]{64}\\.webp"))
                            return new WebResourceResponse("image/webp",null,new FileInputStream(new File(store.photos,path.substring(7))));
                    }
                } catch(IOException ignored){}
                return new WebResourceResponse("text/plain","utf-8",404,"Unavailable",Collections.singletonMap("Cache-Control","no-store"),new ByteArrayInputStream(new byte[0]));
            }
        });
        web.addJavascriptInterface(new Bridge(),"Uma");
        getOnBackPressedDispatcher().addCallback(this,new OnBackPressedCallback(true){
            @Override public void handleOnBackPressed(){
                if(pages.live.getVisibility()==View.VISIBLE){
                    if(pages.live.canGoBack())pages.live.goBack();else finish();return;
                }
                if(pages.saved.getVisibility()==View.VISIBLE){localCatalog();return;}
                if(!ready){finish();return;}
                web.evaluateJavascript("window.umaBack()",value->{if(!"true".equals(value))finish();});
            }
        });
        notificationUrl=getIntent().getStringExtra("umaUrl");
        network.registerDefaultNetworkCallback(connectivity);
        web.loadUrl("https://"+HOST+"/ui/index.html");
        String restored=state==null?null:state.getString("publicPage");
        requestedPage=MobilePages.publicPage(restored)?restored:pages.home(lang);
        if(online())openSite(requestedPage);else displayOffline(requestedPage);
    }
    @Override protected void onSaveInstanceState(Bundle out){
        super.onSaveInstanceState(out);if(pages!=null)out.putString("publicPage",pages.current());
    }
    private void openSite(String u){
        if(!MobilePages.publicPage(u))u=pages.home(lang);
        networkFallback=false;requestedPage=u;web.setVisibility(View.GONE);pages.saved.setVisibility(View.GONE);
        offlineBar.setVisibility(View.GONE);pages.live.setVisibility(View.VISIBLE);pages.open(u,lang);
    }
    private void displayOffline(String u){
        if(isDestroyed())return;
        networkFallback=true;offlineUrl=MobilePages.publicPage(u)?u:pages.home(lang);
        pages.live.setVisibility(View.GONE);offlineBar.setVisibility(View.VISIBLE);
        if(pages.showSaved(offlineUrl,lang)){
            web.setVisibility(View.GONE);pages.saved.setVisibility(View.VISIBLE);
            catalogButton.setText("Sin conexión · Ver catálogo descargado");
        }else localCatalog();
    }
    private void localCatalog(){
        networkFallback=true;pages.live.setVisibility(View.GONE);pages.saved.setVisibility(View.GONE);
        web.setVisibility(View.VISIBLE);offlineBar.setVisibility(View.VISIBLE);
        catalogButton.setText("Sin conexión · Ver página guardada");status();
    }
    private void openExternal(Uri u){
        String scheme=u.getScheme();if(!Arrays.asList("https","mailto","tel","geo","whatsapp").contains(scheme))return;
        if(!online()){displayOffline(pages.current());return;}
        try{startActivity(new Intent(Intent.ACTION_VIEW,u).addCategory(Intent.CATEGORY_BROWSABLE));}
        catch(ActivityNotFoundException e){Toast.makeText(this,"No hay una aplicación disponible para abrir este enlace.",Toast.LENGTH_SHORT).show();}
    }
    private void noticeDialog(){
        boolean enabled=Avisos.prefs(this).getBoolean("enabled",false);
        new AlertDialog.Builder(this).setTitle("Avisos de nuevas publicaciones")
            .setMessage(enabled?"Los avisos están activados en este dispositivo.":"Recibe avisos de nuevas publicaciones en este dispositivo.")
            .setPositiveButton(enabled?"Desactivar":"Activar",(dialog,which)->new Bridge().notifications(!enabled))
            .setNegativeButton(android.R.string.cancel,null).show();
    }
    private boolean online(){return validated;}
    private void updateConnection(Network current,boolean connected){
        boolean changed=validated!=connected;
        defaultNetwork=current;validated=connected;
        if(!changed)return;
        runOnUiThread(()->{
            if(isDestroyed() || pages==null || online()!=connected)return;
            if(connected && networkFallback)openSite(offlineUrl);
            if(!connected && !networkFallback)displayOffline(pages.current());
        });
        if(!ready)return;
        status();
        if(connected && active){refresh(false,true);Avisos.retry(this);}
    }
    private static JSONObject obj(Object... pairs) {
        JSONObject j=new JSONObject();try{for(int i=0;i<pairs.length;i+=2)j.put((String)pairs[i],pairs[i+1]);}
        catch(JSONException e){throw new IllegalArgumentException(e);}return j;
    }
    private void event(String name,JSONObject value){
        if(!ready || isDestroyed())return;
        runOnUiThread(()->{if(ready && !isDestroyed())web.evaluateJavascript("window.umaEvent("+JSONObject.quote(name)+","+value+");",null);});
    }
    private void status(){
        if(!ready)return;
        SharedPreferences p=Avisos.prefs(this);
        String push=!p.getBoolean("enabled",false)?"off":!Avisos.permitted(this)?"denied":p.contains("registered")?"on":"pending";
        if("on".equals(push))runOnUiThread(()->{if(!isDestroyed())pages.pushState("Avisos activados en este dispositivo.");});
        event("status",obj("online",online() && siteReachable,"push",push));
    }
    private void snapshot(String code){
        event("feed",obj("lang",code,"feed",store.feed(code),"recent",store.recent()));
    }
    private void refresh(boolean append,boolean force){
        String code=lang;
        if(!ready || !online()){status();return;}
        if(!force && siteReachable && System.currentTimeMillis()-store.feed(code).optLong("updated")<60000)return;
        if(!busy.add(code))return;
        event("busy",obj("lang",code,"value",true));
        data.execute(()->{
            try{
                JSONObject feed=store.sync(code,append);siteReachable=true;status();snapshot(code);
                runOnUiThread(()->{if(!isDestroyed() && !networkFallback){String u=pages.current();
                    pages.captureLater(u,code);data.execute(()->{try{store.visitUrl(u,code);}catch(Exception ignored){}});}});
                JSONArray list=feed.getJSONArray("items");
                images.execute(()->{
                    for(int i=0;i<list.length()&&!Thread.currentThread().isInterrupted();i++){
                        JSONObject item=list.optJSONObject(i);if(item==null || !item.has("thumb"))continue;
                        File photo=new File(store.photos,item.optString("thumb")+".webp");boolean existed=photo.isFile();
                        store.downloadPhoto(item);if(!existed && photo.isFile())event("photo",obj("id",item.optString("thumb")));
                    }store.trimPhotos();
                });
            }catch(Exception e){siteReachable=false;status();event("problem",obj("lang",code,"reason","sync"));}
            finally{busy.remove(code);event("busy",obj("lang",code,"value",false));}
        });
    }
    private void browse(String url){
        if(!PublicStore.siteUrl(url))return;
        runOnUiThread(()->{
            if(!online()){event("problem",obj("reason","connection"));return;}
            if(MobilePages.publicPage(url))openSite(url);else openExternal(Uri.parse(url));
        });
    }
    private void fromNotification(){
        String u=notificationUrl;notificationUrl=null;
        if(PublicStore.siteUrl(u)) {
            if(online()){browse(u);return;}
            if(!MobilePages.publicPage(u)){
                Toast.makeText(this,"Conéctate a Internet para abrir este aviso.",Toast.LENGTH_LONG).show();
                return;
            }
            displayOffline(u);
            if(pages.saved.getVisibility()==View.VISIBLE)return;
            for(Object entry : Arrays.asList(store.feed(lang).optJSONArray("items"),store.recent())){
                if(!(entry instanceof JSONArray))continue;JSONArray a=(JSONArray)entry;
                for(int i=0;i<a.length();i++){JSONObject item=a.optJSONObject(i);
                    if(item!=null && u.equals(item.optString("url"))){new Bridge().openItem(item.optString("id"),item.optString("lang"));return;}}
            }
            Toast.makeText(this,"Este anuncio aún no se ha descargado.",Toast.LENGTH_LONG).show();
        }
    }
    @Override protected void onResume(){super.onResume();active=true;verifyNetwork.run();if(ready){status();refresh(false,false);Avisos.retry(this);}}
    @Override protected void onPause(){active=false;main.removeCallbacks(verifyNetwork);super.onPause();}
    @Override protected void onNewIntent(Intent i){super.onNewIntent(i);setIntent(i);notificationUrl=i.getStringExtra("umaUrl");if(ready)fromNotification();}
    @Override public void onRequestPermissionsResult(int request,String[] names,int[] grants){
        super.onRequestPermissionsResult(request,names,grants);
        if(request==41){boolean granted=grants.length>0 && grants[0]==PackageManager.PERMISSION_GRANTED;
            if(granted)Avisos.enable(this,true);else event("problem",obj("reason","permission"));status();}
    }
    @Override protected void onDestroy(){
        ready=false;network.unregisterNetworkCallback(connectivity);
        Avisos.prefs(this).unregisterOnSharedPreferenceChangeListener(noticeListener);
        data.shutdownNow();images.shutdownNow();web.removeJavascriptInterface("Uma");
        viewport.removeAllViews();pages.close();web.destroy();super.onDestroy();
    }
    private final class Bridge {
        @JavascriptInterface public void start(){ready=true;event("language",obj("lang",lang));snapshot(lang);status();refresh(false,false);Avisos.retry(MainActivity.this);runOnUiThread(MainActivity.this::fromNotification);}
        @JavascriptInterface public void setLanguage(String value){
            lang=PublicStore.language(value);getPreferences(MODE_PRIVATE).edit().putString("language",lang).apply();
            event("language",obj("lang",lang));snapshot(lang);refresh(false,false);
        }
        @JavascriptInterface public void synchronize(boolean append){refresh(append,true);}
        @JavascriptInterface public void openItem(String id,String code){
            data.execute(()->{try{JSONObject item=store.openItem(id,PublicStore.language(code));
                event("detail",obj("item",item,"recent",store.recent()));}catch(Exception e){event("problem",obj("reason","missing"));}});
        }
        @JavascriptInterface public void plans(){String code=lang;
            data.execute(()->{try{JSONObject x=online()?store.readPlans(code):store.openItem("plans",code);
                event("detail",obj("item",x,"recent",store.recent()));}catch(Exception e){event("problem",obj("reason","missing"));}});
        }
        @JavascriptInterface public void original(String id,String code){data.execute(()->{try{JSONObject x=store.openItem(id,PublicStore.language(code));
            browse(Uri.parse(x.getString("url")).buildUpon().appendQueryParameter("mv_lang",code).build().toString());}catch(Exception ignored){}});}
        @JavascriptInterface public void external(String action){
            String path;
            switch(action){case "login":path="/login/";break;case "register":path="/registro/";break;case "recover":path="/wp-login.php?action=lostpassword";break;
                case "publish":path="/publicar/";break;case "profile":path="/perfil/";break;case "saved":path="/favoritos/";break;
                default:return;}
            browse(Uri.parse(PublicStore.SITE+path).buildUpon().appendQueryParameter("mv_lang",lang).build().toString());
        }
        @JavascriptInterface public void notifications(boolean enable){runOnUiThread(()->{
            if(enable && Build.VERSION.SDK_INT>=33 && checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS)!=PackageManager.PERMISSION_GRANTED){
                requestPermissions(new String[]{Manifest.permission.POST_NOTIFICATIONS},41);return;}
            if(enable && !Avisos.permitted(MainActivity.this)){event("problem",obj("reason","permission"));return;}
            Avisos.enable(MainActivity.this,enable);status();
        });}
    }
}
