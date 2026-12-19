package com.app.musicplayer.music_player

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.graphics.BitmapFactory
import android.media.MediaMetadata
import android.media.session.MediaSession
import android.media.session.PlaybackState
import android.os.Build
import android.os.IBinder
import android.os.SystemClock

class MediaNotificationService : Service() {

    companion object {
        const val CHANNEL_ID = "music_playback_channel_v3"
        const val NOTIFICATION_ID = 101

        const val ACTION_START_OR_UPDATE = "com.app.musicplayer.ACTION_START_OR_UPDATE"
        const val ACTION_STOP = "com.app.musicplayer.ACTION_STOP"

        const val ACTION_PREVIOUS = "com.app.musicplayer.ACTION_PREVIOUS"
        const val ACTION_PLAY_PAUSE = "com.app.musicplayer.ACTION_PLAY_PAUSE"
        const val ACTION_NEXT = "com.app.musicplayer.ACTION_NEXT"

        const val EXTRA_TITLE = "extra_title"
        const val EXTRA_ARTIST = "extra_artist"
        const val EXTRA_IS_PLAYING = "extra_is_playing"
        const val EXTRA_ARTWORK = "extra_artwork"
        const val EXTRA_POSITION_MS = "extra_position_ms"
        const val EXTRA_DURATION_MS = "extra_duration_ms"

        var isServiceRunning = false
    }

    private var mediaSession: MediaSession? = null

    override fun onCreate() {
        super.onCreate()
        createNotificationChannel()
        mediaSession = MediaSession(this, "MusicPlayerSession").apply {
            isActive = true
            setFlags(MediaSession.FLAG_HANDLES_MEDIA_BUTTONS or MediaSession.FLAG_HANDLES_TRANSPORT_CONTROLS)
            setCallback(object : MediaSession.Callback() {
                // Play y pausa van por separado: con un "alternar", si Android
                // y la app no coinciden en el estado, el botón hace lo contrario.
                override fun onPlay() {
                    MainActivity.sendActionToFlutter("play")
                }
                override fun onPause() {
                    MainActivity.sendActionToFlutter("pause")
                }
                override fun onSeekTo(pos: Long) {
                    MainActivity.sendActionToFlutter("seek:$pos")
                }
                override fun onSkipToNext() {
                    MainActivity.sendActionToFlutter("next")
                }
                override fun onSkipToPrevious() {
                    MainActivity.sendActionToFlutter("previous")
                }
                override fun onStop() {
                    MainActivity.sendActionToFlutter("stop")
                    stopForegroundService()
                }
            })
        }
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent == null) return START_NOT_STICKY

        when (intent.action) {
            ACTION_START_OR_UPDATE -> {
                val title = intent.getStringExtra(EXTRA_TITLE) ?: "Canción desconocida"
                val artist = intent.getStringExtra(EXTRA_ARTIST) ?: "Artista desconocido"
                val isPlaying = intent.getBooleanExtra(EXTRA_IS_PLAYING, true)
                val artworkBytes = intent.getByteArrayExtra(EXTRA_ARTWORK)
                val positionMs = intent.getLongExtra(EXTRA_POSITION_MS, -1L)
                val durationMs = intent.getLongExtra(EXTRA_DURATION_MS, 0L)
                showNotification(title, artist, isPlaying, artworkBytes, positionMs, durationMs)
                isServiceRunning = true
            }
            ACTION_PREVIOUS -> {
                MainActivity.sendActionToFlutter("previous")
            }
            ACTION_PLAY_PAUSE -> {
                MainActivity.sendActionToFlutter("play_pause")
            }
            ACTION_NEXT -> {
                MainActivity.sendActionToFlutter("next")
            }
            ACTION_STOP -> {
                stopForegroundService(startId)
            }
        }

        return START_NOT_STICKY
    }

    private fun showNotification(
        title: String,
        artist: String,
        isPlaying: Boolean,
        artworkBytes: ByteArray?,
        positionMs: Long,
        durationMs: Long,
    ) {
        val openAppIntent = Intent(this, MainActivity::class.java).apply {
            this.flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val openAppPendingIntent = PendingIntent.getActivity(
            this,
            0,
            openAppIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        // Intents de acciones
        val prevPendingIntent = createServicePendingIntent(ACTION_PREVIOUS, 1)
        val playPausePendingIntent = createServicePendingIntent(ACTION_PLAY_PAUSE, 2)
        val nextPendingIntent = createServicePendingIntent(ACTION_NEXT, 3)
        val stopPendingIntent = createServicePendingIntent(ACTION_STOP, 4)

        val playPauseIcon = if (isPlaying) {
            android.R.drawable.ic_media_pause
        } else {
            android.R.drawable.ic_media_play
        }
        val playPauseText = if (isPlaying) "Pausar" else "Reproducir"

        val bitmap = if (artworkBytes != null && artworkBytes.isNotEmpty()) {
            try {
                BitmapFactory.decodeByteArray(artworkBytes, 0, artworkBytes.size)
            } catch (e: Exception) {
                null
            }
        } else null

        // Actualizar sesión multimedia del sistema para pantalla de bloqueo
        val metadataBuilder = MediaMetadata.Builder()
            .putString(MediaMetadata.METADATA_KEY_TITLE, title)
            .putString(MediaMetadata.METADATA_KEY_ARTIST, artist)
        // Con la duración, Android muestra la barra para adelantar.
        if (durationMs > 0) {
            metadataBuilder.putLong(MediaMetadata.METADATA_KEY_DURATION, durationMs)
        }
        if (bitmap != null) {
            metadataBuilder.putBitmap(MediaMetadata.METADATA_KEY_ALBUM_ART, bitmap)
        }
        mediaSession?.setMetadata(metadataBuilder.build())

        // Actualizar estado de reproducción con acciones para la pantalla de bloqueo y barra multimedia
        val playbackStateVal = if (isPlaying) PlaybackState.STATE_PLAYING else PlaybackState.STATE_PAUSED
        val playbackState = PlaybackState.Builder()
            .setActions(
                PlaybackState.ACTION_PLAY or
                PlaybackState.ACTION_PAUSE or
                PlaybackState.ACTION_PLAY_PAUSE or
                PlaybackState.ACTION_SKIP_TO_NEXT or
                PlaybackState.ACTION_SKIP_TO_PREVIOUS or
                PlaybackState.ACTION_SEEK_TO or
                PlaybackState.ACTION_STOP
            )
            // Posición de este momento; Android la avanza solo mientras suena.
            .setState(
                playbackStateVal,
                if (positionMs >= 0) positionMs else PlaybackState.PLAYBACK_POSITION_UNKNOWN,
                if (isPlaying) 1.0f else 0f,
                SystemClock.elapsedRealtime()
            )
            .build()
        mediaSession?.setPlaybackState(playbackState)

        val mediaStyle = Notification.MediaStyle()
        mediaSession?.let {
            mediaStyle.setMediaSession(it.sessionToken)
        }
        mediaStyle.setShowActionsInCompactView(0, 1, 2)

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }

        if (bitmap != null) {
            builder.setLargeIcon(bitmap)
        }

        val notification = builder
            .setContentTitle(title)
            .setContentText(artist)
            .setSmallIcon(android.R.drawable.ic_media_play)
            .setColor(0xFF7C3AED.toInt())
            .setColorized(true)
            .setContentIntent(openAppPendingIntent)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setOngoing(true)
            .setStyle(mediaStyle)
            .addAction(Notification.Action.Builder(android.R.drawable.ic_media_previous, "Anterior", prevPendingIntent).build())
            .addAction(Notification.Action.Builder(playPauseIcon, playPauseText, playPausePendingIntent).build())
            .addAction(Notification.Action.Builder(android.R.drawable.ic_media_next, "Siguiente", nextPendingIntent).build())
            .addAction(Notification.Action.Builder(android.R.drawable.ic_menu_close_clear_cancel, "Cerrar", stopPendingIntent).build())
            .build()

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(
                NOTIFICATION_ID,
                notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK
            )
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }
    }

    private fun createServicePendingIntent(action: String, requestCode: Int): PendingIntent {
        val intent = Intent(this, MediaNotificationService::class.java).apply {
            this.action = action
        }
        return PendingIntent.getService(
            this,
            requestCode,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Reproducción de Música",
                NotificationManager.IMPORTANCE_DEFAULT
            ).apply {
                description = "Controles de reproducción y estado en segundo plano"
                setShowBadge(true)
                lockscreenVisibility = Notification.VISIBILITY_PUBLIC
                setSound(null, null)
                enableVibration(false)
            }
            val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            manager.createNotificationChannel(channel)
        }
    }

    /**
     * Con [startId] solo se detiene si no llegó un pedido más nuevo: detener
     * el servicio con un startForegroundService pendiente cierra la app
     * (ForegroundServiceDidNotStartInTimeException).
     */
    private fun stopForegroundService(startId: Int? = null) {
        isServiceRunning = false
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } else {
            @Suppress("DEPRECATION")
            stopForeground(true)
        }
        if (startId != null) stopSelf(startId) else stopSelf()
        MainActivity.sendActionToFlutter("stop")
    }

    override fun onTaskRemoved(rootIntent: Intent?) {
        super.onTaskRemoved(rootIntent)
        stopForegroundService()
    }

    override fun onDestroy() {
        mediaSession?.release()
        mediaSession = null
        isServiceRunning = false
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null
}
