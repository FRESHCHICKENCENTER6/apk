package com.fcc.admin

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.content.pm.ServiceInfo
import android.net.wifi.WifiManager
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import android.os.SystemClock
import androidx.core.app.NotificationCompat
import androidx.core.app.ServiceCompat
import org.json.JSONArray
import org.json.JSONObject
import java.io.BufferedReader
import java.io.InputStreamReader
import java.io.OutputStreamWriter
import java.net.HttpURLConnection
import java.net.URL
import java.text.SimpleDateFormat
import java.util.Locale
import java.util.TimeZone
import java.util.concurrent.Executors
import java.util.concurrent.ScheduledExecutorService
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean

class OrderMonitorService : Service() {

    private lateinit var prefs: SharedPreferences
    private lateinit var alarmPlayer: AlarmPlayer
    private lateinit var notifManager: NotificationManager
    private var scheduler: ScheduledExecutorService? = null
    private val pollInFlight = AtomicBoolean(false)
    private val shownHeadsUpIds = mutableSetOf<String>()
    private var serviceCpuLock: PowerManager.WakeLock? = null
    private var lastNotifiedRingBatchKey: String = ""

    data class PendingRingOrder(
        val id: String,
        val customerName: String,
        val area: String,
        val totalAmount: Double,
        val itemsSummary: String
    )

    override fun onCreate() {
        super.onCreate()
        prefs = getSharedPreferences(AdminConfig.PREFS_NAME, Context.MODE_PRIVATE)
        alarmPlayer = AlarmPlayer(this)
        notifManager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

        if (!prefs.contains(AdminConfig.KEY_BASELINE_CUTOFF_MS)) {
            prefs.edit()
                .putLong(AdminConfig.KEY_BASELINE_CUTOFF_MS, System.currentTimeMillis() - 30L * 60L * 1000L)
                .apply()
        }
        if (!prefs.contains(AdminConfig.KEY_RING_ENABLED)) {
            prefs.edit().putBoolean(AdminConfig.KEY_RING_ENABLED, true).apply()
        }
        if (!prefs.contains(AdminConfig.KEY_MONITOR_ENABLED)) {
            prefs.edit().putBoolean(AdminConfig.KEY_MONITOR_ENABLED, true).apply()
        }

        ensureChannels()
        MonitorStateHolder.ringEnabled = isRingEnabled()
        MonitorStateHolder.alarmVolumeZero = alarmPlayer.isAlarmStreamZero()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val action = intent?.action

        val fgType = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC or ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK
        } else {
            0
        }
        ServiceCompat.startForeground(
            this,
            AdminConfig.MONITOR_NOTIFICATION_ID,
            buildMonitorStatusNotification(0),
            fgType
        )
        MonitorStateHolder.isServiceRunning = true

        when (action) {
            AdminConfig.ACTION_STOP_MONITOR -> {
                cancelWakePollAlarm()
                releaseServiceCpuLock()
                alarmPlayer.stop()
                notifManager.cancel(AdminConfig.ALARM_NOTIFICATION_ID)
                lastNotifiedRingBatchKey = ""
                MonitorStateHolder.isRinging = false
                MonitorStateHolder.isServiceRunning = false
                MonitorStateHolder.ringingOrderIds = emptyList()
                MonitorStateHolder.ringingOrderSummary = ""
                broadcastState()
                stopSelf()
                return START_NOT_STICKY
            }
            AdminConfig.ACTION_SILENCE_RING -> {
                val extraIds = intent.getStringArrayListExtra(AdminConfig.EXTRA_ORDER_IDS)
                silenceOrders(extraIds ?: MonitorStateHolder.unacceptedOrderIds)
                alarmPlayer.stop()
                notifManager.cancel(AdminConfig.ALARM_NOTIFICATION_ID)
                lastNotifiedRingBatchKey = ""
                MonitorStateHolder.isRinging = false
                MonitorStateHolder.ringingOrderIds = emptyList()
                MonitorStateHolder.ringingOrderSummary = ""
                broadcastState()
                ensureServiceKeepAlive()
                return START_STICKY
            }
            AdminConfig.ACTION_TEST_RING -> {
                MonitorStateHolder.alarmVolumeZero = alarmPlayer.isAlarmStreamZero()
                alarmPlayer.playTestBurst(3500L) {
                    MonitorStateHolder.alarmVolumeZero = alarmPlayer.isAlarmStreamZero()
                    broadcastState()
                }
                MonitorStateHolder.ringEnabled = isRingEnabled()
                broadcastState()
                ensureServiceKeepAlive()
                return START_STICKY
            }
            AdminConfig.ACTION_SCHEDULED_TEST_CALL -> {
                // Triggered 5s later (even when phone screen is off) to test call-style lock-screen alert
                MonitorStateHolder.alarmVolumeZero = alarmPlayer.isAlarmStreamZero()
                wakeScreenForIncomingOrder()
                alarmPlayer.startLooping(testMode = true)
                MonitorStateHolder.isRinging = true
                MonitorStateHolder.ringingOrderSummary = "Test Lock-Screen Call Alert"

                val testOrder = PendingRingOrder(
                    id = "test_call_preview",
                    customerName = "Test Customer (Preview)",
                    area = "Shaniwar Peth, Solapur",
                    totalAmount = 290.0,
                    itemsSummary = "Curry Cut (1kg) — Screen-Off Alarm Test"
                )
                notifManager.notify(
                    AdminConfig.ALARM_NOTIFICATION_ID,
                    buildAlarmNotification(listOf(testOrder), ringActive = true, isTest = true)
                )
                launchIncomingCallActivityIfPossible(testOrder, listOf("test_call_preview"), isTest = true)
                broadcastState()
                ensureServiceKeepAlive()
                return START_STICKY
            }
            AdminConfig.ACTION_SYNC_CONFIG -> {
                val enabled = isRingEnabled()
                MonitorStateHolder.ringEnabled = enabled
                MonitorStateHolder.alarmVolumeZero = alarmPlayer.isAlarmStreamZero()
                if (!enabled) {
                    alarmPlayer.stop()
                    notifManager.cancel(AdminConfig.ALARM_NOTIFICATION_ID)
                    lastNotifiedRingBatchKey = ""
                    MonitorStateHolder.isRinging = false
                    MonitorStateHolder.ringingOrderIds = emptyList()
                    MonitorStateHolder.ringingOrderSummary = ""
                }
                broadcastState()
                ensureServiceKeepAlive()
                triggerAsyncPoll()
                return START_STICKY
            }
            AdminConfig.ACTION_POLL_NOW -> {
                val acceptedIds = intent.getStringArrayListExtra(AdminConfig.EXTRA_ORDER_IDS)
                if (!acceptedIds.isNullOrEmpty()) {
                    val remaining = MonitorStateHolder.unacceptedOrderIds.filterNot { acceptedIds.contains(it) }
                    MonitorStateHolder.unacceptedOrderIds = remaining
                    val remainingRing = MonitorStateHolder.ringingOrderIds.filterNot { acceptedIds.contains(it) }
                    MonitorStateHolder.ringingOrderIds = remainingRing
                    if (remainingRing.isEmpty()) {
                        alarmPlayer.stop()
                        notifManager.cancel(AdminConfig.ALARM_NOTIFICATION_ID)
                        lastNotifiedRingBatchKey = ""
                        MonitorStateHolder.isRinging = false
                        MonitorStateHolder.ringingOrderSummary = ""
                    }
                    broadcastState()
                }
                ensureServiceKeepAlive()
                triggerAsyncPoll()
                return START_STICKY
            }
            else -> {
                ensureServiceKeepAlive()
                triggerAsyncPoll()
                return START_STICKY
            }
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onDestroy() {
        cancelWakePollAlarm()
        scheduler?.shutdownNow()
        scheduler = null
        alarmPlayer.stop()
        releaseServiceCpuLock()
        MonitorStateHolder.isServiceRunning = false
        MonitorStateHolder.isRinging = false
        super.onDestroy()
    }

    private fun ensureServiceKeepAlive() {
        acquireServiceCpuLock()
        ensurePollLoopRunning()
        scheduleNextWakePoll(12_000L)
    }

    private fun acquireServiceCpuLock() {
        try {
            if (serviceCpuLock?.isHeld == true) return
            val pm = getSystemService(Context.POWER_SERVICE) as? PowerManager ?: return
            val lock = pm.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "FCCAdmin:MonitorServiceCpu")
            lock.setReferenceCounted(false)
            lock.acquire()
            serviceCpuLock = lock
        } catch (_: Exception) {
        }
    }

    private fun releaseServiceCpuLock() {
        try {
            if (serviceCpuLock?.isHeld == true) serviceCpuLock?.release()
        } catch (_: Exception) {
        } finally {
            serviceCpuLock = null
        }
    }

    private fun scheduleNextWakePoll(delayMs: Long) {
        if (!prefs.getBoolean(AdminConfig.KEY_MONITOR_ENABLED, true)) return
        try {
            val am = getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
            val intent = Intent(this, WakePollReceiver::class.java).apply {
                action = AdminConfig.ACTION_POLL_NOW
            }
            val pi = PendingIntent.getBroadcast(
                this,
                401,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            val triggerAt = SystemClock.elapsedRealtime() + delayMs
            val canExact = Build.VERSION.SDK_INT < Build.VERSION_CODES.S || am.canScheduleExactAlarms()
            if (canExact) {
                am.setExactAndAllowWhileIdle(AlarmManager.ELAPSED_REALTIME_WAKEUP, triggerAt, pi)
            } else {
                am.setAndAllowWhileIdle(AlarmManager.ELAPSED_REALTIME_WAKEUP, triggerAt, pi)
            }
        } catch (_: Exception) {
        }
    }

    private fun cancelWakePollAlarm() {
        try {
            val am = getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
            val intent = Intent(this, WakePollReceiver::class.java).apply {
                action = AdminConfig.ACTION_POLL_NOW
            }
            val pi = PendingIntent.getBroadcast(
                this,
                401,
                intent,
                PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE
            )
            if (pi != null) am.cancel(pi)
        } catch (_: Exception) {
        }
    }

    private fun ensurePollLoopRunning() {
        if (scheduler != null && !scheduler!!.isShutdown) return
        val exec = Executors.newSingleThreadScheduledExecutor()
        exec.scheduleWithFixedDelay({
            runPollSafely()
        }, 0L, 10L, TimeUnit.SECONDS)
        scheduler = exec
    }

    private fun triggerAsyncPoll() {
        scheduler?.execute { runPollSafely() }
    }

    private fun isRingEnabled(): Boolean = prefs.getBoolean(AdminConfig.KEY_RING_ENABLED, true)

    private fun getSilencedIds(): MutableSet<String> {
        return (prefs.getStringSet(AdminConfig.KEY_SILENCED_IDS, emptySet()) ?: emptySet()).toMutableSet()
    }

    private fun saveSilencedIds(ids: Set<String>) {
        prefs.edit().putStringSet(AdminConfig.KEY_SILENCED_IDS, HashSet(ids)).apply()
    }

    private fun silenceOrders(ids: Collection<String>) {
        if (ids.isEmpty()) return
        val set = getSilencedIds()
        set.addAll(ids)
        saveSilencedIds(set)
    }

    @Suppress("DEPRECATION")
    private fun acquireBriefWifiLock(): WifiManager.WifiLock? {
        return try {
            val wm = applicationContext.getSystemService(Context.WIFI_SERVICE) as? WifiManager ?: return null
            val mode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                WifiManager.WIFI_MODE_FULL_LOW_LATENCY
            } else {
                WifiManager.WIFI_MODE_FULL_HIGH_PERF
            }
            wm.createWifiLock(mode, "FCCAdmin:PollWifiLock").apply {
                setReferenceCounted(false)
                acquire()
            }
        } catch (_: Exception) {
            null
        }
    }

    private fun runPollSafely() {
        if (!pollInFlight.compareAndSet(false, true)) return
        val wifiLock = acquireBriefWifiLock()
        try {
            // Re-arm hardware wakeup alarm so screen-off Doze continues waking cleanly
            scheduleNextWakePoll(12_000L)

            var ordersJson = fetchRecentOrdersJson()
            if (ordersJson == null) {
                MonitorStateHolder.lastError = "Connection error checking orders"
                broadcastState()
                return
            }

            val nowMs = System.currentTimeMillis()
            val twoHoursAgoMs = nowMs - 2L * 60L * 60L * 1000L
            var hasRecentPending = false
            for (i in 0 until ordersJson.length()) {
                val obj = ordersJson.optJSONObject(i) ?: continue
                val merchId = obj.optString("merchant_order_id", "")
                val payStatus = obj.optString("payment_status", "").uppercase(Locale.ROOT)
                val ts = parseIsoMillis(obj.optString("created_at", ""))
                if (merchId.isNotEmpty() && payStatus == "PENDING" && ts >= twoHoursAgoMs) {
                    hasRecentPending = true
                    break
                }
            }

            val lastRec = prefs.getLong(AdminConfig.KEY_LAST_RECONCILE_MS, 0L)
            if (hasRecentPending && (nowMs - lastRec > 15_000L)) {
                prefs.edit().putLong(AdminConfig.KEY_LAST_RECONCILE_MS, nowMs).apply()
                val reconciledNewlyPaid = triggerPhonePeReconcile()
                if (reconciledNewlyPaid) {
                    ordersJson = fetchRecentOrdersJson() ?: ordersJson
                }
            }

            val baselineMs = prefs.getLong(AdminConfig.KEY_BASELINE_CUTOFF_MS, nowMs - 30L * 60L * 1000L)
            val activeNew = mutableListOf<PendingRingOrder>()
            for (i in 0 until ordersJson.length()) {
                val o = ordersJson.optJSONObject(i) ?: continue
                val id = o.optString("id", "").trim()
                if (id.isEmpty()) continue
                val payStatus = o.optString("payment_status", "").uppercase(Locale.ROOT)
                val merchId = o.optString("merchant_order_id", "")
                val isPaid = payStatus == "PAID" || (payStatus.isEmpty() && merchId.isEmpty())
                if (!isPaid) continue

                val ordStatus = o.optString("order_status", "").trim().lowercase(Locale.ROOT)
                if (ordStatus.isNotEmpty() && ordStatus != "new") {
                    MonitorStateHolder.pendingAcceptUntilMs.remove(id)
                    continue
                }
                val acceptGrace = MonitorStateHolder.pendingAcceptUntilMs[id] ?: 0L
                if (acceptGrace > nowMs) continue
                MonitorStateHolder.pendingAcceptUntilMs.remove(id)

                val paidTs = parseIsoMillis(o.optString("paid_at", ""))
                val createdTs = parseIsoMillis(o.optString("created_at", ""))
                val effectiveTs = maxOf(paidTs, createdTs)
                if (effectiveTs > 0L && effectiveTs < baselineMs) continue

                val itemsArr = o.optJSONArray("items")
                val itemNames = mutableListOf<String>()
                if (itemsArr != null) {
                    for (j in 0 until itemsArr.length()) {
                        val itObj = itemsArr.optJSONObject(j) ?: continue
                        val nm = itObj.optString("name", "Item").trim()
                        val qty = itObj.optDouble("qty", 1.0)
                        val unit = itObj.optString("unit", "kg").trim()
                        val qtyStr = if (qty % 1.0 == 0.0) qty.toInt().toString() else qty.toString()
                        itemNames.add("$nm (${qtyStr}${unit})")
                    }
                }

                activeNew.add(
                    PendingRingOrder(
                        id = id,
                        customerName = o.optString("customer_name", "Customer").ifBlank { "Customer" },
                        area = o.optString("area", "").trim(),
                        totalAmount = o.optDouble("total_amount", 0.0),
                        itemsSummary = itemNames.take(3).joinToString(", ")
                    )
                )
            }

            val activeIdSet = activeNew.map { it.id }.toSet()
            val silenced = getSilencedIds()
            val prunedSilenced = silenced.filter { activeIdSet.contains(it) }.toSet()
            if (prunedSilenced.size != silenced.size) {
                saveSilencedIds(prunedSilenced)
            }
            shownHeadsUpIds.retainAll(activeIdSet)

            val unmutedOrders = activeNew.filter { !prunedSilenced.contains(it.id) }
            val ringOn = isRingEnabled()

            MonitorStateHolder.ringEnabled = ringOn
            MonitorStateHolder.alarmVolumeZero = alarmPlayer.isAlarmStreamZero()
            MonitorStateHolder.unacceptedOrderIds = activeNew.map { it.id }
            MonitorStateHolder.lastPollAtMs = System.currentTimeMillis()
            MonitorStateHolder.lastError = null

            if (unmutedOrders.isNotEmpty() && ringOn) {
                val first = unmutedOrders.first()
                val summary = if (unmutedOrders.size == 1) {
                    "${first.customerName} • ₹${first.totalAmount.toInt()}" +
                        (if (first.area.isNotEmpty()) " • ${first.area}" else "")
                } else {
                    "${unmutedOrders.size} New Paid Orders (${first.customerName} +${unmutedOrders.size - 1} more)"
                }

                MonitorStateHolder.isRinging = true
                MonitorStateHolder.ringingOrderIds = unmutedOrders.map { it.id }
                MonitorStateHolder.ringingOrderSummary = summary

                alarmPlayer.startLooping(testMode = false)

                val batchKey = unmutedOrders.map { it.id }.sorted().joinToString(",")
                if (batchKey != lastNotifiedRingBatchKey) {
                    lastNotifiedRingBatchKey = batchKey
                    wakeScreenForIncomingOrder()
                    notifManager.notify(
                        AdminConfig.ALARM_NOTIFICATION_ID,
                        buildAlarmNotification(unmutedOrders, ringActive = true, isTest = false)
                    )
                    launchIncomingCallActivityIfPossible(
                        first,
                        unmutedOrders.map { it.id },
                        isTest = false
                    )
                }
            } else if (!alarmPlayer.isTestMode) {
                lastNotifiedRingBatchKey = ""
                if (alarmPlayer.isPlaying || MonitorStateHolder.isRinging) {
                    alarmPlayer.stop()
                }
                MonitorStateHolder.isRinging = false
                MonitorStateHolder.ringingOrderIds = emptyList()
                MonitorStateHolder.ringingOrderSummary = ""

                if (activeNew.isEmpty()) {
                    notifManager.cancel(AdminConfig.ALARM_NOTIFICATION_ID)
                } else if (!ringOn && unmutedOrders.any { !shownHeadsUpIds.contains(it.id) }) {
                    unmutedOrders.forEach { shownHeadsUpIds.add(it.id) }
                    notifManager.notify(
                        AdminConfig.ALARM_NOTIFICATION_ID,
                        buildAlarmNotification(unmutedOrders, ringActive = false, isTest = false)
                    )
                } else if (unmutedOrders.isEmpty()) {
                    notifManager.cancel(AdminConfig.ALARM_NOTIFICATION_ID)
                }
            }

            notifManager.notify(
                AdminConfig.MONITOR_NOTIFICATION_ID,
                buildMonitorStatusNotification(activeNew.size)
            )
            broadcastState()
        } catch (e: Exception) {
            MonitorStateHolder.lastError = e.message ?: "Monitor error"
            broadcastState()
        } finally {
            try {
                if (wifiLock?.isHeld == true) wifiLock.release()
            } catch (_: Exception) {
            }
            pollInFlight.set(false)
        }
    }

    @Suppress("DEPRECATION")
    private fun wakeScreenForIncomingOrder() {
        try {
            val pm = getSystemService(Context.POWER_SERVICE) as? PowerManager ?: return
            if (!pm.isInteractive) {
                val screenLock = pm.newWakeLock(
                    PowerManager.SCREEN_BRIGHT_WAKE_LOCK or
                        PowerManager.ACQUIRE_CAUSES_WAKEUP or
                        PowerManager.ON_AFTER_RELEASE,
                    "FCCAdmin:IncomingOrderScreenWake"
                )
                screenLock.setReferenceCounted(false)
                screenLock.acquire(15_000L)
            }
        } catch (_: Exception) {
        }
    }

    private fun buildIncomingCallIntent(
        first: PendingRingOrder,
        orderIds: List<String>,
        isTest: Boolean
    ): Intent {
        val title = if (isTest) {
            "TEST LOCK-SCREEN ORDER CALL"
        } else if (orderIds.size == 1) {
            "INCOMING PAID ORDER"
        } else {
            "${orderIds.size} NEW PAID ORDERS!"
        }
        return Intent(this, IncomingOrderActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                Intent.FLAG_ACTIVITY_SINGLE_TOP or
                Intent.FLAG_ACTIVITY_CLEAR_TOP
            putStringArrayListExtra(AdminConfig.EXTRA_ORDER_IDS, ArrayList(orderIds))
            putExtra(AdminConfig.EXTRA_ORDER_TITLE, title)
            putExtra(AdminConfig.EXTRA_ORDER_CUSTOMER, first.customerName)
            putExtra(AdminConfig.EXTRA_ORDER_AREA, first.area)
            putExtra(AdminConfig.EXTRA_ORDER_ITEMS, first.itemsSummary)
            putExtra(AdminConfig.EXTRA_ORDER_AMOUNT, "₹${first.totalAmount.toInt()}")
            putExtra(AdminConfig.EXTRA_IS_TEST, isTest)
        }
    }

    private fun launchIncomingCallActivityIfPossible(
        first: PendingRingOrder,
        orderIds: List<String>,
        isTest: Boolean
    ) {
        try {
            val pm = getSystemService(Context.POWER_SERVICE) as? PowerManager
            val screenOff = pm != null && !pm.isInteractive
            if (screenOff || isTest) {
                startActivity(buildIncomingCallIntent(first, orderIds, isTest))
            }
        } catch (_: Exception) {
        }
    }

    private fun fetchRecentOrdersJson(): JSONArray? {
        val urlStr = AdminConfig.SUPABASE_URL +
            "/rest/v1/orders?select=id,customer_name,phone,area,items,total_amount,payment_status,order_status,merchant_order_id,paid_at,created_at&order=created_at.desc&limit=40"
        var conn: HttpURLConnection? = null
        return try {
            conn = (URL(urlStr).openConnection() as HttpURLConnection).apply {
                requestMethod = "GET"
                connectTimeout = 7000
                readTimeout = 7000
                setRequestProperty("apikey", AdminConfig.SUPABASE_ANON_KEY)
                setRequestProperty("Authorization", "Bearer ${AdminConfig.SUPABASE_ANON_KEY}")
                setRequestProperty("Accept", "application/json")
            }
            if (conn.responseCode !in 200..299) return null
            val text = BufferedReader(InputStreamReader(conn.inputStream, Charsets.UTF_8)).use { it.readText() }
            JSONArray(text)
        } catch (_: Exception) {
            null
        } finally {
            conn?.disconnect()
        }
    }

    private fun triggerPhonePeReconcile(): Boolean {
        var conn: HttpURLConnection? = null
        return try {
            conn = (URL(AdminConfig.API_NOTIFY_URL).openConnection() as HttpURLConnection).apply {
                requestMethod = "POST"
                connectTimeout = 6000
                readTimeout = 6000
                doOutput = true
                setRequestProperty("Content-Type", "application/json")
            }
            OutputStreamWriter(conn.outputStream, Charsets.UTF_8).use {
                it.write("""{"action":"reconcile","limit":5}""")
                it.flush()
            }
            if (conn.responseCode !in 200..299) return false
            val text = BufferedReader(InputStreamReader(conn.inputStream, Charsets.UTF_8)).use { it.readText() }
            val json = JSONObject(text)
            val arr = json.optJSONArray("newlyPaidOrderIds")
            arr != null && arr.length() > 0
        } catch (_: Exception) {
            false
        } finally {
            conn?.disconnect()
        }
    }

    private fun parseIsoMillis(raw: String): Long {
        if (raw.isBlank()) return 0L
        val cleaned = raw.trim()
            .replace(Regex("\\.\\d+"), "")
            .replace("Z", "+0000")
            .replace(Regex("([+-]\\d{2}):(\\d{2})$"), "$1$2")
        val patterns = listOf(
            "yyyy-MM-dd'T'HH:mm:ssZ",
            "yyyy-MM-dd'T'HH:mm:ss"
        )
        for (p in patterns) {
            try {
                val sdf = SimpleDateFormat(p, Locale.US)
                sdf.timeZone = TimeZone.getTimeZone("UTC")
                val d = sdf.parse(cleaned)
                if (d != null) return d.time
            } catch (_: Exception) {
            }
        }
        return 0L
    }

    private fun ensureChannels() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val monChannel = NotificationChannel(
            AdminConfig.CHANNEL_MONITOR_ID,
            "Background Order Monitor",
            NotificationManager.IMPORTANCE_LOW
        ).apply {
            description = "Keeps FCC Admin listening for new paid orders even when screen is off or app is closed"
            setShowBadge(false)
            setSound(null, null)
        }
        val alarmChannel = NotificationChannel(
            AdminConfig.CHANNEL_ALARM_ID,
            "Incoming Paid Order Calls",
            NotificationManager.IMPORTANCE_HIGH
        ).apply {
            description = "Full-screen urgent call-style alerts for new paid orders"
            lockscreenVisibility = Notification.VISIBILITY_PUBLIC
            setBypassDnd(true)
            setSound(null, null)
            enableVibration(false)
        }
        notifManager.createNotificationChannel(monChannel)
        notifManager.createNotificationChannel(alarmChannel)
    }

    private fun buildMonitorStatusNotification(unacceptedCount: Int): Notification {
        val openIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
        }
        val openPi = PendingIntent.getActivity(
            this,
            10,
            openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val ringTag = if (isRingEnabled()) "Ring: ON" else "Ring: OFF"
        val sub = if (unacceptedCount > 0) {
            "$unacceptedCount new order(s) waiting acceptance • $ringTag"
        } else {
            "Screen-off monitor active (10s) • $ringTag"
        }

        return NotificationCompat.Builder(this, AdminConfig.CHANNEL_MONITOR_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle("FCC Admin Active")
            .setContentText(sub)
            .setOngoing(true)
            .setSilent(true)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setContentIntent(openPi)
            .build()
    }

    private fun buildAlarmNotification(
        orders: List<PendingRingOrder>,
        ringActive: Boolean,
        isTest: Boolean
    ): Notification {
        val first = orders.first()
        val idsList = ArrayList(orders.map { it.id })

        val incomingCallIntent = buildIncomingCallIntent(first, idsList, isTest)
        val fullScreenPi = PendingIntent.getActivity(
            this,
            14,
            incomingCallIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val openMainIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
        }
        val openMainPi = PendingIntent.getActivity(
            this,
            11,
            openMainIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val acceptIntent = Intent(this, NotificationActionReceiver::class.java).apply {
            action = if (isTest) AdminConfig.ACTION_SILENCE_RING else AdminConfig.ACTION_ACCEPT_ORDERS
            putStringArrayListExtra(AdminConfig.EXTRA_ORDER_IDS, idsList)
        }
        val acceptPi = PendingIntent.getBroadcast(
            this,
            12,
            acceptIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val silenceIntent = Intent(this, NotificationActionReceiver::class.java).apply {
            action = AdminConfig.ACTION_SILENCE_RING
            putStringArrayListExtra(AdminConfig.EXTRA_ORDER_IDS, idsList)
        }
        val silencePi = PendingIntent.getBroadcast(
            this,
            13,
            silenceIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val title = if (isTest) {
            "Test Order Call • ₹${first.totalAmount.toInt()}"
        } else if (orders.size == 1) {
            "New Paid Order • ₹${first.totalAmount.toInt()}"
        } else {
            "${orders.size} New Paid Orders Waiting!"
        }

        val bodyLines = buildString {
            append(first.customerName)
            if (first.area.isNotEmpty()) append(" · ${first.area}")
            if (first.itemsSummary.isNotEmpty()) append("\n${first.itemsSummary}")
        }

        val acceptLabel = if (isTest) {
            "Stop Test"
        } else if (orders.size == 1) {
            "Accept Order"
        } else {
            "Accept All (${orders.size})"
        }

        val builder = NotificationCompat.Builder(this, AdminConfig.CHANNEL_ALARM_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(title)
            .setContentText(bodyLines)
            .setStyle(NotificationCompat.BigTextStyle().bigText(bodyLines))
            .setPriority(NotificationCompat.PRIORITY_MAX)
            .setCategory(NotificationCompat.CATEGORY_CALL)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setOngoing(ringActive)
            .setAutoCancel(!ringActive)
            .setOnlyAlertOnce(false)
            .setContentIntent(if (ringActive) fullScreenPi else openMainPi)
            .addAction(0, acceptLabel, acceptPi)

        if (ringActive) {
            builder.addAction(0, "Silence", silencePi)
            builder.setFullScreenIntent(fullScreenPi, true)
        }

        return builder.build()
    }

    private fun broadcastState() {
        val b = Intent(AdminConfig.BROADCAST_STATE_CHANGED).apply {
            `package` = packageName
        }
        sendBroadcast(b)
    }
}
