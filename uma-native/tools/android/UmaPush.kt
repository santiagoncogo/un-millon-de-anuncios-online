package com.unmillondeanuncios.app

import android.Manifest
import android.app.Notification
import android.app.job.JobInfo
import android.app.job.JobService
import android.app.job.JobParameters
import android.app.job.JobScheduler
import android.content.ComponentName
import android.os.Handler
import android.os.Looper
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

/** Separate consent for public and account pushes. No Flutter bearer is written to disk. */
object UmaPush {
    private const val channel = "uma_public_updates"
    private const val accountChannel = "uma_account_updates"
    private const val original = "com.unmillondeanuncios.app"
    private const val api = "https://unmillondeanuncios.online/wp-json/"
    private const val previewPath = "uma-live/v1/android-preview"
    private var accountEpoch = 0L
    private val executor = Executors.newSingleThreadExecutor()
    // SharedPreferences.getInstance() uses the legacy Flutter store, including the language selected before the update.
    private fun locale(c: Context) = runCatching { c.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
            .getString("flutter.uma.native.lang","es") }.getOrNull() ?: "es"
    private fun copyFor(c: Context, slot: Int): String {
        val labels = when (locale(c)) {
            "fr" -> listOf("Nouvelles annonces UMA","Test de notification UMA.","Notifications UMA","Messages UMA","Transport UMA","État de mes annonces")
            "en" -> listOf("New UMA listings","UMA test notification.","UMA alerts","UMA messages","UMA transport","My listing status")
            "pt" -> listOf("Novos anúncios da UMA","Notificação de teste da UMA.","Avisos da UMA","Mensagens UMA","Transporte UMA","Estado dos meus anúncios")
            "zh" -> listOf("UMA 新发布信息","UMA 测试通知。","UMA 通知","UMA 消息","UMA 交通","我的广告状态")
            "ar" -> listOf("إعلانات UMA الجديدة","إشعار تجريبي من UMA.","إشعارات UMA","رسائل UMA","النقل في UMA","حالة إعلاناتي")
            else -> listOf("Nuevas publicaciones UMA","Prueba de notificación UMA.","Avisos de UMA","Mensajes de UMA","Transporte de UMA","Estado de mis anuncios")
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
            .createNotificationChannel(NotificationChannel(channel,copyFor(c,0),NotificationManager.IMPORTANCE_HIGH))
    }
    private val categories=listOf(UmaNotice.MESSAGES,UmaNotice.TRANSPORT,UmaNotice.OWN_STATUS)
    private fun channelAllowed(c: Context, name: String=channel): Boolean {
        if(Build.VERSION.SDK_INT < 26) return true
        val system=manager(c)
        if(name==channel) createChannel(c)
        else if(name==accountChannel) {
            system.createNotificationChannel(NotificationChannel(accountChannel,copyFor(c,2),NotificationManager.IMPORTANCE_HIGH))
            val parent=system.getNotificationChannel(accountChannel) ?: return false
            if(parent.importance<=NotificationManager.IMPORTANCE_NONE)return false
            // Never clone an opt-in, reset a muted category, or increase its importance.
            for((i,id) in categories.withIndex()){
                if(system.getNotificationChannel(id)==null){
                    system.createNotificationChannel(NotificationChannel(id,copyFor(c,i+3),minOf(parent.importance,NotificationManager.IMPORTANCE_HIGH)))
                }
            }
        } else return false
        return (system.getNotificationChannel(name)?.importance ?: 0)>NotificationManager.IMPORTANCE_NONE
    }
    private fun deliveryChannel(c:Context,data:Map<*,*>,personal:Boolean):String {
        val parent=if(personal)accountChannel else channel
        if(!channelAllowed(c,parent))return ""
        if(!personal || Build.VERSION.SDK_INT<26)return parent
        val system=manager(c)
        val child=UmaNotice.category(data)
        val level=system.getNotificationChannel(parent)?.importance ?: 0
        val childLevel=if(child.isEmpty())level else system.getNotificationChannel(child)?.importance ?: 0
        return UmaNotice.resolveChannel(parent,level,child,childLevel)
    }
    private fun high(c:Context,id:String):Boolean = channelAllowed(c,id) &&
        (Build.VERSION.SDK_INT<26 || (manager(c).getNotificationChannel(id)?.importance ?: 0)>=NotificationManager.IMPORTANCE_HIGH)
    fun allowed(c: Context) = permission(c) && channelAllowed(c)
    fun diagnostics(c: Context): Map<String,Any> = mapOf(
        "choiceMade" to (c.packageName!=original || prefs(c).contains("public_opt_in")),
        "high" to high(c,channel), "privateHigh" to high(c,accountChannel),
        "pending" to prefs(c).getBoolean("registration_pending",false),
        "enabled" to enabled(c), "permission" to permission(c), "channel" to channelAllowed(c),
        "privateEnabled" to privateEnabled(c),
        "privateRegistered" to (privateEnabled(c) && verified(c) && channelAllowed(c, accountChannel) && permission(c)),
        "registered" to prefs(c).getLong("registered_at",0),
        "lastReceived" to prefs(c).getLong("last_received",0),
        "lastResult" to (prefs(c).getString("last_result","") ?: "")
    )
    private fun post(path:String, body:JSONObject, bearer:String?=null): JSONObject? {
        var conn: HttpsURLConnection? = null
        return try {
            conn = URL(api+path).openConnection() as HttpsURLConnection
            conn.requestMethod = "POST"
            conn.instanceFollowRedirects = false
            conn.connectTimeout = if (path=="uma-live/v1/receipt" || path==previewPath) 3000 else 10000
            conn.readTimeout = conn.connectTimeout
            conn.doOutput = true
            conn.setRequestProperty("Content-Type","application/json")
            conn.setRequestProperty("Cache-Control","no-store")
            conn.useCaches = false
            conn.setRequestProperty("User-Agent","UMA-Android/2.0.25")
            if(path=="uma-live/v1/receipt" || path==previewPath)conn.setRequestProperty("Cookie","")
            if(path==previewPath){
                require(bearer==null)
                conn.setFixedLengthStreamingMode(body.toString().toByteArray(Charsets.UTF_8).size)
            }
            conn.setRequestProperty("X-UMA-Client","android")
            if (bearer!=null) conn.setRequestProperty("Authorization","Bearer $bearer")
            conn.outputStream.use { it.write(body.toString().toByteArray(Charsets.UTF_8)) }
            // The receipt endpoint deliberately returns 204 with no body.
            // Registration always needs its original, verified JSON response.
            val code=conn.responseCode
            if(path=="uma-live/v1/receipt" && code in 200..299) JSONObject()
            else if(code !in 200..299 || path==previewPath && code!=200) null else conn.inputStream.use { stream ->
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
    private data class Session(val owner:String,val bearer:String,val expires:Long)
    @Volatile private var session:Session?=null
    @Volatile private var nextRefresh=0L
    private fun digest(input:String)=java.security.MessageDigest.getInstance("SHA-256").digest(input.toByteArray()).joinToString(""){"%02x".format(it)}
    private fun privateEnabled(c:Context)=c.packageName==original && prefs(c).getBoolean("private_opt_in",false)
    private fun verified(c:Context)=prefs(c).getBoolean("private_verified",false) &&
        prefs(c).getLong("private_until",0)>System.currentTimeMillis()/1000
    private fun active(c:Context)=session?.takeIf { it.expires>System.currentTimeMillis()/1000 && it.owner==prefs(c).getString("owner","") }
    // Called from the single network executor. Installation proof is separate from the account credential.
    private fun identity(c:Context):JSONObject {
        val p=prefs(c)
        val install=p.getString("installation_id",null) ?: java.util.UUID.randomUUID().toString().replace("-","")
        val secret=p.getString("installation_proof",null) ?: digest(java.util.UUID.randomUUID().toString()+java.util.UUID.randomUUID().toString())
        val seq=maxOf(p.getLong("sequence",0)+1,System.currentTimeMillis())
        check(p.edit().putString("installation_id",install).putString("installation_proof",secret).putLong("sequence",seq).commit())
        return JSONObject().put("installation_id",install).put("installation_secret",secret).put("sequence",seq)
    }
    private fun accepted(r:JSONObject?,data:JSONObject):Boolean = r!=null && r.optBoolean("success") &&
        r.optInt("protocol_version")==54 && r.optString("installation_id")==data.optString("installation_id") &&
        r.optLong("sequence")==data.optLong("sequence")
    private fun release(c:Context,all:Boolean):Boolean {
        val p=prefs(c)
        if(!p.contains("installation_id")){p.edit().remove("release_pending").apply();return true}
        val path=if(all)"unsubscribe" else "unbind"
        val data=identity(c)
        val r=post("uma-web-notifications/v1/"+path,data) ?: post("uma-fcm/v1/"+path,data)
        val ok=accepted(r,data)
        if(ok)p.edit().remove("release_pending").apply()
        return ok
    }
    private fun subscribe(c:Context, token:String):Boolean {
        val p=prefs(c)
        if(p.getBoolean("release_pending",false) && !release(c,false))return false
        val pub=enabled(c)
        val user=if(privateEnabled(c))active(c) ?: return false else null
        if(!pub && user==null || !permission(c))return false
        val binding=if(user==null)"public" else "account"
        val data=identity(c).put("token",token).put("platform","android").put("binding",binding)
            .put("public_enabled",pub).put("private_enabled",user!=null).put("locale",locale(c))
        val r=post("uma-web-notifications/v1/android",data,user?.bearer)
            ?: if(user==null)post("uma-fcm/v1/token",data) else null
        val ok=accepted(r,data) && r!=null && r.optString("binding")==binding && r.optString("user_id")== (user?.owner ?: "0")
        if(enabled(c)!=pub || privateEnabled(c)!=(user!=null) || user!=null && active(c)!=user)return false
        if(ok){
            p.edit().putLong("registered_at",System.currentTimeMillis()).putBoolean("private_verified",user!=null)
                .putLong("private_until",minOf(user?.expires ?: 0L,r?.optLong("expires_at") ?: 0L)).apply()
        }
        return ok
    }
    private const val REGISTRATION=167031
    private const val RECEIPTS=167032
    private val receiptExecutor=Executors.newSingleThreadExecutor()
    private fun schedule(c:Context,id:Int) {
        if(c.packageName!=original)return
        runCatching {
            val jobs=c.getSystemService(JobScheduler::class.java)
            if(jobs.getPendingJob(id)!=null)return
            val task=JobInfo.Builder(id,ComponentName(c,UmaRegistrationJob::class.java))
                .setRequiredNetworkType(JobInfo.NETWORK_TYPE_ANY)
                .setMinimumLatency(if(id==REGISTRATION)30000L else 15000L)
                .setBackoffCriteria(30000L,JobInfo.BACKOFF_POLICY_EXPONENTIAL)
                .build()
            jobs.schedule(task)
        }
    }
    private fun pending(c:Context){
        prefs(c).edit().putBoolean("registration_pending",true).apply()
        schedule(c,REGISTRATION)
    }
    // A token change or a process exit must not lose the registration.
    // Never write a login credential to a Job or to disk. An account
    // binding can be renewed only after Flutter supplies a live session.
    fun register(c:Context,token:String,done:(Boolean)->Unit={}) {
        if(c.packageName!=original || token.length !in 30..4096){done(false);return}
        if(!enabled(c) && !privateEnabled(c)){done(false);return}
        pending(c)
        executor.execute {
            val ok=runCatching { subscribe(c,token) }.getOrDefault(false)
            if(ok)prefs(c).edit().remove("registration_pending").apply()
            done(ok)
        }
    }
    private fun refresh(c:Context,done:(Boolean)->Unit={}) {
        if(c.packageName!=original || !permission(c)){ done(false);return }
        pending(c)
        try{
            val f=FirebaseMessaging.getInstance()
            f.isAutoInitEnabled=true
            f.token.addOnSuccessListener { register(c,it,done) }.addOnFailureListener { done(false) }
        } catch (_:Exception){done(false)}
    }
    fun runJob(c:Context,id:Int,finish:(Boolean)->Unit) {
        if(c.packageName!=original){finish(false);return}
        if(id==RECEIPTS){receiptExecutor.execute { finish(drainReceipts(c)) };return}
        val p=prefs(c)
        if(id!=REGISTRATION){finish(false);return}
        if(p.getBoolean("release_pending",false)){
            executor.execute {
                val ok=runCatching { release(c,!enabled(c) && !privateEnabled(c)) }.getOrDefault(false)
                finish(!ok || p.getBoolean("registration_pending",false))
            }
            return
        }
        if(!p.getBoolean("registration_pending",false) || !permission(c)
            || (!enabled(c) && !privateEnabled(c)) || (privateEnabled(c) && active(c)==null)){
            finish(false);return
        }
        refresh(c){ok->finish(!ok)}
    }
    @Synchronized private fun removeReceipt(c:Context,item:String) {
        val q=prefs(c).getStringSet("pending_receipts",emptySet()).orEmpty()
        prefs(c).edit().putStringSet("pending_receipts",q-item).apply()
    }
    private fun drainReceipts(c:Context):Boolean {
        val q=prefs(c).getStringSet("pending_receipts",emptySet()).orEmpty().toList()
        for(item in q){
            val fields=item.split(":")
            if(fields.size!=3 || (fields[0].toLongOrNull()?:0L)<System.currentTimeMillis()-86400000L){
                removeReceipt(c,item);continue
            }
            val response=post("uma-live/v1/receipt",JSONObject().put("receipt",fields[1]).put("status",fields[2]))
            if(response==null)return true
            removeReceipt(c,item)
        }
        return prefs(c).getStringSet("pending_receipts",emptySet()).orEmpty().isNotEmpty()
    }
    @Synchronized private fun acknowledge(c:Context,ack:String?,status:String) {
        if(c.packageName!=original || ack==null || !ack.matches(Regex("[a-f0-9]{32}")))return
        val state=UmaNotice.receiptStatus(status)
        val p=prefs(c)
        val oldest=System.currentTimeMillis()-86400000L
        val q=p.getStringSet("pending_receipts",emptySet()).orEmpty().filter {
            (it.substringBefore(':').toLongOrNull() ?: 0L)>=oldest
        }
        // Expire at the server's 24-hour cutoff, never evict fresh acknowledgements by count.
        if(q.none { it.substringAfter(':').substringBefore(':')==ack }){
            val record="${System.currentTimeMillis()}:$ack:$state"
            p.edit().putStringSet("pending_receipts",(q+record).toSet()).commit()
        }
        schedule(c,RECEIPTS)
        receiptExecutor.execute { drainReceipts(c) }
    }
    fun resume(c:Context){
        if (c.packageName!=original)return
        if(prefs(c).getStringSet("pending_receipts",emptySet()).orEmpty().isNotEmpty())schedule(c,RECEIPTS)
        if (prefs(c).getBoolean("release_pending",false)) {
            schedule(c,REGISTRATION)
            executor.execute { runCatching { release(c,!enabled(c) && !privateEnabled(c)) } }
        }
        if(enabled(c) && !privateEnabled(c))refresh(c)
    }
    @Synchronized fun sync(c:Context,data:Map<*,*>):Long? {
        if(c.packageName!=original)return null
        val user=data["owner"] as? String ?: return null
        val token=data["token"] as? String ?: return null
        val expiry=(data["expires"] as? Number)?.toLong() ?: return null
        if(!user.matches(Regex("[1-9][0-9]{0,14}"))||!token.matches(Regex("uw1_[A-Za-z0-9_-]{43}"))||expiry<=System.currentTimeMillis()/1000)return null
        val p=prefs(c)
        if(p.contains("owner") && p.getString("owner","")!=user)clear(c)
        val next=Session(user,token,expiry)
        if(session!=next)nextRefresh=0
        session=next
        p.edit().putString("owner",user).apply()
        if(privateEnabled(c) && System.currentTimeMillis()>=nextRefresh && permission(c)){
            nextRefresh=System.currentTimeMillis()+60000L
            refresh(c){ ok -> if(ok && next==session)nextRefresh=System.currentTimeMillis()+3600000L }
        }
        return if(localAllowed(c,user)) accountEpoch else null
    }
    private fun cancelAccount(c:Context){
        val m=manager(c)
        m.cancel(152)
        runCatching { m.activeNotifications.filter { it.tag=="uma.account" }.forEach { m.cancel(it.tag,it.id) } }
    }
    @Synchronized fun clear(c:Context) {
        accountEpoch++
        val remove=privateEnabled(c)
        session=null
        nextRefresh=0
        prefs(c).edit().remove("owner").remove("recent_account").apply()
        cancelAccount(c)
        if(remove)privateOptIn(c,false){}
        prefs(c).edit().remove("local_allowed").apply()
    }
    fun optIn(c:Context,done:(Boolean)->Unit) {
        if(c.packageName!=original || !allowed(c)){done(false);return}
        prefs(c).edit().putBoolean("public_opt_in",true).apply()
        refresh(c,done)
    }
    @Synchronized fun privateOptIn(c:Context,on:Boolean,done:(Boolean)->Unit) {
        if(c.packageName!=original || on && (active(c)==null || !permission(c) || !channelAllowed(c,accountChannel))){done(false);return}
        accountEpoch++
        prefs(c).edit().putBoolean("private_opt_in",on).putBoolean("private_verified",false)
            .putBoolean("local_allowed",on).remove("private_until").apply()
        if(on){refresh(c,done);return}
        cancelAccount(c)
        prefs(c).edit().putBoolean("release_pending",true).apply()
        removeSubscription(c,done)
    }
    private fun removeSubscription(c:Context,done:(Boolean)->Unit) {
        schedule(c,REGISTRATION)
        executor.execute {
            val all=!enabled(c) && !privateEnabled(c)
            val ok=runCatching { release(c,all) }.getOrDefault(false)
            if(!all || enabled(c) || privateEnabled(c)){done(ok);return@execute}
            try {
                val f=FirebaseMessaging.getInstance()
                f.isAutoInitEnabled=false
                f.deleteToken().addOnSuccessListener { done(ok) }.addOnFailureListener { done(false) }
            } catch (_:Exception){ done(false) }
        }
    }
    fun disable(c:Context, done:(Boolean)->Unit) {
        if(c.packageName!=original){done(false);return}
        prefs(c).edit().putBoolean("public_opt_in",false).remove("registered_at").apply()
        if(privateEnabled(c))refresh(c,done) else {
            prefs(c).edit().putBoolean("release_pending",true).apply()
            removeSubscription(c,done)
        }
    }
    fun channelSettings(c:Context,personal:Boolean):Boolean {
        if(Build.VERSION.SDK_INT<26)return settings(c)
        return try {
            val name=if(personal)accountChannel else channel
            channelAllowed(c,name)
            c.startActivity(Intent(Settings.ACTION_CHANNEL_NOTIFICATION_SETTINGS)
                .putExtra(Settings.EXTRA_APP_PACKAGE,c.packageName)
                .putExtra(Settings.EXTRA_CHANNEL_ID,name)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
            true
        } catch(_:Exception){settings(c)}
    }
    fun settings(c: Context): Boolean {
        return try {
            createChannel(c)
            val i = if(Build.VERSION.SDK_INT >= 26) Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                .putExtra(Settings.EXTRA_APP_PACKAGE,c.packageName)
            else Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS,android.net.Uri.parse("package:"+c.packageName))
            c.startActivity(i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK));true
        } catch (_: Exception) { false }
    }
    private fun testData(c:Context,source:Map<String,String> = emptyMap()):Map<String,String>{
        val title=source["title"].orEmpty().trim()
        val body=source["body"].orEmpty().trim()
        val description=when(locale(c)){
            "fr" -> "Cet appareil a reçu la notification de test."
            "en" -> "This device received the test notification."
            "pt" -> "Este dispositivo recebeu a notificação de teste."
            "zh" -> "此设备已收到测试通知。"
            "ar" -> "تلقى هذا الجهاز إشعار الاختبار."
            else -> "Este dispositivo ha recibido la notificación de prueba."
        }
        return mapOf("id" to "test","title" to title.ifBlank { copyFor(c,1) },
            "body" to (if(body.isBlank() || body==title)description else body),
            "url" to "/notificaciones/")
    }
    fun localTest(c:Context) = enabled(c) && show(c,testData(c),false,true)=="posted"
    private fun localAllowed(c:Context,owner:String):Boolean =
        UmaNotice.localAllowed(owner,active(c)?.owner,prefs(c).getBoolean("local_allowed",false),mayRead(c,owner)) &&
            permission(c) && channelAllowed(c,accountChannel)
    @Synchronized fun account(c:Context, data:Map<*,*>) {
        val owner=data["owner"] as? String ?: return
        // Consent or the active account can change while a Flutter callback is queued.
        if(!UmaNotice.sameEpoch(data["epoch"],accountEpoch) || !localAllowed(c,owner))return
        show(c,data,true)
    }
    @Synchronized private fun show(c:Context, data:Map<*,*>, personal:Boolean, test:Boolean=false):String {
        if(!permission(c)) return "permission"
        if(UmaNotice.restricted(data))return "disabled"
        return try {
            val ch=deliveryChannel(c,data,personal)
            if(ch.isEmpty())return "channel"
            val item=UmaNotice(data)
            if(item.title.isBlank())return "empty"
            val key=digest(item.id)
            val history=if(personal)"recent_account" else "recent_public"
            val old=prefs(c).getString(history,"").orEmpty().split(',').filter { it.isNotEmpty() }
            val keys=item.aliases.map { digest(it) }
            if(!test && c.packageName==original && keys.any { it in old }){
                // Link inbox, job and event aliases even if the first delivery was local.
                prefs(c).edit().putString(history,(keys+old).distinct().take(400).joinToString(",")).apply()
                return "duplicate"
            }
            val isPlay=item.target==UmaNotice.PLAY
            val id=if(isPlay) 165 else key.take(7).toInt(16) + if(personal) 0x10000000 else 0x20000000
            val intent = if (item.target==UmaNotice.PLAY) {
                // The system opens the listing without a notification trampoline or a running Flutter engine.
                val store=Intent(Intent.ACTION_VIEW,android.net.Uri.parse(UmaNotice.PLAY)).setPackage("com.android.vending")
                if (store.resolveActivity(c.packageManager)==null) store.setPackage(null)
                store
            } else Intent(c,MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
                .putExtra("uma_notice_path",item.target)
            val pending=PendingIntent.getActivity(c,id,intent,PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
            val builder=if(Build.VERSION.SDK_INT>=26)Notification.Builder(c,ch) else Notification.Builder(c)
            builder.setSmallIcon(R.drawable.uma_notification)
                .setLargeIcon(android.graphics.BitmapFactory.decodeResource(c.resources,R.mipmap.ic_launcher))
                .setColor(0xff007325.toInt()).setContentTitle(item.title).setContentIntent(pending)
                .setVisibility(if(personal) Notification.VISIBILITY_SECRET else Notification.VISIBILITY_PUBLIC)
                .setLocalOnly(personal)
                .setAutoCancel(true).setOnlyAlertOnce(!test)
            if(personal){
                // Also supply a content-free version for surfaces that request redaction.
                val redacted=if(Build.VERSION.SDK_INT>=26)Notification.Builder(c,ch) else Notification.Builder(c)
                builder.setPublicVersion(redacted.setSmallIcon(R.drawable.uma_notification)
                    .setVisibility(Notification.VISIBILITY_PRIVATE).setLocalOnly(true).build())
            }
            if(Build.VERSION.SDK_INT<26){
                builder.setPriority(Notification.PRIORITY_HIGH).setDefaults(Notification.DEFAULT_ALL)
            }
            // A tap on Android's automatic summary can open the launcher instead of the store.
            // Keep a single, independently actionable update, replacing any older Play version.
            if(isPlay)builder.setGroup("uma.play.updates").setOnlyAlertOnce(false)
            if(item.body.isNotBlank())builder.setContentText(item.body).setStyle(Notification.BigTextStyle().bigText(item.body))
            manager(c).notify(if(personal)"uma.account" else "uma.public",id,builder.build())
            if(!test)prefs(c).edit().putString(history,(keys+old).distinct().take(400).joinToString(",")).apply()
            "posted"
        } catch (_:Exception) { "failed" }
    }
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
    private fun mayRead(c:Context,owner:String):Boolean {
        val p=prefs(c)
        return privateEnabled(c) && verified(c) && !p.getBoolean("release_pending",false) &&
            owner.matches(Regex("[1-9][0-9]{0,14}")) && owner==p.getString("owner","")
    }
    // Firebase calls this on its own worker. Do not hold the account lock across network I/O.
    private fun preview(c:Context,data:Map<String,String>,owner:String,epoch:Long):String {
        val job=UmaNotice.privateJob(data,owner)
        if(job.isEmpty())return "failed"
        val request=synchronized(this){
            if(epoch!=accountEpoch || !mayRead(c,owner))return "disabled"
            if(!permission(c))return "permission"
            if(!channelAllowed(c,accountChannel))return "channel"
            val p=prefs(c)
            val old=p.getString("recent_account","").orEmpty().split(',')
            if(digest("job-"+job) in old)return "duplicate"
            // Reuse only an existing verified installation. No identity(), account token or new secret.
            val install=p.getString("installation_id",null) ?: return "disabled"
            val secret=p.getString("installation_proof",null) ?: return "disabled"
            if(!install.matches(Regex("[a-f0-9]{32,64}")) || !secret.matches(Regex("[a-f0-9]{64}")))return "disabled"
            JSONObject().put("installation_id",install).put("installation_secret",secret)
                .put("job",job).put("proof",data.getValue("proof"))
        }
        val response=post(previewPath,request) ?: return "failed"
        val fields=listOf("success","job","user_id","title","body","url","inbox_id","event_id","context")
            .associateWith { response.opt(it) }
        val item=UmaNotice.privatePreview(data,fields,owner) ?: return "failed"
        return synchronized(this){
            val p=prefs(c)
            if(epoch!=accountEpoch || !mayRead(c,owner) ||
                request.optString("installation_id")!=p.getString("installation_id",null) ||
                request.optString("installation_secret")!=p.getString("installation_proof",null))return "disabled"
            show(c,item,true)
        }
    }
    private fun deliver(c:Context,data:Map<String,String>,directed:Boolean):String {
        if(UmaNotice.restricted(data))return "disabled"
        val personal=UmaNotice.personal(data)
        val owner=data["user_id"].orEmpty()
        val epoch=synchronized(this){
            if(personal){
                if(!mayRead(c,owner))return "disabled"
            }else if(!enabled(c))return "disabled"
            val id=data["google.message_id"]
            if(id!=null && prefs(c).getStringSet("received_ids",emptySet()).orEmpty().contains(id))return "duplicate"
            if(!data.containsKey("preview") && !data.containsKey("proof")){
                // The private path requires an authenticated preview or the bound inbox.
                if(personal)return "disabled"
                return show(c,if(directed)testData(c,data) else data,personal,directed)
            }
            accountEpoch
        }
        return preview(c,data,owner,epoch)
    }
    fun receive(c:Context,message:RemoteMessage) {
        val data=message.data.toMutableMap()
        val directed=data["uma_kind"]=="device_test"
        val receipt=data["receipt"].orEmpty()
        val ack=data["uma_ack"]
        val validTest=directed && receipt.matches(Regex("[a-f0-9]{32}"))
        val id=message.messageId
        if(id!=null)data["google.message_id"]=id
        // A preview is data-only. Never use transport text as a fallback after a failed check.
        if(!data.containsKey("preview") && !data.containsKey("proof"))message.notification?.let { n ->
            if (!n.title.isNullOrBlank()) data["gcm.n.title"] = n.title.orEmpty()
            if (!n.body.isNullOrBlank()) data["gcm.n.body"] = n.body.orEmpty()
        }
        val status=runCatching {
            if(directed && (!validTest || UmaNotice.personal(data)))"failed" else deliver(c,data,directed)
        }.getOrDefault("failed")
        synchronized(this){
            if(id!=null && status=="posted"){
                val previous=prefs(c).getStringSet("received_ids",emptySet()).orEmpty()
                prefs(c).edit().putStringSet("received_ids",(previous.take(31)+id).toSet()).apply()
            }
            prefs(c).edit().putLong("last_received",System.currentTimeMillis()).putString("last_result",status).apply()
            acknowledge(c,ack,status)
        }
        if(validTest)executor.execute {
            post("uma-push-diag/v1/receipt",JSONObject().put("receipt",receipt).put("status",status))
        }
    }
}
class UmaMessagingService: FirebaseMessagingService(){
    override fun onNewToken(token: String) { UmaPush.register(applicationContext,token) }
    override fun onMessageReceived(message: RemoteMessage) { UmaPush.receive(applicationContext,message) }
}

/** Restricted to Android's scheduler using BIND_JOB_SERVICE. */
class UmaRegistrationJob : JobService() {
    private val running=mutableMapOf<Int,JobParameters>()
    override fun onStartJob(params: JobParameters):Boolean {
        running[params.jobId]=params
        UmaPush.runJob(applicationContext,params.jobId){retry->
            Handler(Looper.getMainLooper()).post {
                if(running[params.jobId]===params){
                    running.remove(params.jobId)
                    jobFinished(params,retry)
                }
            }
        }
        return true
    }
    override fun onStopJob(params:JobParameters):Boolean{
        running.remove(params.jobId)
        return true
    }
}
