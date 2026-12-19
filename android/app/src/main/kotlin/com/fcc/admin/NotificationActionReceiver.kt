package com.fcc.admin

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import androidx.core.content.ContextCompat
import java.io.OutputStreamWriter
import java.net.HttpURLConnection
import java.net.URL
import java.net.URLEncoder
import java.util.concurrent.Executors

class NotificationActionReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val action = intent.action ?: return
        val orderIds = intent.getStringArrayListExtra(AdminConfig.EXTRA_ORDER_IDS) ?: arrayListOf()

        if (action == AdminConfig.ACTION_SILENCE_RING) {
            val svcIntent = Intent(context, OrderMonitorService::class.java).apply {
                this.action = AdminConfig.ACTION_SILENCE_RING
                putStringArrayListExtra(AdminConfig.EXTRA_ORDER_IDS, orderIds)
            }
            ContextCompat.startForegroundService(context, svcIntent)
            return
        }

        if (action == AdminConfig.ACTION_ACCEPT_ORDERS && orderIds.isNotEmpty()) {
            val graceUntil = System.currentTimeMillis() + 8_000L
            for (id in orderIds) {
                MonitorStateHolder.pendingAcceptUntilMs[id] = graceUntil
            }
            // Stop sound immediately, then patch order_status = 'preparing' on Supabase
            val silenceFirst = Intent(context, OrderMonitorService::class.java).apply {
                this.action = AdminConfig.ACTION_POLL_NOW
                putStringArrayListExtra(AdminConfig.EXTRA_ORDER_IDS, orderIds)
            }
            ContextCompat.startForegroundService(context, silenceFirst)

            val pendingResult = goAsync()
            Executors.newSingleThreadExecutor().execute {
                try {
                    for (id in orderIds) {
                        patchOrderStatusToPreparing(id)
                    }
                    val refreshIntent = Intent(context, OrderMonitorService::class.java).apply {
                        this.action = AdminConfig.ACTION_POLL_NOW
                    }
                    ContextCompat.startForegroundService(context, refreshIntent)
                } finally {
                    pendingResult.finish()
                }
            }
        }
    }

    private fun patchOrderStatusToPreparing(orderId: String): Boolean {
        val encodedId = URLEncoder.encode(orderId, "UTF-8")
        val urlStr = "${AdminConfig.SUPABASE_URL}/rest/v1/orders?id=eq.$encodedId"
        var conn: HttpURLConnection? = null
        return try {
            conn = (URL(urlStr).openConnection() as HttpURLConnection).apply {
                requestMethod = "PATCH"
                connectTimeout = 7000
                readTimeout = 7000
                doOutput = true
                setRequestProperty("apikey", AdminConfig.SUPABASE_ANON_KEY)
                setRequestProperty("Authorization", "Bearer ${AdminConfig.SUPABASE_ANON_KEY}")
                setRequestProperty("Content-Type", "application/json")
                setRequestProperty("Prefer", "return=minimal")
            }
            OutputStreamWriter(conn.outputStream, Charsets.UTF_8).use {
                it.write("""{"order_status":"preparing"}""")
                it.flush()
            }
            conn.responseCode in 200..299
        } catch (_: Exception) {
            false
        } finally {
            conn?.disconnect()
        }
    }
}
