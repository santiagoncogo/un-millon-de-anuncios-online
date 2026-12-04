package com.unmillondeanuncios.app;

import android.app.Instrumentation;
import android.content.Context;
import android.net.Uri;
import android.os.Build;
import android.webkit.WebResourceRequest;
import androidx.test.platform.app.InstrumentationRegistry;
import org.junit.Test;
import java.io.File;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.util.Collections;
import java.util.Map;
import java.util.concurrent.atomic.AtomicInteger;
import java.util.concurrent.atomic.AtomicReference;
import static org.junit.Assert.*;
import static org.junit.Assume.assumeTrue;

/** Exercises the actual saved WebViewClient, without contacting WordPress or using a login. */
public final class SavedNavigationDeviceTest {
    @Test public void savedLinkNavigatesWhileTheLiveViewIsInFallback()throws Exception{
        assumeTrue("Reading the WebViewClient requires API 26",Build.VERSION.SDK_INT>=26);
        Instrumentation test=InstrumentationRegistry.getInstrumentation();
        Context context=test.getTargetContext();
        String source=PublicStore.SITE+"/uma-navigation-fixture-126/";
        String destination=PublicStore.SITE+"/contacto/";
        File directory=new File(context.getFilesDir(),"mobile-public-pages");
        directory.mkdirs();
        File archive=new File(directory,PublicStore.key("es "+MobilePages.path(source))+".mht");
        assertFalse("The isolated fixture must not replace an existing archive",archive.exists());
        Files.write(archive.toPath(),("MIME-Version: 1.0\r\nContent-Type: text/html; charset=UTF-8\r\nContent-Location: "+source+"\r\n\r\n<html><body><a href=\""+destination+"\">Contacto</a></body></html>").getBytes(StandardCharsets.UTF_8));
        AtomicReference<String> opened=new AtomicReference<>();
        AtomicInteger errors=new AtomicInteger();
        AtomicReference<MobilePages> holder=new AtomicReference<>();
        try{
            test.runOnMainSync(()->{
                MobilePages pages=new MobilePages(context,new MobilePages.Host(){
                    public void external(Uri uri){}
                    public void unavailable(String url){errors.incrementAndGet();}
                    public void openSaved(String url){opened.set(url);}
                    public void visited(String url,String language){}
                    public void visible(String url){}
                    public boolean canArchive(String url,String language){return false;}
                    public void notices(){}
                    public void storage(){}
                    public boolean connected(){return false;}
                    public boolean awaitingReveal(){return false;}
                });
                holder.set(pages);
                assertTrue(pages.showSaved(source,"es"));
                WebResourceRequest click=new WebResourceRequest(){
                    public Uri getUrl(){return Uri.parse(destination);}
                    public boolean isForMainFrame(){return true;}
                    public boolean isRedirect(){return false;}
                    public boolean hasGesture(){return true;}
                    public String getMethod(){return "GET";}
                    public Map<String,String> getRequestHeaders(){return Collections.emptyMap();}
                };
                assertTrue(pages.saved.getWebViewClient().shouldOverrideUrlLoading(pages.saved,click));
            });
            assertEquals("A saved link remains navigable during fallback",destination,opened.get());
            assertEquals("An intentional navigation is not a live-page failure",0,errors.get());
        }finally{
            test.runOnMainSync(()->{if(holder.get()!=null)holder.get().close();});
            Files.deleteIfExists(archive.toPath());
        }
    }
}
