package com.fcc.admin

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager

class AlarmPlayer(private val context: Context) {
    private var mediaPlayer: MediaPlayer? = null
    private var testStopRunnable: Runnable? = null
    private val mainHandler = Handler(Looper.getMainLooper())
    private var wakeLock: PowerManager.WakeLock? = null
    private var focusRequest: AudioFocusRequest? = null

    @Volatile
    var isPlaying: Boolean = false
        private set

    @Volatile
    var isTestMode: Boolean = false
        private set

    @Synchronized
    fun startLooping(testMode: Boolean = false) {
        cancelScheduledStop()
        if (isPlaying && mediaPlayer?.isPlaying == true) {
            isTestMode = testMode
            return
        }
        stopAudioOnly()

        isTestMode = testMode
        acquireWakeLock()
        requestAudioFocus()
        startVibration(loop = true)

        try {
            val audioManager = context.getSystemService(Context.AUDIO_SERVICE) as? AudioManager
            val alarmVol = audioManager?.getStreamVolume(AudioManager.STREAM_ALARM) ?: 1
            val ringVol = audioManager?.getStreamVolume(AudioManager.STREAM_RING) ?: 1
            val usage = if (alarmVol <= 0 && ringVol > 0) {
                AudioAttributes.USAGE_NOTIFICATION_RINGTONE
            } else {
                AudioAttributes.USAGE_ALARM
            }

            val player = MediaPlayer()
            val attrs = AudioAttributes.Builder()
                .setUsage(usage)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .build()
            player.setAudioAttributes(attrs)
            player.setWakeMode(context.applicationContext, PowerManager.PARTIAL_WAKE_LOCK)
            player.setVolume(1.0f, 1.0f)

            val afd = context.resources.openRawResourceFd(R.raw.order_ring)
            if (afd != null) {
                player.setDataSource(afd.fileDescriptor, afd.startOffset, afd.length)
                afd.close()
            } else {
                val fallbackUri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_RINGTONE)
                    ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
                player.setDataSource(context, fallbackUri)
            }
            player.isLooping = true
            player.prepare()
            player.start()
            mediaPlayer = player
            isPlaying = true
        } catch (_: Exception) {
            isPlaying = false
            abandonAudioFocus()
            releaseWakeLock()
        }
    }

    @Synchronized
    fun playTestBurst(durationMs: Long = 3500L, onStopped: (() -> Unit)? = null) {
        startLooping(testMode = true)
        val stopTask = Runnable {
            stop()
            onStopped?.invoke()
        }
        testStopRunnable = stopTask
        mainHandler.postDelayed(stopTask, durationMs)
    }

    @Synchronized
    fun stop() {
        cancelScheduledStop()
        stopAudioOnly()
        stopVibration()
        abandonAudioFocus()
        releaseWakeLock()
        isPlaying = false
        isTestMode = false
    }

    fun isAlarmStreamZero(): Boolean {
        return try {
            val am = context.getSystemService(Context.AUDIO_SERVICE) as? AudioManager ?: return false
            am.getStreamVolume(AudioManager.STREAM_ALARM) <= 0 &&
                am.getStreamVolume(AudioManager.STREAM_RING) <= 0
        } catch (_: Exception) {
            false
        }
    }

    private fun cancelScheduledStop() {
        testStopRunnable?.let { mainHandler.removeCallbacks(it) }
        testStopRunnable = null
    }

    private fun stopAudioOnly() {
        try {
            mediaPlayer?.let { p ->
                if (p.isPlaying) p.stop()
                p.reset()
                p.release()
            }
        } catch (_: Exception) {
        } finally {
            mediaPlayer = null
        }
    }

    @Suppress("DEPRECATION")
    private fun requestAudioFocus() {
        try {
            val am = context.getSystemService(Context.AUDIO_SERVICE) as? AudioManager ?: return
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val attrs = AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ALARM)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build()
                val req = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
                    .setAudioAttributes(attrs)
                    .setWillPauseWhenDucked(false)
                    .build()
                focusRequest = req
                am.requestAudioFocus(req)
            } else {
                am.requestAudioFocus(null, AudioManager.STREAM_ALARM, AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
            }
        } catch (_: Exception) {
        }
    }

    @Suppress("DEPRECATION")
    private fun abandonAudioFocus() {
        try {
            val am = context.getSystemService(Context.AUDIO_SERVICE) as? AudioManager ?: return
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                focusRequest?.let { am.abandonAudioFocusRequest(it) }
                focusRequest = null
            } else {
                am.abandonAudioFocus(null)
            }
        } catch (_: Exception) {
        }
    }

    @Suppress("DEPRECATION")
    private fun getVibrator(): Vibrator? {
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                val vm = context.getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager
                vm?.defaultVibrator
            } else {
                context.getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
            }
        } catch (_: Exception) {
            null
        }
    }

    @Suppress("DEPRECATION")
    private fun startVibration(loop: Boolean) {
        try {
            val vib = getVibrator() ?: return
            if (!vib.hasVibrator()) return
            val pattern = longArrayOf(0, 500, 220, 500, 950)
            val repeatIdx = if (loop) 0 else -1
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                vib.vibrate(VibrationEffect.createWaveform(pattern, repeatIdx))
            } else {
                vib.vibrate(pattern, repeatIdx)
            }
        } catch (_: Exception) {
        }
    }

    private fun stopVibration() {
        try {
            getVibrator()?.cancel()
        } catch (_: Exception) {
        }
    }

    private fun acquireWakeLock() {
        try {
            if (wakeLock?.isHeld == true) return
            val pm = context.getSystemService(Context.POWER_SERVICE) as? PowerManager ?: return
            val lock = pm.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "FCCAdmin:OrderRingLock")
            lock.setReferenceCounted(false)
            lock.acquire(10 * 60 * 1000L)
            wakeLock = lock
        } catch (_: Exception) {
        }
    }

    private fun releaseWakeLock() {
        try {
            if (wakeLock?.isHeld == true) wakeLock?.release()
        } catch (_: Exception) {
        } finally {
            wakeLock = null
        }
    }
}
