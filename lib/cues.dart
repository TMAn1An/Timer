/// The Tactus tactile vocabulary, mirrored from android Patterns.kt so the
/// app can draw each rhythm. Segments alternate gap / buzz in milliseconds.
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
