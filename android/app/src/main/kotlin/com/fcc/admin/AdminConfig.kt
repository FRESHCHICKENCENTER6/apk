package com.fcc.admin

object AdminConfig {
    const val SUPABASE_URL = "https://bcyyuovgskspnzarjnwq.supabase.co"
    const val SUPABASE_ANON_KEY =
        "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImJjeXl1b3Znc2tzcG56YXJqbndxIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzUwNTEwNTcsImV4cCI6MjA5MDYyNzA1N30.4avWDx_FI7snOoT9d-gg8KCIhmJYkBWHuPcHtHpgSBg"
    const val API_NOTIFY_URL = "https://freshchickencenter.in/api/notify"

    const val PREFS_NAME = "fcc_admin_native_prefs"
    const val KEY_RING_ENABLED = "ring_enabled"
    const val KEY_MONITOR_ENABLED = "monitor_enabled"
    const val KEY_BASELINE_CUTOFF_MS = "baseline_cutoff_ms"
    const val KEY_SILENCED_IDS = "silenced_order_ids"
    const val KEY_LAST_RECONCILE_MS = "last_reconcile_ms"

    const val CHANNEL_MONITOR_ID = "fcc_admin_monitor_service"
    const val CHANNEL_ALARM_ID = "fcc_admin_order_alarm_v3"
    const val MONITOR_NOTIFICATION_ID = 1001
    const val ALARM_NOTIFICATION_ID = 1002

    const val ACTION_START_MONITOR = "com.fcc.admin.action.START_MONITOR"
    const val ACTION_STOP_MONITOR = "com.fcc.admin.action.STOP_MONITOR"
    const val ACTION_POLL_NOW = "com.fcc.admin.action.POLL_NOW"
    const val ACTION_TEST_RING = "com.fcc.admin.action.TEST_RING"
    const val ACTION_SCHEDULED_TEST_CALL = "com.fcc.admin.action.SCHEDULED_TEST_CALL"
    const val ACTION_SILENCE_RING = "com.fcc.admin.action.SILENCE_RING"
    const val ACTION_ACCEPT_ORDERS = "com.fcc.admin.action.ACCEPT_ORDERS"
    const val ACTION_SYNC_CONFIG = "com.fcc.admin.action.SYNC_CONFIG"
    const val EXTRA_ORDER_IDS = "extra_order_ids"
    const val EXTRA_ORDER_TITLE = "extra_order_title"
    const val EXTRA_ORDER_CUSTOMER = "extra_order_customer"
    const val EXTRA_ORDER_AREA = "extra_order_area"
    const val EXTRA_ORDER_ITEMS = "extra_order_items"
    const val EXTRA_ORDER_AMOUNT = "extra_order_amount"
    const val EXTRA_IS_TEST = "extra_is_test"

    const val BROADCAST_STATE_CHANGED = "com.fcc.admin.STATE_CHANGED"
}
