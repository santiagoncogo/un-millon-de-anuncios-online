package com.unmillondeanuncios.app

import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.BitmapFactory
import android.graphics.Color
import android.net.Uri
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.view.WindowManager
import android.widget.Button
import android.widget.FrameLayout
import androidx.biometric.BiometricManager
import androidx.biometric.BiometricPrompt
import androidx.core.content.ContextCompat
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.*
import java.io.ByteArrayOutputStream

/** Per-installation privacy shield. Only Android verifies the credential. */
class UmaAndroid159(private val a: MainActivity) {
    private val prefs = a.getSharedPreferences("uma.screen.159", Context.MODE_PRIVATE)
    private val enabled get() = prefs.getBoolean("lock",false)
    private val auth = BiometricManager.Authenticators.BIOMETRIC_WEAK or BiometricManager.Authenticators.DEVICE_CREDENTIAL
    private val scope = CoroutineScope(SupervisorJob()+Dispatchers.Main)
    private var overlay: FrameLayout? = null
    val covered get() = overlay != null
    private var channel: MethodChannel? = null
    private var checking = false
    private var active = false
    private var closed = false

    fun bind(engine: FlutterEngine) {
        channel = MethodChannel(engine.dartExecutor.binaryMessenger,"uma/android159").also { bridge ->
            bridge.setMethodCallHandler { call, reply ->
                when (call.method) {
                    "locked" -> reply.success(enabled)
                    "getInstaller" -> reply.success(runCatching { if(android.os.Build.VERSION.SDK_INT>=30) a.packageManager.getInstallSourceInfo(a.packageName).installingPackageName else a.packageManager.getInstallerPackageName(a.packageName) }.getOrNull().orEmpty())
                    "configure" -> {
                        val value = call.arguments as? Boolean
                        if (value == null || covered || !active || checking) reply.success(false)
                        else verify { ok ->
                            val saved = ok && prefs.edit().putBoolean("lock",value).commit()
                            if (saved) { protect(); if (!value || active) uncover() }
                            reply.success(saved)
                        }
                    }
                    "peek" -> reply.success(if (!active || covered) null else pending?.let {
                        mapOf("id" to it.id,"count" to it.uris.size,"text" to it.text,"error" to it.bad)
                    })
                    "discard" -> { if (pending?.id == call.arguments) pending=null; reply.success(null) }
                    "receive" -> {
                        val item = pending
                        if (item==null || item.bad || item.id!=call.arguments || !active || covered) reply.success(null)
                        else {
                            pending=null
                            scope.launch {
                                val images = try { withContext(Dispatchers.IO) { readImages(item.uris) } }
                                    catch (_:Exception) { null }
                                if (!closed) reply.success(if (!covered && active) images else null)
                            }
                        }
                    }
                    else -> reply.notImplemented()
                }
            }
        }
    }

    private fun verify(done:(Boolean)->Unit) {
        if (checking || !active || BiometricManager.from(a).canAuthenticate(auth)!=BiometricManager.BIOMETRIC_SUCCESS) {
            done(false); return
        }
        checking=true
        fun finish(ok:Boolean) { if (checking && !closed) { checking=false; done(ok) } }
        try {
            val callback=object : BiometricPrompt.AuthenticationCallback() {
                override fun onAuthenticationSucceeded(result:BiometricPrompt.AuthenticationResult) { finish(true) }
                override fun onAuthenticationError(code:Int,msg:CharSequence) { finish(false) }
            }
            val info=BiometricPrompt.PromptInfo.Builder().setTitle("Un Millón de Anuncios")
                .setSubtitle("Usa la huella o el bloqueo de tu dispositivo").setAllowedAuthenticators(auth).build()
            BiometricPrompt(a,ContextCompat.getMainExecutor(a),callback).authenticate(info)
        } catch (_:Exception) { finish(false) }
    }

    private fun protect() {
        if(enabled) a.window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        else a.window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
    }
    private fun cover() {
        if(!enabled || covered || closed) return
        val root = a.findViewById<ViewGroup>(android.R.id.content)
        val blocker=FrameLayout(a).apply {
            isClickable=true
            isFocusableInTouchMode=true
            setBackgroundColor(Color.rgb(16,46,76))
            addView(Button(a).apply {
                text="Desbloquear UMA"
                setOnClickListener { verify { if(it) uncover() } }
            }, FrameLayout.LayoutParams(-2,-2,Gravity.CENTER))
        }
        overlay=blocker
        root.importantForAccessibility=View.IMPORTANT_FOR_ACCESSIBILITY_NO_HIDE_DESCENDANTS
        root.visibility=View.INVISIBLE
        (a.window.decorView as ViewGroup).addView(blocker,ViewGroup.LayoutParams(-1,-1))
        blocker.requestFocus()
    }
    private fun uncover(){
        overlay?.let { (it.parent as? ViewGroup)?.removeView(it) }
        overlay=null
        val root = a.findViewById<ViewGroup>(android.R.id.content)
        root.visibility=View.VISIBLE
        root.importantForAccessibility=View.IMPORTANT_FOR_ACCESSIBILITY_AUTO
        notifyShare()
    }
    fun foreground(){
        active=true
        protect()
        if(enabled) cover()
        notifyShare()
    }
    fun background(){ active=false;cover() }
    fun close(){ closed=true;scope.cancel();channel?.setMethodCallHandler(null);pending=null }
    private fun notifyShare(){ if(active && !covered && pending!=null)channel?.invokeMethod("shared",null) }

    private data class Share(val id:Int,val text:String,val uris:List<Uri>,val bad:Boolean)
    private var pending:Share?=null
    private var nextId=0
    @Suppress("DEPRECATION")
    fun remember(source: Intent?):Boolean {
        if(source==null || (source.action!=Intent.ACTION_SEND && source.action!=Intent.ACTION_SEND_MULTIPLE))return false
        val id=++nextId
        pending=try {
            val type=source.type?:""
            require(type=="text/plain" || type.startsWith("image/"))
            val text=source.getCharSequenceExtra(Intent.EXTRA_TEXT)?.toString()?.trim().orEmpty()
            require(text.length<=16000)
            val photos=if(!type.startsWith("image/"))emptyList() else {
                require(source.flags and Intent.FLAG_GRANT_READ_URI_PERMISSION != 0)
                val uris=if(source.action==Intent.ACTION_SEND_MULTIPLE)
                    source.getParcelableArrayListExtra<Uri>(Intent.EXTRA_STREAM).orEmpty()
                    else listOfNotNull(source.getParcelableExtra<Uri>(Intent.EXTRA_STREAM))
                require(uris.size in 1..5)
                uris.distinct().onEach {
                    require(it.scheme=="content" && !it.authority.isNullOrBlank() && it.authority?.contains('@')==false)
                    require(a.checkUriPermission(it,android.os.Process.myPid(),android.os.Process.myUid(),Intent.FLAG_GRANT_READ_URI_PERMISSION)==PackageManager.PERMISSION_GRANTED)
                    require(a.packageManager.resolveContentProvider(it.authority!!,0)?.applicationInfo?.uid != android.os.Process.myUid())
                }
            }
            require(text.isNotBlank() || photos.isNotEmpty())
            Share(id,text,photos,false)
        }catch(_:Exception){Share(id,"",emptyList(),true)}
        source.action=Intent.ACTION_MAIN
        source.removeExtra(Intent.EXTRA_TEXT)
        source.removeExtra(Intent.EXTRA_STREAM)
        source.clipData=null
        notifyShare()
        return true
    }
    private fun readImages(uris:List<Uri>):List<Map<String,Any>> {
        var total=0
        return uris.map { uri ->
            val data=ByteArrayOutputStream()
            requireNotNull(a.contentResolver.openInputStream(uri)).use { stream ->
                val buffer=ByteArray(32768)
                while(true) {
                    val n=stream.read(buffer)
                    if(n<0)break
                    total+=n
                    require(n>0 && data.size()+n<=8*1024*1024 && total<=16*1024*1024)
                    data.write(buffer,0,n)
                }
            }
            val raw=data.toByteArray()
            val bounds=BitmapFactory.Options().also { it.inJustDecodeBounds=true }
            BitmapFactory.decodeByteArray(raw,0,raw.size,bounds)
            require(bounds.outWidth in 1..12000 && bounds.outHeight in 1..12000 &&
                bounds.outWidth.toLong()*bounds.outHeight<=50000000L)
            val ext=when(bounds.outMimeType) {
                "image/jpeg"->"jpg";"image/png"->"png";"image/webp"->"webp"
                else -> throw IllegalArgumentException("Unsupported type")
            }
            mapOf("bytes" to raw, "ext" to ext)
        }
    }
}
