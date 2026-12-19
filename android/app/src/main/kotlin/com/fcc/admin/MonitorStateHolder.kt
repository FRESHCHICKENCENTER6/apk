package com.fcc.admin

import java.util.concurrent.ConcurrentHashMap

object MonitorStateHolder {
    val pendingAcceptUntilMs = ConcurrentHashMap<String, Long>()

    @Volatile
    var isServiceRunning: Boolean = false

    @Volatile
    var isRinging: Boolean = false

    @Volatile
    var ringEnabled: Boolean = true

    @Volatile
    var ringingOrderIds: List<String> = emptyList()

    @Volatile
    var ringingOrderSummary: String = ""

    @Volatile
    var unacceptedOrderIds: List<String> = emptyList()

    @Volatile
    var lastPollAtMs: Long = 0L

    @Volatile
    var lastError: String? = null

    @Volatile
    var alarmVolumeZero: Boolean = false
}
