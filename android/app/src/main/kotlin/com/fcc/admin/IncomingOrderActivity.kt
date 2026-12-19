package com.fcc.admin

import android.app.Activity
import android.app.KeyguardManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.Bundle
import android.util.TypedValue
import android.view.Gravity
import android.view.WindowManager
import android.widget.Button
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import androidx.core.content.ContextCompat

class IncomingOrderActivity : Activity() {

    private var orderIds: ArrayList<String> = arrayListOf()
    private var isTestAlert: Boolean = false

    private val stateReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            if (!isTestAlert && !MonitorStateHolder.isRinging) {
                finish()
            }
        }
    }

    @Suppress("DEPRECATION")
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(true)
            setTurnScreenOn(true)
        }
        window.addFlags(
            WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON or
                WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON or
                WindowManager.LayoutParams.FLAG_DISMISS_KEYGUARD
        )

        val filter = IntentFilter(AdminConfig.BROADCAST_STATE_CHANGED)
        ContextCompat.registerReceiver(this, stateReceiver, filter, ContextCompat.RECEIVER_NOT_EXPORTED)

        renderFromIntent(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        renderFromIntent(intent)
    }

    override fun onDestroy() {
        try {
            unregisterReceiver(stateReceiver)
        } catch (_: Exception) {
        }
        super.onDestroy()
    }

    private fun renderFromIntent(i: Intent) {
        orderIds = i.getStringArrayListExtra(AdminConfig.EXTRA_ORDER_IDS) ?: arrayListOf()
        isTestAlert = i.getBooleanExtra(AdminConfig.EXTRA_IS_TEST, false)
        val titleText = i.getStringExtra(AdminConfig.EXTRA_ORDER_TITLE)
            ?: (if (isTestAlert) "TEST LOCK-SCREEN ORDER CALL" else "INCOMING PAID ORDER")
        val customerName = i.getStringExtra(AdminConfig.EXTRA_ORDER_CUSTOMER) ?: "Customer"
        val areaText = i.getStringExtra(AdminConfig.EXTRA_ORDER_AREA) ?: ""
        val itemsText = i.getStringExtra(AdminConfig.EXTRA_ORDER_ITEMS) ?: ""
        val amountText = i.getStringExtra(AdminConfig.EXTRA_ORDER_AMOUNT) ?: "₹0"

        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            setPadding(dp(24), dp(48), dp(24), dp(36))
            background = GradientDrawable(
                GradientDrawable.Orientation.TOP_BOTTOM,
                intArrayOf(Color.parseColor("#04150A"), Color.parseColor("#0D3B20"), Color.parseColor("#1A6B3A"))
            )
        }

        val brandTxt = TextView(this).apply {
            text = "FRESH CHICKEN CENTER"
            setTextColor(Color.parseColor("#BBF7D0"))
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 12f)
            typeface = Typeface.DEFAULT_BOLD
            letterSpacing = 0.14f
            gravity = Gravity.CENTER
        }
        root.addView(brandTxt)

        val badgeTxt = TextView(this).apply {
            text = titleText
            setTextColor(Color.WHITE)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 14f)
            typeface = Typeface.DEFAULT_BOLD
            setPadding(dp(16), dp(8), dp(16), dp(8))
            background = GradientDrawable().apply {
                setColor(Color.parseColor("#C62828"))
                cornerRadius = dp(999).toFloat()
            }
        }
        val badgeLp = LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.WRAP_CONTENT,
            LinearLayout.LayoutParams.WRAP_CONTENT
        ).apply { topMargin = dp(18) }
        root.addView(badgeTxt, badgeLp)

        val scroll = ScrollView(this).apply {
            isFillViewport = true
        }
        val centerBox = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            setPadding(dp(12), dp(28), dp(12), dp(28))
        }

        val amountTxt = TextView(this).apply {
            text = amountText
            setTextColor(Color.WHITE)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 48f)
            typeface = Typeface.DEFAULT_BOLD
            gravity = Gravity.CENTER
        }
        centerBox.addView(amountTxt)

        val custTxt = TextView(this).apply {
            text = customerName
            setTextColor(Color.WHITE)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 24f)
            typeface = Typeface.DEFAULT_BOLD
            gravity = Gravity.CENTER
            setPadding(0, dp(10), 0, 0)
        }
        centerBox.addView(custTxt)

        if (areaText.isNotEmpty()) {
            val areaTxt = TextView(this).apply {
                text = areaText
                setTextColor(Color.parseColor("#D9FCE6"))
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 16f)
                typeface = Typeface.DEFAULT_BOLD
                gravity = Gravity.CENTER
                setPadding(0, dp(8), 0, 0)
            }
            centerBox.addView(areaTxt)
        }

        if (itemsText.isNotEmpty()) {
            val itemsCard = TextView(this).apply {
                text = itemsText
                setTextColor(Color.WHITE)
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 15f)
                gravity = Gravity.CENTER
                setPadding(dp(16), dp(14), dp(16), dp(14))
                background = GradientDrawable().apply {
                    setColor(Color.parseColor("#24FFFFFF"))
                    cornerRadius = dp(14).toFloat()
                    setStroke(dp(1), Color.parseColor("#44FFFFFF"))
                }
            }
            val itemLp = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            ).apply { topMargin = dp(20) }
            centerBox.addView(itemsCard, itemLp)
        }

        scroll.addView(centerBox)
        val scrollLp = LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.MATCH_PARENT,
            0,
            1f
        )
        root.addView(scroll, scrollLp)

        val acceptBtn = Button(this).apply {
            text = if (isTestAlert) "STOP TEST ALARM" else (if (orderIds.size > 1) "ACCEPT ALL (${orderIds.size})" else "ACCEPT ORDER")
            setTextColor(Color.parseColor("#04150A"))
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 17f)
            typeface = Typeface.DEFAULT_BOLD
            isAllCaps = true
            setPadding(dp(20), dp(16), dp(20), dp(16))
            background = GradientDrawable().apply {
                setColor(Color.parseColor("#86EFAC"))
                cornerRadius = dp(16).toFloat()
            }
            setOnClickListener { handleAcceptClick() }
        }
        val acceptLp = LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.MATCH_PARENT,
            LinearLayout.LayoutParams.WRAP_CONTENT
        ).apply { bottomMargin = dp(12) }
        root.addView(acceptBtn, acceptLp)

        val bottomRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER
        }

        val silenceBtn = Button(this).apply {
            text = "Silence Ring"
            setTextColor(Color.WHITE)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 14f)
            typeface = Typeface.DEFAULT_BOLD
            isAllCaps = false
            setPadding(dp(14), dp(12), dp(14), dp(12))
            background = GradientDrawable().apply {
                setColor(Color.parseColor("#30FFFFFF"))
                cornerRadius = dp(12).toFloat()
            }
            setOnClickListener { handleSilenceClick() }
        }
        val rowBtnLp1 = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f).apply {
            marginEnd = dp(6)
        }
        bottomRow.addView(silenceBtn, rowBtnLp1)

        val openBtn = Button(this).apply {
            text = "Open Panel"
            setTextColor(Color.WHITE)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 14f)
            typeface = Typeface.DEFAULT_BOLD
            isAllCaps = false
            setPadding(dp(14), dp(12), dp(14), dp(12))
            background = GradientDrawable().apply {
                setColor(Color.parseColor("#30FFFFFF"))
                cornerRadius = dp(12).toFloat()
            }
            setOnClickListener { handleOpenPanelClick() }
        }
        val rowBtnLp2 = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f).apply {
            marginStart = dp(6)
        }
        bottomRow.addView(openBtn, rowBtnLp2)

        root.addView(bottomRow)
        setContentView(root)
    }

    private fun handleAcceptClick() {
        if (isTestAlert || orderIds.isEmpty()) {
            handleSilenceClick()
            return
        }
        val acceptIntent = Intent(this, NotificationActionReceiver::class.java).apply {
            action = AdminConfig.ACTION_ACCEPT_ORDERS
            putStringArrayListExtra(AdminConfig.EXTRA_ORDER_IDS, orderIds)
        }
        sendBroadcast(acceptIntent)
        finish()
    }

    private fun handleSilenceClick() {
        val svcIntent = Intent(this, OrderMonitorService::class.java).apply {
            action = AdminConfig.ACTION_SILENCE_RING
            putStringArrayListExtra(AdminConfig.EXTRA_ORDER_IDS, orderIds)
        }
        ContextCompat.startForegroundService(this, svcIntent)
        finish()
    }

    private fun handleOpenPanelClick() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            try {
                val km = getSystemService(Context.KEYGUARD_SERVICE) as? KeyguardManager
                km?.requestDismissKeyguard(this, null)
            } catch (_: Exception) {
            }
        }
        val openIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP
        }
        startActivity(openIntent)
        finish()
    }

    private fun dp(v: Int): Int =
        TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_DIP, v.toFloat(), resources.displayMetrics).toInt()
}
