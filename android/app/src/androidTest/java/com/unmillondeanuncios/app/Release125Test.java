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
        public HomeRunner(Class<?> type){suite.addChild(home);}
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