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
    final p = context.pal;
    final total = s.totalMs == 0 ? widget.config.totalMs : s.totalMs;
    final over = s.running && s.elapsedMs >= total;
    final countIn = s.elapsedMs < 0;

    final String status;
    final String big;
    final Color bigColor;
    if (countIn) {
      status = 'Get ready';
      big = clock(total);
      bigColor = p.grey;
    } else if (over) {
      status = 'Overtime';
      big = '+${clockFloor(s.elapsedMs - total)}';
      bigColor = p.red;
    } else {
      status = s.paused ? 'Paused' : 'Remaining';
      big = clock(total - s.elapsedMs);
      bigColor = s.paused ? p.grey : p.ink;
    }

    final String next;
    if (countIn) {
      next = 'Pocket your phone. One tap means the clock has started.';
    } else if (s.nextCueAtMs >= s.elapsedMs && s.nextCuePattern.isNotEmpty) {
      final cue = cueById(s.nextCuePattern);
      next = 'Next: ${cue.name} in ${clock(s.nextCueAtMs - s.elapsedMs)}';
    } else if (over) {
      next = 'Time is up.';
    } else {
      next = '';
    }

    return PopScope(
      canPop: _closing,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Hold the end button to stop.')),
          );
        }
      },
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              Container(height: 4, color: over ? p.red : p.ink),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(status, style: Type.head(over ? p.red : p.ink)),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'You can lock the screen',
                              textAlign: TextAlign.right,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Type.small(p.grey),
                            ),
                          ),
                        ],
                      ),
                      Expanded(
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            child: ClockDial(
                              totalMs: total,
                              elapsedMs: s.elapsedMs,
                              cues: plan,
                              center: countIn
                                  ? Text(
                                      '${(-s.elapsedMs + 999) ~/ 1000}',
                                      style: Type.figure(84, p.ink),
                                    )
                                  : null,
                            ),
                          ),
                        ),
                      ),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                big,
                                style: Type.figure(80, bigColor),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            'of ${clockFloor(total)}',
                            style: Type.head(p.grey),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Container(height: 1, color: p.rule),
                      const SizedBox(height: 10),
                      SizedBox(
                        height: 44,
                        child: Text(next, style: Type.body(p.ink)),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          if (!countIn && !over) ...[
                            Expanded(
                              child: BigButton(
                                s.paused ? 'Resume' : 'Pause',
                                outlined: !s.paused,
                                onPressed: () =>
                                    s.paused ? Engine.resume() : Engine.pause(),
                              ),
                            ),
                            const SizedBox(width: 12),
                          ],
                          Expanded(
                            child: HoldToConfirm(
                              countIn ? 'Hold to cancel' : 'Hold to end',
                              onConfirmed: _stop,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
