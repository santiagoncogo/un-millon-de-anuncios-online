package com.unmillondeanuncios.app;

import android.app.Activity;
import android.app.Instrumentation;
import android.content.Context;
import android.content.Intent;
import android.content.pm.ResolveInfo;
import android.net.Uri;
import android.os.SystemClock;
import android.view.View;
import android.view.ViewGroup;
import android.webkit.WebView;
import androidx.test.platform.app.InstrumentationRegistry;
import org.json.JSONObject;
import org.junit.Test;
import java.net.HttpURLConnection;
import java.nio.charset.StandardCharsets;
import java.util.concurrent.atomic.AtomicReference;
import static org.junit.Assert.*;

public final class Release124Test {
    private final Instrumentation test=InstrumentationRegistry.getInstrumentation();
    private final Context context=test.getTargetContext();

    private String visibleUrl(View view){
        if(view instanceof WebView page && page.isShown())return page.getUrl();
        if(view instanceof ViewGroup group)for(int i=0;i<group.getChildCount();i++){
            String url=visibleUrl(group.getChildAt(i));
            if(url!=null)return url;
        }
        return null;
    }
    @Test public void verifiedLinkOpensRequestedPage(){
        Uri target=Uri.parse(PublicStore.SITE+"/contacto/");
        Intent link=new Intent(Intent.ACTION_VIEW,target).addCategory(Intent.CATEGORY_BROWSABLE).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
        String owner="";
        long until=SystemClock.elapsedRealtime()+90000;
        do{
            ResolveInfo resolved=context.getPackageManager().resolveActivity(link,android.content.pm.PackageManager.MATCH_DEFAULT_ONLY);
            owner=resolved==null?"":resolved.activityInfo.packageName;
            if(context.getPackageName().equals(owner))break;
            SystemClock.sleep(1000);
        }while(SystemClock.elapsedRealtime()<until);
        assertEquals("Android debe resolver el enlace del dominio",context.getPackageName(),owner);
        Activity app=test.startActivitySync(link);
        try{
            AtomicReference<String> current=new AtomicReference<>();
            until=SystemClock.elapsedRealtime()+90000;
            do{
                test.runOnMainSync(()->current.set(visibleUrl(app.findViewById(android.R.id.content))));
                if(target.toString().equals(current.get()))return;
                SystemClock.sleep(400);
            }while(SystemClock.elapsedRealtime()<until);
            fail("La vista de la aplicación no llegó a la dirección de contacto");
        }finally{test.runOnMainSync(app::finish);}
    }
    @Test public void foregroundDownloadsWordPressRevision()throws Exception{
        SectionCache cache=new SectionCache(context);
        String oldRevision=cache.meta.getString("revision-es","");
        HttpURLConnection request=PublicStore.connect(PublicStore.SITE+"/wp-json/uma-offline/v1/version?check="+System.currentTimeMillis());
        JSONObject server;
        try{assertEquals(200,request.getResponseCode());server=new JSONObject(new String(SectionCache.bytes(request.getInputStream(),8192),StandardCharsets.UTF_8));}
        finally{request.disconnect();}
        String revision=server.getString("revision");
        assertFalse("El ensayo requiere una instalación nueva o un cambio real en WordPress",revision.equals(oldRevision));
        Activity app=test.startActivitySync(context.getPackageManager().getLaunchIntentForPackage(context.getPackageName()));
        try{
            long until=SystemClock.elapsedRealtime()+540000;
            while(!revision.equals(cache.meta.getString("revision-es",""))&&SystemClock.elapsedRealtime()<until)SystemClock.sleep(1500);
            assertEquals("Revisión descargada automáticamente",revision,cache.meta.getString("revision-es",""));
            assertEquals(server.getLong("probe"),cache.meta.getLong("probe-es",-1));
            assertTrue("Portada guardada",cache.get("/","es").length()>20);
        }finally{test.runOnMainSync(app::finish);}
    }
}
