package com.timetogo.filament

import android.content.ComponentCallbacks2
import android.content.res.Configuration
import android.view.Surface
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.view.TextureRegistry

class TimetogoFilamentPlugin :
    FlutterPlugin,
    MethodChannel.MethodCallHandler,
    ActivityAware,
    ComponentCallbacks2 {

    companion object {
        private const val CHANNEL_NAME = "com.timetogo/filament"

        init {
            System.loadLibrary("timetogo_filament")
        }
    }

    private lateinit var channel: MethodChannel
    private lateinit var textureRegistry: TextureRegistry
    private var appContext: android.content.Context? = null

    private data class EngineSession(
        val textureId: Long,
        val producer: TextureRegistry.SurfaceProducer,
        var nativeHandle: Long,
        var surface: Surface? = null,
    )

    private val sessions = mutableMapOf<Long, EngineSession>()

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        textureRegistry = binding.textureRegistry
        appContext = binding.applicationContext
        appContext?.registerComponentCallbacks(this)
        channel = MethodChannel(binding.binaryMessenger, CHANNEL_NAME)
        channel.setMethodCallHandler(this)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
        appContext?.unregisterComponentCallbacks(this)
        appContext = null
        disposeAllSessions()
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "createRenderer" -> {
                val width = ((call.argument<Int>("width") ?: 1080)).coerceAtLeast(1)
                val height = ((call.argument<Int>("height") ?: 1920)).coerceAtLeast(1)
                val backend = call.argument<Int>("backend") ?: 0

                val producer = textureRegistry.createSurfaceProducer()
                producer.setSize(width, height)
                val surface = producer.surface
                val handle = nativeCreateEngine(surface, width, height, backend)
                val textureId = producer.id()

                val session = EngineSession(
                    textureId = textureId,
                    producer = producer,
                    nativeHandle = handle,
                    surface = surface,
                )

                producer.setCallback(object : TextureRegistry.SurfaceProducer.Callback {
                    override fun onSurfaceAvailable() {
                        val s = producer.surface
                        session.surface = s
                        nativeAttachSurface(session.nativeHandle, s, producer.width, producer.height)
                    }

                    override fun onSurfaceCleanup() {
                        nativeDetachSurface(session.nativeHandle)
                        session.surface = null
                    }
                })

                sessions[textureId] = session
                val lastErr = nativeLastError(handle)
                result.success(
                    mapOf(
                        "textureId" to textureId,
                        "nativeHandle" to handle,
                        "diagnostic" to lastErr,
                    )
                )
            }

            "resizeRenderer" -> {
                val textureId = (call.argument<Number>("textureId"))?.toLong() ?: -1L
                val width = (call.argument<Int>("width") ?: 1).coerceAtLeast(1)
                val height = (call.argument<Int>("height") ?: 1).coerceAtLeast(1)
                val session = sessions[textureId]
                if (session == null) {
                    result.error("NO_SESSION", "Renderer session $textureId not found.", null)
                    return
                }
                session.producer.setSize(width, height)
                nativeResize(session.nativeHandle, width, height)
                result.success(true)
            }

            "pauseRenderer" -> {
                val textureId = (call.argument<Number>("textureId"))?.toLong() ?: -1L
                sessions[textureId]?.let { nativePause(it.nativeHandle) }
                result.success(true)
            }

            "resumeRenderer" -> {
                val textureId = (call.argument<Number>("textureId"))?.toLong() ?: -1L
                sessions[textureId]?.let { nativeResume(it.nativeHandle) }
                result.success(true)
            }

            "disposeRenderer" -> {
                val textureId = (call.argument<Number>("textureId"))?.toLong() ?: -1L
                disposeSession(textureId)
                result.success(true)
            }

            else -> result.notImplemented()
        }
    }

    private fun disposeSession(textureId: Long) {
        val session = sessions.remove(textureId) ?: return
        nativeDetachSurface(session.nativeHandle)
        nativeDestroyEngine(session.nativeHandle)
        session.nativeHandle = 0L
        session.producer.release()
        session.surface = null
    }

    private fun disposeAllSessions() {
        val ids = sessions.keys.toList()
        ids.forEach { disposeSession(it) }
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        sessions.values.forEach { nativeResume(it.nativeHandle) }
    }

    override fun onDetachedFromActivityForConfigChanges() {
        sessions.values.forEach { nativePause(it.nativeHandle) }
    }

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) {
        sessions.values.forEach { nativeResume(it.nativeHandle) }
    }

    override fun onDetachedFromActivity() {
        sessions.values.forEach { nativePause(it.nativeHandle) }
    }

    override fun onTrimMemory(level: Int) {
        if (level >= ComponentCallbacks2.TRIM_MEMORY_UI_HIDDEN) {
            sessions.values.forEach { nativePause(it.nativeHandle) }
        }
    }

    override fun onConfigurationChanged(newConfig: Configuration) {}
    override fun onLowMemory() {
        sessions.values.forEach { nativePause(it.nativeHandle) }
    }

    private external fun nativeCreateEngine(surface: Surface?, width: Int, height: Int, preferredBackend: Int): Long
    private external fun nativeAttachSurface(handlePtr: Long, surface: Surface?, width: Int, height: Int)
    private external fun nativeDetachSurface(handlePtr: Long)
    private external fun nativeResize(handlePtr: Long, width: Int, height: Int)
    private external fun nativePause(handlePtr: Long)
    private external fun nativeResume(handlePtr: Long)
    private external fun nativeDestroyEngine(handlePtr: Long)
    private external fun nativeLastError(handlePtr: Long): String
}
