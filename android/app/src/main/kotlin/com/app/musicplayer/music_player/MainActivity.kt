package com.app.musicplayer.music_player

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.database.ContentObserver
import android.media.AudioManager
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.view.View
import android.view.ViewGroup
import android.view.ViewTreeObserver
import android.webkit.WebView
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import kotlin.math.roundToInt

class MainActivity : FlutterActivity() {

    companion object {
        const val CHANNEL = "com.app.musicplayer/media_notification"
        const val VOLUME_CHANNEL = "com.app.musicplayer/volume"
        private var methodChannel: MethodChannel? = null
        private var volumeMethodChannel: MethodChannel? = null

        fun sendActionToFlutter(action: String) {
            Handler(Looper.getMainLooper()).post {
                methodChannel?.invokeMethod("onAction", action)
            }
        }
    }

    private var volumeReceiver: BroadcastReceiver? = null
    private var volumeObserver: ContentObserver? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        methodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "updateNotification" -> {
                        val title = call.argument<String>("title") ?: "Canción"
                        val artist = call.argument<String>("artist") ?: "Artista"
                        val isPlaying = call.argument<Boolean>("isPlaying") ?: true
                        val artworkBytes = call.argument<ByteArray>("artworkBytes")

                        val serviceIntent = Intent(context, MediaNotificationService::class.java).apply {
                            action = MediaNotificationService.ACTION_START_OR_UPDATE
                            putExtra(MediaNotificationService.EXTRA_TITLE, title)
                            putExtra(MediaNotificationService.EXTRA_ARTIST, artist)
                            putExtra(MediaNotificationService.EXTRA_IS_PLAYING, isPlaying)
                            putExtra(MediaNotificationService.EXTRA_ARTWORK, artworkBytes)
                        }

                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            context.startForegroundService(serviceIntent)
                        } else {
                            context.startService(serviceIntent)
                        }
                        updateShowWhenLocked(isPlaying)
                        result.success(true)
                    }
                    "stopNotification" -> {
                        val serviceIntent = Intent(context, MediaNotificationService::class.java).apply {
                            action = MediaNotificationService.ACTION_STOP
                        }
                        context.startService(serviceIntent)
                        updateShowWhenLocked(false)
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
        }

        // Canal bidireccional de volumen de música del sistema
        val audioManager = getSystemService(Context.AUDIO_SERVICE) as AudioManager
        volumeMethodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, VOLUME_CHANNEL).apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "getVolume" -> {
                        val max = audioManager.getStreamMaxVolume(AudioManager.STREAM_MUSIC)
                        val cur = audioManager.getStreamVolume(AudioManager.STREAM_MUSIC)
                        val ratio = if (max > 0) cur.toDouble() / max.toDouble() else 1.0
                        result.success(ratio)
                    }
                    "setVolume" -> {
                        val volume = call.argument<Double>("volume") ?: 1.0
                        val max = audioManager.getStreamMaxVolume(AudioManager.STREAM_MUSIC)
                        val target = (volume * max).roundToInt().coerceIn(0, max)
                        audioManager.setStreamVolume(AudioManager.STREAM_MUSIC, target, 0)
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
        }

        registerVolumeListeners(audioManager)
    }

    private fun registerVolumeListeners(audioManager: AudioManager) {
        val notifyVolume = {
            val max = audioManager.getStreamMaxVolume(AudioManager.STREAM_MUSIC)
            val cur = audioManager.getStreamVolume(AudioManager.STREAM_MUSIC)
            val ratio = if (max > 0) cur.toDouble() / max.toDouble() else 1.0
            Handler(Looper.getMainLooper()).post {
                volumeMethodChannel?.invokeMethod("onVolumeChanged", ratio)
            }
        }

        // 1. BroadcastReceiver para capturar eventos de volumen del hardware/sistema
        volumeReceiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context?, intent: Intent?) {
                if (intent?.action == "android.media.VOLUME_CHANGED_ACTION") {
                    notifyVolume()
                }
            }
        }
        val filter = IntentFilter("android.media.VOLUME_CHANGED_ACTION")
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                registerReceiver(volumeReceiver, filter, Context.RECEIVER_EXPORTED)
            } else {
                registerReceiver(volumeReceiver, filter)
            }
        } catch (_: Exception) {
            try {
                registerReceiver(volumeReceiver, filter)
            } catch (_: Exception) {}
        }

        // 2. ContentObserver para cambios vía settings o controles externos
        try {
            volumeObserver = object : ContentObserver(Handler(Looper.getMainLooper())) {
                override fun onChange(selfChange: Boolean) {
                    super.onChange(selfChange)
                    notifyVolume()
                }
            }
            contentResolver.registerContentObserver(
                Settings.System.CONTENT_URI,
                true,
                volumeObserver!!
            )
        } catch (_: Exception) {}
    }

    private fun updateShowWhenLocked(enable: Boolean) {
        runOnUiThread {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
                setShowWhenLocked(enable)
                setTurnScreenOn(enable)
            } else {
                @Suppress("DEPRECATION")
                if (enable) {
                    window.addFlags(
                        android.view.WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                        android.view.WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON
                    )
                } else {
                    window.clearFlags(
                        android.view.WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                        android.view.WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON
                    )
                }
            }
        }
    }

    /**
     * Mantiene sonando el video de YouTube con la pantalla apagada o la app en
     * segundo plano. Al ocultarse la ventana, Android avisa a cada vista y el
     * WebView marca la página como oculta, y el reproductor de YouTube se pausa.
     * Aquí se le vuelve a avisar al WebView que su ventana está visible.
     *
     * Ojo: las políticas de YouTube prohíben la reproducción en segundo plano
     * con el reproductor incrustado. Para quitarlo, borrar este bloque
     * (listener + onStop) y la reanudación en YoutubeVideoPlayerImpl.
     */
    private val keepWebViewsVisible = Runnable { dispatchVisibleToWebViews(window.decorView) }

    /**
     * Se ejecuta justo después de que Android avisa "ventana oculta" a las
     * vistas, en el mismo ciclo: la página casi no llega a quedar oculta y
     * YouTube no alcanza a pausar (antes se reanudaba ~1,5 s después).
     */
    private val windowVisibilityListener =
        ViewTreeObserver.OnWindowVisibilityChangeListener { visibility ->
            if (visibility != View.VISIBLE) dispatchVisibleToWebViews(window.decorView)
        }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.decorView.viewTreeObserver.addOnWindowVisibilityChangeListener(
            windowVisibilityListener
        )
    }

    override fun onStop() {
        super.onStop()
        // Respaldo por si el listener llegó antes que el aviso a algún WebView.
        val handler = Handler(Looper.getMainLooper())
        handler.postDelayed(keepWebViewsVisible, 100)
        handler.postDelayed(keepWebViewsVisible, 500)
    }

    private fun dispatchVisibleToWebViews(view: View) {
        when (view) {
            is WebView -> view.dispatchWindowVisibilityChanged(View.VISIBLE)
            is ViewGroup -> for (i in 0 until view.childCount) {
                dispatchVisibleToWebViews(view.getChildAt(i))
            }
        }
    }

    override fun onDestroy() {
        methodChannel = null
        volumeMethodChannel = null

        volumeReceiver?.let {
            try {
                unregisterReceiver(it)
            } catch (_: Exception) {}
            volumeReceiver = null
        }

        volumeObserver?.let {
            try {
                contentResolver.unregisterContentObserver(it)
            } catch (_: Exception) {}
            volumeObserver = null
        }

        super.onDestroy()
    }
}

