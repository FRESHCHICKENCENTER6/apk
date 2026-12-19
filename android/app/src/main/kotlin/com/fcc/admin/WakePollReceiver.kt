package com.fcc.admin

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.PowerManager
import androidx.core.content.ContextCompat

class WakePollReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val prefs = context.getSharedPreferences(AdminConfig.PREFS_NAME, Context.MODE_PRIVATE)
        if (!prefs.getBoolean(AdminConfig.KEY_MONITOR_ENABLED, true)) return

        // Hold brief CPU wake lock across service handoff so Doze sleep does not suspend the poll
        try {
            val pm = context.getSystemService(Context.POWER_SERVICE) as? PowerManager
            val lock = pm?.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "FCCAdmin:WakePollHandoff")
            lock?.setReferenceCounted(false)
            lock?.acquire(15_000L)
        } catch (_: Exception) {
        }

        val actionToRun = if (intent.action == AdminConfig.ACTION_SCHEDULED_TEST_CALL) {
            AdminConfig.ACTION_SCHEDULED_TEST_CALL
        } else {
            AdminConfig.ACTION_POLL_NOW
        }

        val svcIntent = Intent(context, OrderMonitorService::class.java).apply {
            action = actionToRun
        }
        try {
            ContextCompat.startForegroundService(context, svcIntent)
        } catch (_: Exception) {
        }
    }
}
