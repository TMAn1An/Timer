import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../cues.dart';
import '../engine.dart';
import '../theme.dart';
import '../widgets/common.dart';

class SessionScreen extends StatefulWidget {
  /// The config used to start the session, for drawing the plan.
  final SessionConfig config;
  const SessionScreen({super.key, required this.config});

  @override
  State<SessionScreen> createState() => _SessionScreenState();
}

class _SessionScreenState extends State<SessionScreen> {
  EngineState s = const EngineState(running: true);
  Timer? _poll;
  late final plan = widget.config.plan();
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    _refresh();
    _poll = Timer.periodic(
      const Duration(milliseconds: 200),
      (_) => _refresh(),
    );
  }

  Future<void> _refresh() async {
    final next = await Engine.state();
    if (!mounted) return;
    if (!next.running && !_closing) {
      _closing = true;
      Navigator.of(context).maybePop();
      return;
    }
    setState(() => s = next);
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _stop() async {
    _closing = true;
    await Engine.stop();
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final total = s.totalMs == 0 ? widget.config.totalMs : s.totalMs;
    final over = s.running && s.elapsedMs >= total;
    final countIn = s.elapsedMs < 0;

    final String label;
    final String big;
    final Color bigColor;
    if (countIn) {
      label = 'STARTING IN';
      big = '${(-s.elapsedMs + 999) ~/ 1000}';
      bigColor = T.accent;
    } else if (over) {
      label = 'OVERTIME';
      big = '+${clockFloor(s.elapsedMs - total)}';
      bigColor = T.danger;
    } else {
      label = s.paused ? 'PAUSED' : 'REMAINING';
      big = clock(total - s.elapsedMs);
      bigColor = s.paused ? T.muted : T.text;
    }

    String? nextLine;
    if (countIn) {
      nextLine = 'Pocket your phone. You’ll feel one tap at the start.';
    } else if (s.nextCueAtMs >= s.elapsedMs && s.nextCuePattern.isNotEmpty) {
      final cue = cueById(s.nextCuePattern);
      nextLine = 'Next: ${cue.name} in ${clock(s.nextCueAtMs - s.elapsedMs)}';
    } else if (over) {
      nextLine = 'Time is up.';
    }

    return PopScope(
      canPop: _closing,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Hold “End session” to stop the timer.'),
            ),
          );
        }
      },
      child: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 20),
            child: Column(
              children: [
                Row(
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        color: over ? T.danger : T.muted,
                        letterSpacing: 2,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Icon(Icons.vibration, size: 16, color: T.muted),
                          SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              'Screen can be locked',
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: T.muted, fontSize: 13),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                Expanded(
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        big,
                        style: TextStyle(
                          fontSize: 120,
                          height: 1,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -4,
                          color: bigColor,
                          fontFeatures: T.tabular,
                        ),
                      ),
                    ),
                  ),
                ),
                if (!countIn) ...[
                  CueTimeline(
                    cues: plan,
                    totalMs: total,
                    progress: (s.elapsedMs / total).clamp(0.0, 1.0),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Text(
                        'Elapsed ${clockFloor(s.elapsedMs.clamp(0, 1 << 40))}',
                        style: const TextStyle(
                          color: T.muted,
                          fontFeatures: T.tabular,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        'of ${clockFloor(total)}',
                        style: const TextStyle(
                          color: T.muted,
                          fontFeatures: T.tabular,
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 20),
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 24),
                  child: nextLine == null
                      ? null
                      : Text(
                          nextLine,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            fontFeatures: T.tabular,
                          ),
                        ),
                ),
                const SizedBox(height: 24),
                if (!countIn && !over)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: BigButton(
                      s.paused ? 'Resume' : 'Pause',
                      outlined: !s.paused,
                      icon: s.paused ? Icons.play_arrow_rounded : Icons.pause,
                      onPressed: () =>
                          s.paused ? Engine.resume() : Engine.pause(),
                    ),
                  ),
                HoldToConfirm(
                  countIn ? 'Hold to cancel' : 'Hold to end session',
                  onConfirmed: _stop,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
