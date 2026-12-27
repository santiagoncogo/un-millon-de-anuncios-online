package com.unmillondeanuncios.app

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import com.google.firebase.messaging.FirebaseMessaging
import com.google.firebase.messaging.FirebaseMessagingService
import com.google.firebase.messaging.RemoteMessage
import org.json.JSONObject
import java.net.URL
import javax.net.ssl.HttpsURLConnection
import java.util.concurrent.Executors

/** Public publication alerts only. Private account notices stay in the authenticated API. */
object UmaPush {
    private const val channel = "uma_public_updates"
    private const val original = "com.unmillondeanuncios.app"
    private val executor = Executors.newSingleThreadExecutor()
    private fun prefs(c: Context) = c.getSharedPreferences("uma_push_preferences", Context.MODE_PRIVATE)
    fun enabled(c: Context) = c.packageName == original && prefs(c).getBoolean("public_opt_in", false)
    fun allowed(c: Context): Boolean = c.getSystemService(NotificationManager::class.java).areNotificationsEnabled() &&
        (Build.VERSION.SDK_INT < 33 || c.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED)
    fun createChannel(c: Context) {
        if (Build.VERSION.SDK_INT >= 26) c.getSystemService(NotificationManager::class.java)
            .createNotificationChannel(NotificationChannel(channel,"Nuevas publicaciones UMA",NotificationManager.IMPORTANCE_DEFAULT))
    }
    fun register(c: Context, token: String, done: (Boolean) -> Unit = {}) {
        if (!enabled(c) || !allowed(c) || token.length !in 30..4096) { done(false); return }
        executor.execute {
            var conn: HttpsURLConnection? = null
            try {
                if (!enabled(c) || !allowed(c)) { done(false); return@execute }
                conn = URL("https://unmillondeanuncios.online/wp-json/uma-fcm/v1/token").openConnection() as HttpsURLConnection
                conn.requestMethod = "POST"
                conn.instanceFollowRedirects = false
                conn.connectTimeout = 12000
                conn.readTimeout = 12000
                conn.doOutput = true
                conn.setRequestProperty("Content-Type","application/json")
                conn.setRequestProperty("Cache-Control","no-store")
                // No cookies, bearer, email or user identifier: public announcements only.
                conn.outputStream.use { it.write(JSONObject().put("token",token).toString().toByteArray(Charsets.UTF_8)) }
                val ok = conn.responseCode in 200..299
                val confirmed = ok && conn.inputStream.use { stream ->
                    val bytes = ByteArray(4096)
                    val n = stream.read(bytes)
                    n > 0 && JSONObject(String(bytes,0,n,Charsets.UTF_8)).optBoolean("success",false)
                }
                done(confirmed)
            } catch (_: Exception) { done(false) } finally { conn?.disconnect() }
        }
    }
    fun optIn(c: Context, done: (Boolean) -> Unit) {
        if (c.packageName != original || !allowed(c)) { done(false); return }
        try {
            createChannel(c)
            prefs(c).edit().putBoolean("public_opt_in",true).apply()
            val f = FirebaseMessaging.getInstance()
            f.isAutoInitEnabled = true
            f.token.addOnSuccessListener { register(c,it,done) }.addOnFailureListener { done(false) }
        } catch (_: Exception) { done(false) }
    }
    fun disable(c: Context, done: (Boolean) -> Unit) {
        if (c.packageName != original) { done(false); return }
        prefs(c).edit().putBoolean("public_opt_in",false).apply()
        try {
            val f = FirebaseMessaging.getInstance()
            f.isAutoInitEnabled = false
            f.deleteToken().addOnSuccessListener { done(true) }.addOnFailureListener { done(false) }
        } catch (_: Exception) { done(false) }
    }
    fun show(c: Context) {
        if (!enabled(c) || !allowed(c)) return
        createChannel(c)
        val intent = c.packageManager.getLaunchIntentForPackage(c.packageName) ?: Intent(c,MainActivity::class.java)
        val pending = PendingIntent.getActivity(c,152,intent,PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(c,channel) else Notification.Builder(c)
        c.getSystemService(NotificationManager::class.java).notify(153,builder.setSmallIcon(android.R.drawable.ic_dialog_info)
            .setContentTitle("Un Millón de Anuncios").setContentText("Hay novedades en UMA. Abre la aplicación para verlas.")
            .setAutoCancel(true).setContentIntent(pending).build())
    }
}
class UmaMessagingService: FirebaseMessagingService(){
    override fun onNewToken(token: String) { UmaPush.register(applicationContext,token) }
    override fun onMessageReceived(message: RemoteMessage) { UmaPush.show(applicationContext) }
}
