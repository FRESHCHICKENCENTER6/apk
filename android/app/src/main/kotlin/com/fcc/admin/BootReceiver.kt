package com.fcc.admin

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import androidx.core.content.ContextCompat

class BootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val act = intent.action ?: return
        if (act == Intent.ACTION_BOOT_COMPLETED || act == Intent.ACTION_MY_PACKAGE_REPLACED) {
            val prefs = context.getSharedPreferences(AdminConfig.PREFS_NAME, Context.MODE_PRIVATE)
            val monitorEnabled = prefs.getBoolean(AdminConfig.KEY_MONITOR_ENABLED, true)
            if (monitorEnabled) {
                val svcIntent = Intent(context, OrderMonitorService::class.java).apply {
                    action = AdminConfig.ACTION_START_MONITOR
                }
                try {
                    ContextCompat.startForegroundService(context, svcIntent)
                } catch (_: Exception) {
                }
            }
        }
    }
}
