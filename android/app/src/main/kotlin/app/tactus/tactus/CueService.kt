package app.tactus.tactus

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.media.session.MediaSession
import android.media.session.PlaybackState
import android.media.VolumeProvider
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.os.SystemClock

/**
 * Foreground service that owns the presentation clock and fires the
 * vibration cues, so timing stays exact while the phone is locked in a pocket.
 *
 * Time model: "elapsed" is talk time in ms. It is negative during the
 * count-in, 0 at the "go" tap, [totalMs] at time-up, and above that in overtime.
 */
class CueService : Service() {

    data class Cue(val atMs: Long, val pattern: String)

    companion object {
        const val ACTION_START = "app.tactus.START"
        const val ACTION_PAUSE = "app.tactus.PAUSE"
        const val ACTION_RESUME = "app.tactus.RESUME"
        const val ACTION_STOP = "app.tactus.STOP"
        const val ACTION_TOGGLE = "app.tactus.TOGGLE"

        private const val CHANNEL_ID = "tactus_session"
        private const val NOTIFICATION_ID = 7

        // Shared state, read by MainActivity's method channel.
        @Volatile var running = false
        @Volatile var paused = false
        @Volatile var totalMs = 0L
        @Volatile private var anchorRealtime = 0L   // realtime at which elapsed == 0 (while not paused)
        @Volatile private var pausedElapsed = 0L
        @Volatile var nextCueAtMs: Long = -1
        @Volatile var nextCuePattern: String = ""

        /** The user's own cue vibrations for this session, by cue id. */
        @Volatile var patterns: Map<String, Patterns.Pattern> = emptyMap()

        fun elapsedMs(): Long =
            if (!running) 0L
            else if (paused) pausedElapsed
            else SystemClock.elapsedRealtime() - anchorRealtime
    }

    private val handler = Handler(Looper.getMainLooper())
    private var cues: List<Cue> = emptyList()
    private var cueIndex = 0
    private var overtimeEveryMs = 0L
    private var nextOvertimeAt = 0L
    private var wakeLock: PowerManager.WakeLock? = null

    // Volume-button control: a media session with a remote volume provider
    // receives volume key presses, also while the screen is locked.
    private var mediaSession: MediaSession? = null
    private var lastPress = 0L
    private var lastDirection = 0

    // Do Not Disturb: the filter that was on before the talk, restored after.
    private var previousFilter = -1

    private val tick = object : Runnable {
        override fun run() = onTick()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_START -> start(intent)
            ACTION_PAUSE -> pause()
            ACTION_RESUME -> resume()
            ACTION_STOP -> stopSession()
            ACTION_TOGGLE -> if (paused) resume() else pause()
            else -> if (!running) stopSelf()
        }
        return START_NOT_STICKY
    }

    private fun start(intent: Intent) {
        handler.removeCallbacks(tick)
        totalMs = intent.getLongExtra("totalMs", 0L)
        val countInMs = intent.getLongExtra("countInMs", 0L)
        overtimeEveryMs = intent.getLongExtra("overtimeEveryMs", 0L)
        val cueTimes = intent.getLongArrayExtra("cueTimes") ?: LongArray(0)
        val cuePatterns = intent.getStringArrayExtra("cuePatterns") ?: emptyArray()
        cues = cueTimes.indices.map { Cue(cueTimes[it], cuePatterns[it]) }.sortedBy { it.atMs }
        cueIndex = 0
        nextOvertimeAt = totalMs + overtimeEveryMs
        patterns = Patterns.parse(intent.getStringExtra("patterns"))

        anchorRealtime = SystemClock.elapsedRealtime() + countInMs
        paused = false
        running = true

        startInForeground()
        acquireWakeLock(countInMs + totalMs)
        if (intent.getBooleanExtra("dnd", false)) enterDnd()
        if (intent.getBooleanExtra("volumeControl", false)) startVolumeControl() else stopVolumeControl()
        onTick()
    }

    private fun startVolumeControl() {
        if (mediaSession != null) return
        val session = MediaSession(this, "tactus")
        session.setPlaybackToRemote(object : VolumeProvider(VOLUME_CONTROL_RELATIVE, 100, 50) {
            // Two presses of the same volume button within 800 ms
            // pause or resume. Either button works, so it can be found by feel.
            override fun onAdjustVolume(direction: Int) {
                if (direction == 0) return
                val now = SystemClock.elapsedRealtime()
                if (direction == lastDirection && now - lastPress < 800) {
                    lastPress = 0L
                    lastDirection = 0
                    if (!running) return
                    if (paused) resume() else pause()
                } else {
                    lastPress = now
                    lastDirection = direction
                }
            }
        })
        session.setPlaybackState(
            PlaybackState.Builder()
                .setState(PlaybackState.STATE_PLAYING, 0L, 1f)
                .build()
        )
        session.isActive = true
        mediaSession = session
    }

    private fun stopVolumeControl() {
        mediaSession?.let {
            it.isActive = false
            it.release()
        }
        mediaSession = null
    }

    private fun pause() {
        if (!running || paused) return
        pausedElapsed = elapsedMs()
        paused = true
        handler.removeCallbacks(tick)
        Patterns.play(this, "pause", patterns)
        updateNotification()
    }

    private fun resume() {
        if (!running || !paused) return
        anchorRealtime = SystemClock.elapsedRealtime() - pausedElapsed
        paused = false
        Patterns.play(this, "go", patterns)
        updateNotification()
        onTick()
    }

    private fun stopSession() {
        handler.removeCallbacks(tick)
        running = false
        paused = false
        nextCueAtMs = -1
        nextCuePattern = ""
        stopVolumeControl()
        leaveDnd()
        releaseWakeLock()
        if (Build.VERSION.SDK_INT >= 24) stopForeground(STOP_FOREGROUND_REMOVE)
        else @Suppress("DEPRECATION") stopForeground(true)
        stopSelf()
    }

    private fun onTick() {
        if (!running || paused) return
        val now = elapsedMs()

        // Fire every cue that is due. Cues more than 3 s late (e.g. the
        // device was asleep despite the wake lock) are skipped, not stacked.
        var fired: String? = null
        while (cueIndex < cues.size && cues[cueIndex].atMs <= now) {
            if (now - cues[cueIndex].atMs < 3000) fired = cues[cueIndex].pattern
            cueIndex++
        }
        if (overtimeEveryMs > 0 && now >= nextOvertimeAt) {
            if (now - nextOvertimeAt < 3000 && fired == null) fired = "overtime"
            while (nextOvertimeAt <= now) nextOvertimeAt += overtimeEveryMs
        }
        fired?.let { Patterns.play(this, it, patterns) }

        // Publish the next upcoming cue for the UI.
        if (cueIndex < cues.size) {
            nextCueAtMs = cues[cueIndex].atMs
            nextCuePattern = cues[cueIndex].pattern
        } else if (overtimeEveryMs > 0) {
            nextCueAtMs = nextOvertimeAt
            nextCuePattern = "overtime"
        } else {
            nextCueAtMs = -1
            nextCuePattern = ""
        }

        if (fired == "wrap" || (fired != null && cueIndex == 1)) updateNotification()

        // Sleep until the next cue (capped so we stay responsive to clock drift).
        val wait = if (nextCueAtMs >= 0) (nextCueAtMs - now).coerceIn(5, 1000) else 1000
        handler.postDelayed(tick, wait)
    }

    // ---- Notification -------------------------------------------------------

    private fun startInForeground() {
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= 26 && manager.getNotificationChannel(CHANNEL_ID) == null) {
            val channel = NotificationChannel(CHANNEL_ID, "Running session", NotificationManager.IMPORTANCE_LOW)
            channel.description = "Shown while a Tactus session is running."
            channel.setShowBadge(false)
            channel.enableVibration(false)
            channel.setSound(null, null)
            manager.createNotificationChannel(channel)
        }
        val notification = buildNotification()
        if (Build.VERSION.SDK_INT >= 34) {
            startForeground(NOTIFICATION_ID, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE)
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }
    }

    private fun updateNotification() {
        if (!running) return
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        manager.notify(NOTIFICATION_ID, buildNotification())
    }

    private fun buildNotification(): Notification {
        val open = PendingIntent.getActivity(
            this, 0,
            Intent(this, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
        val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(this, CHANNEL_ID)
        else @Suppress("DEPRECATION") Notification.Builder(this)

        val elapsed = elapsedMs()
        val wallNow = System.currentTimeMillis()
        builder.setSmallIcon(R.drawable.ic_stat_tactus)
            .setContentIntent(open)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setCategory(Notification.CATEGORY_STOPWATCH)
            .setVisibility(Notification.VISIBILITY_PUBLIC)

        // Pause / Resume right from the notification and the lock screen.
        val toggle = PendingIntent.getService(
            this, 1,
            Intent(this, CueService::class.java).setAction(ACTION_TOGGLE),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
        if (elapsed >= 0 || paused) {
            @Suppress("DEPRECATION")
            builder.addAction(
                Notification.Action.Builder(
                    null as android.graphics.drawable.Icon?,
                    if (paused) "Resume" else "Pause",
                    toggle
                ).build()
            )
        }

        when {
            paused -> builder.setContentTitle("Paused")
                .setContentText("Tap Resume, or press a volume button twice.")
                .setShowWhen(false)
            elapsed < totalMs -> {
                builder.setContentTitle("Time remaining")
                    .setContentText("Cues will vibrate. Pocket your phone.")
                    .setShowWhen(true)
                    .setUsesChronometer(true)
                    .setWhen(wallNow + (totalMs - elapsed))
                if (Build.VERSION.SDK_INT >= 24) builder.setChronometerCountDown(true)
            }
            else -> {
                builder.setContentTitle("Overtime")
                    .setContentText("Time is up. Wrap up now.")
                    .setShowWhen(true)
                    .setUsesChronometer(true)
                    .setWhen(wallNow - (elapsed - totalMs))
                if (Build.VERSION.SDK_INT >= 24) builder.setChronometerCountDown(false)
            }
        }
        return builder.build()
    }

    // ---- Wake lock ----------------------------------------------------------

    private fun acquireWakeLock(sessionMs: Long) {
        releaseWakeLock()
        val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
        // Hard ceiling: the talk plus two hours of pauses and overtime,
        // and never less than four hours.
        val ceiling = maxOf(4 * 60 * 60 * 1000L, sessionMs + 2 * 60 * 60 * 1000L)
        wakeLock = pm.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "tactus:session").apply {
            setReferenceCounted(false)
            acquire(ceiling)
        }
    }

    // ---- Do Not Disturb -----------------------------------------------------

    private fun enterDnd() {
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT < 23 || !nm.isNotificationPolicyAccessGranted) return
        if (previousFilter == -1) previousFilter = nm.currentInterruptionFilter
        // Alarms only: calls and messages stay quiet, while Tactus cues
        // (sent as alarm vibrations) still come through.
        try {
            nm.setInterruptionFilter(NotificationManager.INTERRUPTION_FILTER_ALARMS)
        } catch (_: Exception) {
            previousFilter = -1
        }
    }

    private fun leaveDnd() {
        if (previousFilter == -1) return
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        try {
            if (Build.VERSION.SDK_INT >= 23 && nm.isNotificationPolicyAccessGranted) {
                nm.setInterruptionFilter(previousFilter)
            }
        } catch (_: Exception) {
        }
        previousFilter = -1
    }

    private fun releaseWakeLock() {
        wakeLock?.let { if (it.isHeld) it.release() }
        wakeLock = null
    }

    override fun onDestroy() {
        handler.removeCallbacks(tick)
        stopVolumeControl()
        leaveDnd()
        running = false
        releaseWakeLock()
        super.onDestroy()
    }
}
