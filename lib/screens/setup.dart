import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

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

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final plan = c.plan();
    const gap = SizedBox(height: 28);

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const TopRule(),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 8, 0),
              child: Row(
                children: [
                  Text(
                    'Tactus',
                    style: Type.figure(22, p.ink).copyWith(letterSpacing: 0),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const LibraryScreen()),
                    ),
                    style: TextButton.styleFrom(foregroundColor: p.ink),
                    child: const Text(
                      'Cue library',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                children: [
                  const FieldLabel('Talk length'),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.bottomLeft,
                          child: Text(
                            '${c.minutes}',
                            style: Type.figure(96, p.ink),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text('min', style: Type.head(p.grey)),
                      ),
                      const Spacer(),
                      const SizedBox(width: 12),
                      _Stepper(
                        onStep: _step,
                        onHold: _startRepeat,
                        onRelease: _stopRepeat,
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Segments<int>(
                    values: quick,
                    label: (q) => '$q',
                    selected: (q) => c.minutes == q,
                    onTap: (q) => _set(c.copyWith(minutes: q)),
                  ),
                  gap,
                  const FieldLabel(
                    'Checkpoints',
                    info: 'Two quick taps tell you a checkpoint has passed. Choose Half for a single cue at the midpoint, or a number for a cue every that many minutes. A checkpoint that lands within 20 seconds of a warning is left out so the two never blur.',
                  ),
                  Segments<int>(
                    values: SessionConfig.checkpointChoices,
                    label: (v) => switch (v) {
                      0 => 'Off',
                      -1 => 'Half',
                      _ => '$v',
                    },
                    selected: (v) => c.checkpoint == v,
                    onTap: (v) => _set(c.copyWith(checkpoint: v)),
                  ),
                  gap,
                  const FieldLabel(
                    'Warnings',
                    info: 'Three firm beats when that many minutes are left. Pick as many as you like. The 1 minute warning plays Last call instead: one long buzz, then two short. A warning longer than the talk is crossed out and skipped.',
                  ),
                  Segments<int>(
                    values: SessionConfig.warningChoices,
                    label: (m) => '$m',
                    selected: (m) => c.warnings.contains(m),
                    dimmed: (m) => m >= c.minutes,
                    onTap: (m) {
                      final w = {...c.warnings};
                      w.contains(m) ? w.remove(m) : w.add(m);
                      _set(c.copyWith(warnings: w));
                    },
                  ),
                  gap,
                  const FieldLabel(
                    'Count-in',
                    info: 'A pause between pressing Start and the first tap, so you can put the phone away. The talk clock starts on that tap.',
                  ),
                  Segments<int>(
                    values: SessionConfig.countInChoices,
                    label: (s) => s == 0 ? 'None' : '$s sec',
                    selected: (s) => c.countIn == s,
                    onTap: (s) => _set(c.copyWith(countIn: s)),
                  ),
                  gap,
                  const FieldLabel(
                    'Overtime nudges',
                    info: 'After Time\u2019s up, two long buzzes repeat every 30 seconds until you end the session.',
                  ),
                  Segments<bool>(
                    values: const [false, true],
                    label: (v) => v ? 'On' : 'Off',
                    selected: (v) => c.overtime == v,
                    onTap: (v) => _set(c.copyWith(overtime: v)),
                  ),
                  const SizedBox(height: 40),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text('Cue sheet', style: Type.title(p.ink)),
                      const Spacer(),
                      Text('${plan.length} cues', style: Type.small(p.grey)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  CueSheet(cues: plan),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: p.rule)),
              ),
              child: BigButton(
                'Start ${c.minutes}-minute talk',
                onPressed: _start,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Stepper extends StatelessWidget {
  final ValueChanged<int> onStep;
  final ValueChanged<int> onHold;
  final VoidCallback onRelease;
  const _Stepper({
    required this.onStep,
    required this.onHold,
    required this.onRelease,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    Widget cell(int d, IconData icon, {bool left = false}) => Semantics(
      button: true,
      label: d < 0 ? 'One minute less' : 'One minute more',
      child: GestureDetector(
        onTap: () => onStep(d),
        onLongPressStart: (_) => onHold(d),
        onLongPressEnd: (_) => onRelease(),
        onLongPressCancel: onRelease,
        child: Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            border: left
                ? null
                : Border(left: BorderSide(color: p.ink, width: 1.5)),
          ),
          child: Icon(icon, color: p.ink, size: 26),
        ),
      ),
    );
    return Container(
      decoration: BoxDecoration(border: Border.all(color: p.ink, width: 1.5)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [cell(-1, Icons.remove, left: true), cell(1, Icons.add)],
      ),
    );
  }
}
