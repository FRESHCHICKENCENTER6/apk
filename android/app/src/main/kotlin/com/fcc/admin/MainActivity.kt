package com.fcc.admin

import android.Manifest
import android.annotation.SuppressLint
import android.app.AlarmManager
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.PowerManager
import android.os.SystemClock
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    private var eventSink: EventChannel.EventSink? = null

    private val stateReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            eventSink?.success(buildStateMap())
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(true)
            setTurnScreenOn(true)
        }

        val filter = IntentFilter(AdminConfig.BROADCAST_STATE_CHANGED)
        ContextCompat.registerReceiver(this, stateReceiver, filter, ContextCompat.RECEIVER_NOT_EXPORTED)

        val prefs = getSharedPreferences(AdminConfig.PREFS_NAME, Context.MODE_PRIVATE)
        if (prefs.getBoolean(AdminConfig.KEY_MONITOR_ENABLED, true)) {
            startMonitorService(AdminConfig.ACTION_START_MONITOR)
        }
        requestNotificationPermissionIfNeeded()
    }

    override fun onResume() {
        super.onResume()
        eventSink?.success(buildStateMap())
    }

    override fun onDestroy() {
        try {
            unregisterReceiver(stateReceiver)
        } catch (_: Exception) {
        }
        super.onDestroy()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.fcc.admin/ring")
            .setMethodCallHandler { call, result ->
                val prefs = getSharedPreferences(AdminConfig.PREFS_NAME, Context.MODE_PRIVATE)
                when (call.method) {
                    "getState" -> result.success(buildStateMap())
                    "startService" -> {
                        prefs.edit().putBoolean(AdminConfig.KEY_MONITOR_ENABLED, true).apply()
                        startMonitorService(AdminConfig.ACTION_START_MONITOR)
                        result.success(buildStateMap())
                    }
                    "stopService" -> {
                        prefs.edit().putBoolean(AdminConfig.KEY_MONITOR_ENABLED, false).apply()
                        startMonitorService(AdminConfig.ACTION_STOP_MONITOR)
                        result.success(buildStateMap())
                    }
                    "setRingEnabled" -> {
                        val enabled = call.argument<Boolean>("enabled") ?: true
                        prefs.edit().putBoolean(AdminConfig.KEY_RING_ENABLED, enabled).apply()
                        MonitorStateHolder.ringEnabled = enabled
                        startMonitorService(AdminConfig.ACTION_SYNC_CONFIG)
                        result.success(buildStateMap())
                    }
                    "testRing" -> {
                        startMonitorService(AdminConfig.ACTION_TEST_RING)
                        result.success(true)
                    }
                    "scheduleDelayedTestCall" -> {
                        val delaySec = call.argument<Int>("delaySeconds") ?: 5
                        scheduleDelayedTestCall(delaySec)
                        result.success(true)
                    }
                    "silenceCurrentRing" -> {
                        val orderIds = call.argument<List<String>>("orderIds") ?: emptyList()
                        startMonitorService(AdminConfig.ACTION_SILENCE_RING, ArrayList(orderIds))
                        result.success(true)
                    }
                    "notifyOrderAccepted" -> {
                        val orderId = call.argument<String>("orderId") ?: ""
                        val ids = if (orderId.isNotEmpty()) arrayListOf(orderId) else arrayListOf()
                        startMonitorService(AdminConfig.ACTION_POLL_NOW, ids)
                        result.success(true)
                    }
                    "triggerPollNow" -> {
                        startMonitorService(AdminConfig.ACTION_POLL_NOW)
                        result.success(true)
                    }
                    "requestBatteryOptimization" -> {
                        requestIgnoreBatteryOptimizations()
                        result.success(true)
                    }
                    "requestFullScreenIntentPermission" -> {
                        requestFullScreenIntentPermission()
                        result.success(true)
                    }
                    "requestNotificationPermission" -> {
                        requestNotificationPermissionIfNeeded()
                        result.success(hasNotificationPermission())
                    }
                    else -> result.notImplemented()
                }
            }

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, "com.fcc.admin/ring_events")
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    eventSink = events
                    events?.success(buildStateMap())
                }

                override fun onCancel(arguments: Any?) {
                    eventSink = null
                }
            })
    }

    private fun startMonitorService(action: String, orderIds: ArrayList<String>? = null) {
        val intent = Intent(this, OrderMonitorService::class.java).apply {
            this.action = action
            if (orderIds != null && orderIds.isNotEmpty()) {
                putStringArrayListExtra(AdminConfig.EXTRA_ORDER_IDS, orderIds)
            }
        }
        try {
            ContextCompat.startForegroundService(this, intent)
        } catch (_: Exception) {
        }
    }

    private fun scheduleDelayedTestCall(delaySeconds: Int) {
        try {
            val am = getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
            val intent = Intent(this, WakePollReceiver::class.java).apply {
                action = AdminConfig.ACTION_SCHEDULED_TEST_CALL
            }
            val pi = PendingIntent.getBroadcast(
                this,
                402,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            val triggerAt = SystemClock.elapsedRealtime() + (delaySeconds.coerceIn(2, 30) * 1000L)
            val canExact = Build.VERSION.SDK_INT < Build.VERSION_CODES.S || am.canScheduleExactAlarms()
            if (canExact) {
                am.setExactAndAllowWhileIdle(AlarmManager.ELAPSED_REALTIME_WAKEUP, triggerAt, pi)
            } else {
                am.setAndAllowWhileIdle(AlarmManager.ELAPSED_REALTIME_WAKEUP, triggerAt, pi)
            }
        } catch (_: Exception) {
        }
    }

    private fun hasNotificationPermission(): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            ContextCompat.checkSelfPermission(this, Manifest.permission.POST_NOTIFICATIONS) ==
                PackageManager.PERMISSION_GRANTED
        } else {
            true
        }
    }

    private fun requestNotificationPermissionIfNeeded() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU && !hasNotificationPermission()) {
            ActivityCompat.requestPermissions(
                this,
                arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                2001
            )
        }
    }

    private fun isIgnoringBatteryOptimizations(): Boolean {
        return try {
            val pm = getSystemService(Context.POWER_SERVICE) as? PowerManager ?: return true
            pm.isIgnoringBatteryOptimizations(packageName)
        } catch (_: Exception) {
            true
        }
    }

    private fun canUseFullScreenIntentCompat(): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            try {
                val nm = getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
                nm?.canUseFullScreenIntent() ?: true
            } catch (_: Exception) {
                true
            }
        } else {
            true
        }
    }

    private fun requestFullScreenIntentPermission() {
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                val intent = Intent(
                    Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT,
                    Uri.parse("package:$packageName")
                )
                startActivity(intent)
                return
            }
            val intent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                data = Uri.parse("package:$packageName")
            }
            startActivity(intent)
        } catch (_: Exception) {
        }
    }

    @SuppressLint("BatteryLife")
    private fun requestIgnoreBatteryOptimizations() {
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && !isIgnoringBatteryOptimizations()) {
                val intent = Intent(
                    Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS,
                    Uri.parse("package:$packageName")
                )
                startActivity(intent)
            } else {
                val intent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                    data = Uri.parse("package:$packageName")
                }
                startActivity(intent)
            }
        } catch (_: Exception) {
        }
    }

    private fun buildStateMap(): Map<String, Any?> {
        val prefs = getSharedPreferences(AdminConfig.PREFS_NAME, Context.MODE_PRIVATE)
        val ringEnabled = prefs.getBoolean(AdminConfig.KEY_RING_ENABLED, true)
        val monitorEnabled = prefs.getBoolean(AdminConfig.KEY_MONITOR_ENABLED, true)
        return mapOf(
            "serviceRunning" to MonitorStateHolder.isServiceRunning,
            "monitorEnabled" to monitorEnabled,
            "ringEnabled" to ringEnabled,
            "isRinging" to MonitorStateHolder.isRinging,
            "ringingOrderIds" to MonitorStateHolder.ringingOrderIds,
            "ringingOrderSummary" to MonitorStateHolder.ringingOrderSummary,
            "unacceptedOrderIds" to MonitorStateHolder.unacceptedOrderIds,
            "hasNotifPermission" to hasNotificationPermission(),
            "isBatteryIgnored" to isIgnoringBatteryOptimizations(),
            "canUseFullScreenIntent" to canUseFullScreenIntentCompat(),
            "alarmVolumeZero" to MonitorStateHolder.alarmVolumeZero,
            "lastError" to MonitorStateHolder.lastError
        )
    }
}
