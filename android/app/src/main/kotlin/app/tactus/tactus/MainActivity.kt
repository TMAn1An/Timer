package app.tactus.tactus

import android.Manifest
import android.content.ComponentName
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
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
                    "setIcon" -> {
                        setLauncherIcon(call.argument<String>("id") ?: "cobalt")
                        result.success(true)
                    }
                    "hasVibrator" -> result.success(Patterns.hasVibrator(this))
                    "requestNotifications" -> {
                        if (Build.VERSION.SDK_INT >= 33 &&
                            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
                        ) {
                            requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 41)
                        }
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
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
