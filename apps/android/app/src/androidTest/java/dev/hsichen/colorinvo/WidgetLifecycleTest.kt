package dev.hsichen.colorinvo

import android.appwidget.AppWidgetHost
import android.appwidget.AppWidgetHostView
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProviderInfo
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.drawable.BitmapDrawable
import android.os.Bundle
import android.os.SystemClock
import android.view.View
import android.view.ViewGroup
import android.widget.ImageView
import android.widget.RemoteViews
import androidx.test.filters.SdkSuppress
import androidx.test.platform.app.InstrumentationRegistry
import androidx.glance.appwidget.updateAll
import dev.hsichen.colorinvo.data.CarrierSettings
import dev.hsichen.colorinvo.data.CarrierStore
import dev.hsichen.colorinvo.widget.ColorInvoWidget
import dev.hsichen.colorinvo.widget.ColorInvoWidgetReceiver
import dev.hsichen.colorinvo.widget.decode
import java.util.concurrent.atomic.AtomicBoolean
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertTrue
import org.junit.Test

/** Exercises the provider → Glance → WorkManager → actual host RemoteViews path. */
@SdkSuppress(minSdkVersion = 29)
class WidgetLifecycleTest {
    @Test fun savedCarrierRendersInARealWidgetHost() {
        val instrumentation = InstrumentationRegistry.getInstrumentation()
        val context = instrumentation.targetContext
        val rendered = AtomicBoolean(false)
        val refreshed = AtomicBoolean(false)
        val store = CarrierStore(context)
        val preferences = context.getSharedPreferences("carrier-settings", Context.MODE_PRIVATE)
        val previous = preferences.all
        val host = object : AppWidgetHost(context, 0x4349) {
            override fun onCreateView(context: Context, appWidgetId: Int, appWidget: AppWidgetProviderInfo): AppWidgetHostView =
                object : AppWidgetHostView(context) {
                    override fun updateAppWidget(remoteViews: RemoteViews?) {
                        super.updateAppWidget(remoteViews)
                        if (hasRenderedImage(this, "/ABC1234")) rendered.set(true)
                        if (hasRenderedImage(this, "/XYZ5678")) refreshed.set(true)
                    }
                }
        }
        var widgetId = AppWidgetManager.INVALID_APPWIDGET_ID
        try {
            store.save(CarrierSettings(carrierCode = "/ABC1234"))
            instrumentation.uiAutomation.adoptShellPermissionIdentity("android.permission.BIND_APPWIDGET")
            val manager = AppWidgetManager.getInstance(context)
            widgetId = host.allocateAppWidgetId()
            val options = Bundle().apply {
                putInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 329)
                putInt(AppWidgetManager.OPTION_APPWIDGET_MAX_WIDTH, 329)
                putInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 155)
                putInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT, 155)
            }
            val provider = ComponentName(context, ColorInvoWidgetReceiver::class.java)
            assertTrue("Test host must bind the provider", manager.bindAppWidgetIdIfAllowed(widgetId, provider, options))
            instrumentation.runOnMainSync {
                host.startListening()
                host.createView(context, widgetId, manager.getAppWidgetInfo(widgetId))
            }
            context.sendBroadcast(Intent(AppWidgetManager.ACTION_APPWIDGET_UPDATE).apply {
                component = provider
                putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, intArrayOf(widgetId))
            })
            val deadline = SystemClock.elapsedRealtime() + 15000
            while (!rendered.get() && SystemClock.elapsedRealtime() < deadline) SystemClock.sleep(100)
            assertTrue("The saved carrier must reach the widget host as rendered artwork", rendered.get())
            // A second save must update the same active composition, without removing
            // the widget or waiting for Glance's session to expire.
            assertTrue(store.save(CarrierSettings(carrierCode = "/XYZ5678")))
            runBlocking { ColorInvoWidget().updateAll(context) }
            val refreshDeadline = SystemClock.elapsedRealtime() + 10000
            while (!refreshed.get() && SystemClock.elapsedRealtime() < refreshDeadline) SystemClock.sleep(100)
            assertTrue("A running widget must display the newly saved carrier", refreshed.get())
        } finally {
            if (widgetId != AppWidgetManager.INVALID_APPWIDGET_ID) host.deleteAppWidgetId(widgetId)
            host.stopListening()
            instrumentation.uiAutomation.dropShellPermissionIdentity()
            val editor = preferences.edit().clear()
            for ((key, value) in previous) {
                when (value) {
                    is String -> editor.putString(key, value)
                    is Boolean -> editor.putBoolean(key, value)
                }
            }
            editor.apply()
        }
    }

    private fun hasRenderedImage(view: View, code: String): Boolean {
        if (view is ViewGroup) return (0 until view.childCount).any { hasRenderedImage(view.getChildAt(it), code) }
        if (view !is ImageView || view.contentDescription?.contains(code) != true) return false
        val bitmap = (view.drawable as? BitmapDrawable)?.bitmap ?: return false
        return runCatching { decode(bitmap, bitmap.height / 5) }.getOrNull() == code
    }
}
