package com.unmillondeanuncios.app

import com.google.android.play.core.appupdate.AppUpdateManagerFactory
import com.google.android.play.core.install.InstallStateUpdatedListener
import com.google.android.play.core.install.model.AppUpdateType
import com.google.android.play.core.install.model.InstallStatus
import com.google.android.play.core.install.model.UpdateAvailability
import android.Manifest
import android.content.Intent
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.os.Build
import android.content.pm.PackageManager
import androidx.credentials.CredentialManager
import androidx.credentials.ClearCredentialStateRequest
import androidx.credentials.exceptions.GetCredentialCancellationException
import androidx.credentials.exceptions.GetCredentialInterruptedException
import androidx.credentials.exceptions.NoCredentialException
import androidx.credentials.exceptions.GetCredentialProviderConfigurationException
import com.google.android.libraries.identity.googleid.GetGoogleIdOption
import androidx.credentials.CustomCredential
import androidx.credentials.GetCredentialRequest
import com.google.android.libraries.identity.googleid.GetSignInWithGoogleOption
import com.google.android.libraries.identity.googleid.GoogleIdTokenCredential
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch

class MainActivity : FlutterFragmentActivity() {
    private val manager169 by lazy { AppUpdateManagerFactory.create(applicationContext) }
    private var listening169 = false
    private var state169: Map<String, Any> = mapOf("state" to "idle")
    private val channel169 by lazy { MethodChannel(flutterEngine!!.dartExecutor.binaryMessenger, "uma/updates169") }
    private fun isPlay169(): Boolean {
        if (packageName != "com.unmillondeanuncios.app") return false
        @Suppress("DEPRECATION")
        val src = if (Build.VERSION.SDK_INT >= 30) packageManager.getInstallSourceInfo(packageName).installingPackageName
            else packageManager.getInstallerPackageName(packageName)
        return src == "com.android.vending"
    }
    private fun updateState169(status:Int, bytes:Long, total:Long): Map<String, Any> {
        val phase = when(status) {
            InstallStatus.PENDING -> "pending"
            InstallStatus.DOWNLOADING -> "downloading"
            InstallStatus.DOWNLOADED -> "ready"
            InstallStatus.INSTALLING -> "installing"
            InstallStatus.FAILED -> "failed"
            InstallStatus.CANCELED -> "canceled"
            else -> "idle"
        }
        return mapOf("state" to phase, "done" to bytes.coerceAtLeast(0), "total" to total.coerceAtLeast(0))
    }
    private val listener169 = InstallStateUpdatedListener { state ->
        if (state.packageName() == packageName && !isDestroyed && listening169) {
            state169 = updateState169(state.installStatus(),state.bytesDownloaded(),state.totalBytesToDownload())
            channel169.invokeMethod("progress",state169)
        }
    }
    private fun listen169() {
        try {
            if (!isPlay169() || listening169 || flutterEngine == null) return
            manager169.registerListener(listener169)
            listening169 = true
            manager169.appUpdateInfo.addOnSuccessListener(this) { info ->
                if (listening169 && info.packageName() == packageName) {
                    state169 = updateState169(info.installStatus(),info.bytesDownloaded(),info.totalBytesToDownload())
                    channel169.invokeMethod("progress",state169)
                }
            }
        } catch (_: Exception) { /* Play is optional for direct installations. */ }
    }
    private fun query169(action:String, result:MethodChannel.Result?) {
        fun respond(state:String) { result?.success(mapOf("state" to state)) }
        try {
            if (!isPlay169()) {
                // Never authorize a direct update using only a missing installer name.
                @Suppress("DEPRECATION")
                val certs = packageManager.getPackageInfo(packageName,PackageManager.GET_SIGNATURES).signatures
                val signer = certs?.singleOrNull()?.let {
                    java.security.MessageDigest.getInstance("SHA-256").digest(it.toByteArray())
                        .joinToString("") { b -> "%02x".format(b.toInt() and 255) }
                }
                respond(if (signer == "02c951bc19508a76dbb8aedb0828f84ff055906492d1ce63e73f9ad82cd2f918") "direct" else "unknown")
                return
            }
            manager169.appUpdateInfo.addOnSuccessListener { info ->
                if (isDestroyed || isFinishing || info.packageName() != packageName) {respond("unknown"); return@addOnSuccessListener}
                val progress = updateState169(info.installStatus(),info.bytesDownloaded(),info.totalBytesToDownload())
                val available = info.updateAvailability()==UpdateAvailability.UPDATE_AVAILABLE &&
                    info.availableVersionCode()>packageManager.getPackageInfo(packageName,0).versionCode
                try {
                    if(action=="complete" && progress["state"]=="ready" && !mobile159.covered && hasWindowFocus()){
                        manager169.completeUpdate().addOnSuccessListener {respond("installing")}.addOnFailureListener {respond("failed")}
                    } else if (progress["state"] in setOf("pending","downloading","ready","installing")) {
                        result?.success(progress)
                        if (result==null) channel169.invokeMethod("progress",progress)
                    } else if(action=="start" && available && !mobile159.covered && !inFlight && permissionResult==null) {
                        @Suppress("DEPRECATION")
                        val started=info.isUpdateTypeAllowed(AppUpdateType.FLEXIBLE) &&
                            manager169.startUpdateFlowForResult(info,AppUpdateType.FLEXIBLE,this,7169)
                        if(!started) playUpdate.openStore()
                        respond(if(started) "pending" else "store")
                    } else if (available) {
                        result?.success(mapOf("state" to "available","code" to info.availableVersionCode(),"total" to info.totalBytesToDownload()))
                    } else respond(if(info.updateAvailability()==UpdateAvailability.UPDATE_NOT_AVAILABLE) "current" else "unknown")
                } catch (_:Exception) {if(action=="start") playUpdate.openStore(); respond("failed")}
            }.addOnFailureListener { if(action=="start" && !isDestroyed && !mobile159.covered) playUpdate.openStore(); respond("failed") }
        } catch (_:Exception) {respond("failed")}
    }

    private val mobile159 by lazy { UmaAndroid159(this) }
    override fun onStart() {
        super.onStart()
        mobile159.foreground()
    }
    private val playUpdate by lazy {
        UmaPlayUpdate(this) { !mobile159.covered && !inFlight && permissionResult == null }
    }
    private var lastResumeRefresh=0L
    override fun onResume() {
        super.onResume()
        val now=android.os.SystemClock.elapsedRealtime()
        if(lastResumeRefresh!=0L && now-lastResumeRefresh>60000L) UmaPush.resume(applicationContext)
        lastResumeRefresh=now
        playUpdate.setStart { query169("start",null) }
        listen169()
        playUpdate.setFlutterControlled(true)
        playUpdate.resume()
    }
    override fun onPause() {
        playUpdate.pause()
        super.onPause()
    }
    override fun onStop() {
        if (listening169) {
            listening169=false
            runCatching { manager169.unregisterListener(listener169) }
        }
        mobile159.background()
        super.onStop()
    }
    override fun onDestroy() {
        mobile159.close()
        super.onDestroy()
    }
    override fun dispatchKeyEvent(event: android.view.KeyEvent): Boolean {
        if (mobile159.covered && event.keyCode != android.view.KeyEvent.KEYCODE_BACK &&
            event.keyCode !in listOf(android.view.KeyEvent.KEYCODE_VOLUME_UP, android.view.KeyEvent.KEYCODE_VOLUME_DOWN)) return true
        return super.dispatchKeyEvent(event)
    }
    private var inFlight = false
    private var openedNotice: String? = null
    private fun rememberNotice(source: Intent?) {
        if (source == null) return
        val incoming = source.getStringExtra("uma_notice_path")
            ?: (if (source.hasExtra("google.message_id")) UmaNotice.destination(
                listOf("url","event","type","context","uma_kind","post_id","kind").associateWith { source.getStringExtra(it).orEmpty() }
            ) else null)
            ?: return
        openedNotice = incoming.take(512)
        source.removeExtra("uma_notice_path")
        source.removeExtra("google.message_id")
    }
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        if (mobile159.remember(intent)) return
        rememberNotice(intent)
        if (openedNotice != null) flutterEngine?.let {
            MethodChannel(it.dartExecutor.binaryMessenger, "uma/push").invokeMethod("noticeOpened", null)
        }
    }
    private var permissionResult: MethodChannel.Result? = null
    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == 149) {
            permissionResult?.success(grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED)
            permissionResult = null
        }
    }
    // Read metadata for the user's selection only. Never invoke an installer,
    // grant file access or trust an archive on the strength of this comparison.
    @Suppress("DEPRECATION")
    private fun localApk172(path: String): String {
        val file = java.io.File(path).canonicalFile
        val root = java.io.File(cacheDir, "file_picker").canonicalFile
        if (!file.path.startsWith(root.path + java.io.File.separator) ||
            !file.isFile || !file.extension.equals("apk", true) ||
            file.length() !in 1L..536870912L) return "apkUnreadable"
        val modern = Build.VERSION.SDK_INT >= 28
        val flags = if (modern) PackageManager.GET_SIGNING_CERTIFICATES else PackageManager.GET_SIGNATURES
        val archive = packageManager.getPackageArchiveInfo(file.path, flags) ?: return "apkUnreadable"
        if (archive.packageName != packageName) return "apkOther"
        val local = packageManager.getPackageInfo(packageName, flags)
        fun single(info: android.content.pm.PackageInfo): android.content.pm.Signature? =
            if (Build.VERSION.SDK_INT >= 28) info.signingInfo?.apkContentsSigners?.singleOrNull()
            else info.signatures?.singleOrNull()
        val current = single(local) ?: return "apkUnreadable"
        val candidate = single(archive) ?: return "apkUnreadable"
        if (candidate != current) return "apkOther"
        fun code(info: android.content.pm.PackageInfo): Long =
            if (Build.VERSION.SDK_INT >= 28) info.longVersionCode else info.versionCode.toLong()
        return when {
            code(archive) < code(local) -> "apkOlder"
            code(archive) == code(local) -> "apkSame"
            else -> "apkNewer"
        }
    }

    // Inspect only the active system route. Never collect SSID, IP or subscriber identifiers.
    private fun network171(): Map<String,Any?> {
        val unknown=mapOf<String,Any?>("transport" to "unknown","internet" to null)
        return try {
            val cm=getSystemService(ConnectivityManager::class.java) ?: return unknown
            val route=cm.activeNetwork ?: return mapOf("transport" to "none","internet" to false)
            val caps=cm.getNetworkCapabilities(route) ?: return unknown
            val kind=when {
                caps.hasTransport(NetworkCapabilities.TRANSPORT_ETHERNET) -> "ethernet"
                caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) -> "wifi"
                caps.hasTransport(NetworkCapabilities.TRANSPORT_CELLULAR) -> "mobile"
                else -> "other"
            }
            val validated=caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET) &&
                caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED)
            mapOf("transport" to kind,"internet" to validated)
        } catch (_: Exception) { unknown }
    }
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        mobile159.bind(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "uma/network171").setMethodCallHandler { call,result ->
            if (call.method == "read") result.success(network171()) else result.notImplemented()
        }
        if (!mobile159.remember(intent)) rememberNotice(intent)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "uma/updates169").setMethodCallHandler { call,result ->
            if (call.method == "inspectLocalApk" && packageName == "com.unmillondeanuncios.app.direct") {
                val path = call.arguments as? String
                if (path == null) result.success("apkUnreadable")
                else CoroutineScope(Dispatchers.IO).launch {
                    val state = try { localApk172(path) } catch (_: Exception) { "apkUnreadable" }
                    runOnUiThread { if (!isDestroyed) result.success(state) }
                }
            } else if (call.method in setOf("query","start","complete")) query169(call.method,result)
            else result.notImplemented()
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "uma/permissions").setMethodCallHandler { call, result ->
            if (call.method in setOf("newNotice", "syncNotices", "clearNotices")) {
                val data = call.arguments as? Map<*, *> ?: emptyMap<String, Any>()
                when (call.method) {
                    "newNotice" -> UmaPush.account(applicationContext, data)
                    "syncNotices" -> {
                        result.success(UmaPush.sync(applicationContext, data))
                        return@setMethodCallHandler
                    }
                    "clearNotices" -> UmaPush.clear(applicationContext)
                }
                result.success(null)
                return@setMethodCallHandler
            }
            val permission = when (call.method) {
                "notifications" -> if (Build.VERSION.SDK_INT >= 33) Manifest.permission.POST_NOTIFICATIONS else null
                "camera" -> Manifest.permission.CAMERA
                else -> { result.notImplemented(); return@setMethodCallHandler }
            }
            if (permission != null && checkSelfPermission(permission) != PackageManager.PERMISSION_GRANTED) {
                if (permissionResult != null) { result.error("BUSY","Otra solicitud de permiso está activa",null); return@setMethodCallHandler }
                permissionResult = result
                try { requestPermissions(arrayOf(permission), 149) } catch (_: Exception) { permissionResult = null; result.success(false) }
            } else { result.success(true) }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "uma/push").setMethodCallHandler { call,result ->
            when(call.method) {
                "openPlayStore" -> { playUpdate.openStore(); result.success(true) }
                "takeOpened" -> { val next = openedNotice; openedNotice = null; result.success(next) }
                "status" -> result.success(UmaPush.enabled(applicationContext))
                "diagnostics" -> result.success(UmaPush.diagnostics(applicationContext))
                "testLocal" -> result.success(UmaPush.localTest(applicationContext))
                "publicChannel" -> result.success(UmaPush.channelSettings(applicationContext,false))
                "accountChannel" -> result.success(UmaPush.channelSettings(applicationContext,true))
                "openSettings" -> result.success(UmaPush.settings(applicationContext))
                "pair" -> UmaPush.pair(applicationContext) { runOnUiThread { result.success(it) } }
                "privateOptIn" -> UmaPush.privateOptIn(applicationContext, call.arguments == true) { runOnUiThread { result.success(it) } }
                "enable" -> UmaPush.optIn(applicationContext) { runOnUiThread { result.success(it) } }
                "disable" -> UmaPush.disable(applicationContext) { runOnUiThread { result.success(it) } }
                else -> result.notImplemented()
            }
        }
        UmaPush.resume(applicationContext)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "uma/native_google").setMethodCallHandler { call, result ->
            if (call.method == "signOut") {
                CoroutineScope(Dispatchers.Main).launch {
                    try { CredentialManager.create(this@MainActivity).clearCredentialState(ClearCredentialStateRequest()); result.success(null) }
                    catch (_: Exception) { result.error("GOOGLE_UNAVAILABLE", "No se pudo limpiar el estado local", null) }
                }
                return@setMethodCallHandler
            }
            if (call.method != "signIn") { result.notImplemented(); return@setMethodCallHandler }
            val nonce = call.argument<String>("nonce") ?: ""
            val audience = call.argument<String>("audience") ?: ""
            if (inFlight || !nonce.matches(Regex("[0-9a-f]{64}")) ||
                !audience.matches(Regex("[0-9]+-[A-Za-z0-9_-]+\\.apps\\.googleusercontent\\.com"))) {
                result.error("INVALID_REQUEST", "Invalid Google challenge", null)
                return@setMethodCallHandler
            }
            inFlight = true
            CoroutineScope(Dispatchers.Main).launch {
                try {
                    val option = GetSignInWithGoogleOption.Builder(audience).setNonce(nonce).build()
                    val request = GetCredentialRequest.Builder().addCredentialOption(option).build()
                    val manager = CredentialManager.create(this@MainActivity)
                    val credential = try {
                        manager.getCredential(this@MainActivity, request).credential
                    } catch (_: NoCredentialException) {
                        // Allow the account chooser to offer any eligible Google account,
                        // not only a previously authorized client. The nonce is unchanged.
                        val fallback = GetGoogleIdOption.Builder()
                            .setServerClientId(audience)
                            .setFilterByAuthorizedAccounts(false)
                            .setAutoSelectEnabled(false)
                            .setNonce(nonce).build()
                        manager.getCredential(this@MainActivity,
                            GetCredentialRequest.Builder().addCredentialOption(fallback).build()).credential
                    }
                    if (credential !is CustomCredential ||
                        credential.type != GoogleIdTokenCredential.TYPE_GOOGLE_ID_TOKEN_CREDENTIAL) {
                        result.error("UNAVAILABLE", "Google credential unavailable", null)
                    } else {
                        result.success(GoogleIdTokenCredential.createFrom(credential.data).idToken)
                    }
                } catch (_: GetCredentialCancellationException) {
                    result.error("GOOGLE_CANCELLED", "Acceso cancelado", null)
                } catch (_: NoCredentialException) {
                    result.error("GOOGLE_NO_CREDENTIAL", "Cuenta Google no disponible", null)
                } catch (_: GetCredentialInterruptedException) {
                    result.error("GOOGLE_INTERRUPTED", "Acceso interrumpido", null)
                } catch (_: GetCredentialProviderConfigurationException) {
                    result.error("GOOGLE_CONFIGURATION", "Proveedor de credenciales no disponible", null)
                } catch (_: Exception) {
                    // Never log tokens, identity details or provider exceptions.
                    result.error("GOOGLE_UNAVAILABLE", "Google sign-in cancelled or unavailable", null)
                } finally {
                    inFlight = false
                }
            }
        }
    }
}
