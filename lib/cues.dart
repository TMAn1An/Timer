import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The Tactus tactile vocabulary, mirrored from android Patterns.kt so the
/// app can draw each rhythm. Segments alternate gap / buzz in milliseconds.
/// These are the defaults; [cueStyles] holds the user's own versions.
class CueInfo {
  final String id;
  final String name;

  /// How it feels, as a short sentence.
  final String feel;

  /// What it tells you.
  final String meaning;
  final List<int> segments;
  final double strength;

  /// Time-pressure cues are drawn in signal red.
  final bool urgent;
  const CueInfo(
    this.id,
    this.name,
    this.feel,
    this.meaning,
    this.segments, {
    this.strength = 1,
    this.urgent = false,
  });
}

const cueGo = CueInfo(
  'go',
  'Go',
  'One short tap.',
  'The clock is running. Also plays when you resume.',
  [0, 90],
);
const cuePulse = CueInfo(
  'pulse',
  'Checkpoint',
  'Two quick taps.',
  'You passed a checkpoint.',
  [0, 80, 160, 80],
);
const cueHeadsUp = CueInfo(
  'headsup',
  'Heads-up',
  'Three firm beats.',
  'A few minutes left.',
  [0, 220, 160, 220, 160, 220],
  urgent: true,
);
const cueLastCall = CueInfo(
  'lastcall',
  'Last call',
  'One long, two short.',
  'One minute left. Start your close.',
  [0, 650, 200, 110, 140, 110],
  urgent: true,
);
const cueSection = CueInfo(
  'section',
  'Next section',
  'Short, short, long.',
  'Time to move to your next section.',
  [0, 80, 130, 80, 130, 420],
);
const cueHeartbeat = CueInfo(
  'heartbeat',
  'Heartbeat',
  'Lub-dub, lub-dub.',
  'A gentle section change.',
  [0, 70, 90, 150, 380, 70, 90, 150],
);
const cueLadder = CueInfo(
  'ladder',
  'Ladder',
  'Four quick taps.',
  'A busy section change, easy to notice.',
  [0, 55, 95, 55, 95, 55, 95, 55],
);
const cueLongHold = CueInfo(
  'longhold',
  'Long hold',
  'One long, steady buzz.',
  'A calm, unmistakable section change.',
  [0, 700],
);

/// Silent: the section changes without a vibration.
const cueSilent = CueInfo(
  'silent',
  'Silent',
  'No vibration.',
  'The section changes quietly.',
  [0],
);
const cueWrap = CueInfo(
  'wrap',
  'Time’s up',
  'Three long buzzes.',
  'Finish your sentence.',
  [0, 900, 250, 900, 250, 900],
  urgent: true,
);
const cueOvertime = CueInfo(
  'overtime',
  'Overtime',
  'Two long buzzes, every 30 seconds.',
  'You are running over.',
  [0, 500, 220, 500],
  urgent: true,
);
const cuePause = CueInfo(
  'pause',
  'Paused',
  'One soft press.',
  'The clock is paused.',
  [0, 260],
  strength: 0.55,
);

const allCues = [
  cueGo,
  cuePulse,
  cueSection,
  cueHeadsUp,
  cueLastCall,
  cueWrap,
  cueOvertime,
];

/// Vibrations a section can start with. None of them is used for warnings,
/// so a section change can never be mistaken for running out of time.
const sectionCues = [
  cueSection,
  cueHeartbeat,
  cueLadder,
  cueLongHold,
  cueSilent,
];

bool isSectionCue(String id) => sectionCues.any((c) => c.id == id);

CueInfo cueById(String id) => [
  ...allCues,
  ...sectionCues,
  cuePause,
].firstWhere((c) => c.id == id, orElse: () => cueGo);

/// Cues whose vibration the user can change. Section alternatives
/// (Heartbeat, Ladder, Long hold) are fixed so they stay recognisable.
const customisableCues = [
  cueGo,
  cuePulse,
  cueSection,
  cueHeadsUp,
  cueLastCall,
  cueWrap,
  cueOvertime,
  cuePause,
];

/// A rhythm the user can give to any cue.
class Shape {
  final String id;
  final String name;
  final List<int> segments;
  const Shape(this.id, this.name, this.segments);
}

const shapes = [
  Shape('go', 'One tap', [0, 90]),
  Shape('pulse', 'Two quick taps', [0, 80, 160, 80]),
  Shape('triple', 'Three quick taps', [0, 70, 120, 70, 120, 70]),
  Shape('ladder', 'Four quick taps', [0, 55, 95, 55, 95, 55, 95, 55]),
  Shape('headsup', 'Three firm beats', [0, 220, 160, 220, 160, 220]),
  Shape('section', 'Short, short, long', [0, 80, 130, 80, 130, 420]),
  Shape('lastcall', 'Long, short, short', [0, 650, 200, 110, 140, 110]),
  Shape('wave', 'Short, long, short', [0, 90, 150, 450, 150, 90]),
  Shape('heartbeat', 'Heartbeat', [0, 70, 90, 150, 380, 70, 90, 150]),
  Shape('pause', 'Soft press', [0, 260]),
  Shape('longhold', 'One long buzz', [0, 700]),
  Shape('overtime', 'Two long buzzes', [0, 500, 220, 500]),
  Shape('wrap', 'Three long buzzes', [0, 900, 250, 900, 250, 900]),
];

Shape? shapeById(String id) {
  for (final s in shapes) {
    if (s.id == id) return s;
  }
  return null;
}

/// Strength levels, as vibration amplitudes (1-255).
const strengthNames = ['Light', 'Medium', 'Strong'];
const strengthAmps = [110, 180, 255];

/// Longest custom rhythm, so a recorded pattern stays a cue and not a buzz.
const maxCustomMs = 4000;

/// How one cue feels: a rhythm, a strength and how many times it plays.
class CueStyle {
  /// A [Shape] id, or 'custom' for a rhythm the user tapped in.
  final String shape;
  final List<int> custom;

  /// Index into [strengthNames].
  final int strength;

  /// 1 to 3 plays, 350 ms apart.
  final int repeat;
  const CueStyle({
    required this.shape,
    this.custom = const [],
    this.strength = 2,
    this.repeat = 1,
  });

  static const repeatGapMs = 350;

  List<int> get base {
    if (shape == 'custom' && custom.length >= 2) return custom;
    return shapeById(shape)?.segments ?? const [0, 90];
  }

  List<int> get segments {
    final b = base;
    final out = [...b];
    for (var i = 1; i < repeat; i++) {
      out.add(repeatGapMs + (b.isEmpty ? 0 : b[0]));
      out.addAll(b.skip(1));
    }
    return out;
  }

  int get amplitude => strengthAmps[strength.clamp(0, 2)];

  CueStyle copyWith({
    String? shape,
    List<int>? custom,
    int? strength,
    int? repeat,
  }) => CueStyle(
    shape: shape ?? this.shape,
    custom: custom ?? this.custom,
    strength: strength ?? this.strength,
    repeat: repeat ?? this.repeat,
  );

  Map<String, Object> toJson() => {
    'shape': shape,
    'custom': custom,
    'strength': strength,
    'repeat': repeat,
  };

  static CueStyle fromJson(Map<String, dynamic> j, CueStyle fallback) {
    final custom = ((j['custom'] as List?) ?? const [])
        .map((e) => (e as num).toInt())
        .toList();
    var shape = j['shape'] as String? ?? fallback.shape;
    if (shape == 'custom' ? custom.length < 2 : shapeById(shape) == null) {
      shape = fallback.shape;
    }
    return CueStyle(
      shape: shape,
      custom: custom,
      strength: ((j['strength'] as num?)?.toInt() ?? fallback.strength).clamp(
        0,
        2,
      ),
      repeat: ((j['repeat'] as num?)?.toInt() ?? 1).clamp(1, 3),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is CueStyle &&
      other.shape == shape &&
      listEquals(other.custom, custom) &&
      other.strength == strength &&
      other.repeat == repeat;

  @override
  int get hashCode =>
      Object.hash(shape, Object.hashAll(custom), strength, repeat);

  /// The out-of-the-box feel of a cue.
  static CueStyle defaultFor(String id) =>
      CueStyle(shape: id, strength: id == 'pause' ? 0 : 2);
}

/// The user's cue vibrations, saved between launches.
class CueStyles extends ChangeNotifier {
  final Map<String, CueStyle> _styles = {};

  bool isCustomisable(String id) => customisableCues.any((c) => c.id == id);

  CueStyle styleFor(String id) => _styles[id] ?? CueStyle.defaultFor(id);

  bool isChanged(String id) =>
      _styles.containsKey(id) && _styles[id] != CueStyle.defaultFor(id);

  bool get anyChanged => customisableCues.any((c) => isChanged(c.id));

  /// What actually plays for [id]: the user's style for customisable cues,
  /// the fixed rhythm for the rest.
  List<int> segments(String id) {
    if (isCustomisable(id)) return styleFor(id).segments;
    return cueById(id).segments;
  }

  int amplitude(String id) {
    if (isCustomisable(id)) return styleFor(id).amplitude;
    return (cueById(id).strength * 255).round();
  }

  /// Every playable pattern, for the native engine.
  Map<String, Object> patternDefs() => {
    for (final c in [...customisableCues, ...sectionCues])
      if (c.id != 'silent')
        c.id: {'timings': segments(c.id), 'amp': amplitude(c.id)},
  };

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString('cueStyles');
    if (raw == null) return;
    try {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      for (final c in customisableCues) {
        final j = m[c.id];
        if (j is Map<String, dynamic>) {
          _styles[c.id] = CueStyle.fromJson(j, CueStyle.defaultFor(c.id));
        }
      }
    } catch (_) {}
  }

  Future<void> _save() async {
    final p = await SharedPreferences.getInstance();
    await p.setString(
      'cueStyles',
      jsonEncode({for (final e in _styles.entries) e.key: e.value.toJson()}),
    );
  }

  Future<void> set(String id, CueStyle style) async {
    _styles[id] = style;
    notifyListeners();
    await _save();
  }

  Future<void> reset(String id) async {
    _styles.remove(id);
    notifyListeners();
    await _save();
  }

  Future<void> resetAll() async {
    _styles.clear();
    notifyListeners();
    await _save();
  }
}

final cueStyles = CueStyles();
