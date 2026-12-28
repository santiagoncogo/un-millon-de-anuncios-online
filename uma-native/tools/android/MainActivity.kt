package com.unmillondeanuncios.app

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Intent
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
    private val mobile159 by lazy { UmaAndroid159(this) }
    override fun onStart() {
        super.onStart()
        mobile159.foreground()
    }
    private val playUpdate by lazy {
        UmaPlayUpdate(this) { !mobile159.covered && !inFlight && permissionResult == null }
    }
    override fun onResume() {
        super.onResume()
        playUpdate.resume()
    }
    override fun onPause() {
        playUpdate.pause()
        super.onPause()
    }
    override fun onStop() {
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
            ?: (if (source.hasExtra("google.message_id")) source.getStringExtra("url") ?: "/notificaciones/" else null)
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
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        mobile159.bind(flutterEngine)
        if (!mobile159.remember(intent)) rememberNotice(intent)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "uma/permissions").setMethodCallHandler { call, result ->
            if (call.method == "newNotice") {
                val manager = getSystemService(NotificationManager::class.java)
                if (manager.areNotificationsEnabled() && (Build.VERSION.SDK_INT < 33 || checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED)) {
                    val channel = "uma_account_updates"
                    if (Build.VERSION.SDK_INT >= 26) manager.createNotificationChannel(NotificationChannel(channel,UmaPush.copyFor(this,3),NotificationManager.IMPORTANCE_DEFAULT))
                    val intent = packageManager.getLaunchIntentForPackage(packageName) ?: Intent(this, MainActivity::class.java)
                    intent.putExtra("uma_notice_path","/notificaciones/")
                    val pending = PendingIntent.getActivity(this, 0, intent, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
                    val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(this,channel) else Notification.Builder(this)
                    manager.notify(152,builder.setSmallIcon(R.drawable.uma_notification).setContentTitle("Un Millón de Anuncios").setContentText(UmaPush.copyFor(this,4)).setVisibility(Notification.VISIBILITY_PRIVATE).setAutoCancel(true).setContentIntent(pending).build())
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
                "takeOpened" -> { val next = openedNotice; openedNotice = null; result.success(next) }
                "status" -> result.success(UmaPush.enabled(applicationContext))
                "diagnostics" -> result.success(UmaPush.diagnostics(applicationContext))
                "testLocal" -> result.success(UmaPush.localTest(applicationContext))
                "openSettings" -> result.success(UmaPush.settings(applicationContext))
                "pair" -> UmaPush.pair(applicationContext) { runOnUiThread { result.success(it) } }
                "enable" -> UmaPush.optIn(applicationContext) { runOnUiThread { result.success(it) } }
                "disable" -> UmaPush.disable(applicationContext) { runOnUiThread { result.success(it) } }
                else -> result.notImplemented()
            }
        }
        if (UmaPush.enabled(applicationContext)) UmaPush.optIn(applicationContext) {}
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
