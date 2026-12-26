package com.zen.generalized

import android.app.Activity
import android.appwidget.AppWidgetManager
import android.content.Intent
import android.graphics.Color
import android.os.Build
import android.os.Bundle
import android.view.LayoutInflater
import android.view.View
import android.view.WindowInsetsController
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.TextView

class ZenWidgetConfigureActivity : Activity() {

    private var appWidgetId: Int = AppWidgetManager.INVALID_APPWIDGET_ID

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        // Default to CANCELED if user backs out before picking a chat
        setResult(RESULT_CANCELED)

        appWidgetId = intent?.extras?.getInt(
            AppWidgetManager.EXTRA_APPWIDGET_ID,
            AppWidgetManager.INVALID_APPWIDGET_ID
        ) ?: AppWidgetManager.INVALID_APPWIDGET_ID

        if (appWidgetId == AppWidgetManager.INVALID_APPWIDGET_ID) {
            finish()
            return
        }

        setContentView(R.layout.zen_widget_configure)

        val isDark = ZenWidgetProvider.isDarkTheme(this)
        val bgColor = Color.parseColor(if (isDark) "#FF09090B" else "#FFF7F7F5")
        val primaryInk = Color.parseColor(if (isDark) "#FFF4F4F6" else "#FF111114")
        val secondaryInk = Color.parseColor(if (isDark) "#FF94949E" else "#FF63636B")
        val tertiaryInk = Color.parseColor(if (isDark) "#FF63636E" else "#FF94949E")
        val dividerColor = Color.parseColor(if (isDark) "#16FFFFFF" else "#14000000")

        window.statusBarColor = bgColor
        window.navigationBarColor = bgColor
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            val appearance = if (isDark) {
                0
            } else {
                WindowInsetsController.APPEARANCE_LIGHT_STATUS_BARS or
                    WindowInsetsController.APPEARANCE_LIGHT_NAVIGATION_BARS
            }
            window.insetsController?.setSystemBarsAppearance(
                appearance,
                WindowInsetsController.APPEARANCE_LIGHT_STATUS_BARS or
                    WindowInsetsController.APPEARANCE_LIGHT_NAVIGATION_BARS
            )
        }

        findViewById<View>(R.id.configure_root).setBackgroundColor(bgColor)
        findViewById<TextView>(R.id.configure_eyebrow).setTextColor(tertiaryInk)
        findViewById<TextView>(R.id.configure_title).setTextColor(primaryInk)
        findViewById<TextView>(R.id.configure_subtitle).setTextColor(secondaryInk)
        findViewById<View>(R.id.configure_divider).setBackgroundColor(dividerColor)

        val currentSelectedId = ZenWidgetProvider.getSelectedHabitId(this, appWidgetId)
        val chats = ZenWidgetProvider.loadChats(this)
        val listContainer = findViewById<LinearLayout>(R.id.configure_chat_list)
        val inflater = LayoutInflater.from(this)

        chats.forEachIndexed { index, chat ->
            val itemView = inflater.inflate(R.layout.zen_widget_chat_item, listContainer, false)
            val colorDot = itemView.findViewById<ImageView>(R.id.chat_item_color)
            val nameView = itemView.findViewById<TextView>(R.id.chat_item_name)
            val bnView = itemView.findViewById<TextView>(R.id.chat_item_bottleneck)
            val checkView = itemView.findViewById<TextView>(R.id.chat_item_check)
            val dividerView = itemView.findViewById<View>(R.id.chat_item_divider)

            val parsedColor = try {
                Color.parseColor(chat.colorHex)
            } catch (_: Exception) {
                Color.parseColor("#FF3F51B5")
            }
            colorDot.setColorFilter(parsedColor)

            nameView.text = chat.name
            nameView.setTextColor(primaryInk)

            val defaultBn = chat.defaultBottleneckTitle
            bnView.text = if (!defaultBn.isNullOrBlank()) {
                "Default: $defaultBn"
            } else {
                "No default bottleneck yet"
            }
            bnView.setTextColor(if (!defaultBn.isNullOrBlank()) secondaryInk else tertiaryInk)

            checkView.setTextColor(primaryInk)
            checkView.visibility = if (chat.id == currentSelectedId) View.VISIBLE else View.GONE

            dividerView.setBackgroundColor(dividerColor)
            dividerView.visibility = if (index == chats.lastIndex) View.GONE else View.VISIBLE

            itemView.findViewById<View>(R.id.chat_item_row).setOnClickListener {
                ZenWidgetProvider.setSelectedHabitId(this, appWidgetId, chat.id)
                val manager = AppWidgetManager.getInstance(this)
                ZenWidgetProvider.updateSingleWidget(this, manager, appWidgetId)

                val resultValue = Intent().apply {
                    putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, appWidgetId)
                }
                setResult(RESULT_OK, resultValue)
                finish()
            }

            listContainer.addView(itemView)
        }
    }
}
