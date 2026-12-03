package com.unmillondeanuncios.app;

import android.app.Activity;
import android.app.Instrumentation;
import android.content.Context;
import android.content.Intent;
import android.os.SystemClock;
import android.view.View;
import android.view.ViewGroup;
import android.webkit.WebView;
import androidx.test.ext.junit.runners.AndroidJUnit4;
import androidx.test.platform.app.InstrumentationRegistry;
import org.junit.Test;
import org.junit.runner.RunWith;
import java.util.concurrent.CompletableFuture;
import java.util.concurrent.TimeUnit;
import static org.junit.Assert.*;

@RunWith(AndroidJUnit4.class)
public class OfflineAcceptanceTest {
    private final Instrumentation test=InstrumentationRegistry.getInstrumentation();
    private Activity main;
    private WebView screen;
    private void launch(){
        Context c=test.getTargetContext();
        Intent i=c.getPackageManager().getLaunchIntentForPackage(c.getPackageName());
        i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK|Intent.FLAG_ACTIVITY_CLEAR_TASK);
        main=test.startActivitySync(i);
    }
    private WebView find(View v,String label){
        if(v instanceof WebView && label.contentEquals(String.valueOf(v.getContentDescription())))return (WebView)v;
        if(v instanceof ViewGroup g)for(int i=0;i<g.getChildCount();i++){WebView w=find(g.getChildAt(i),label);if(w!=null)return w;}
        return null;
    }
    private void screen(String label){test.runOnMainSync(()->screen=find(main.findViewById(android.R.id.content),label));assertNotNull(label,screen);}
    private String js(String expression)throws Exception{
        CompletableFuture<String> result=new CompletableFuture<>();test.runOnMainSync(()->screen.evaluateJavascript(expression,result::complete));return result.get(35,TimeUnit.SECONDS);
    }
    private void waitFor(String expression,int seconds)throws Exception{
        long end=SystemClock.elapsedRealtime()+seconds*1000L;
        do{if("true".equals(js(expression)))return;SystemClock.sleep(300);}while(SystemClock.elapsedRealtime()<end);
        fail(expression);
    }
    @Test public void liveAccountStaysInOfficialWebView()throws Exception{
        launch();screen("Web móvil");
        waitFor("!!document.querySelector('.mv-abn-profile')",120);
        js("document.querySelector('.mv-abn-profile').click()");
        waitFor("location.hostname==='unmillondeanuncios.online' && /login|perfil|cuenta/.test(location.pathname) && document.readyState!=='loading'",100);
        assertFalse(main.isFinishing());
        test.runOnMainSync(main::finish);
    }
    @Test public void signInTestSubscriberInsideWordPress()throws Exception{
        org.junit.Assume.assumeTrue("Local dedicated device", "yes".equals(InstrumentationRegistry.getArguments().getString("localSubscriber")));
        launch();screen("Web móvil");waitFor("!!document.querySelector('.mv-abn-profile')",120);
        js("document.querySelector('.mv-abn-profile').click()");
        waitFor("document.readyState==='complete' && !!document.querySelector('#mv-rest-login-form [type=submit]')",120);
        String password;
        try(android.os.ParcelFileDescriptor handle=test.getUiAutomation().executeShellCommand("cat /data/local/tmp/uma-subscriber-input");
            java.io.BufferedReader reader=new java.io.BufferedReader(new java.io.InputStreamReader(new android.os.ParcelFileDescriptor.AutoCloseInputStream(handle)))){
            password=reader.readLine();
        }
        assertTrue(password!=null && password.length()>15);
        js("(()=>{const user=document.getElementById('mv-login-id'),pw=document.getElementById('mv-login-pass');user.value='info+android120qa@unmillondeanuncios.online';pw.value="+org.json.JSONObject.quote(password)+";for(const field of [user,pw])for(const type of ['input','change'])field.dispatchEvent(new Event(type,{bubbles:true}));document.querySelector('#mv-rest-login-form [type=submit]').click()})()");
        AccountStore local=new AccountStore(test.getTargetContext());
        long deadline=SystemClock.elapsedRealtime()+110000;
        String reason="";
        do{try{local.sync();}catch(Exception e){reason=e.getClass().getSimpleName();}if(local.view().has("profile"))break;SystemClock.sleep(1200);}while(SystemClock.elapsedRealtime()<deadline);
        String cookies=android.webkit.CookieManager.getInstance().getCookie(PublicStore.SITE+"/");
        String feedback=js("(()=>{let s=document.querySelector('#mv-rest-login-form [data-mv-auth-status]');return s?String(s.textContent).slice(0,100):''})()");
        assertTrue("Perfil sin sincronizar. Ruta "+js("location.pathname")+"; sesión "+(cookies!=null&&cookies.contains("wordpress_logged_in_"))+"; "+reason+" "+feedback,local.view().has("profile"));
        org.json.JSONObject profile=local.view().getJSONObject("profile");
        assertEquals("info+android120qa@unmillondeanuncios.online",profile.getString("email"));
        assertTrue(profile.getJSONArray("roles").toString().contains("subscriber"));
        test.runOnMainSync(main::finish);
    }
    @Test public void signedInProfileAndDraftPersistInAirplaneMode()throws Exception{
        launch();screen("WordPress sin conexión");waitFor("typeof info==='object' && !!info",45);
        js("go('account')");waitFor("document.getElementById('local-content').innerText.includes('info+android120qa@unmillondeanuncios.online')",15);
        js("go('publish')");waitFor("!!document.getElementById('field-title')",10);
        js("document.getElementById('field-title').value='Ensayo local de persistencia';document.getElementById('field-description').value='Borrador offline de control';persist()");
        assertEquals("true",js("Object.values(JSON.parse(Device.personal()).drafts).some(d=>d.title==='Ensayo local de persistencia'&&d.state==='draft')"));
        test.runOnMainSync(main::finish);
    }
    @Test public void restoredDraftAfterReboot()throws Exception{
        launch();screen("WordPress sin conexión");waitFor("typeof info==='object' && !!info",60);
        assertEquals("true",js("!JSON.parse(Device.state()).online && Object.values(JSON.parse(Device.personal()).drafts||{}).some(d=>d.title==='Ensayo local de persistencia')"));
        test.runOnMainSync(main::finish);
    }
    @Test public void controlledWordPressRevision()throws Exception{
        String expected=InstrumentationRegistry.getArguments().getString("probe");
        org.junit.Assume.assumeNotNull(expected);
        launch();
        android.content.Context ctx=test.getTargetContext();
        SectionCache cache=new SectionCache(ctx);
        boolean offline="yes".equals(InstrumentationRegistry.getArguments().getString("offline"));
        if(!offline)cache.sync("es",true);
        assertEquals("Revisión persistente del recurso",Long.parseLong(expected),cache.meta.getLong("probe-es",-1));
        assertTrue("Portada descargada",cache.get("/","es").length()>20);
        AccountStore account=new AccountStore(ctx);
        assertTrue("Perfil personal conservado",account.view().has("profile"));
        assertTrue("Borradores conservados",account.view().getJSONObject("drafts").length()>0);
        if(offline){
            screen("WordPress sin conexión");waitFor("!!document.querySelector('[data-key=account]')",50);
            js("go('storage')");assertEquals("true",js("document.querySelector('#local-content').innerText.includes('Revisión · "+expected+"')"));
        }
        test.runOnMainSync(main::finish);
    }
    /** Run after disabling network on the dedicated device, including a cold restart. */
    @Test public void allEightSectionsMenusAndArabicInAirplaneMode()throws Exception{
        launch();screen("WordPress sin conexión");waitFor("document.querySelectorAll('#offline-nav a[data-key]').length===8",35);
        assertEquals("true",js("!JSON.parse(Device.state()).online"));
        for(String key:new String[]{"plans","directories","community","publish","transport","jobs","account","home"}){
            js("document.querySelector('[data-key="+key+"]').click()");
            waitFor("route==='"+key+"' && document.querySelector('#local-content').innerText.trim().length>0",8);
        }
        js("document.querySelector('#uma2266-menu-trigger').click()");
        waitFor("document.getElementById('panel').open",5);js("window.portalBack()");
        js("document.querySelector('details.uma523-more summary').click()");
        waitFor("document.getElementById('panel').open",5);js("window.portalBack()");
        js("languages();[...document.querySelectorAll('#panel-content button')].find(b=>b.innerText==='العربية').click()");
        waitFor("document.documentElement.dir==='rtl' && document.querySelector('[data-key=account]').innerText.includes('الحساب')",5);
        js("languages();[...document.querySelectorAll('#panel-content button')].find(b=>b.innerText==='Español').click()");
        js("go('notices')");waitFor("route==='notices' && document.querySelector('.offline-card h1').innerText==='Notificaciones'",5);
        assertFalse(main.isFinishing());test.runOnMainSync(main::finish);
    }
}
