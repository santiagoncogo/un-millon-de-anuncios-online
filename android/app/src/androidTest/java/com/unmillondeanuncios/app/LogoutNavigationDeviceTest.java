package com.unmillondeanuncios.app;

import android.app.Instrumentation;
import android.net.Uri;
import android.os.Build;
import android.webkit.WebResourceRequest;
import androidx.test.platform.app.InstrumentationRegistry;
import org.junit.Test;
import java.util.Collections;
import java.util.Map;
import java.util.concurrent.atomic.AtomicInteger;
import static org.junit.Assert.*;
import static org.junit.Assume.assumeTrue;

/** Verifies the real navigation callback without opening a URL or touching a real session. */
public final class LogoutNavigationDeviceTest{
    private static WebResourceRequest request(String url,boolean gesture){return new WebResourceRequest(){
        public Uri getUrl(){return Uri.parse(url);}
        public boolean isForMainFrame(){return true;}
        public boolean isRedirect(){return false;}
        public boolean hasGesture(){return gesture;}
        public String getMethod(){return "GET";}
        public Map<String,String> getRequestHeaders(){return Collections.emptyMap();}
    };}
    @Test public void aUserLogoutLocksTheLocalIdentityBeforeWordPressRedirects()throws Exception{
        assumeTrue("Reading the WebViewClient requires API 26",Build.VERSION.SDK_INT>=26);
        Instrumentation test=InstrumentationRegistry.getInstrumentation();AtomicInteger logouts=new AtomicInteger();
        test.runOnMainSync(()->{
            MobilePages pages=new MobilePages(test.getTargetContext(),new MobilePages.Host(){
                public void external(Uri uri){}
                public void unavailable(String url){}
                public void openSaved(String url){}
                public void visited(String url,String language){}
                public void visible(String url){}
                public boolean canArchive(String url,String language){return false;}
                public void notices(){}
                public void storage(){}
                public void logout(){logouts.incrementAndGet();}
                public boolean connected(){return true;}
                public boolean awaitingReveal(){return false;}
            });
            try{
                pages.initLive();
                String logout=PublicStore.SITE+"/wp-login.php?action=logout&_wpnonce=synthetic";
                assertFalse(pages.live.getWebViewClient().shouldOverrideUrlLoading(pages.live,request(logout,false)));
                assertEquals("An automatic URL is not an explicit user logout",0,logouts.get());
                assertFalse(pages.live.getWebViewClient().shouldOverrideUrlLoading(pages.live,request(PublicStore.SITE+"/wp-login.php?action=login",true)));
                assertEquals(0,logouts.get());
                assertFalse("The legitimate WordPress navigation continues",pages.live.getWebViewClient().shouldOverrideUrlLoading(pages.live,request(logout,true)));
                assertEquals("The local account is notified before a redirect can hide the logout URL",1,logouts.get());
            }finally{pages.close();}
        });
    }
}
