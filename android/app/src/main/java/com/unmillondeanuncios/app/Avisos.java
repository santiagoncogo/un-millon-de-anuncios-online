package com.unmillondeanuncios.app;

import android.app.*;
import android.content.*;
import android.os.Build;
import com.google.firebase.messaging.FirebaseMessaging;
import com.google.firebase.messaging.FirebaseMessagingService;
import com.google.firebase.messaging.RemoteMessage;
import org.json.JSONObject;
import java.io.*;
import java.net.HttpURLConnection;
import java.nio.charset.StandardCharsets;
import java.util.Map;
import java.util.concurrent.Executors;
import java.util.concurrent.ExecutorService;

public final class Avisos extends FirebaseMessagingService {
    static final String CHANNEL = "anuncios";
    private static final ExecutorService worker = Executors.newSingleThreadExecutor();
    static SharedPreferences prefs(Context c) { return c.getSharedPreferences("avisos", MODE_PRIVATE); }
    static boolean permitted(Context c) {
        NotificationManager manager=c.getSystemService(NotificationManager.class);
        if(!manager.areNotificationsEnabled())return false;
        if(Build.VERSION.SDK_INT>=26){
            NotificationChannel channel=manager.getNotificationChannel(CHANNEL);
            return channel==null || channel.getImportance()!=NotificationManager.IMPORTANCE_NONE;
        }
        return true;
    }
    static void channel(Context c) {
        if (Build.VERSION.SDK_INT >= 26) c.getSystemService(NotificationManager.class)
            .createNotificationChannel(new NotificationChannel(CHANNEL,"Anuncios",NotificationManager.IMPORTANCE_DEFAULT));
    }
    static void enable(Context c,boolean enabled) {
        prefs(c).edit().putBoolean("enabled",enabled).remove("registered").apply();
        FirebaseMessaging.getInstance().setAutoInitEnabled(enabled);
        if(enabled) retry(c); else FirebaseMessaging.getInstance().deleteToken();
    }
    static void retry(Context c) {
        if(!prefs(c).getBoolean("enabled",false) || !permitted(c)) return;
        FirebaseMessaging.getInstance().getToken().addOnSuccessListener(t -> register(c,t));
    }
    private static void register(Context c,String token) {
        worker.execute(()->{
            SharedPreferences p=prefs(c);
            if(!p.getBoolean("enabled",false) || !permitted(c)) return;
            String digest=PublicStore.key(token);
            if(digest.equals(p.getString("registered",""))) return;
            HttpURLConnection conn=null;
            try {
                conn=PublicStore.connect(PublicStore.SITE+"/wp-json/uma-fcm/v1/token");
                conn.setRequestMethod("POST");conn.setDoOutput(true);conn.setRequestProperty("Content-Type","application/json");
                try(OutputStream out=conn.getOutputStream()){out.write(new JSONObject().put("token",token).toString().getBytes(StandardCharsets.UTF_8));}
                if(conn.getResponseCode()!=200) return;
                String line;
                try(BufferedReader in=new BufferedReader(new InputStreamReader(conn.getInputStream(),StandardCharsets.UTF_8))){line=in.readLine();}
                if(line!=null && new JSONObject(line).optBoolean("success") && p.getBoolean("enabled",false))
                    p.edit().putString("registered",digest).apply();
            }catch(Exception ignored){/* Retry on reconnection or the next launch. */}
            finally{if(conn!=null)conn.disconnect();}
        });
    }
    @Override public void onNewToken(String token){register(this,token);}
    @Override public void onMessageReceived(RemoteMessage msg) {
        if(!prefs(this).getBoolean("enabled",false) || !permitted(this))return;
        channel(this);
        Map<String,String> d=msg.getData();
        RemoteMessage.Notification n=msg.getNotification();
        String title=d.get("title"),body=d.get("body"),url=d.get("url");
        if(title==null && n!=null)title=n.getTitle();if(body==null && n!=null)body=n.getBody();
        if(title==null && body==null)return;
        String tag=d.get("tag");if(tag==null || tag.isEmpty())tag=msg.getMessageId();
        if(tag==null)tag=PublicStore.key(String.valueOf(title)+body+url);
        AccountStore store=new AccountStore(this);
        String recipient=d.get("user_id");
        if(recipient!=null && !"0".equals(recipient)){
            JSONObject profile=store.view().optJSONObject("profile");
            if(profile==null||!recipient.equals(profile.optString("id")))return;
        }
        store.receive(d,tag,title,body,url);
        Intent open=new Intent(this,MainActivity.class).setAction("com.unmillondeanuncios.app.AVISO")
            .setData(new android.net.Uri.Builder().scheme("uma-aviso").authority("item").appendPath(tag).build());
        if(PublicStore.siteUrl(url))open.putExtra("umaUrl",url);
        PendingIntent tap=PendingIntent.getActivity(this,0,open,PendingIntent.FLAG_UPDATE_CURRENT|PendingIntent.FLAG_IMMUTABLE);
        Notification.Builder b=Build.VERSION.SDK_INT>=26 ? new Notification.Builder(this,CHANNEL) : new Notification.Builder(this);
        b.setSmallIcon(R.drawable.uma_notification).setContentTitle(title==null?"Un Millón de Anuncios":title)
          .setContentText(body).setStyle(new Notification.BigTextStyle().bigText(body)).setAutoCancel(true)
          .setOnlyAlertOnce(true).setContentIntent(tap);
        getSystemService(NotificationManager.class).notify(tag,1,b.build());
        String receipt=d.get("uma_test_receipt");
        if(receipt!=null && receipt.matches("[0-9a-f]{64}")){
            HttpURLConnection c=null;
            try{
                c=PublicStore.connect(PublicStore.SITE+"/wp-json/uma-fcm/v1/receipt");
                c.setRequestMethod("POST");c.setDoOutput(true);c.setRequestProperty("Content-Type","application/json");
                try(OutputStream out=c.getOutputStream()){out.write(new JSONObject().put("receipt",receipt).toString().getBytes(StandardCharsets.UTF_8));}
                c.getResponseCode();
            }catch(Exception ignored){}finally{if(c!=null)c.disconnect();}
        }
    }
}
