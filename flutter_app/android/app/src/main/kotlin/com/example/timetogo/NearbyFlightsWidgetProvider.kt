package com.example.timetogo

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews

class NearbyFlightsWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        val prefs = context.getSharedPreferences(
            "FlutterSharedPreferences",
            Context.MODE_PRIVATE
        )

        val depCallsign = prefs.getString("flutter.widget_dep_callsign", null)
            ?: prefs.getString("widget_dep_callsign", null)
            ?: "Tap to load live departures"
        val depInfo = prefs.getString("flutter.widget_dep_info", null)
            ?: prefs.getString("widget_dep_info", null)
            ?: "Open TimeToGo to refresh nearby radar"
        val arrCallsign = prefs.getString("flutter.widget_arr_callsign", null)
            ?: prefs.getString("widget_arr_callsign", null)
            ?: "Tap to load live arrivals"
        val arrInfo = prefs.getString("flutter.widget_arr_info", null)
            ?: prefs.getString("widget_arr_info", null)
            ?: "Nearby takeoffs & landings update automatically"

        for (appWidgetId in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.nearby_flights_widget)
            views.setTextViewText(R.id.widget_dep_callsign, depCallsign)
            views.setTextViewText(R.id.widget_dep_info, depInfo)
            views.setTextViewText(R.id.widget_arr_callsign, arrCallsign)
            views.setTextViewText(R.id.widget_arr_info, arrInfo)

            val launchIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val pendingIntent = PendingIntent.getActivity(
                context,
                appWidgetId,
                launchIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.widget_root, pendingIntent)

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
