import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../engine.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'library.dart';
import 'session.dart';

class SetupScreen extends StatefulWidget {
  final SessionConfig initial;
  const SetupScreen({super.key, required this.initial});

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  late SessionConfig c = widget.initial;
  Timer? _repeat;

  static const quick = [5, 10, 15, 20, 30, 45, 60];

  void _set(SessionConfig next) {
    setState(() => c = next);
    next.save();
  }

  void _step(int d) {
    final m = (c.minutes + d).clamp(1, 180);
    if (m != c.minutes) {
      HapticFeedback.selectionClick();
      _set(c.copyWith(minutes: m));
    }
  }

  void _startRepeat(int d) {
    _repeat?.cancel();
    _repeat = Timer.periodic(const Duration(milliseconds: 90), (_) => _step(d));
  }

  void _stopRepeat() => _repeat?.cancel();

  @override
  void dispose() {
    _repeat?.cancel();
    super.dispose();
  }

  Future<void> _start() async {
    await Engine.requestNotifications();
    await Engine.startSession(c);
    if (!mounted) return;
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => SessionScreen(config: c)));
  }

  String _checkpointLabel(int v) => switch (v) {
    0 => 'Off',
    -1 => 'Halfway',
    _ => '$v min',
  };

  @override
  Widget build(BuildContext context) {
    final plan = c.plan();
    final skipped = c.warnings.where((m) => m >= c.minutes).toList()..sort();
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 24,
        title: const Text(
          'Tactus',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 24,
            letterSpacing: -0.5,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Cue library',
            icon: const Icon(Icons.graphic_eq),
            onPressed: () => Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => const LibraryScreen())),
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                children: [
                  const SectionLabel('Talk length'),
                  Row(
                    children: [
                      _RoundButton(
                        Icons.remove,
                        onTap: () => _step(-1),
                        onHold: () => _startRepeat(-1),
                        onRelease: _stopRepeat,
                      ),
                      Expanded(
                        child: Column(
                          children: [
                            Text(
                              '${c.minutes}',
                              style: const TextStyle(
                                fontSize: 88,
                                height: 1,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -3,
                                fontFeatures: T.tabular,
                              ),
                            ),
                            const Text(
                              'minutes',
                              style: TextStyle(color: T.muted, fontSize: 15),
                            ),
                          ],
                        ),
                      ),
                      _RoundButton(
                        Icons.add,
                        onTap: () => _step(1),
                        onHold: () => _startRepeat(1),
                        onRelease: _stopRepeat,
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      for (final q in quick)
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 3),
                            child: Pill(
                              '$q',
                              selected: c.minutes == q,
                              onTap: () => _set(c.copyWith(minutes: q)),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 32),
                  const SectionLabel(
                    'Checkpoints',
                    hint: 'Halfway or every… · two quick taps',
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final v in SessionConfig.checkpointChoices)
                        Pill(
                          _checkpointLabel(v),
                          selected: c.checkpoint == v,
                          onTap: () => _set(c.copyWith(checkpoint: v)),
                        ),
                    ],
                  ),
                  const SizedBox(height: 32),
                  const SectionLabel(
                    'Warnings',
                    hint: 'Minutes left · three firm beats',
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final m in SessionConfig.warningChoices)
                        Pill(
                          '$m min',
                          selected: c.warnings.contains(m),
                          onTap: () {
                            final w = {...c.warnings};
                            w.contains(m) ? w.remove(m) : w.add(m);
                            _set(c.copyWith(warnings: w));
                          },
                        ),
                    ],
                  ),
                  if (c.warnings.contains(1))
                    const Padding(
                      padding: EdgeInsets.only(top: 10),
                      child: Text(
                        '1 min plays the Last call pattern.',
                        style: TextStyle(color: T.muted, fontSize: 13),
                      ),
                    ),
                  if (skipped.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text(
                        '${skipped.join(', ')} min warning is longer than the talk and will be skipped.',
                        style: const TextStyle(color: T.danger, fontSize: 13),
                      ),
                    ),
                  const SizedBox(height: 32),
                  const SectionLabel(
                    'Count-in',
                    hint: 'Time to pocket your phone',
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final s in SessionConfig.countInChoices)
                        Pill(
                          s == 0 ? 'None' : '$s s',
                          selected: c.countIn == s,
                          onTap: () => _set(c.copyWith(countIn: s)),
                        ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  InkWell(
                    onTap: () => _set(c.copyWith(overtime: !c.overtime)),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        children: [
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Overtime nudges',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                SizedBox(height: 2),
                                Text(
                                  'Buzz every 30 s after time is up',
                                  style: TextStyle(
                                    color: T.muted,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Switch(
                            value: c.overtime,
                            onChanged: (v) => _set(c.copyWith(overtime: v)),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),
                  SectionLabel('Your plan', hint: '${plan.length} cues'),
                  CueTimeline(cues: plan, totalMs: c.totalMs),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Text(
                        '0:00',
                        style: TextStyle(color: T.muted, fontSize: 12),
                      ),
                      const Spacer(),
                      Text(
                        '${c.minutes}:00',
                        style: const TextStyle(
                          color: T.muted,
                          fontSize: 12,
                          fontFeatures: T.tabular,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  for (final p in plan)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 56,
                            child: Text(
                              clockFloor(p.atMs),
                              style: const TextStyle(
                                color: T.muted,
                                fontFeatures: T.tabular,
                              ),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              p.cue.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Rhythm(p.cue, height: 8, width: 90),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: T.line)),
              ),
              child: BigButton(
                'Start ${c.minutes} min',
                icon: Icons.play_arrow_rounded,
                onPressed: _start,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final VoidCallback onHold;
  final VoidCallback onRelease;
  const _RoundButton(
    this.icon, {
    required this.onTap,
    required this.onHold,
    required this.onRelease,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      onLongPressStart: (_) => onHold(),
      onLongPressEnd: (_) => onRelease(),
      onLongPressCancel: onRelease,
      child: Container(
        width: 64,
        height: 64,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: T.line, width: 1.5),
        ),
        child: Icon(icon, size: 30),
      ),
    );
  }
}
