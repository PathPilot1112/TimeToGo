package com.example.timetogo

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
import org.json.JSONObject
import java.io.BufferedReader
import java.io.InputStreamReader
import java.net.HttpURLConnection
import java.net.URL
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import kotlin.math.asin
import kotlin.math.cos
import kotlin.math.roundToInt
import kotlin.math.sin
import kotlin.math.sqrt

class NearbyFlightsWidgetProvider : AppWidgetProvider() {

    companion object {
        const val ACTION_REFRESH = "com.example.timetogo.ACTION_REFRESH_WIDGET"
        private const val PREFS_NAME = "FlutterSharedPreferences"

        fun renderAll(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val component = ComponentName(context, NearbyFlightsWidgetProvider::class.java)
            val ids = manager.getAppWidgetIds(component)
            if (ids.isEmpty()) return
            for (id in ids) {
                renderSingle(context, manager, id)
            }
        }

        private fun renderSingle(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetId: Int
        ) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

            val depCallsign = prefs.getString("flutter.widget_dep_callsign", null)
                ?: prefs.getString("widget_dep_callsign", null)
                ?: "Tap refresh to load departures"
            val depInfo = prefs.getString("flutter.widget_dep_info", null)
                ?: prefs.getString("widget_dep_info", null)
                ?: "Open TimeToGo to sync your GPS area"
            val arrCallsign = prefs.getString("flutter.widget_arr_callsign", null)
                ?: prefs.getString("widget_arr_callsign", null)
                ?: "Tap refresh to load arrivals"
            val arrInfo = prefs.getString("flutter.widget_arr_info", null)
                ?: prefs.getString("widget_arr_info", null)
                ?: "Nearby takeoffs & landings update live"
            val updatedAt = prefs.getString("flutter.widget_updated_at", null)
                ?: prefs.getString("widget_updated_at", null)
            val locLabel = prefs.getString("flutter.widget_location_label", null)
                ?: prefs.getString("widget_location_label", null)
                ?: "Nearby Radar"

            val views = RemoteViews(context.packageName, R.layout.nearby_flights_widget)
            views.setTextViewText(R.id.widget_title, "Nearby • $locLabel")
            views.setTextViewText(R.id.widget_badge, if (updatedAt != null) updatedAt else "LIVE")
            views.setTextViewText(R.id.widget_dep_callsign, depCallsign)
            views.setTextViewText(R.id.widget_dep_info, depInfo)
            views.setTextViewText(R.id.widget_arr_callsign, arrCallsign)
            views.setTextViewText(R.id.widget_arr_info, arrInfo)

            val launchIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val openPending = PendingIntent.getActivity(
                context,
                appWidgetId,
                launchIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.widget_root, openPending)

            val refreshIntent = Intent(context, NearbyFlightsWidgetProvider::class.java).apply {
                action = ACTION_REFRESH
            }
            val refreshPending = PendingIntent.getBroadcast(
                context,
                9000 + appWidgetId,
                refreshIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.widget_refresh_btn, refreshPending)

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (appWidgetId in appWidgetIds) {
            renderSingle(context, appWidgetManager, appWidgetId)
        }
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val hasCoords = readFlutterDouble(prefs.all["flutter.widget_last_lat"]) != null &&
            readFlutterDouble(prefs.all["flutter.widget_last_lon"]) != null
        if (hasCoords) {
            val pendingResult = goAsync()
            Thread {
                try {
                    fetchLiveFromAdsbLol(context.applicationContext)
                } finally {
                    renderAll(context.applicationContext)
                    pendingResult.finish()
                }
            }.start()
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action == ACTION_REFRESH) {
            val pendingResult = goAsync()
            Thread {
                try {
                    fetchLiveFromAdsbLol(context.applicationContext)
                } finally {
                    renderAll(context.applicationContext)
                    pendingResult.finish()
                }
            }.start()
        }
    }

    private fun fetchLiveFromAdsbLol(context: Context) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        // Flutter SharedPreferences stores doubles as String-encoded values or Long bits depending on version.
        val lat = readFlutterDouble(prefs.all["flutter.widget_last_lat"]) ?: return
        val lon = readFlutterDouble(prefs.all["flutter.widget_last_lon"]) ?: return

        val url = URL("https://api.adsb.lol/v2/lat/$lat/lon/$lon/dist/90")
        val conn = (url.openConnection() as HttpURLConnection).apply {
            requestMethod = "GET"
            connectTimeout = 6000
            readTimeout = 6000
            setRequestProperty("Accept", "application/json")
            setRequestProperty("User-Agent", "TimeToGoWidget/1.0")
        }

        try {
            if (conn.responseCode !in 200..299) return
            val body = BufferedReader(InputStreamReader(conn.inputStream)).use { it.readText() }
            val json = JSONObject(body)
            val arr = json.optJSONArray("ac") ?: return

            var bestDep: Triple<Double, String, String>? = null
            var bestArr: Triple<Double, String, String>? = null

            for (i in 0 until arr.length()) {
                val ac = arr.optJSONObject(i) ?: continue
                val aLat = ac.optDouble("lat", Double.NaN)
                val aLon = ac.optDouble("lon", Double.NaN)
                if (aLat.isNaN() || aLon.isNaN()) continue
                val altObj = ac.opt("alt_baro")
                if (altObj is String && altObj == "ground") continue
                val altFt = (altObj as? Number)?.toDouble() ?: continue
                if (altFt > 26000) continue

                val baroRate = ac.optDouble("baro_rate", ac.optDouble("geom_rate", 0.0))
                val gs = ac.optDouble("gs", 0.0)
                val callsignRaw = ac.optString("flight", "").trim()
                val hex = ac.optString("hex", "").uppercase(Locale.US)
                val type = ac.optString("t", "").trim()
                val label = if (callsignRaw.isNotEmpty()) callsignRaw else hex
                val title = if (type.isNotEmpty()) "$label  •  $type" else label
                val distKm = haversineKm(lat, lon, aLat, aLon)
                val vsStr = if (baroRate >= 0) "+${baroRate.roundToInt()} fpm" else "${baroRate.roundToInt()} fpm"
                val info = "${distKm.roundToInt()} km • ${(altFt / 100).roundToInt() * 100} ft • ${gs.roundToInt()} kt • $vsStr"

                if (baroRate >= 180) {
                    if (bestDep == null || distKm < bestDep.first) {
                        bestDep = Triple(distKm, title, info)
                    }
                } else if (baroRate <= -180) {
                    if (bestArr == null || distKm < bestArr.first) {
                        bestArr = Triple(distKm, title, info)
                    }
                }
            }

            val stamp = SimpleDateFormat("HH:mm", Locale.getDefault()).format(Date())
            prefs.edit().apply {
                putString("flutter.widget_updated_at", stamp)
                if (bestDep != null) {
                    putString("flutter.widget_dep_callsign", bestDep.second)
                    putString("flutter.widget_dep_info", bestDep.third)
                }
                if (bestArr != null) {
                    putString("flutter.widget_arr_callsign", bestArr.second)
                    putString("flutter.widget_arr_info", bestArr.third)
                }
                apply()
            }
        } catch (_: Exception) {
            // Keep previously cached flight text on transient network failure.
        } finally {
            conn.disconnect()
        }
    }

    private fun readFlutterDouble(raw: Any?): Double? {
        return when (raw) {
            is Double -> raw
            is Float -> raw.toDouble()
            is Long -> java.lang.Double.longBitsToDouble(raw)
            is String -> {
                // shared_preferences prefixes encoded doubles with VGhpcyBpcyB0aGUgcHJlZml4IGZvciBEb3VibGUu
                val prefix = "VGhpcyBpcyB0aGUgcHJlZml4IGZvciBEb3VibGUu"
                val stripped = if (raw.startsWith(prefix)) raw.removePrefix(prefix) else raw
                stripped.toDoubleOrNull()
            }
            else -> null
        }
    }

    private fun haversineKm(lat1: Double, lon1: Double, lat2: Double, lon2: Double): Double {
        val r = 6371.0
        val dLat = Math.toRadians(lat2 - lat1)
        val dLon = Math.toRadians(lon2 - lon1)
        val a = sin(dLat / 2) * sin(dLat / 2) +
            cos(Math.toRadians(lat1)) * cos(Math.toRadians(lat2)) *
            sin(dLon / 2) * sin(dLon / 2)
        return 2 * r * asin(sqrt(a))
    }
}
