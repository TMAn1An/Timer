import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter/foundation.dart';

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

  /// Seconds between overtime nudges after time is up; 0 = off.
  final int overtimeEverySec;

  /// Seconds between pressing Start and the "Go" tap.
  final int countIn;

  /// Named parts of the talk. When not empty they set the talk length.
  final List<Section> sections;

  /// Double-press a volume button to pause or resume.
  final bool volumeControl;

  /// Turn on Do Not Disturb while the talk runs.
  final bool dnd;

  const SessionConfig({
    int minutes = 10,
    this.checkpoint = -1,
    this.warnings = const {2},
    this.overtimeEverySec = 30,
    this.countIn = 5,
    this.sections = const [],
    this.volumeControl = true,
    this.dnd = false,
  }) : baseMinutes = minutes;

  static const maxMinutes = 600;
  static const maxSections = 12;
  static const lengthChoices = [5, 10, 15, 20, 30, 45, 60, 90, 120];
  static const warningChoices = [1, 2, 3, 5, 10, 15, 30];
  static const checkpointChoices = [0, -1, 1, 2, 5, 10, 15, 30];
  static const countInChoices = [0, 3, 5, 10, 15, 30];
  static const overtimeChoices = [0, 30, 60, 120, 300];

  bool get overtime => overtimeEverySec > 0;

  /// Warnings that fit inside the talk, longest first.
  List<int> get activeWarnings =>
      (warnings.where((m) => m > 0 && m < minutes).toList()
        ..sort((a, b) => b.compareTo(a)));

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
    int? overtimeEverySec,
    int? countIn,
    List<Section>? sections,
    bool? volumeControl,
    bool? dnd,
  }) => SessionConfig(
    minutes: (minutes ?? baseMinutes).clamp(1, maxMinutes),
    checkpoint: checkpoint ?? this.checkpoint,
    warnings: warnings ?? this.warnings,
    overtimeEverySec: overtimeEverySec ?? this.overtimeEverySec,
    countIn: countIn ?? this.countIn,
    sections: sections ?? this.sections,
    volumeControl: volumeControl ?? this.volumeControl,
    dnd: dnd ?? this.dnd,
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
    'overtimeEverySec': overtimeEverySec,
    'countIn': countIn,
    'sections': sections.map((s) => s.toJson()).toList(),
    'volumeControl': volumeControl,
    'dnd': dnd,
  };

  static SessionConfig fromJson(Map<String, dynamic> j) => SessionConfig(
    minutes: (j['minutes'] as num?)?.toInt() ?? 10,
    checkpoint: (j['checkpoint'] as num?)?.toInt() ?? -1,
    warnings: ((j['warnings'] as List?) ?? const [2])
        .map((e) => (e as num).toInt())
        .toSet(),
    // Versions before 1.9 stored overtime as on/off, every 30 s.
    overtimeEverySec:
        (j['overtimeEverySec'] as num?)?.toInt() ??
        ((j['overtime'] as bool? ?? true) ? 30 : 0),
    countIn: (j['countIn'] as num?)?.toInt() ?? 5,
    sections: ((j['sections'] as List?) ?? const [])
        .map((e) => Section.fromJson(e as Map<String, dynamic>))
        .toList(),
    volumeControl: j['volumeControl'] as bool? ?? true,
    dnd: j['dnd'] as bool? ?? false,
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
      overtimeEverySec: (p.getBool('overtime') ?? true) ? 30 : 0,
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

/// What the phone allows Tactus to do.
class Permissions {
  final bool notifications;
  final bool battery;
  final bool dnd;
  const Permissions({
    required this.notifications,
    required this.battery,
    required this.dnd,
  });

  /// Everything the timer needs to be reliable (DND is optional).
  bool get essentials => notifications && battery;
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
    bool dnd = false,
  }) => _ch.invokeMethod('start', {
    'totalMs': totalMs,
    'countInMs': countInMs,
    'overtimeEveryMs': overtimeEveryMs,
    'cueTimes': cues.map((c) => c.atMs).toList(),
    'cuePatterns': cues.map((c) => c.cue.id).toList(),
    // The user's own vibrations, so the service plays what they chose.
    'patterns': jsonEncode(cueStyles.patternDefs()),
    'volumeControl': volumeControl,
    'dnd': dnd,
  });

  static Future<void> startSession(SessionConfig c) => start(
    totalMs: c.totalMs,
    cues: c.plan(),
    countInMs: c.countIn * 1000,
    overtimeEveryMs: c.overtimeEverySec * 1000,
    volumeControl: c.volumeControl,
    dnd: c.dnd,
  );

  static Future<void> pause() => _ch.invokeMethod('pause');
  static Future<void> resume() => _ch.invokeMethod('resume');
  static Future<void> stop() => _ch.invokeMethod('stop');

  /// Plays a cue as the user has set it up.
  static Future<void> preview(String id) => previewRaw(
    cueStyles.segments(id),
    cueStyles.amplitude(id),
  );

  /// Plays any rhythm, e.g. one being edited.
  static Future<void> previewRaw(List<int> timings, int amp) async {
    try {
      await _ch.invokeMethod('previewRaw', {'timings': timings, 'amp': amp});
    } on MissingPluginException {
      // No engine (tests).
    }
  }

  /// Starts or stops a steady buzz, for tapping in a rhythm.
  static Future<void> buzz(bool on) async {
    try {
      await _ch.invokeMethod('buzz', {'on': on});
    } on MissingPluginException {
      // No engine (tests).
    }
  }

  /// Which of the things that keep the timer reliable are allowed.
  static Future<Permissions> permissions() async {
    try {
      final m =
          await _ch.invokeMapMethod<String, Object?>('permissions') ?? {};
      return Permissions(
        notifications: m['notifications'] != false,
        battery: m['battery'] != false,
        dnd: m['dnd'] == true,
      );
    } catch (_) {
      return const Permissions(notifications: true, battery: true, dnd: true);
    }
  }

  /// Opens the battery-optimisation exemption dialog.
  static Future<void> requestBattery() => _ch.invokeMethod('requestBattery');

  /// Opens the Do Not Disturb access page in system settings.
  static Future<void> requestDnd() => _ch.invokeMethod('requestDnd');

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

/// Talk length in words: "45 min", "1 h", "1 h 30 min".
String minutesLabel(int m) {
  if (m < 60) return '$m min';
  final h = m ~/ 60, r = m % 60;
  return r == 0 ? '$h h' : '$h h $r min';
}

/// The setup being edited, shared by every tab and saved on each change.
class TalkStore extends ChangeNotifier {
  SessionConfig config = const SessionConfig();

  Future<void> load() async => config = await SessionConfig.load();

  void set(SessionConfig next) {
    config = next;
    notifyListeners();
    next.save();
  }
}

final talk = TalkStore();
