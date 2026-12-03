package com.unmillondeanuncios.app.test;

import android.app.*;
import android.content.*;
import android.os.*;
import android.view.ViewGroup;
import android.view.View;
import android.webkit.WebView;
import org.json.*;
import java.util.concurrent.*;

/** Run on a dedicated test device: connected, then offline after restarting the process. */
public final class CatalogChecks extends Instrumentation {
    private Bundle args;
    private Activity activity;
    private WebView screen;
    private WebView site;
    private String checkpoint="launch";
    private WebView find(View root,String description){
        if(root instanceof WebView && description.contentEquals(String.valueOf(root.getContentDescription())))return (WebView)root;
        if(root instanceof ViewGroup group)for(int i=0;i<group.getChildCount();i++){
            WebView found=find(group.getChildAt(i),description);if(found!=null)return found;
        }
        return null;
    }
    @Override public void onCreate(Bundle arguments){super.onCreate(arguments);args=arguments;start();}
    private String js(String code) throws Exception {
        CompletableFuture<String> result=new CompletableFuture<>();
        runOnMainSync(()->screen.evaluateJavascript(code,result::complete));
        try { return result.get(90,TimeUnit.SECONDS); }
        catch(TimeoutException timeout){throw new AssertionError("WebView timeout at "+checkpoint,timeout);}
    }
    private void until(String expression,int seconds,String failure) throws Exception {
        long end=SystemClock.elapsedRealtime()+seconds*1000L;
        checkpoint=failure;
        android.util.Log.i("UmaChecks",failure);
        while(SystemClock.elapsedRealtime()<end){if("true".equals(js(expression)))return;SystemClock.sleep(300);}
        throw new AssertionError(failure);
    }
    private void connected() throws Exception {
        mobile();
        catalog();
    }
    private void mobile() throws Exception {
        WebView catalog=screen;screen=site;
        until("location.origin==='https://unmillondeanuncios.online' && document.querySelector('nav.mv-app-bottombar')!==null && !!document.querySelector('#uma2266-menu-trigger')",180,"published mobile home");
        until("document.querySelector('meta[name=viewport]').content.includes('width=device-width') && document.querySelector('h1').innerText.toLowerCase().includes('anuncios') && document.querySelector('form[action*=buscar]')!==null && typeof Uma==='undefined'",35,"real viewport, header, search and isolated site");
        String listing=(String)new JSONTokener(js("document.querySelector('a.mv-card-media').href")).nextValue();
        if(!listing.startsWith("https://unmillondeanuncios.online/"))throw new AssertionError("public listing on a different site");
        runOnMainSync(()->site.loadUrl(listing));
        until("location.pathname!=='/' && document.readyState!=='loading' && document.title.length>0",120,"open a published listing");
        runOnMainSync(()->{if(!site.canGoBack())throw new AssertionError("missing website navigation history");});
        runOnMainSync(()->((androidx.activity.ComponentActivity)activity).getOnBackPressedDispatcher().onBackPressed());
        until("location.pathname==='/' && !!document.querySelector('.mv-app-bottombar')",90,"return to site home");
        screen=catalog;
    }
    private void catalog() throws Exception {
        until("state.online && state.feed.items.length>=12",150,"catalog download");
        js("by('content').querySelector('input').value=state.feed.items[0].title;by('content').querySelector('input').dispatchEvent(new Event('input'))");
        until("document.querySelectorAll('.card').length>0 && document.querySelectorAll('.card').length<state.feed.items.length",5,"search");
        js("state.query='';draw()");
        js("document.querySelector('.controls select').selectedIndex=1;document.querySelector('.controls select').dispatchEvent(new Event('change'))");
        until("state.category!=='' && document.querySelectorAll('.card').length>0",5,"categories");
        js("state.category='';draw()");
        for(int i=0;i<11;i++){
            js("document.querySelectorAll('.card')["+i+"].click()");
            until("state.item && state.item.id===state.feed.items["+i+"].id",15,"public detail "+i);
            js("window.umaBack()");
        }
        until("state.recent.length===10 && !state.recent.some(x=>x.id===state.feed.items[0].id)",10,"history limit");
        js("Uma.plans()");
        until("state.item && state.item.id==='plans' && state.item.body.length>20",45,"plans");
        js("window.umaBack()");
        js("Uma.setLanguage('ar')");
        until("document.documentElement.dir==='rtl' && state.lang==='ar'",10,"Arabic");
        js("Uma.setLanguage('es')");
        until("state.lang==='es' && state.feed.items.length>=12",40,"language cache");
        until("Array.from(document.querySelectorAll('.photo img')).some(i=>i.complete && i.naturalWidth>0)",70,"thumbnail cache");
        js("Uma.setLanguage('fr')");
        until("state.lang==='fr'",10,"saved language");
    }
    private void offline() throws Exception {
        until("!state.online && state.lang==='fr'",15,"language after restart offline");
        js("Uma.setLanguage('es')");
        until("!state.online && state.feed.items.length>=12",10,"cached catalog after process restart");
        js("document.querySelectorAll('#tabs button')[1].click()");
        until("document.querySelectorAll('.card').length===10",10,"ten offline pages");
        js("document.querySelector('.card').click()");
        until("state.item && state.item.id==='plans' && state.item.body.length>20",10,"cached plans");
        js("window.umaBack();document.querySelectorAll('.card')[1].click()");
        until("state.item && state.item.id!=='plans' && state.item.title.length>0",10,"cached detail");
        js("window.umaBack();document.querySelector('#tabs button').click()");
        until("Array.from(document.querySelectorAll('.photo img')).some(i=>i.complete && i.naturalWidth>0)",15,"offline image");
        js("Uma.external('login')");
        until("state.problem==='connection'",10,"private actions offline");
    }
    @Override public void onStart(){
        Bundle out=new Bundle();int status=Activity.RESULT_CANCELED;
        String phase=args.getString("phase","connected");
        Bundle report=new Bundle();
        report.putString("id","InstrumentationTestRunner");
        report.putString("class",getClass().getName());
        report.putString("test",phase);
        report.putInt("numtests",1);
        report.putInt("current",1);
        sendStatus(1,report);
        try {
            Context target=getTargetContext();
            Intent launch=target.getPackageManager().getLaunchIntentForPackage(target.getPackageName());
            launch.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK|Intent.FLAG_ACTIVITY_CLEAR_TASK);
            activity=startActivitySync(launch);
            runOnMainSync(()->{View root=activity.findViewById(android.R.id.content);screen=find(root,"Catálogo descargado");site=find(root,"Web móvil");});
            until("typeof window.umaEvent==='function'",35,"packaged interface");
            switch(phase){
                case "connected":connected();break;
                case "mobile":mobile();break;
                case "catalog":catalog();break;
                case "offline":offline();break;
                case "reconnect":
                    until("state.online && state.feed.updated>Date.now()-90000",90,"reconnect sync");
                    break;
                case "notices":
                    until("state.online",35,"network for notifications");
                    js("Uma.notifications(true)");
                    until("state.push==='on'",150,"Firebase and WordPress device registration");
                    break;
                default:throw new AssertionError("unknown phase");
            }
            out.putString("checks","PASS");status=Activity.RESULT_OK;sendStatus(0,report);
        }catch(Throwable e){
            out.putString("checks","FAIL "+checkpoint+" - "+e.getClass().getSimpleName()+": "+e.getMessage());
            report.putString("stack",android.util.Log.getStackTraceString(e));sendStatus(-2,report);
        }
        finally{finish(status,out);}
    }
}
