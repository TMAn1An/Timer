import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'cues.dart';

/// A planned cue at a point in talk time.
class PlannedCue {
  final int atMs;
  final CueInfo cue;
  const PlannedCue(this.atMs, this.cue);
}

/// What the presenter sets up before a talk.
class SessionConfig {
  /// Talk length in minutes.
  final int minutes;

  /// 0 = off, -1 = halfway only, N = every N minutes.
  final int checkpoint;

  /// Remaining-time warnings, in minutes left.
  final Set<int> warnings;

  /// Vibrate every 30 s after time is up.
  final bool overtime;

  /// Seconds between pressing Start and the "Go" tap.
  final int countIn;

  const SessionConfig({
    this.minutes = 10,
    this.checkpoint = -1,
    this.warnings = const {2},
    this.overtime = true,
    this.countIn = 5,
  });

  static const warningChoices = [10, 5, 3, 2, 1];
  static const checkpointChoices = [0, -1, 1, 2, 5, 10];
  static const countInChoices = [0, 5, 10];
  static const overtimeEveryMs = 30000;

  int get totalMs => minutes * 60000;

  SessionConfig copyWith({
    int? minutes,
    int? checkpoint,
    Set<int>? warnings,
    bool? overtime,
    int? countIn,
  }) => SessionConfig(
    minutes: minutes ?? this.minutes,
    checkpoint: checkpoint ?? this.checkpoint,
    warnings: warnings ?? this.warnings,
    overtime: overtime ?? this.overtime,
    countIn: countIn ?? this.countIn,
  );

  /// Builds the ordered cue list. Warnings and time-up always win; a
  /// checkpoint landing within 20 s of another cue is dropped so two
  /// patterns never blur together.
  List<PlannedCue> plan() {
    final total = totalMs;
    final fixed = <PlannedCue>[const PlannedCue(0, cueGo)];
    for (final m in warnings) {
      final at = total - m * 60000;
      if (at > 0) fixed.add(PlannedCue(at, m == 1 ? cueLastCall : cueHeadsUp));
    }
    fixed.add(PlannedCue(total, cueWrap));

    final checkpoints = <int>[];
    if (checkpoint == -1) {
      checkpoints.add(total ~/ 2);
    } else if (checkpoint > 0) {
      for (var t = checkpoint * 60000; t < total; t += checkpoint * 60000) {
        checkpoints.add(t);
      }
    }
    final out = [...fixed];
    for (final t in checkpoints) {
      final clash = fixed.any((c) => (c.atMs - t).abs() < 20000);
      if (!clash) out.add(PlannedCue(t, cuePulse));
    }
    out.sort((a, b) => a.atMs.compareTo(b.atMs));
    return out;
  }

  // ---- persistence ----
  static Future<SessionConfig> load() async {
    final p = await SharedPreferences.getInstance();
    return SessionConfig(
      minutes: p.getInt('minutes') ?? 10,
      checkpoint: p.getInt('checkpoint') ?? -1,
      warnings: (p.getStringList('warnings') ?? const ['2'])
          .map(int.parse)
          .toSet(),
      overtime: p.getBool('overtime') ?? true,
      countIn: p.getInt('countIn') ?? 5,
    );
  }

  Future<void> save() async {
    final p = await SharedPreferences.getInstance();
    await p.setInt('minutes', minutes);
    await p.setInt('checkpoint', checkpoint);
    await p.setStringList('warnings', warnings.map((e) => '$e').toList());
    await p.setBool('overtime', overtime);
    await p.setInt('countIn', countIn);
  }
}

/// Live snapshot of the native session.
class EngineState {
  final bool running;
  final bool paused;
  final int elapsedMs;
  final int totalMs;
  final int nextCueAtMs;
  final String nextCuePattern;
  const EngineState({
    this.running = false,
    this.paused = false,
    this.elapsedMs = 0,
    this.totalMs = 0,
    this.nextCueAtMs = -1,
    this.nextCuePattern = '',
  });

  bool get countingIn => running && elapsedMs < 0;
  bool get over => running && elapsedMs >= totalMs;
  int get remainingMs => totalMs - elapsedMs;
}

/// Thin wrapper over the Android foreground service (CueService.kt).
class Engine {
  static const _ch = MethodChannel('tactus/engine');

  static Future<void> start({
    required int totalMs,
    required List<PlannedCue> cues,
    int countInMs = 0,
    int overtimeEveryMs = 0,
  }) => _ch.invokeMethod('start', {
    'totalMs': totalMs,
    'countInMs': countInMs,
    'overtimeEveryMs': overtimeEveryMs,
    'cueTimes': cues.map((c) => c.atMs).toList(),
    'cuePatterns': cues.map((c) => c.cue.id).toList(),
  });

  static Future<void> startSession(SessionConfig c) => start(
    totalMs: c.totalMs,
    cues: c.plan(),
    countInMs: c.countIn * 1000,
    overtimeEveryMs: c.overtime ? SessionConfig.overtimeEveryMs : 0,
  );

  static Future<void> pause() => _ch.invokeMethod('pause');
  static Future<void> resume() => _ch.invokeMethod('resume');
  static Future<void> stop() => _ch.invokeMethod('stop');
  static Future<void> preview(String pattern) =>
      _ch.invokeMethod('preview', {'pattern': pattern});
  static Future<void> requestNotifications() =>
      _ch.invokeMethod('requestNotifications');

  static Future<bool> hasVibrator() async =>
      (await _ch.invokeMethod<bool>('hasVibrator')) ?? false;

  static Future<EngineState> state() async {
    final m = await _ch.invokeMapMethod<String, Object?>('state') ?? {};
    int i(String k) => (m[k] as num?)?.toInt() ?? 0;
    return EngineState(
      running: m['running'] == true,
      paused: m['paused'] == true,
      elapsedMs: i('elapsedMs'),
      totalMs: i('totalMs'),
      nextCueAtMs: (m['nextCueAtMs'] as num?)?.toInt() ?? -1,
      nextCuePattern: (m['nextCuePattern'] as String?) ?? '',
    );
  }
}

String clock(int ms) {
  final neg = ms < 0;
  final s = (ms.abs() + 999) ~/ 1000; // round up so 0:00 means truly done
  final h = s ~/ 3600, m = (s % 3600) ~/ 60, sec = s % 60;
  final body = h > 0
      ? '$h:${m.toString().padLeft(2, '0')}:${sec.toString().padLeft(2, '0')}'
      : '$m:${sec.toString().padLeft(2, '0')}';
  return neg ? '-$body' : body;
}

String clockFloor(int ms) {
  final s = ms.abs() ~/ 1000;
  final h = s ~/ 3600, m = (s % 3600) ~/ 60, sec = s % 60;
  return h > 0
      ? '$h:${m.toString().padLeft(2, '0')}:${sec.toString().padLeft(2, '0')}'
      : '$m:${sec.toString().padLeft(2, '0')}';
}
