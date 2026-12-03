package com.unmillondeanuncios.app;

import android.app.Activity;
import android.app.Instrumentation;
import android.content.Context;
import android.content.Intent;
import android.net.ConnectivityManager;
import android.os.ParcelFileDescriptor;
import android.os.SystemClock;
import android.view.View;
import android.view.ViewGroup;
import android.webkit.WebView;
import androidx.test.platform.app.InstrumentationRegistry;
import java.io.BufferedReader;
import java.io.InputStreamReader;
import java.util.concurrent.CompletableFuture;
import java.util.concurrent.TimeUnit;
import org.junit.Test;
import static org.junit.Assert.*;

public class OfflineRevisionDeviceTest {
    private final Instrumentation test=InstrumentationRegistry.getInstrumentation();
    private String shell(String command)throws Exception{
        try(ParcelFileDescriptor fd=test.getUiAutomation().executeShellCommand(command);
            BufferedReader result=new BufferedReader(new InputStreamReader(new ParcelFileDescriptor.AutoCloseInputStream(fd)))){
            String line=result.readLine();return line==null?"":line.trim();
        }
    }
    private WebView portal(View v){
        if(v instanceof WebView w && "WordPress sin conexión".contentEquals(String.valueOf(w.getContentDescription())))return w;
        if(v instanceof ViewGroup g)for(int i=0;i<g.getChildCount();i++){
            WebView result=portal(g.getChildAt(i));if(result!=null)return result;
        }
        return null;
    }
    @Test public void downloadedRevisionIsVisibleAfterOfflineRelaunch()throws Exception{
        new Release124Test().foregroundDownloadsWordPressRevision();
        Context ctx=test.getTargetContext();
        long revision=new SectionCache(ctx).meta.getLong("probe-es",-1);
        assertTrue("Marcador de WordPress descargado",revision>=0);
        boolean airplane="1".equals(shell("settings get global airplane_mode_on"));
        boolean wifi="1".equals(shell("settings get global wifi_on"));
        boolean data=!"0".equals(shell("settings get global mobile_data"));
        Activity app=null;
        try{
            shell("cmd connectivity airplane-mode enable");shell("svc wifi disable");shell("svc data disable");
            ConnectivityManager cm=ctx.getSystemService(ConnectivityManager.class);
            long until=SystemClock.elapsedRealtime()+20000;
            while(cm.getActiveNetwork()!=null && SystemClock.elapsedRealtime()<until)SystemClock.sleep(250);
            assertNull("La prueba debe ejecutarse sin una red activa",cm.getActiveNetwork());
            Intent intent=ctx.getPackageManager().getLaunchIntentForPackage(ctx.getPackageName());
            intent.putExtra("umaUrl",PublicStore.SITE+"/app-almacenamiento/");
            app=test.startActivitySync(intent);
            Activity activity=app;
            until=SystemClock.elapsedRealtime()+90000;
            do{
                CompletableFuture<String> observed=new CompletableFuture<>();
                test.runOnMainSync(()->{
                    WebView web=portal(activity.findViewById(android.R.id.content));
                    if(web==null){observed.complete("false");return;}
                    web.evaluateJavascript("document.getElementById('local-content')?.innerText.includes('Revisión · "+revision+"') === true",observed::complete);
                });
                if("true".equals(observed.get(20,TimeUnit.SECONDS)))break;
                if(SystemClock.elapsedRealtime()>=until)fail("La revisión descargada no apareció en Almacenamiento");
                SystemClock.sleep(500);
            }while(true);
            assertNull("Sin red al leer la revisión",cm.getActiveNetwork());
            test.runOnMainSync(activity::finish);app=null;
            new OfflineAcceptanceTest().allEightSectionsMenusAndArabicInAirplaneMode();
        }finally{
            if(app!=null){Activity activity=app;test.runOnMainSync(activity::finish);}
            shell("cmd connectivity airplane-mode "+(airplane?"enable":"disable"));
            shell("svc wifi "+(wifi?"enable":"disable"));shell("svc data "+(data?"enable":"disable"));
        }
    }
}
