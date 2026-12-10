import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../engine.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'appearance.dart';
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
    const gap = SizedBox(height: 22);
    final white70 = p.onBrand.withValues(alpha: 0.72);

    return Scaffold(
      body: Column(
        children: [
          AnnotatedRegion<SystemUiOverlayStyle>(
            value: SystemUiOverlayStyle.light.copyWith(statusBarColor: p.brand),
            child: Container(
              color: p.brand,
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 6, 20, 22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            'Tactus',
                            style: Type.figure(
                              22,
                              p.onBrand,
                            ).copyWith(letterSpacing: 0),
                          ),
                          const Spacer(),
                          _HeaderIcon(
                            icon: Icons.graphic_eq,
                            tooltip: 'Cue library',
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const LibraryScreen(),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          _HeaderIcon(
                            icon: Icons.palette_outlined,
                            tooltip: 'Appearance',
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const AppearanceScreen(),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Text('Talk length', style: Type.head(white70)),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.bottomLeft,
                              child: Text(
                                '${c.minutes}',
                                style: Type.figure(112, p.onBrand),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Text('min', style: Type.head(white70)),
                          ),
                          const Spacer(),
                          const SizedBox(width: 12),
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: _Stepper(
                              onStep: _step,
                              onHold: _startRepeat,
                              onRelease: _stopRepeat,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Segments<int>(
                        onField: true,
                        values: quick,
                        label: (q) => '$q',
                        selected: (q) => c.minutes == q,
                        onTap: (q) => _set(c.copyWith(minutes: q)),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
              children: [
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
                const SizedBox(height: 36),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text('Cue sheet', style: Type.title(p.ink)),
                    const Spacer(),
                    Text('${plan.length} cues', style: Type.small(p.grey)),
                  ],
                ),
                const SizedBox(height: 8),
                CueSheet(cues: plan),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: BigButton(
                'Start ${c.minutes}-minute talk',
                onPressed: _start,
              ),
            ),
          ),
        ],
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
    Widget cell(int d, IconData icon) => Semantics(
      button: true,
      label: d < 0 ? 'One minute less' : 'One minute more',
      child: GestureDetector(
        onTap: () => onStep(d),
        onLongPressStart: (_) => onHold(d),
        onLongPressEnd: (_) => onRelease(),
        onLongPressCancel: onRelease,
        child: Container(
          width: 54,
          height: 54,
          decoration: BoxDecoration(
            color: p.onBrand,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(icon, color: p.brand, size: 26),
        ),
      ),
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        cell(-1, Icons.remove),
        const SizedBox(width: 8),
        cell(1, Icons.add),
      ],
    );
  }
}

/// Square white-on-colour icon button for the cobalt header.
class _HeaderIcon extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  const _HeaderIcon({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: p.onBrand.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Icon(icon, color: p.onBrand, size: 22),
          ),
        ),
      ),
    );
  }
}
