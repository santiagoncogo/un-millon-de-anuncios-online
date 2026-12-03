package com.unmillondeanuncios.app;

import android.app.Activity;
import android.app.Instrumentation;
import android.content.Context;
import android.content.Intent;
import android.os.Bundle;
import android.os.SystemClock;
import android.view.View;
import android.view.ViewGroup;
import android.webkit.WebView;

import androidx.test.platform.app.InstrumentationRegistry;
import org.junit.runner.Description;
import org.junit.runner.RunWith;
import org.junit.runner.Runner;
import org.junit.runner.notification.Failure;
import org.junit.runner.notification.RunNotifier;

import java.util.concurrent.CountDownLatch;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicBoolean;

/** Reports the actual measured times in the device's JUnit results as well as logcat. */
@RunWith(Release125Test.HomeRunner.class)
public final class Release125Test {
    public static final class HomeRunner extends Runner {
        private final Description suite = Description.createSuiteDescription(Release125Test.class);
        private final Description home = Description.createTestDescription(Release125Test.class, "portadaPublicadaYMenu");
        private final Description reconnect=Description.createTestDescription(Release125Test.class,"arranqueSinRedYRecuperacionDeLaPortada");
        public HomeRunner(Class<?> type){suite.addChild(home);suite.addChild(reconnect);}
        @Override public Description getDescription(){return suite;}
        @Override public void run(RunNotifier notifier){
            notifier.fireTestStarted(home);
            try {
                Instrumentation test = InstrumentationRegistry.getInstrumentation();
                Context context = test.getTargetContext();
                // Current customers have already finished or skipped the one-time guide.
                context.getSharedPreferences("welcome-guide",Context.MODE_PRIVATE).edit().putBoolean("seen",true).commit();
                for(int i=1;i<=3;i++){
                    Intent launch = context.getPackageManager().getLaunchIntentForPackage(context.getPackageName());
                    long start = SystemClock.elapsedRealtime();
                    Activity app = test.startActivitySync(launch);
                    long duration;
                    try {
                        waitForMenu(test, app, start);
                        duration = SystemClock.elapsedRealtime() - start;
                    } finally {
                        test.runOnMainSync(app::finish);
                        test.waitForIdleSync();
                    }
                    String metric = "apertura_" + i + "_menu_operativo_" + duration + "_ms";
                    android.util.Log.i("UMA125",metric);
                    Bundle result = new Bundle();
                    result.putString("stream","\n"+metric+"\n");
                    test.sendStatus(2,result);
                    Description observation = Description.createTestDescription(Release125Test.class,metric);
                    notifier.fireTestStarted(observation);
                    notifier.fireTestFinished(observation);
                }
            } catch(Throwable error){notifier.fireTestFailure(new Failure(home,error));}
            finally{notifier.fireTestFinished(home);}
            notifier.fireTestStarted(reconnect);
            try{checkOfflineLaunch();}
            catch(Throwable error){notifier.fireTestFailure(new Failure(reconnect,error));}
            finally{notifier.fireTestFinished(reconnect);}
        }
        private static String shell(Instrumentation test,String command)throws Exception{
            android.os.ParcelFileDescriptor fd=test.getUiAutomation().executeShellCommand(command);
            try(java.io.InputStream in=new android.os.ParcelFileDescriptor.AutoCloseInputStream(fd);
                java.io.BufferedReader reader=new java.io.BufferedReader(new java.io.InputStreamReader(in))){
                String value=reader.readLine();
                while(reader.readLine()!=null){/* Wait for the device command to finish. */}
                return value==null?"":value.trim();
            }
        }
        private static boolean offlineShown(View view){
            if(view instanceof WebView w && w.isShown() && "WordPress sin conexión".contentEquals(String.valueOf(w.getContentDescription())))return true;
            if(view instanceof ViewGroup group)for(int i=0;i<group.getChildCount();i++)if(offlineShown(group.getChildAt(i)))return true;
            return false;
        }
        private static void checkOfflineLaunch()throws Exception{
            Instrumentation test=InstrumentationRegistry.getInstrumentation();
            Context ctx=test.getTargetContext();
            android.net.ConnectivityManager net=ctx.getSystemService(android.net.ConnectivityManager.class);
            boolean airplane="1".equals(shell(test,"settings get global airplane_mode_on"));
            boolean wifi="1".equals(shell(test,"settings get global wifi_on"));
            boolean data=!"0".equals(shell(test,"settings get global mobile_data"));
            Activity app=null;
            try{
                shell(test,"cmd connectivity airplane-mode enable");
                shell(test,"svc wifi disable");shell(test,"svc data disable");
                long end=SystemClock.elapsedRealtime()+30000;
                while(net.getActiveNetwork()!=null && SystemClock.elapsedRealtime()<end)SystemClock.sleep(250);
                if(net.getActiveNetwork()!=null)throw new AssertionError("No se pudo desconectar el teléfono");
                app=test.startActivitySync(ctx.getPackageManager().getLaunchIntentForPackage(ctx.getPackageName()));
                Activity launched=app;
                AtomicBoolean visible=new AtomicBoolean();
                end=SystemClock.elapsedRealtime()+45000;
                while(!visible.get() && SystemClock.elapsedRealtime()<end){
                    test.runOnMainSync(()->visible.set(offlineShown(launched.findViewById(android.R.id.content))
                        && launched.findViewById(R.id.enter_local)==null));
                    if(!visible.get())SystemClock.sleep(200);
                }
                if(!visible.get())throw new AssertionError("No se presentó la portada sin conexión");
                shell(test,"cmd connectivity airplane-mode disable");
                shell(test,"svc wifi "+(wifi?"enable":"disable"));shell(test,"svc data "+(data?"enable":"disable"));
                waitForMenu(test,launched,SystemClock.elapsedRealtime());
            }finally{
                if(app!=null){Activity launched=app;test.runOnMainSync(launched::finish);}
                shell(test,"cmd connectivity airplane-mode "+(airplane?"enable":"disable"));
                shell(test,"svc wifi "+(wifi?"enable":"disable"));shell(test,"svc data "+(data?"enable":"disable"));
            }
        }
        private static WebView live(View view){
            if(view instanceof WebView page && page.isShown() && PublicStore.siteUrl(page.getUrl())
                    && "Web móvil".contentEquals(String.valueOf(page.getContentDescription())))return page;
            if(view instanceof ViewGroup group)for(int i=0;i<group.getChildCount();i++){
                WebView page=live(group.getChildAt(i));
                if(page!=null)return page;
            }
            return null;
        }
        private static void waitForMenu(Instrumentation test,Activity app,long start)throws Exception{
            String probe = """
                (() => {
                    if(location.pathname!=='/' || document.readyState==='loading')return false;
                    const b=document.getElementById('uma2266-menu-trigger');
                    if(!b || !b.getBoundingClientRect().width)return false;
                    const loaded=Array.from(document.images).some(i=>i.complete && i.naturalWidth>0
                        && i.getBoundingClientRect().width>20 && i.getBoundingClientRect().top<innerHeight
                        && i.getBoundingClientRect().bottom>0);
                    if(!loaded)return false;
                    if(b.getAttribute('aria-expanded')!=='true')b.click();
                    const open=b.getAttribute('aria-expanded')==='true';
                    if(open)b.click();
                    return open;
                })()
                """;
            while(SystemClock.elapsedRealtime()-start<120000){
                CountDownLatch done=new CountDownLatch(1);
                AtomicBoolean ready=new AtomicBoolean();
                test.runOnMainSync(()->{
                    WebView page=live(app.findViewById(android.R.id.content));
                    if(page==null){done.countDown();return;}
                    page.evaluateJavascript(probe,value->{ready.set("true".equals(value));done.countDown();});
                });
                if(done.await(2,TimeUnit.SECONDS) && ready.get())return;
                SystemClock.sleep(150);
            }
            throw new AssertionError("La portada publicada no mostró una imagen y un menú operativo en 120 segundos");
        }
    }
}