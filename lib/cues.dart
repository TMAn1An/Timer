/// The Tactus tactile vocabulary, mirrored from android Patterns.kt so the
/// app can draw each rhythm. Segments alternate gap / buzz in milliseconds.
class CueInfo {
  final String id;
  final String name;
  final String feel;
  final String meaning;
  final List<int> segments;
  final double strength;
  const CueInfo(
    this.id,
    this.name,
    this.feel,
    this.meaning,
    this.segments, {
    this.strength = 1,
  });
}

const cueGo = CueInfo(
  'go',
  'Go',
  'One crisp tap',
  'The clock is running. Also plays when you resume.',
  [0, 90],
);
const cuePulse = CueInfo(
  'pulse',
  'Checkpoint',
  'Two quick taps',
  'You passed a checkpoint. Keep going.',
  [0, 80, 160, 80],
);
const cueHeadsUp = CueInfo(
  'headsup',
  'Heads-up',
  'Three firm beats',
  'A time warning: a few minutes left.',
  [0, 220, 160, 220, 160, 220],
);
const cueLastCall = CueInfo(
  'lastcall',
  'Last call',
  'One long, two short',
  'One minute left. Start your close.',
  [0, 650, 200, 110, 140, 110],
);
const cueWrap = CueInfo(
  'wrap',
  'Time’s up',
  'Three long buzzes',
  'Your time is over. Finish your sentence.',
  [0, 900, 250, 900, 250, 900],
);
const cueOvertime = CueInfo(
  'overtime',
  'Overtime',
  'Two long buzzes, repeating',
  'Repeats every 30 seconds while you run over.',
  [0, 500, 220, 500],
);
const cuePause = CueInfo(
  'pause',
  'Paused',
  'One soft press',
  'The clock is paused.',
  [0, 260],
  strength: 0.55,
);

const allCues = [
  cueGo,
  cuePulse,
  cueHeadsUp,
  cueLastCall,
  cueWrap,
  cueOvertime,
];

CueInfo cueById(String id) =>
    [...allCues, cuePause].firstWhere((c) => c.id == id, orElse: () => cueGo);
