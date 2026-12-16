package app.tactus.tactus

import android.Manifest
import android.app.NotificationManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "tactus/engine")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "start" -> {
                        val times = (call.argument<List<Number>>("cueTimes") ?: emptyList())
                            .map { it.toLong() }.toLongArray()
                        val patterns = (call.argument<List<String>>("cuePatterns") ?: emptyList())
                            .toTypedArray()
                        val intent = Intent(this, CueService::class.java).apply {
                            action = CueService.ACTION_START
                            putExtra("totalMs", (call.argument<Number>("totalMs") ?: 0).toLong())
                            putExtra("countInMs", (call.argument<Number>("countInMs") ?: 0).toLong())
                            putExtra("overtimeEveryMs", (call.argument<Number>("overtimeEveryMs") ?: 0).toLong())
                            putExtra("cueTimes", times)
                            putExtra("cuePatterns", patterns)
                            putExtra("volumeControl", call.argument<Boolean>("volumeControl") ?: false)
                            putExtra("dnd", call.argument<Boolean>("dnd") ?: false)
                            putExtra("patterns", call.argument<String>("patterns"))
                        }
                        if (Build.VERSION.SDK_INT >= 26) startForegroundService(intent) else startService(intent)
                        result.success(true)
                    }
                    "pause" -> { send(CueService.ACTION_PAUSE); result.success(true) }
                    "resume" -> { send(CueService.ACTION_RESUME); result.success(true) }
                    "stop" -> { send(CueService.ACTION_STOP); result.success(true) }
                    "state" -> result.success(
                        mapOf(
                            "running" to CueService.running,
                            "paused" to CueService.paused,
                            "elapsedMs" to CueService.elapsedMs(),
                            "totalMs" to CueService.totalMs,
                            "nextCueAtMs" to CueService.nextCueAtMs,
                            "nextCuePattern" to CueService.nextCuePattern,
                        )
                    )
                    "preview" -> {
                        Patterns.play(this, call.argument<String>("pattern") ?: "go")
                        result.success(true)
                    }
                    "previewRaw" -> {
                        val t = (call.argument<List<Number>>("timings") ?: emptyList())
                            .map { it.toLong() }.toLongArray()
                        Patterns.of(t, call.argument<Number>("amp")?.toInt() ?: 255)
                            ?.let { Patterns.play(this, it) }
                        result.success(true)
                    }
                    "buzz" -> {
                        if (call.argument<Boolean>("on") == true) {
                            Patterns.of(longArrayOf(0, Patterns.MAX_BUZZ_MS), 255)?.let { Patterns.play(this, it) }
                        } else {
                            Patterns.cancel(this)
                        }
                        result.success(true)
                    }
                    "permissions" -> result.success(
                        mapOf(
                            "notifications" to notificationsAllowed(),
                            "battery" to batteryUnrestricted(),
                            "dnd" to dndAccess(),
                        )
                    )
                    "requestBattery" -> { requestBattery(); result.success(true) }
                    "requestDnd" -> { openSettings(Intent(Settings.ACTION_NOTIFICATION_POLICY_ACCESS_SETTINGS)); result.success(true) }
                    "setIcon" -> {
                        setLauncherIcon(call.argument<String>("id") ?: "cobalt")
                        result.success(true)
                    }
                    "hasVibrator" -> result.success(Patterns.hasVibrator(this))
                    "requestNotifications" -> { requestNotifications(); result.success(true) }
                    else -> result.notImplemented()
                }
            }
    }

    // ---- Permissions ---------------------------------------------------------

    private fun notificationsAllowed(): Boolean {
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (!nm.areNotificationsEnabled()) return false
        return Build.VERSION.SDK_INT < 33 ||
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED
    }

    private fun batteryUnrestricted(): Boolean {
        val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
        return pm.isIgnoringBatteryOptimizations(packageName)
    }

    private fun dndAccess(): Boolean {
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        return nm.isNotificationPolicyAccessGranted
    }

    /**
     * Shows the system permission prompt. Android only shows it twice; after
     * that (or when notifications were switched off in settings) it opens the
     * app's notification settings instead, so the button always does something.
     */
    private fun requestNotifications() {
        if (notificationsAllowed()) return
        val prefs = getSharedPreferences("tactus_native", MODE_PRIVATE)
        val asked = prefs.getInt("notifAsked", 0)
        val canPrompt = Build.VERSION.SDK_INT >= 33 &&
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED &&
            (asked == 0 || shouldShowRequestPermissionRationale(Manifest.permission.POST_NOTIFICATIONS))
        if (canPrompt) {
            prefs.edit().putInt("notifAsked", asked + 1).apply()
            requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 41)
        } else {
            openSettings(
                Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                    .putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
            )
        }
    }

    /** Asks to be exempt from battery optimisation, so the timer is never put to sleep. */
    private fun requestBattery() {
        if (batteryUnrestricted()) return
        @Suppress("BatteryLife")
        val ask = Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS)
            .setData(Uri.parse("package:$packageName"))
        if (!tryStart(ask)) openSettings(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
    }

    private fun tryStart(intent: Intent): Boolean = try {
        startActivity(intent)
        true
    } catch (_: Exception) {
        false
    }

    /** Opens a settings page, or the app's own page if the phone lacks it. */
    private fun openSettings(intent: Intent) {
        if (!tryStart(intent)) {
            tryStart(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).setData(Uri.parse("package:$packageName")))
        }
    }

    /** Enables the launcher alias for [id] and disables the others. */
    private fun setLauncherIcon(id: String) {
        val ids = listOf("cobalt", "forest", "teal", "plum", "graphite", "rose", "mauve", "lavender", "sage")
        val wanted = if (id in ids) id else "cobalt"
        val pm = packageManager
        // Enable the new one first so there is never a moment with no launcher entry.
        val order = listOf(wanted) + ids.filter { it != wanted }
        for (key in order) {
            val component = ComponentName(this, "app.tactus.tactus.Icon" + key.replaceFirstChar { it.uppercase() })
            val state = if (key == wanted) PackageManager.COMPONENT_ENABLED_STATE_ENABLED
            else PackageManager.COMPONENT_ENABLED_STATE_DISABLED
            if (pm.getComponentEnabledSetting(component) != state) {
                pm.setComponentEnabledSetting(component, state, PackageManager.DONT_KILL_APP)
            }
        }
    }

    private fun send(action: String) {
        if (!CueService.running) return
        startService(Intent(this, CueService::class.java).setAction(action))
    }
}
