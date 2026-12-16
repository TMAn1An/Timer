package app.tactus.tactus

import android.content.Context
import android.media.AudioAttributes
import android.os.Build
import android.os.VibrationAttributes
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager

/**
 * The Tactus tactile vocabulary. Each cue is a waveform of alternating
 * off/on segments in milliseconds, with a matching amplitude per segment.
 * Patterns are intentionally different in rhythm (not only in strength)
 * so they can be told apart through a pocket.
 */
object Patterns {
    data class Pattern(val timings: LongArray, val amplitudes: IntArray)

    private fun p(vararg segments: Long, amp: Int = 255): Pattern {
        val amps = IntArray(segments.size) { i -> if (i % 2 == 0) 0 else amp }
        return Pattern(longArrayOf(*segments), amps)
    }

    val all: Map<String, Pattern> = mapOf(
        // Go: one crisp tap. Timer started / resumed.
        "go" to p(0, 90),
        // Pulse: two quick taps. A checkpoint passed.
        "pulse" to p(0, 80, 160, 80),
        // Heads-up: three firm beats. A remaining-time warning.
        "headsup" to p(0, 220, 160, 220, 160, 220),
        // Last call: one long, two short. One minute left.
        "lastcall" to p(0, 650, 200, 110, 140, 110),
        // Section: short, short, long. Move to the next section.
        "section" to p(0, 80, 130, 80, 130, 420),
        // Alternative section cues, chosen per section.
        // Heartbeat: lub-dub, lub-dub.
        "heartbeat" to p(0, 70, 90, 150, 380, 70, 90, 150),
        // Ladder: four quick taps.
        "ladder" to p(0, 55, 95, 55, 95, 55, 95, 55),
        // Long hold: one long, steady buzz.
        "longhold" to p(0, 700),
        // Wrap: three long buzzes. Time is up.
        "wrap" to p(0, 900, 250, 900, 250, 900),
        // Overtime: two long buzzes, repeats while running over.
        "overtime" to p(0, 500, 220, 500),
        // Pause: one soft long tap.
        "pause" to p(0, 260, amp = 140),
    )

    /** Plays [id], using the user's own version from [custom] when there is one. */
    fun play(context: Context, id: String, custom: Map<String, Pattern> = emptyMap()) {
        val pattern = custom[id] ?: all[id] ?: return
        play(context, pattern)
    }

    /** Builds a pattern from gap/buzz timings and one amplitude (1-255). */
    fun of(timings: LongArray, amp: Int): Pattern? {
        if (timings.size < 2 || timings.any { it < 0 }) return null
        val a = amp.coerceIn(1, 255)
        return Pattern(timings, IntArray(timings.size) { i -> if (i % 2 == 0) 0 else a })
    }

    /** Parses the JSON map sent from Dart: {id: {timings: [...], amp: n}}. */
    fun parse(json: String?): Map<String, Pattern> {
        if (json.isNullOrEmpty()) return emptyMap()
        return try {
            val o = org.json.JSONObject(json)
            val out = HashMap<String, Pattern>()
            for (key in o.keys()) {
                val e = o.getJSONObject(key)
                val arr = e.getJSONArray("timings")
                val t = LongArray(arr.length()) { arr.getLong(it) }
                of(t, e.optInt("amp", 255))?.let { out[key] = it }
            }
            out
        } catch (_: Exception) {
            emptyMap()
        }
    }

    fun play(context: Context, pattern: Pattern) {
        val vibrator = vibrator(context) ?: return
        if (!vibrator.hasVibrator()) return
        if (Build.VERSION.SDK_INT >= 26) {
            val effect = if (vibrator.hasAmplitudeControl()) {
                VibrationEffect.createWaveform(pattern.timings, pattern.amplitudes, -1)
            } else {
                VibrationEffect.createWaveform(pattern.timings, -1)
            }
            if (Build.VERSION.SDK_INT >= 33) {
                // Alarm usage lets cues through silent mode / Do Not Disturb.
                vibrator.vibrate(effect, VibrationAttributes.createForUsage(VibrationAttributes.USAGE_ALARM))
            } else {
                @Suppress("DEPRECATION")
                vibrator.vibrate(
                    effect,
                    AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_ALARM).build()
                )
            }
        } else {
            @Suppress("DEPRECATION")
            vibrator.vibrate(pattern.timings, -1)
        }
    }

    /** Longest steady buzz while tapping in a rhythm. */
    const val MAX_BUZZ_MS = 4000L

    fun cancel(context: Context) {
        vibrator(context)?.cancel()
    }

    fun hasVibrator(context: Context): Boolean = vibrator(context)?.hasVibrator() == true

    private fun vibrator(context: Context): Vibrator? =
        if (Build.VERSION.SDK_INT >= 31) {
            (context.getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager)?.defaultVibrator
        } else {
            @Suppress("DEPRECATION")
            context.getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
        }
}
