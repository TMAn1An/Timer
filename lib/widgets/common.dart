import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../cues.dart';
import '../engine.dart';
import '../theme.dart';

/// Heavy rule across the top of a screen, as on a printed timetable.
class TopRule extends StatelessWidget {
  const TopRule({super.key});

  @override
  Widget build(BuildContext context) =>
      Container(height: 4, color: context.pal.ink);
}

/// Opens a short explanation in a bottom sheet. Keeps screens free of
/// helper text while the detail stays one tap away.
Future<void> showInfo(BuildContext context, String title, String body) {
  final p = context.pal;
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: p.paper,
    shape: const RoundedRectangleBorder(),
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(height: 4, color: p.ink),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Type.title(p.ink).copyWith(fontSize: 26)),
                const SizedBox(height: 10),
                Text(body, style: Type.body(p.ink)),
                const SizedBox(height: 24),
                BigButton('Done', onPressed: () => Navigator.of(context).pop()),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// Small circled "i" that opens [showInfo].
class InfoDot extends StatelessWidget {
  final String title;
  final String body;
  const InfoDot(this.title, this.body, {super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return IconButton(
      tooltip: 'About $title',
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
      onPressed: () => showInfo(context, title, body),
      icon: Icon(Icons.info_outline, size: 19, color: p.grey),
    );
  }
}

/// A field heading, with an optional info icon for its explanation.
class FieldLabel extends StatelessWidget {
  final String title;
  final String? info;
  final Widget? trailing;
  const FieldLabel(this.title, {super.key, this.info, this.trailing});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return SizedBox(
      height: 40,
      child: Row(
        children: [
          Text(title, style: Type.head(p.ink)),
          if (info != null) InfoDot(title, info!),
          const Spacer(),
          ?trailing,
        ],
      ),
    );
  }
}

/// Joined row of square cells. Works for single and multiple choice.
class Segments<V> extends StatelessWidget {
  final List<V> values;
  final String Function(V) label;
  final bool Function(V) selected;
  final ValueChanged<V> onTap;

  /// Values that are selected but have no effect (drawn struck through).
  final bool Function(V)? dimmed;
  const Segments({
    this.dimmed,
    super.key,
    required this.values,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Container(
      height: 48,
      decoration: BoxDecoration(border: Border.all(color: p.ink, width: 1.5)),
      child: Row(
        children: [
          for (var i = 0; i < values.length; i++)
            Expanded(
              child: Semantics(
                button: true,
                selected: selected(values[i]),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    onTap(values[i]);
                  },
                  child: Container(
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: selected(values[i]) ? p.ink : p.paper,
                      border: i == 0
                          ? null
                          : Border(left: BorderSide(color: p.ink, width: 1.5)),
                    ),
                    child: Text(
                      label(values[i]),
                      maxLines: 1,
                      style:
                          Type.small(
                            selected(values[i]) ? p.onInk : p.ink,
                            w: FontWeight.w600,
                          ).copyWith(
                            fontSize: 15,
                            decoration: dimmed?.call(values[i]) == true
                                ? TextDecoration.lineThrough
                                : null,
                            decorationThickness: 2,
                          ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A vibration rhythm drawn as bars, like a line of notation.
/// All cues share one scale so their lengths compare honestly.
class Rhythm extends StatelessWidget {
  final CueInfo cue;
  final Color? color;
  final double height;
  final double width;
  const Rhythm(
    this.cue, {
    super.key,
    this.color,
    this.height = 8,
    this.width = 120,
  });

  static const longestMs = 3200;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final c = color ?? (cue.urgent ? p.red : p.ink);
    final msPerPx = longestMs / width;
    final s = cue.segments;
    return SizedBox(
      height: height,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < s.length; i++)
            if (i.isEven)
              SizedBox(width: s[i] / msPerPx)
            else
              Container(
                width: math.max(4, s[i] / msPerPx),
                height: height * (cue.strength < 1 ? 0.5 : 1),
                color: c,
              ),
        ],
      ),
    );
  }
}

/// One cue in the library: name, how it feels, and a Feel button.
class CueRow extends StatelessWidget {
  final CueInfo cue;
  final bool felt;
  final VoidCallback? onFelt;
  const CueRow(this.cue, {super.key, this.felt = false, this.onFelt});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    void feel() {
      Engine.preview(cue.id);
      onFelt?.call();
    }

    return InkWell(
      onTap: feel,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(cue.name, style: Type.head(p.ink)),
                  const SizedBox(height: 10),
                  Rhythm(cue),
                ],
              ),
            ),
            InfoDot(cue.name, '${cue.feel} ${cue.meaning}'),
            const SizedBox(width: 8),
            SizedBox(
              width: 84,
              height: 44,
              child: OutlinedButton(
                onPressed: feel,
                style: OutlinedButton.styleFrom(
                  padding: EdgeInsets.zero,
                  backgroundColor: felt ? p.ink : p.paper,
                  foregroundColor: felt ? p.onInk : p.ink,
                  side: BorderSide(color: p.ink, width: 1.5),
                  shape: const RoundedRectangleBorder(),
                ),
                child: Text(
                  felt ? 'Again' : 'Feel',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The plan as a timetable: large hanging times, cue names beside them.
class CueSheet extends StatelessWidget {
  final List<PlannedCue> cues;
  final int highlightUpToMs;
  const CueSheet({super.key, required this.cues, this.highlightUpToMs = -1});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Column(
      children: [
        for (final c in cues)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: p.rule)),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 96,
                  child: Text(
                    clockFloor(c.atMs),
                    style: Type.figure(
                      22,
                      highlightUpToMs >= c.atMs
                          ? p.grey
                          : (c.cue.urgent ? p.red : p.ink),
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    c.cue.name,
                    style: Type.body(highlightUpToMs >= c.atMs ? p.grey : p.ink)
                        .copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
                Rhythm(c.cue, width: 84, height: 7),
              ],
            ),
          ),
        Container(height: 1, color: p.rule),
      ],
    );
  }
}

/// The talk drawn as a clock face. One turn of the hand is the whole talk.
/// Cue marks sit on the rim; elapsed time is shaded; the hand is red.
class ClockDial extends StatelessWidget {
  final int totalMs;
  final int elapsedMs;
  final List<PlannedCue> cues;
  final Widget? center;
  const ClockDial({
    super.key,
    required this.totalMs,
    required this.elapsedMs,
    required this.cues,
    this.center,
  });

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1,
      child: CustomPaint(
        painter: _DialPainter(totalMs, elapsedMs, cues, context.pal),
        child: center == null ? null : Center(child: center),
      ),
    );
  }
}

class _DialPainter extends CustomPainter {
  final int total;
  final int elapsed;
  final List<PlannedCue> cues;
  final Pal p;
  _DialPainter(this.total, this.elapsed, this.cues, this.p);

  double _angle(int ms) => -math.pi / 2 + 2 * math.pi * (ms / total);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2 - 3;
    final over = elapsed >= total;
    Offset at(double a, double rad) =>
        c + Offset(math.cos(a) * rad, math.sin(a) * rad);

    // Elapsed sector.
    if (elapsed > 0) {
      final frac = (elapsed / total).clamp(0.0, 1.0);
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: r),
        -math.pi / 2,
        2 * math.pi * frac,
        true,
        Paint()..color = p.tint,
      );
    }

    // Rim.
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = over ? p.red : p.ink,
    );

    // Minute ticks.
    final minutes = total ~/ 60000;
    final step = minutes <= 30 ? 1 : (minutes <= 90 ? 5 : 10);
    final tick = Paint()
      ..strokeWidth = 1.5
      ..color = p.grey;
    for (var m = 0; m < minutes; m += step) {
      final a = _angle(m * 60000);
      final major = step == 1 && m % 5 == 0;
      canvas.drawLine(
        at(a, r - (major ? 14 : 9)),
        at(a, r - 3),
        tick..strokeWidth = major ? 2.5 : 1.5,
      );
    }

    // Cue marks, drawn inside the minute ticks.
    for (final q in cues) {
      final a = _angle(q.atMs);
      final pulse = q.cue.id == 'pulse';
      canvas.drawLine(
        at(a, r - (pulse ? 34 : 44)),
        at(a, r - 18),
        Paint()
          ..strokeWidth = pulse ? 4 : 7
          ..color = q.cue.urgent ? p.red : p.ink,
      );
    }

    // Hand (hidden during the count-in, when a number sits in the middle).
    if (elapsed < 0) return;
    final a = _angle(elapsed.clamp(0, total));
    final hand = Paint()
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.square
      ..color = p.red;
    canvas.drawLine(at(a + math.pi, r * 0.14), at(a, r - 8), hand);
    canvas.drawCircle(c, 8, Paint()..color = p.red);
    canvas.drawCircle(c, 2.5, Paint()..color = p.paper);
  }

  @override
  bool shouldRepaint(_DialPainter o) =>
      o.elapsed != elapsed || o.total != total || o.p != p || o.cues != cues;
}

/// Full-width rectangular button. Solid ink by default.
class BigButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool outlined;
  const BigButton(
    this.label, {
    super.key,
    this.onPressed,
    this.outlined = false,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return SizedBox(
      height: 58,
      width: double.infinity,
      child: TextButton(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          backgroundColor: outlined ? p.paper : p.ink,
          foregroundColor: outlined ? p.ink : p.onInk,
          shape: RoundedRectangleBorder(
            side: outlined
                ? BorderSide(color: p.ink, width: 1.5)
                : BorderSide.none,
          ),
          textStyle: const TextStyle(
            fontFamily: 'Archivo',
            fontSize: 17,
            fontWeight: FontWeight.w700,
          ),
        ),
        child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
    );
  }
}

/// Press and hold to confirm, so a pocket brush can never end a talk.
class HoldToConfirm extends StatefulWidget {
  final String label;
  final VoidCallback onConfirmed;
  const HoldToConfirm(this.label, {super.key, required this.onConfirmed});

  @override
  State<HoldToConfirm> createState() => _HoldToConfirmState();
}

class _HoldToConfirmState extends State<HoldToConfirm>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 900),
      )..addStatusListener((s) {
        if (s == AnimationStatus.completed) {
          HapticFeedback.heavyImpact();
          widget.onConfirmed();
          _c.reset();
        }
      });

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return GestureDetector(
      onTapDown: (_) => _c.forward(),
      onTapUp: (_) => _c.reverse(),
      onTapCancel: () => _c.reverse(),
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => Container(
          height: 58,
          decoration: BoxDecoration(
            border: Border.all(color: p.ink, width: 1.5),
          ),
          child: Stack(
            children: [
              FractionallySizedBox(
                widthFactor: _c.value,
                child: Container(color: p.red),
              ),
              Center(
                child: Text(
                  _c.value > 0 ? 'Keep holding' : widget.label,
                  maxLines: 1,
                  style: Type.body(_c.value > 0.5 ? Colors.white : p.ink)
                      .copyWith(fontWeight: FontWeight.w700, fontSize: 17),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
