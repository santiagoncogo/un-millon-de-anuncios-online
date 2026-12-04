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
    private View welcome;
    private boolean launchPending;
    private final LaunchRecovery launchRecovery=new LaunchRecovery();
    private final Runnable retryStartup=this::recoverStartup;
    private final Runnable recoverSlowLaunch=()->{
        if(welcome!=null && !isFinishing() && !isDestroyed() && !this.networkFallback){
            String target=this.requestedPage;
            displayOffline(target);
            // Keep the original request alive underneath the saved page. A touch cancels recovery.
            launchRecovery.await(target,true);
            if(pages.live!=null)pages.live.setVisibility(View.INVISIBLE);
        }
    };
    private WelcomeGuide guide;
    private LinearLayout offlineBar;
    private Button catalogButton;
    private String offlineUrl,requestedPage;
    private boolean networkFallback;
    private PublicStore store;
    private SectionCache sections;
    private AccountStore account;
    private OfflinePortal portal;
    private final ExecutorService sectionsWorker=Executors.newSingleThreadExecutor();
    private final java.util.concurrent.atomic.AtomicBoolean syncing=new java.util.concurrent.atomic.AtomicBoolean();
    private volatile boolean syncConfirmed;
    private long lastAccountCheck;
    private String lastSession="",attachmentDraft="",attachmentScope="";
    private ValueCallback<Uri[]> upload;
    private Uri cameraOutput;
    private GeolocationPermissions.Callback geoCallback;
    private String geoOrigin="";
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
    private final Runnable checkPublicRevision=new Runnable(){
        @Override public void run(){
            if(!active||isDestroyed())return;
            syncSections(false);
            main.postDelayed(this,5*60000L);
        }
    };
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
        store=new PublicStore(this);account=new AccountStore(this);sections=new SectionCache(this);
        lang=PublicStore.language(getPreferences(MODE_PRIVATE).getString("language","es"));
        network=getSystemService(ConnectivityManager.class);
        defaultNetwork=network.getActiveNetwork();
        NetworkCapabilities initial=network.getNetworkCapabilities(defaultNetwork);
        validated=initial!=null && initial.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED);
        Avisos.channel(this);Avisos.prefs(this).registerOnSharedPreferenceChangeListener(noticeListener);
        LinearLayout layout=new LinearLayout(this);layout.setOrientation(LinearLayout.VERTICAL);
        offlineBar=new LinearLayout(this);offlineBar.setGravity(Gravity.CENTER_VERTICAL);
        catalogButton=new Button(this);catalogButton.setAllCaps(false);
        catalogButton.setOnClickListener(v->{if(web!=null && web.getVisibility()==View.VISIBLE){displayOffline(offlineUrl);}else{localCatalog();}});
        Button retry=new Button(this);retry.setAllCaps(false);retry.setText("↻");retry.setContentDescription("Volver a comprobar la conexión");
        retry.setOnClickListener(v->{if(online())openSite(offlineUrl);else status();});
        offlineBar.addView(catalogButton,new LinearLayout.LayoutParams(0,-2,1));offlineBar.addView(retry);
        layout.addView(offlineBar);viewport=new FrameLayout(this);layout.addView(viewport,new LinearLayout.LayoutParams(-1,0,1));

        pages=new MobilePages(this,new MobilePages.Host(){
            @Override public void external(Uri u){openExternal(u);}
            @Override public void openSaved(String u){displayOffline(u);}
            @Override public void unavailable(String u){
                if(networkFallback){
                    if(launchRecovery.pending()){
                        launchRecovery.failed();
                        main.removeCallbacks(retryStartup);
                        main.postDelayed(retryStartup,15000);
                    }
                    return;
                }
                boolean startup=welcome!=null;
                displayOffline(u);
                if(startup){launchRecovery.await(u,false);main.postDelayed(retryStartup,15000);}
            }
            @Override public boolean connected(){return online() && !networkFallback;}
            @Override public boolean awaitingReveal(){return welcome!=null||launchRecovery.pending();}
            @Override public void visible(String u){
                if(networkFallback){if(launchRecovery.canReveal(active,online()))revealRecoveredPage();}
                else {if(portal!=null)portal.hide();contentVisible();}
            }
            @Override public void visited(String u,String code){
                checkAccount(false);
                if(!lang.equals(code)){lang=code;getPreferences(MODE_PRIVATE).edit().putString("language",lang).apply();event("language",obj("lang",lang));snapshot(lang);refresh(false,false);}
                data.execute(()->{try{store.visitUrl(u,code);event("feed",obj("lang",code,"feed",store.feed(code),"recent",store.recent()));}catch(Exception ignored){}});
            }
            @Override public boolean canArchive(String u,String code){return store.archivable(u,code);}
            @Override public void notices(){noticeDialog();}
            @Override public void storage(){displayOffline(PublicStore.SITE+"/app-almacenamiento/");}
            @Override public void logout(){
                if(portal!=null)portal.flushDraft();
                account.explicitLogout();Avisos.clearAccount(MainActivity.this);
                if(portal!=null)portal.refreshedAccount();
            }
        });
        offlineBar.setVisibility(View.GONE);setContentView(layout);
        if(Build.VERSION.SDK_INT>=30){
            getWindow().setDecorFitsSystemWindows(false);
            layout.setOnApplyWindowInsetsListener((v,i)->{
                android.graphics.Insets s=i.getInsets(WindowInsets.Type.systemBars()|WindowInsets.Type.ime()|WindowInsets.Type.displayCutout());
                v.setPadding(s.left,s.top,s.right,s.bottom);return i;
            });
            getWindow().getInsetsController().setSystemBarsAppearance(WindowInsetsController.APPEARANCE_LIGHT_STATUS_BARS|WindowInsetsController.APPEARANCE_LIGHT_NAVIGATION_BARS,WindowInsetsController.APPEARANCE_LIGHT_STATUS_BARS|WindowInsetsController.APPEARANCE_LIGHT_NAVIGATION_BARS);
        }
        getOnBackPressedDispatcher().addCallback(this,new OnBackPressedCallback(true){
            @Override public void handleOnBackPressed(){
                if(portal!=null && portal.view.getVisibility()==View.VISIBLE){
                    portal.view.evaluateJavascript("window.portalBack?.()",value->{if(!"true".equals(value)){if(online())openSite(pages.home(lang));else finish();}});return;
                }
                if(pages.live!=null&&pages.live.getVisibility()==View.VISIBLE){
                    pages.live.evaluateJavascript("(function(){const d=document.querySelector('dialog[open]');if(d){d.close();return true}const b=document.querySelector('#uma2266-menu-trigger[aria-expanded=true]');if(b){b.click();return true}const m=document.querySelector('details[open]');if(m){m.open=false;return true}return false})()",result->{if(!"true".equals(result)){if(pages.live.canGoBack())pages.live.goBack();else finish();}});return;
                }
                if(pages.savedVisible()){localCatalog();return;}
                if(!ready){finish();return;}
                web.evaluateJavascript("window.umaBack()",value->{if(!"true".equals(value))finish();});
            }
        });
        notificationUrl=incoming(getIntent());
        network.registerDefaultNetworkCallback(connectivity);

        String restored=state==null?null:state.getString("publicPage");
        boolean introduce=state==null&&Intent.ACTION_MAIN.equals(getIntent().getAction())&&notificationUrl==null;
        guide=new WelcomeGuide(this,new WelcomeGuide.Actions(){
            public void language(String code){new Bridge().setLanguage(code);if(online())openSite(pages.home(code));else displayOffline(pages.home(code));}
            public void visit(String path){browse(PublicStore.SITE+path);}
            public void notifications(){noticeDialog();}
            public void location(){if(checkSelfPermission(Manifest.permission.ACCESS_COARSE_LOCATION)!=PackageManager.PERMISSION_GRANTED)
                requestPermissions(new String[]{Manifest.permission.ACCESS_COARSE_LOCATION},54);}
        });
        requestedPage=PublicStore.siteUrl(notificationUrl)?notificationUrl:PublicStore.siteUrl(restored)?restored:pages.home(lang);
        notificationUrl=null;
        welcome=getLayoutInflater().inflate(R.layout.launch_welcome,viewport,false);
        viewport.addView(welcome);
        welcome.findViewById(R.id.enter_local).setOnClickListener(v->{launchPending=false;displayOffline(requestedPage);});
        launchPending=true;
        viewport.getViewTreeObserver().addOnPreDrawListener(new ViewTreeObserver.OnPreDrawListener(){
            @Override public boolean onPreDraw(){
                viewport.getViewTreeObserver().removeOnPreDrawListener(this);
                viewport.post(()->{
                    if(isDestroyed()||isFinishing()||!launchPending)return;
                    launchPending=false;
                    if(online()){
                        openSite(requestedPage);
                    }else{
                        displayOffline(requestedPage);
                        launchRecovery.await(requestedPage,false);
                    }
                    if(introduce)guide.firstVisit();
                });
                return true;
            }
        });
        main.postDelayed(()->{if(!isDestroyed())OfflineSyncJob.schedule(this,getPreferences(MODE_PRIVATE).getBoolean("wifiOnly",false));},12000);
    }
    @Override public boolean dispatchTouchEvent(MotionEvent event){
        if(event.getActionMasked()==MotionEvent.ACTION_DOWN&&launchRecovery.pending()){
            if(launchRecovery.loading())pages.cancelPending();
            launchRecovery.cancel();main.removeCallbacks(retryStartup);
        }
        return super.dispatchTouchEvent(event);
    }
    private void recoverStartup(){
        if(isDestroyed()||!networkFallback||!launchRecovery.canReveal(active,online()))return;
        if(pages.readyForCurrent()){revealRecoveredPage();return;}
        if(!launchRecovery.beginRetry(active,online()))return;
        ensureLive();
        pages.live.setVisibility(View.INVISIBLE);
        pages.open(launchRecovery.target(),lang);
    }
    private void revealRecoveredPage(){
        launchRecovery.cancel();main.removeCallbacks(retryStartup);
        networkFallback=false;
        if(portal!=null)portal.hide();
        if(web!=null)web.setVisibility(View.GONE);
        pages.hideSaved();offlineBar.setVisibility(View.GONE);pages.live.setVisibility(View.VISIBLE);
        contentVisible();
    }
    private void contentVisible(){
        main.removeCallbacks(recoverSlowLaunch);
        if(welcome==null)return;
        viewport.removeView(welcome);
        welcome=null;
        reportFullyDrawn();
    }
    @Override protected void onSaveInstanceState(Bundle out){
        super.onSaveInstanceState(out);if(pages!=null)out.putString("publicPage",pages.current());
    }
    private void ensureLive(){
        if(pages.live!=null)return;
        pages.initLive();
        viewport.addView(pages.live);
        pages.live.setWebChromeClient(new WebChromeClient(){
            @Override public boolean onShowFileChooser(WebView v,ValueCallback<Uri[]> cb,FileChooserParams params){
                if(!PublicStore.siteUrl(v.getUrl()))return false;
                if(upload!=null)upload.onReceiveValue(null);upload=cb;
                Intent pick=new Intent(Intent.ACTION_OPEN_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE).setType("*/*");
                List<String> types=new ArrayList<>();
                for(String group:params.getAcceptTypes())for(String m:group.split(","))if(m.trim().matches("[A-Za-z0-9.+*-]+/[A-Za-z0-9.+*-]+"))types.add(m.trim());
                if(!types.isEmpty())pick.putExtra(Intent.EXTRA_MIME_TYPES,types.toArray(new String[0]));
                pick.putExtra(Intent.EXTRA_ALLOW_MULTIPLE,params.getMode()==FileChooserParams.MODE_OPEN_MULTIPLE);
                try{pickMedia(pick,53,types.isEmpty()||types.stream().anyMatch(m->m.startsWith("image/")),params.isCaptureEnabled());}
                catch(ActivityNotFoundException e){upload=null;cb.onReceiveValue(null);}
                return true;
            }
            @Override public void onGeolocationPermissionsShowPrompt(String origin,GeolocationPermissions.Callback cb){
                if(!PublicStore.siteUrl(origin)||!PublicStore.siteUrl(pages.live.getUrl())){cb.invoke(origin,false,false);return;}
                if(geoCallback!=null)geoCallback.invoke(geoOrigin,false,false);
                geoOrigin=origin;geoCallback=cb;
                if(checkSelfPermission(Manifest.permission.ACCESS_COARSE_LOCATION)==PackageManager.PERMISSION_GRANTED){
                    cb.invoke(origin,true,false);geoCallback=null;
                }else requestPermissions(new String[]{Manifest.permission.ACCESS_COARSE_LOCATION},52);
            }
        });
        CookieManager.getInstance().setAcceptCookie(true);
        CookieManager.getInstance().setAcceptThirdPartyCookies(pages.live,false);
    }
    private void openSite(String u){
        launchRecovery.cancel();main.removeCallbacks(retryStartup);main.removeCallbacks(recoverSlowLaunch);
        ensureLive();
        if(!PublicStore.siteUrl(u))u=pages.home(lang);
        if(portal!=null)portal.hide();
        networkFallback=false;requestedPage=u;if(web!=null)web.setVisibility(View.GONE);pages.hideSaved();
        offlineBar.setVisibility(View.GONE);pages.live.setVisibility(View.VISIBLE);pages.open(u,lang);
        if(welcome!=null){
            welcome.bringToFront();
            // On a slow network Android can report connectivity long before WordPress can paint.
            main.postDelayed(recoverSlowLaunch,15000);
        }
    }
    private void displayOffline(String u){
        if(isDestroyed())return;
        main.removeCallbacks(recoverSlowLaunch);main.removeCallbacks(retryStartup);launchRecovery.cancel();
        networkFallback=true;offlineUrl=PublicStore.siteUrl(u)?u:pages.home(lang);
        if(pages.live!=null)pages.live.setVisibility(View.GONE);offlineBar.setVisibility(View.GONE);
        String path=Uri.parse(offlineUrl).getPath();
        if(path!=null && !SectionCache.PATHS.contains(path) && store.listed(offlineUrl,lang)!=null && pages.showSaved(offlineUrl,lang)){
            if(portal!=null)portal.hide();
            if(web!=null)web.setVisibility(View.GONE);if(pages.saved.getParent()==null)viewport.addView(pages.saved);pages.saved.setVisibility(View.VISIBLE);contentVisible();
        }else {
            if(web!=null)web.setVisibility(View.GONE);pages.hideSaved();
            ensurePortal();portal.view.setVisibility(View.VISIBLE);portal.open(offlineUrl);
        }
    }
    private void ensureCatalog(){
        if(web!=null)return;
        web=new WebView(this);web.setContentDescription("Catálogo descargado");viewport.addView(web);
        WebSettings s=web.getSettings();s.setJavaScriptEnabled(true);s.setAllowFileAccess(false);s.setAllowContentAccess(false);
        s.setMixedContentMode(WebSettings.MIXED_CONTENT_NEVER_ALLOW);s.setJavaScriptCanOpenWindowsAutomatically(false);
        CookieManager.getInstance().setAcceptThirdPartyCookies(web,false);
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
        web.loadUrl("https://"+HOST+"/ui/index.html");
    }
    private void localCatalog(){
        ensureCatalog();
        if(portal!=null)portal.hide();
        networkFallback=true;if(pages.live!=null)pages.live.setVisibility(View.GONE);pages.hideSaved();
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
    private void checkAccount(boolean force){
        if(isDestroyed() || data.isShutdown())return;
        data.execute(()->{
            try{
                CookieManager.getInstance().flush();
                account.reconcile();
                main.post(()->{if(!isDestroyed()&&portal!=null)portal.refreshedAccount();});
                if(!account.hasSessionCookie())Avisos.clearAccount(MainActivity.this);
                String cookies=CookieManager.getInstance().getCookie(PublicStore.SITE+"/");
                String stamp=cookies==null?"":PublicStore.key(cookies);
                long now=SystemClock.elapsedRealtime();
                if(!online() || (!force && stamp.equals(lastSession) && lastAccountCheck>0 && now-lastAccountCheck<300000))return;
                account.sync();
                if(account.currentIdentity()!=null)Avisos.retry(MainActivity.this);
                lastSession=stamp;
                lastAccountCheck=now;
                main.post(()->{if(!isDestroyed() && portal!=null)portal.refreshedAccount();});
            }catch(Exception ignored){main.post(()->{if(!isDestroyed()&&portal!=null)portal.refreshedAccount();});}
        });
    }
    private void syncSections(boolean force){
        if(isDestroyed()||!online())return;
        if(getPreferences(MODE_PRIVATE).getBoolean("wifiOnly",false)&&network.isActiveNetworkMetered())return;
        if(!syncing.compareAndSet(false,true))return;
        String code=lang;syncConfirmed=false;if(portal!=null)portal.update(false);
        sectionsWorker.execute(()->{
            try{sections.sync(code,force);syncConfirmed=sections.meta.getBoolean("design-ready-"+code,false)&&System.currentTimeMillis()-sections.meta.getLong("checked-"+code,0)<6*3600000L;}
            catch(IOException ignored){}finally{syncing.set(false);main.post(()->{if(!isDestroyed()&&portal!=null)portal.update(false);});}
        });
    }
    private long size(File directory){long total=0;File[] list=directory.listFiles();if(list!=null)for(File f:list)if(f.isFile())total+=f.length();return total;}
    private void ensurePortal(){
        if(portal!=null)return;
        portal=new OfflinePortal(this,account,sections,new OfflinePortal.Host(){
            @Override public void visible(){if(networkFallback)contentVisible();}
            @Override public void guide(){guide.show(0);}
            @Override public void syncAccount(){checkAccount(true);}
            @Override public JSONObject state(){
                SharedPreferences p=getPreferences(MODE_PRIVATE);
                return obj("lang",lang,"online",online(),"syncing",syncing.get(),"confirmed",syncConfirmed,"wifi",p.getBoolean("wifiOnly",false),"night",p.getBoolean("night",false),
                    "revision",sections.meta.getString("revision-"+lang,""),"designReady",sections.meta.getBoolean("design-ready-"+lang,false),"contentUpdated",sections.meta.getLong("checked-"+lang,0),
                    "theme",sections.meta.getString("theme",""),"probe",sections.meta.getLong("probe-"+lang,-1),"updated",Math.max(store.feed(lang).optLong("updated"),sections.meta.getLong("checked-"+lang,0)),"recent",store.recent(),"bytes",size(sections.dir)+size(store.photos));
            }
            @Override public void visit(String url){if(online())openSite(url);else displayOffline(url);}
            @Override public void retry(){if(online()){refresh(false,true);syncSections(true);checkAccount(true);}if(portal!=null)portal.update(false);}
            @Override public void language(String code){new Bridge().setLanguage(code);syncSections(false);}
            @Override public void night(boolean flag){getPreferences(MODE_PRIVATE).edit().putBoolean("night",flag).apply();}
            @Override public void wifi(boolean only){getPreferences(MODE_PRIVATE).edit().putBoolean("wifiOnly",only).apply();OfflineSyncJob.schedule(MainActivity.this,only);}
            @Override public void clean(){File[] files=store.photos.listFiles((d,n)->n.endsWith(".webp"));if(files!=null)for(File f:files)f.delete();portal.update(false);}
            @Override public void notices(){noticeDialog();}
            @Override public void attach(String id){
                attachmentDraft=id;attachmentScope=account.verifiedScope();if(attachmentScope.isEmpty())return;
                Intent pick=new Intent(Intent.ACTION_OPEN_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE).setType("*/*");
                pick.putExtra(Intent.EXTRA_MIME_TYPES,new String[]{"image/*","video/*"});pick.putExtra(Intent.EXTRA_ALLOW_MULTIPLE,true);
                try{pickMedia(pick,54,true,false);}catch(ActivityNotFoundException ignored){}
            }
            @Override public void catalog(){localCatalog();}
        });viewport.addView(portal.view);
    }
    private void pickMedia(Intent files,int request,boolean image,boolean captureOnly){
        cameraOutput=null;
        if(!image){startActivityForResult(files,request);return;}
        Intent camera=new Intent(android.provider.MediaStore.ACTION_IMAGE_CAPTURE);
        try{
            File folder=new File(getCacheDir(),"camera-captures");folder.mkdirs();
            File[] old=folder.listFiles();if(old!=null)for(File f:old)if(System.currentTimeMillis()-f.lastModified()>86400000L)f.delete();
            File dest=File.createTempFile("foto-",".jpg",folder);
            cameraOutput=androidx.core.content.FileProvider.getUriForFile(this,getPackageName()+".camera",dest);
            camera.putExtra(android.provider.MediaStore.EXTRA_OUTPUT,cameraOutput);
            camera.addFlags(Intent.FLAG_GRANT_WRITE_URI_PERMISSION|Intent.FLAG_GRANT_READ_URI_PERMISSION);
            camera.setClipData(ClipData.newRawUri("Foto",cameraOutput));
            if(captureOnly){try{startActivityForResult(camera,request);return;}catch(ActivityNotFoundException ignored){}}
            Intent chooser=Intent.createChooser(files,null);chooser.putExtra(Intent.EXTRA_INITIAL_INTENTS,new android.os.Parcelable[]{camera});
            startActivityForResult(chooser,request);
        }catch(IOException e){startActivityForResult(files,request);}
    }
    @Override protected void onActivityResult(int request,int result,Intent intent){
        super.onActivityResult(request,result,intent);
        if(request!=53 && request!=54)return;
        List<Uri> files=new ArrayList<>();
        if(result==RESULT_OK && intent!=null){
            if(intent.getData()!=null)files.add(intent.getData());
            ClipData clip=intent.getClipData();if(clip!=null)for(int i=0;i<Math.min(12,clip.getItemCount());i++)files.add(clip.getItemAt(i).getUri());
            files.removeIf(u->u==null || !"content".equals(u.getScheme()));
        }
        if(result==RESULT_OK&&files.isEmpty()&&cameraOutput!=null){
            try(android.content.res.AssetFileDescriptor fd=getContentResolver().openAssetFileDescriptor(cameraOutput,"r")){
                if(fd!=null&&fd.getLength()>0)files.add(cameraOutput);
            }catch(IOException ignored){}
        }
        cameraOutput=null;
        if(request==53){if(upload!=null){upload.onReceiveValue(files.isEmpty()?null:files.toArray(new Uri[0]));upload=null;}return;}
        String id=attachmentDraft,scope=attachmentScope;attachmentDraft="";attachmentScope="";
        if(files.isEmpty())return;
        data.execute(()->{int added=0;for(Uri uri:files)try{if(account.addMedia(id,scope,uri))added++;}catch(Exception ignored){}
            final int count=added;main.post(()->{if(!isDestroyed())Toast.makeText(this,"Archivos guardados en el borrador: "+count,Toast.LENGTH_SHORT).show();});});
    }
    private boolean online(){return validated;}
    private void updateConnection(Network current,boolean connected){
        boolean changed=validated!=connected;
        defaultNetwork=current;validated=connected;
        if(!changed)return;
        runOnUiThread(()->{
            if(isDestroyed() || pages==null || online()!=connected)return;
            if(connected){
                recoverStartup();
                if(portal!=null)portal.update(false);
                syncSections(false);checkAccount(true);
            }
            if(!connected && !networkFallback){
                boolean startup=welcome!=null;
                String target=pages.current();displayOffline(target);
                if(startup)launchRecovery.await(target,false);
            }
        });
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
        if(!online()){status();return;}

        if(!busy.add(code))return;
        event("busy",obj("lang",code,"value",true));
        data.execute(()->{
            try{
                if(!force && siteReachable && System.currentTimeMillis()-store.feed(code).optLong("updated")<60000)return;
                JSONObject feed=store.sync(code,append);siteReachable=true;status();snapshot(code);
                runOnUiThread(()->{if(!isDestroyed() && !this.networkFallback){String u=pages.current();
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
            if(!online()){displayOffline(url);return;}
            openSite(url);
        });
    }
    private void fromNotification(){
        String u=notificationUrl;notificationUrl=null;
        if(PublicStore.siteUrl(u)) {
            if(online()){browse(u);return;}
            if(!MobilePages.publicPage(u)){displayOffline(u);return;}
            displayOffline(u);
            if(pages.savedVisible() || (portal!=null && portal.view.getVisibility()==View.VISIBLE))return;
            for(Object entry : Arrays.asList(store.feed(lang).optJSONArray("items"),store.recent())){
                if(!(entry instanceof JSONArray))continue;JSONArray a=(JSONArray)entry;
                for(int i=0;i<a.length();i++){JSONObject item=a.optJSONObject(i);
                    if(item!=null && u.equals(item.optString("url"))){new Bridge().openItem(item.optString("id"),item.optString("lang"));return;}}
            }
            Toast.makeText(this,"Este anuncio aún no se ha descargado.",Toast.LENGTH_LONG).show();
        }
    }
    @Override protected void onResume(){super.onResume();active=true;verifyNetwork.run();recoverStartup();checkAccount(false);main.postDelayed(checkPublicRevision,12000);if(pages!=null){status();main.postDelayed(()->{if(!isDestroyed()&&active){refresh(false,false);Avisos.retry(this);}},1500);}}
    @Override protected void onPause(){if(portal!=null)portal.flushDraft();active=false;main.removeCallbacks(verifyNetwork);main.removeCallbacks(checkPublicRevision);super.onPause();}
    private String incoming(Intent i){
        String u=i.getStringExtra("umaUrl");return u!=null?u:(Intent.ACTION_VIEW.equals(i.getAction())&&PublicStore.siteUrl(i.getDataString())?i.getDataString():null);
    }
    @Override protected void onNewIntent(Intent i){super.onNewIntent(i);setIntent(i);notificationUrl=incoming(i);if(PublicStore.siteUrl(notificationUrl))launchPending=false;fromNotification();}
    @Override public void onRequestPermissionsResult(int request,String[] names,int[] grants){
        super.onRequestPermissionsResult(request,names,grants);
        if(request==52&&geoCallback!=null){geoCallback.invoke(geoOrigin,grants.length>0&&grants[0]==PackageManager.PERMISSION_GRANTED,false);geoCallback=null;}
        if(request==41){boolean granted=grants.length>0 && grants[0]==PackageManager.PERMISSION_GRANTED;
            if(granted)Avisos.enable(this,true);else event("problem",obj("reason","permission"));status();}
    }
    @Override protected void onDestroy(){
        main.removeCallbacks(recoverSlowLaunch);
        if(guide!=null)guide.close();
        if(upload!=null){upload.onReceiveValue(null);upload=null;}if(geoCallback!=null)geoCallback.invoke(geoOrigin,false,false);
        sectionsWorker.shutdownNow();if(portal!=null){viewport.removeView(portal.view);portal.close();}
        ready=false;network.unregisterNetworkCallback(connectivity);
        Avisos.prefs(this).unregisterOnSharedPreferenceChangeListener(noticeListener);
        data.shutdownNow();images.shutdownNow();if(web!=null)web.removeJavascriptInterface("Uma");
        viewport.removeAllViews();pages.close();if(web!=null)web.destroy();super.onDestroy();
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
