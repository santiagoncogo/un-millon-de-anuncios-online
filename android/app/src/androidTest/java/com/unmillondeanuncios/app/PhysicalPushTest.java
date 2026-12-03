package com.unmillondeanuncios.app;

import android.Manifest;
import android.app.Activity;
import android.app.Instrumentation;
import android.app.Notification;
import android.app.NotificationManager;
import android.content.Context;
import android.content.Intent;
import android.os.Build;
import android.os.SystemClock;
import android.service.notification.StatusBarNotification;
import androidx.test.ext.junit.runners.AndroidJUnit4;
import androidx.test.platform.app.InstrumentationRegistry;
import com.google.android.gms.tasks.Tasks;
import com.google.firebase.messaging.FirebaseMessaging;
import org.junit.Test;
import org.junit.runner.RunWith;
import java.io.BufferedReader;
import java.io.InputStreamReader;
import java.util.concurrent.TimeUnit;
import static org.junit.Assert.*;

/** Requires an external FCM sender and an isolated test-only topic; never targets a client. */
@RunWith(AndroidJUnit4.class)
public final class PhysicalPushTest {
    private String shell(Instrumentation test,String command)throws Exception{
        try(android.os.ParcelFileDescriptor descriptor=test.getUiAutomation().executeShellCommand(command);
            BufferedReader r=new BufferedReader(new InputStreamReader(new android.os.ParcelFileDescriptor.AutoCloseInputStream(descriptor)))){
            String line=r.readLine();return line==null?"":line.trim();
        }
    }
    @Test public void physicalAirplaneNavigation()throws Exception{
        Instrumentation test=InstrumentationRegistry.getInstrumentation();
        boolean prior="1".equals(shell(test,"settings get global airplane_mode_on"));
        boolean wifi="1".equals(shell(test,"settings get global wifi_on"));
        boolean mobile=!"0".equals(shell(test,"settings get global mobile_data"));
        try{
            shell(test,"cmd connectivity airplane-mode enable");shell(test,"svc wifi disable");shell(test,"svc data disable");
            android.net.ConnectivityManager cm=test.getTargetContext().getSystemService(android.net.ConnectivityManager.class);
            long limit=SystemClock.elapsedRealtime()+18000;
            while(cm.getActiveNetwork()!=null && SystemClock.elapsedRealtime()<limit)SystemClock.sleep(350);
            org.junit.Assume.assumeTrue("El laboratorio mantiene una red obligatoria",cm.getActiveNetwork()==null);
            new OfflineAcceptanceTest().allEightSectionsMenusAndArabicInAirplaneMode();
        }finally{
            shell(test,"cmd connectivity airplane-mode "+(prior?"enable":"disable"));
            shell(test,"svc wifi "+(wifi?"enable":"disable"));shell(test,"svc data "+(mobile?"enable":"disable"));
        }
    }
    private void checkDelivery(Context context, String topic) throws Exception {
        FirebaseMessaging messaging = FirebaseMessaging.getInstance();
        Tasks.await(messaging.subscribeToTopic(topic), 75, TimeUnit.SECONDS);
        NotificationManager manager = context.getSystemService(NotificationManager.class);
        try {
            long deadline = SystemClock.elapsedRealtime() + 100_000;
            do {
                for (StatusBarNotification item : manager.getActiveNotifications()) {
                    if (!topic.equals(item.getTag())) continue;
                    Notification notice = item.getNotification();
                    assertEquals(context.getPackageName(), item.getPackageName());
                    assertEquals("Prueba de entrega UMA", notice.extras.getString(Notification.EXTRA_TITLE));
                    assertNotNull("Debe abrir la aplicación", notice.contentIntent);
                    boolean stored=false;
                    org.json.JSONArray notices=new AccountStore(context).view().getJSONArray("notices");
                    for(int i=0;i<notices.length();i++)stored|=topic.equals(notices.getJSONObject(i).optString("id"));
                    assertTrue("Aviso disponible en el historial local",stored);
                    if (Build.VERSION.SDK_INT >= 26) assertEquals(Avisos.CHANNEL, notice.getChannelId());
                    manager.cancel(item.getTag(), item.getId());
                    return;
                }
                SystemClock.sleep(600);
            } while (SystemClock.elapsedRealtime() < deadline);
            fail("Android no mostró el aviso de esta prueba");
        } finally {
            Tasks.await(messaging.unsubscribeFromTopic(topic), 35, TimeUnit.SECONDS);
        }
    }

    @Test public void firebaseShowsNotificationsInForegroundAndBackground() throws Exception {
        Instrumentation test = InstrumentationRegistry.getInstrumentation();
        Context app = test.getTargetContext();
        String prefix = InstrumentationRegistry.getArguments().getString("umaTopic");
        if (prefix == null) {
            try (BufferedReader reader = new BufferedReader(new InputStreamReader(
                    test.getContext().getAssets().open("uma-lab-topic.txt"), java.nio.charset.StandardCharsets.UTF_8))) {
                prefix = reader.readLine();
            }
        }
        assertTrue("Se requiere un destino de laboratorio individual", prefix != null && prefix.matches("uma-lab-[0-9a-f]{32}"));
        if (Build.VERSION.SDK_INT >= 33)
            test.getUiAutomation().grantRuntimePermission(app.getPackageName(), Manifest.permission.POST_NOTIFICATIONS);
        Intent launch = app.getPackageManager().getLaunchIntentForPackage(app.getPackageName());
        assertNotNull(launch);
        launch.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
        Activity activity = test.startActivitySync(launch);
        try {
            Avisos.channel(app);
            Avisos.enable(app, true);
            long deadline = SystemClock.elapsedRealtime() + 80_000;
            while (!Avisos.prefs(app).contains("registered") && SystemClock.elapsedRealtime() < deadline)
                SystemClock.sleep(500);
            assertTrue("WordPress debe confirmar el registro del teléfono", Avisos.prefs(app).contains("registered"));
            checkDelivery(app, prefix + "-fg");
            test.runOnMainSync(() -> assertTrue("La aplicación debe pasar al fondo", activity.moveTaskToBack(true)));
            checkDelivery(app, prefix + "-bg");
        } finally {
            Avisos.enable(app, false);
            test.runOnMainSync(activity::finish);
        }
    }

    @Test public void firebaseWhenLockedAndAfterClosingActivity() throws Exception {
        Instrumentation test = InstrumentationRegistry.getInstrumentation();
        String topic = InstrumentationRegistry.getArguments().getString("extendedTopic");
        org.junit.Assume.assumeTrue("Ensayo en dispositivo dedicado", topic != null);
        assertTrue(topic.matches("uma-lab-[0-9a-f]{32}"));
        Context app = test.getTargetContext();
        if (Build.VERSION.SDK_INT >= 33)
            test.getUiAutomation().grantRuntimePermission(app.getPackageName(), Manifest.permission.POST_NOTIFICATIONS);
        Activity activity = test.startActivitySync(app.getPackageManager().getLaunchIntentForPackage(app.getPackageName())
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK));
        boolean lockDisabled = "true".equals(shell(test, "locksettings get-disabled"));
        try {
            if (lockDisabled) shell(test, "locksettings set-disabled false");
            Avisos.channel(app);
            Avisos.enable(app, true);
            shell(test, "input keyevent KEYCODE_SLEEP");
            android.app.KeyguardManager guard = app.getSystemService(android.app.KeyguardManager.class);
            long end = SystemClock.elapsedRealtime() + 15000;
            while (!guard.isKeyguardLocked() && SystemClock.elapsedRealtime() < end) SystemClock.sleep(250);
            assertTrue("Android debe confirmar la pantalla bloqueada", guard.isKeyguardLocked());
            checkDelivery(app, topic + "-locked");
            shell(test, "input keyevent KEYCODE_WAKEUP");
            shell(test, "wm dismiss-keyguard");
            test.runOnMainSync(activity::finishAndRemoveTask);
            test.waitForIdleSync();
            end = SystemClock.elapsedRealtime() + 10000;
            while (!activity.isDestroyed() && SystemClock.elapsedRealtime() < end) SystemClock.sleep(250);
            assertTrue("La actividad debe estar cerrada", activity.isDestroyed());
            checkDelivery(app, topic + "-closed");
        } finally {
            shell(test, "input keyevent KEYCODE_WAKEUP");
            shell(test, "wm dismiss-keyguard");
            if (lockDisabled) shell(test, "locksettings set-disabled true");
            Avisos.enable(app, false);
            if (!activity.isDestroyed()) test.runOnMainSync(activity::finish);
        }
    }
}
