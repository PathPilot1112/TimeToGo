package com.example.timetogo

import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Intent
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val WIDGET_CHANNEL = "com.example.timetogo/widget"
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, WIDGET_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "updateWidget" -> {
                        val manager = AppWidgetManager.getInstance(this)
                        val component = ComponentName(this, NearbyFlightsWidgetProvider::class.java)
                        val ids = manager.getAppWidgetIds(component)
                        if (ids.isNotEmpty()) {
                            val intent = Intent(this, NearbyFlightsWidgetProvider::class.java).apply {
                                action = AppWidgetManager.ACTION_APPWIDGET_UPDATE
                                putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids)
                            }
                            sendBroadcast(intent)
                        }
                        result.success(true)
                    }
                    "pinWidget" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            val manager = AppWidgetManager.getInstance(this)
                            val provider = ComponentName(this, NearbyFlightsWidgetProvider::class.java)
                            if (manager.isRequestPinAppWidgetSupported) {
                                val pinned = manager.requestPinAppWidget(provider, null, null)
                                result.success(pinned)
                                return@setMethodCallHandler
                            }
                        }
                        result.success(false)
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
