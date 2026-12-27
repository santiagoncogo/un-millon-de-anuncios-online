package com.unmillondeanuncios.app

import android.Manifest
import android.os.Build
import android.content.pm.PackageManager
import androidx.credentials.CredentialManager
import androidx.credentials.CustomCredential
import androidx.credentials.GetCredentialRequest
import com.google.android.libraries.identity.googleid.GetSignInWithGoogleOption
import com.google.android.libraries.identity.googleid.GoogleIdTokenCredential
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch

class MainActivity : FlutterActivity() {
    private var inFlight = false
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "uma/permissions").setMethodCallHandler { call, result ->
            val permission = when (call.method) {
                "notifications" -> if (Build.VERSION.SDK_INT >= 33) Manifest.permission.POST_NOTIFICATIONS else null
                "camera" -> Manifest.permission.CAMERA
                else -> { result.notImplemented(); return@setMethodCallHandler }
            }
            if (permission != null && checkSelfPermission(permission) != PackageManager.PERMISSION_GRANTED) {
                requestPermissions(arrayOf(permission), 149)
            }
            result.success(null)
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "uma/native_google").setMethodCallHandler { call, result ->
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
                    val credential = CredentialManager.create(this@MainActivity)
                        .getCredential(this@MainActivity, request).credential
                    if (credential !is CustomCredential ||
                        credential.type != GoogleIdTokenCredential.TYPE_GOOGLE_ID_TOKEN_CREDENTIAL) {
                        result.error("UNAVAILABLE", "Google credential unavailable", null)
                    } else {
                        result.success(GoogleIdTokenCredential.createFrom(credential.data).idToken)
                    }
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
