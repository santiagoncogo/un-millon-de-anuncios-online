package com.unmillondeanuncios.app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/** Fixed, offline test fixtures. This file and its manifest entry exist only in lab APKs. */
class UmaLabNotice: BroadcastReceiver() {
    override fun onReceive(c: Context, source: Intent) {
        if (c.packageName != "com.unmillondeanuncios.app.lab") return
        val data = when(source.getStringExtra("fixture")) {
            "play" -> mapOf("id" to "lab-play", "context" to "uma_play_alpha", "title" to "Nueva versión de UMA",
                "body" to "Actualiza Un Millón de Anuncios en Google Play.")
            "reaction" -> mapOf("id" to "lab-reaction", "context" to "reaction", "title" to "Nueva reacción",
                "body" to "Ana reaccionó a tu anuncio Bicicleta en Malabo.", "url" to "/anuncios/?id=123")
            else -> return
        }
        UmaPush.account(c, data)
    }
}
