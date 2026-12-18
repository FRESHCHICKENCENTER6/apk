package com.fcc.admin

import android.content.Context
import android.media.AudioAttributes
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

    @Volatile
    var isPlaying: Boolean = false
        private set

    @Synchronized
    fun startLooping() {
        cancelScheduledStop()
        if (isPlaying && mediaPlayer?.isPlaying == true) return
        stopAudioOnly()

        acquireWakeLock()
        startVibration(loop = true)

        try {
            val player = MediaPlayer()
            val attrs = AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_ALARM)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .build()
            player.setAudioAttributes(attrs)
            player.setVolume(1.0f, 1.0f)

            val afd = context.resources.openRawResourceFd(R.raw.order_ring)
            if (afd != null) {
                player.setDataSource(afd.fileDescriptor, afd.startOffset, afd.length)
                afd.close()
            } else {
                val fallbackUri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
                    ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_RINGTONE)
                player.setDataSource(context, fallbackUri)
            }
            player.isLooping = true
            player.prepare()
            player.start()
            mediaPlayer = player
            isPlaying = true
        } catch (_: Exception) {
            isPlaying = false
            releaseWakeLock()
        }
    }

    @Synchronized
    fun playTestBurst(durationMs: Long = 3000L) {
        startLooping()
        val stopTask = Runnable { stop() }
        testStopRunnable = stopTask
        mainHandler.postDelayed(stopTask, durationMs)
    }

    @Synchronized
    fun stop() {
        cancelScheduledStop()
        stopAudioOnly()
        stopVibration()
        releaseWakeLock()
        isPlaying = false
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
