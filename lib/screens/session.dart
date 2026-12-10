import 'dart:async';

import 'package:flutter/services.dart';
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
    final lastMinute = !countIn && total - s.elapsedMs <= 60000;

    // The whole screen is a colour field you can read from across a stage:
    // cobalt while on time, red in the last minute and overtime, dusk when paused.
    final Color field = s.paused
        ? p.dusk
        : (lastMinute || over)
        ? p.red
        : p.brand;
    const white = Colors.white;
    final soft = white.withValues(alpha: 0.72);

    final String status;
    final String big;
    if (countIn) {
      status = 'Get ready';
      big = clock(total);
    } else if (over) {
      status = 'Overtime';
      big = '+${clockFloor(s.elapsedMs - total)}';
    } else {
      status = s.paused ? 'Paused' : (lastMinute ? 'Last minute' : 'Remaining');
      big = clock(total - s.elapsedMs);
    }

    final String next;
    if (countIn) {
      next = 'Pocket your phone now.';
    } else if (s.nextCueAtMs >= s.elapsedMs && s.nextCuePattern.isNotEmpty) {
      final cue = cueById(s.nextCuePattern);
      final si = widget.config.sectionAt(s.nextCueAtMs);
      final name = isSectionCue(cue.id) && si >= 0
          ? widget.config.sections[si].name
          : cue.name;
      next = 'Next: $name in ${clock(s.nextCueAtMs - s.elapsedMs)}';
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
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light.copyWith(
          statusBarColor: Colors.transparent,
          systemNavigationBarColor: field,
          systemNavigationBarIconBrightness: Brightness.light,
        ),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 500),
          color: field,
          child: Scaffold(
            backgroundColor: Colors.transparent,
            body: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(status, style: Type.head(white)),
                        const Spacer(),
                        InfoDot(
                          'While you present',
                          widget.config.volumeControl
                              ? 'You can lock the screen and put the phone away. The timer keeps running and every cue still vibrates. Press volume down twice to pause or resume. The screen turns red in the last minute. To stop, press and hold the end button.'
                              : 'You can lock the screen and put the phone away. The timer keeps running and every cue still vibrates. The screen turns red in the last minute. To stop, press and hold the end button.',
                          color: soft,
                        ),
                      ],
                    ),
                    Expanded(
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: ClockDial(
                            totalMs: total,
                            elapsedMs: s.elapsedMs,
                            cues: plan,
                            style: DialStyle.field(field),
                            sectionStarts: widget.config.sectionStarts,
                            center: countIn
                                ? Text(
                                    '${(-s.elapsedMs + 999) ~/ 1000}',
                                    style: Type.figure(84, white),
                                  )
                                : null,
                          ),
                        ),
                      ),
                    ),
                    if (widget.config.hasSections && !countIn && !over)
                      Builder(
                        builder: (context) {
                          final i = widget.config.sectionAt(s.elapsedMs);
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    widget.config.sections[i].name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Type.head(white)
                                        .copyWith(fontSize: 20),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: white.withValues(alpha: 0.16),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    '${i + 1} of ${widget.config.sections.length}',
                                    style: Type.small(
                                      white,
                                      w: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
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
                              style: Type.figure(84, countIn ? soft : white),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text('of ${clockFloor(total)}', style: Type.head(soft)),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Container(height: 1, color: white.withValues(alpha: 0.25)),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 30,
                      child: Text(
                        next,
                        style: Type.body(white).copyWith(
                          fontWeight: FontWeight.w600,
                          fontFeatures: Type.tabular,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        if (!countIn && !over) ...[
                          Expanded(
                            child: BigButton(
                              s.paused ? 'Resume' : 'Pause',
                              background: white,
                              foreground: field,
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
                            line: white,
                            fill: white,
                            fillText: field,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
