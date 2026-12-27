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
import android.provider.Settings
import com.google.firebase.messaging.FirebaseMessaging
import com.google.firebase.messaging.FirebaseMessagingService
import com.google.firebase.messaging.RemoteMessage
import org.json.JSONObject
import java.net.URL
import javax.net.ssl.HttpsURLConnection
import java.util.concurrent.Executors

/** Public alerts only. Account notices remain in the authenticated API. */
object UmaPush {
    private const val channel = "uma_public_updates"
    private const val original = "com.unmillondeanuncios.app"
    private const val api = "https://unmillondeanuncios.online/wp-json/"
    private val executor = Executors.newSingleThreadExecutor()
    // SharedPreferences.getInstance() uses the legacy Flutter store, including the language selected before the update.
    fun copyFor(c: Context, slot: Int): String {
        val locale = runCatching { c.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
            .getString("flutter.uma.native.lang","es") }.getOrDefault("es")
        val labels = when (locale) {
            "fr" -> listOf("Nouvelles annonces UMA","Test de notification UMA.","Du nouveau sur UMA. Ouvrez l’application pour en savoir plus.","Notifications UMA","Vous avez de nouvelles notifications. Ouvrez UMA pour les consulter.")
            "en" -> listOf("New UMA listings","UMA test notification.","There are updates on UMA. Open the app to view them.","UMA alerts","You have new alerts. Open UMA to view them.")
            "pt" -> listOf("Novos anúncios da UMA","Notificação de teste da UMA.","Há novidades na UMA. Abra a aplicação para ver.","Avisos da UMA","Tem novos avisos. Abra a UMA para os consultar.")
            "zh" -> listOf("UMA 新发布信息","UMA 测试通知。","UMA 有新动态，打开应用即可查看。","UMA 通知","您有新通知，请打开 UMA 查看。")
            "ar" -> listOf("إعلانات UMA الجديدة","إشعار تجريبي من UMA.","هناك مستجدات في UMA. افتح التطبيق للاطلاع عليها.","إشعارات UMA","لديك إشعارات جديدة. افتح UMA للاطلاع عليها.")
            else -> listOf("Nuevas publicaciones UMA","Prueba de notificación UMA.","Hay novedades en UMA. Abre la aplicación para verlas.","Avisos de UMA","Tienes nuevos avisos. Abre UMA para consultarlos.")
        }
        return labels[slot]
    }
    private fun prefs(c: Context) = c.getSharedPreferences("uma_push_preferences", Context.MODE_PRIVATE)
    private fun manager(c: Context) = c.getSystemService(NotificationManager::class.java)
    fun enabled(c: Context) = c.packageName == original && prefs(c).getBoolean("public_opt_in", false)
    private fun permission(c: Context) = manager(c).areNotificationsEnabled() &&
        (Build.VERSION.SDK_INT < 33 || c.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED)
    fun createChannel(c: Context) {
        if (Build.VERSION.SDK_INT >= 26) manager(c)
            .createNotificationChannel(NotificationChannel(channel,copyFor(c,0),NotificationManager.IMPORTANCE_DEFAULT))
    }
    private fun channelAllowed(c: Context): Boolean {
        createChannel(c)
        return Build.VERSION.SDK_INT < 26 || manager(c).getNotificationChannel(channel)?.importance != NotificationManager.IMPORTANCE_NONE
    }
    fun allowed(c: Context) = permission(c) && channelAllowed(c)
    fun diagnostics(c: Context): Map<String,Any> = mapOf(
        "enabled" to enabled(c), "permission" to permission(c), "channel" to channelAllowed(c),
        "registered" to prefs(c).getLong("registered_at",0),
        "lastReceived" to prefs(c).getLong("last_received",0),
        "lastResult" to (prefs(c).getString("last_result","") ?: "")
    )
    private fun post(path:String, body:JSONObject): JSONObject? {
        var conn: HttpsURLConnection? = null
        return try {
            conn = URL(api+path).openConnection() as HttpsURLConnection
            conn.requestMethod = "POST"
            conn.instanceFollowRedirects = false
            conn.connectTimeout = 12000
            conn.readTimeout = 12000
            conn.doOutput = true
            conn.setRequestProperty("Content-Type","application/json")
            conn.setRequestProperty("Cache-Control","no-store")
            conn.setRequestProperty("User-Agent","UMA-Android/2.0.14")
            conn.outputStream.use { it.write(body.toString().toByteArray(Charsets.UTF_8)) }
            if(conn.responseCode !in 200..299) null else conn.inputStream.use { stream ->
                val bytes = stream.readNBytesCompat(8192)
                JSONObject(String(bytes,Charsets.UTF_8))
            }
        } catch (_: Exception) { null } finally { conn?.disconnect() }
    }
    private fun java.io.InputStream.readNBytesCompat(limit:Int): ByteArray {
        val result = java.io.ByteArrayOutputStream()
        val buffer = ByteArray(1024)
        while(result.size() < limit) {
            val n = read(buffer,0,minOf(buffer.size,limit-result.size()))
            if(n < 0) break
            result.write(buffer,0,n)
        }
        require(result.size() < limit)
        return result.toByteArray()
    }
    fun register(c: Context, token: String, done: (Boolean) -> Unit = {}) {
        if (!enabled(c) || !allowed(c) || token.length !in 30..4096) { done(false); return }
        executor.execute {
            if (!enabled(c) || !allowed(c)) { done(false); return@execute }
            val confirmed = post("uma-fcm/v1/token",JSONObject().put("token",token))?.optBoolean("success",false)==true
            if(enabled(c)) prefs(c).edit().putLong("registered_at",if(confirmed) System.currentTimeMillis() else 0).apply()
            done(confirmed && enabled(c))
        }
    }
    fun optIn(c: Context, done: (Boolean) -> Unit) {
        if (c.packageName != original || !allowed(c)) { done(false); return }
        try {
            prefs(c).edit().putBoolean("public_opt_in",true).apply()
            val f = FirebaseMessaging.getInstance()
            f.isAutoInitEnabled = true
            f.token.addOnSuccessListener { register(c,it,done) }.addOnFailureListener { done(false) }
        } catch (_: Exception) { done(false) }
    }
    fun disable(c: Context, done: (Boolean) -> Unit) {
        if (c.packageName != original) { done(false); return }
        prefs(c).edit().putBoolean("public_opt_in",false).remove("registered_at").apply()
        try {
            val f = FirebaseMessaging.getInstance()
            f.isAutoInitEnabled = false
            f.deleteToken().addOnSuccessListener { done(true) }.addOnFailureListener { done(false) }
        } catch (_: Exception) { done(false) }
    }
    fun settings(c: Context): Boolean {
        return try {
            createChannel(c)
            val i = if(Build.VERSION.SDK_INT >= 26) Intent(Settings.ACTION_CHANNEL_NOTIFICATION_SETTINGS)
                .putExtra(Settings.EXTRA_APP_PACKAGE,c.packageName).putExtra(Settings.EXTRA_CHANNEL_ID,channel)
            else Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS,android.net.Uri.parse("package:"+c.packageName))
            c.startActivity(i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK));true
        } catch (_: Exception) { false }
    }
    private fun show(c: Context, test:Boolean=false, target:String="/notificaciones/"): String {
        if(!enabled(c)) return "disabled"
        if(!permission(c)) return "permission"
        if(!channelAllowed(c)) return "channel"
        return try {
            val intent = c.packageManager.getLaunchIntentForPackage(c.packageName) ?: Intent(c,MainActivity::class.java)
            intent.putExtra("uma_notice_path", target)
            val pending = PendingIntent.getActivity(c,if(test) 155 else 153,intent,PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
            val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(c,channel) else Notification.Builder(c)
            manager(c).notify(if(test) 155 else 153,builder.setSmallIcon(R.drawable.uma_notification)
                .setContentTitle("Un Millón de Anuncios")
                .setContentText(copyFor(c,if(test) 1 else 2))
                .setAutoCancel(true).setContentIntent(pending).build())
            "posted"
        } catch (_: Exception) { "failed" }
    }
    fun localTest(c:Context) = show(c,true)=="posted"
    fun pair(c:Context, done:(String?) -> Unit) {
        if(!enabled(c)||!allowed(c)){done(null);return}
        try {
            FirebaseMessaging.getInstance().token.addOnSuccessListener { token ->
                register(c,token) { registered ->
                    if(!registered || !enabled(c)) { done(null); return@register }
                    executor.execute {
                        if(!enabled(c)){done(null);return@execute}
                        val code=post("uma-push-diag/v1/pair",JSONObject().put("token",token))?.optString("code","")
                        done(code?.takeIf { it.matches(Regex("[A-F0-9]{12}")) })
                    }
                }
            }.addOnFailureListener { done(null) }
        } catch (_:Exception) {done(null)}
    }
    @Synchronized fun receive(c:Context,message:RemoteMessage) {
        val directed=message.data["uma_kind"]=="device_test"
        val receipt=message.data["receipt"] ?: ""
        if(directed && !receipt.matches(Regex("[a-f0-9]{32}"))) return
        val id = message.messageId
        val previous = prefs(c).getStringSet("received_ids",emptySet()).orEmpty()
        if(id != null && previous.contains(id))return
        val status=show(c,directed,if(directed) "/notificaciones/" else message.data["url"] ?: "/notificaciones/")
        if(id != null && status=="posted") prefs(c).edit().putStringSet("received_ids",(previous.take(31)+id).toSet()).apply()
        prefs(c).edit().putLong("last_received",System.currentTimeMillis()).putString("last_result",status).apply()
        if(directed) executor.execute {
            post("uma-push-diag/v1/receipt",JSONObject().put("receipt",receipt).put("status",status))
        }
    }
}
class UmaMessagingService: FirebaseMessagingService(){
    override fun onNewToken(token: String) { UmaPush.register(applicationContext,token) }
    override fun onMessageReceived(message: RemoteMessage) { UmaPush.receive(applicationContext,message) }
}
