package com.unmillondeanuncios.app;

import android.content.Context;
import android.graphics.BitmapFactory;
import androidx.test.platform.app.InstrumentationRegistry;
import org.json.JSONArray;
import org.json.JSONObject;
import org.jsoup.Jsoup;
import org.jsoup.nodes.Document;
import org.junit.Test;
import java.io.InputStream;
import java.nio.charset.StandardCharsets;
import java.util.Collections;
import static org.junit.Assert.*;

public class Release123Test {
    private final Context ctx=InstrumentationRegistry.getInstrumentation().getTargetContext();
    private String arg(String name){return InstrumentationRegistry.getArguments().getString(name,"");}
    @Test public void publicDesignSurvivesRestart() throws Exception {
        OfflineAssets assets=new OfflineAssets(ctx);
        String path="/verificacion-visual-android/", image=arg("image"), css=arg("css"), version=arg("revision");
        assertTrue("Recurso publicado",image.startsWith(PublicStore.SITE+"/wp-content/"));
        if(!arg("offline").equals("yes")){
            Document html=Jsoup.parse("<html><head></head><body><main></main></body></html>",PublicStore.SITE+path);
            html.head().appendElement("link").attr("rel","stylesheet").attr("href",css);
            html.head().appendElement("style").appendChild(new org.jsoup.nodes.DataNode(".uma-revision-"+version+"{color:#123456}"));
            html.selectFirst("main").appendElement("img").attr("src",image);
            assertTrue("Descarga de imagen y estilo",assets.refresh(html,path,"es",version));
            // Instrumentation ends its process abruptly. Wait for the preferences writer as a normal activity stop does.
            assertTrue(ctx.getSharedPreferences("wp-design-v1",Context.MODE_PRIVATE).edit().commit());
        }else{
            android.net.ConnectivityManager manager=ctx.getSystemService(android.net.ConnectivityManager.class);
            assertNull("Comprobación con la red desconectada",manager.getActiveNetwork());
        }
        String cached=assets.style(path,"es");
        assertTrue("Hoja persistente",cached.startsWith("design/"));
        try(InputStream style=assets.open(cached.substring(7))){
            String text=new String(SectionCache.bytes(style,6500000),StandardCharsets.UTF_8);
            assertTrue("Reglas reales de WordPress",text.length()>250);
            assertTrue("Revisión "+version+" en "+cached,text.contains(".uma-revision-"+version));
        }
        String photo=assets.image(image);
        assertTrue("Fotografía persistente",photo.startsWith("design/"));
        try(InputStream data=assets.open(photo.substring(7))){
            BitmapFactory.Options o=new BitmapFactory.Options();o.inJustDecodeBounds=true;
            BitmapFactory.decodeStream(data,null,o);assertTrue(o.outWidth>0&&o.outHeight>0);
        }
    }
    @Test public void accountNoticeReads() throws Exception {
        String tag=arg("tag");assertTrue(tag.startsWith("uma-lab-"));
        AccountStore account=new AccountStore(ctx);account.sync();
        assertEquals("info+android120qa@unmillondeanuncios.online",account.view().getJSONObject("profile").getString("email"));
        account.receive(Collections.singletonMap("audience","public"),tag,"Aviso de prueba","Ensayo de lectura",PublicStore.SITE+"/");
        if(arg("direction").equals("send"))account.markRead(tag);
        account.sync();JSONArray notices=account.view().getJSONArray("notices");
        for(int i=0;i<notices.length();i++){
            JSONObject item=notices.getJSONObject(i);
            if(tag.equals(item.getString("id"))){assertTrue("Lectura recibida",item.getBoolean("read"));return;}
        }
        fail("Aviso ausente");
    }
}
