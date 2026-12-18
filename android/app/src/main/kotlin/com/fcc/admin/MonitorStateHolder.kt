package com.fcc.admin

object MonitorStateHolder {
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
}
