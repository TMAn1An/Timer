import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'cues.dart';

/// A planned cue at a point in talk time.
class PlannedCue {
  final int atMs;
  final CueInfo cue;
  const PlannedCue(this.atMs, this.cue);
}

/// A named part of a talk.
class Section {
  final String name;
  final int minutes;

  /// Vibration felt when this section starts (see [sectionCues]).
  final String cue;
  const Section(this.name, this.minutes, {this.cue = 'section'});

  Section copyWith({String? name, int? minutes, String? cue}) =>
      Section(name ?? this.name, minutes ?? this.minutes, cue: cue ?? this.cue);

  Map<String, Object> toJson() => {
    'name': name,
    'minutes': minutes,
    'cue': cue,
  };

  static Section fromJson(Map<String, dynamic> j) => Section(
    j['name'] as String? ?? 'Section',
    (j['minutes'] as num?)?.toInt() ?? 1,
    cue: isSectionCue(j['cue'] as String? ?? '')
        ? j['cue'] as String
        : 'section',
  );
}

/// What the presenter sets up before a talk.
class SessionConfig {
  /// Talk length in minutes when no sections are set.
  final int baseMinutes;

  /// 0 = off, -1 = halfway only, N = every N minutes.
  final int checkpoint;

  /// Remaining-time warnings, in minutes left.
  final Set<int> warnings;

  /// Vibrate every 30 s after time is up.
  final bool overtime;

  /// Seconds between pressing Start and the "Go" tap.
  final int countIn;

  /// Named parts of the talk. When not empty they set the talk length.
  final List<Section> sections;

  /// Double-press volume down to pause or resume.
  final bool volumeControl;

  const SessionConfig({
    int minutes = 10,
    this.checkpoint = -1,
    this.warnings = const {2},
    this.overtime = true,
    this.countIn = 5,
    this.sections = const [],
    this.volumeControl = true,
  }) : baseMinutes = minutes;

  static const warningChoices = [10, 5, 3, 2, 1];
  static const checkpointChoices = [0, -1, 1, 2, 5, 10];
  static const countInChoices = [0, 5, 10];
  static const overtimeEveryMs = 30000;

  bool get hasSections => sections.isNotEmpty;

  int get minutes =>
      hasSections ? sections.fold(0, (a, s) => a + s.minutes) : baseMinutes;

  int get totalMs => minutes * 60000;

  /// Section start times in ms, one per section.
  List<int> get sectionStarts {
    final out = <int>[];
    var t = 0;
    for (final s in sections) {
      out.add(t);
      t += s.minutes * 60000;
    }
    return out;
  }

  /// Index of the section running at [elapsedMs], or -1 without sections.
  int sectionAt(int elapsedMs) {
    if (!hasSections) return -1;
    final starts = sectionStarts;
    var i = 0;
    while (i + 1 < starts.length && elapsedMs >= starts[i + 1]) {
      i++;
    }
    return i;
  }

  SessionConfig copyWith({
    int? minutes,
    int? checkpoint,
    Set<int>? warnings,
    bool? overtime,
    int? countIn,
    List<Section>? sections,
    bool? volumeControl,
  }) => SessionConfig(
    minutes: minutes ?? baseMinutes,
    checkpoint: checkpoint ?? this.checkpoint,
    warnings: warnings ?? this.warnings,
    overtime: overtime ?? this.overtime,
    countIn: countIn ?? this.countIn,
    sections: sections ?? this.sections,
    volumeControl: volumeControl ?? this.volumeControl,
  );

  /// Builds the ordered cue list. Warnings and time-up always win. A section
  /// change within 10 s of them is dropped, and a checkpoint within 20 s of
  /// any other cue is dropped, so two patterns never blur together.
  List<PlannedCue> plan() {
    final total = totalMs;
    final fixed = <PlannedCue>[const PlannedCue(0, cueGo)];
    for (final m in warnings) {
      final at = total - m * 60000;
      if (at > 0) fixed.add(PlannedCue(at, m == 1 ? cueLastCall : cueHeadsUp));
    }
    fixed.add(PlannedCue(total, cueWrap));

    final out = [...fixed];
    final starts = sectionStarts;
    for (var i = 1; i < starts.length; i++) {
      final t = starts[i];
      final cue = cueById(sections[i].cue);
      if (cue.id == 'silent') continue;
      final clash = fixed.any((c) => (c.atMs - t).abs() < 10000);
      if (!clash) out.add(PlannedCue(t, cue));
    }

    final checkpoints = <int>[];
    if (checkpoint == -1) {
      checkpoints.add(total ~/ 2);
    } else if (checkpoint > 0) {
      for (var t = checkpoint * 60000; t < total; t += checkpoint * 60000) {
        checkpoints.add(t);
      }
    }
    final taken = [...out];
    for (final t in checkpoints) {
      final clash = taken.any((c) => (c.atMs - t).abs() < 20000);
      if (!clash) out.add(PlannedCue(t, cuePulse));
    }
    out.sort((a, b) => a.atMs.compareTo(b.atMs));
    return out;
  }

  // ---- persistence ----
  Map<String, Object> toJson() => {
    'minutes': baseMinutes,
    'checkpoint': checkpoint,
    'warnings': warnings.toList(),
    'overtime': overtime,
    'countIn': countIn,
    'sections': sections.map((s) => s.toJson()).toList(),
    'volumeControl': volumeControl,
  };

  static SessionConfig fromJson(Map<String, dynamic> j) => SessionConfig(
    minutes: (j['minutes'] as num?)?.toInt() ?? 10,
    checkpoint: (j['checkpoint'] as num?)?.toInt() ?? -1,
    warnings: ((j['warnings'] as List?) ?? const [2])
        .map((e) => (e as num).toInt())
        .toSet(),
    overtime: j['overtime'] as bool? ?? true,
    countIn: (j['countIn'] as num?)?.toInt() ?? 5,
    sections: ((j['sections'] as List?) ?? const [])
        .map((e) => Section.fromJson(e as Map<String, dynamic>))
        .toList(),
    volumeControl: j['volumeControl'] as bool? ?? true,
  );

  static Future<SessionConfig> load() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString('config');
    if (raw != null) {
      try {
        return fromJson(jsonDecode(raw) as Map<String, dynamic>);
      } catch (_) {}
    }
    // Settings saved by version 1.x used separate keys.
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
    await p.setString('config', jsonEncode(toJson()));
  }
}

/// A saved setup with a name.
class Preset {
  final String name;
  final SessionConfig config;
  const Preset(this.name, this.config);

  static const starters = [
    Preset(
      'Lightning talk',
      SessionConfig(minutes: 5, checkpoint: 0, warnings: {1}, countIn: 5),
    ),
    Preset(
      'Class presentation',
      SessionConfig(minutes: 10, checkpoint: -1, warnings: {2, 1}),
    ),
    Preset(
      'Conference talk',
      SessionConfig(
        checkpoint: 0,
        warnings: {5, 1},
        sections: [
          Section('Opening', 3),
          Section('Main points', 17),
          Section('Close', 5),
        ],
      ),
    ),
  ];

  static Future<List<Preset>> load() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString('presets');
    if (raw == null) return [...starters];
    try {
      return (jsonDecode(raw) as List)
          .map(
            (e) => Preset(
              e['name'] as String,
              SessionConfig.fromJson(e['config'] as Map<String, dynamic>),
            ),
          )
          .toList();
    } catch (_) {
      return [...starters];
    }
  }

  static Future<void> saveAll(List<Preset> list) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(
      'presets',
      jsonEncode([
        for (final x in list) {'name': x.name, 'config': x.config.toJson()},
      ]),
    );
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
    bool volumeControl = false,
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

  /// Switches the home-screen icon to the given colour theme.
  static Future<void> setIcon(String id) =>
      _ch.invokeMethod('setIcon', {'id': id});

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
