import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../cues.dart';
import '../engine.dart';
import '../theme.dart';

const _radius = BorderRadius.all(Radius.circular(12));

/// Opens a short explanation in a bottom sheet, so screens stay free of
/// helper text while the detail is one tap away.
Future<void> showInfo(BuildContext context, String title, String body) {
  final p = context.pal;
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: p.paper,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (context) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: p.rule,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(title, style: Type.title(p.ink).copyWith(fontSize: 26)),
            const SizedBox(height: 10),
            Text(body, style: Type.body(p.ink)),
            const SizedBox(height: 24),
            BigButton('Done', onPressed: () => Navigator.of(context).pop()),
          ],
        ),
      ),
    ),
  );
}

/// Asks for a short name. Returns the trimmed text, or null if cancelled.
Future<String?> askName(
  BuildContext context, {
  required String title,
  String initial = '',
}) {
  final p = context.pal;
  final ctrl = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (context) {
      void done() {
        final t = ctrl.text.trim();
        Navigator.of(context).pop(t.isEmpty ? null : t);
      }

      return AlertDialog(
        backgroundColor: p.paper,
        surfaceTintColor: p.paper,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(title, style: Type.head(p.ink).copyWith(fontSize: 20)),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          maxLength: 28,
          textCapitalization: TextCapitalization.sentences,
          style: Type.body(p.ink),
          cursorColor: p.brand,
          onSubmitted: (_) => done(),
          decoration: InputDecoration(
            filled: true,
            fillColor: p.tint,
            counterText: '',
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            style: TextButton.styleFrom(foregroundColor: p.grey),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: done,
            style: TextButton.styleFrom(foregroundColor: p.brand),
            child: const Text(
              'Save',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      );
    },
  );
}

/// Lets the user choose which vibration starts a section. Tapping an option
/// plays it, so it can be felt before choosing.
Future<String?> pickSectionCue(
  BuildContext context, {
  required String sectionName,
  required String current,
}) {
  final p = context.pal;
  return showModalBottomSheet<String>(
    context: context,
    backgroundColor: p.paper,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (context) {
      var selected = current;
      return StatefulBuilder(
        builder: (context, setSheet) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: p.rule,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  sectionName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Type.title(p.ink).copyWith(fontSize: 26),
                ),
                const SizedBox(height: 4),
                Text('Vibration when it starts', style: Type.body(p.grey)),
                const SizedBox(height: 16),
                for (final cue in sectionCues)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Material(
                      color: selected == cue.id ? p.brand : p.tint,
                      borderRadius: BorderRadius.circular(12),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () {
                          if (cue.id != 'silent') Engine.preview(cue.id);
                          setSheet(() => selected = cue.id);
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  cue.name,
                                  style: Type.head(
                                    selected == cue.id ? p.onBrand : p.ink,
                                  ),
                                ),
                              ),
                              SizedBox(
                                width: 96,
                                child: Center(
                                  child: cue.id == 'silent'
                                      ? Icon(
                                          Icons.vibration,
                                          size: 18,
                                          color:
                                              (selected == cue.id
                                                      ? p.onBrand
                                                      : p.grey)
                                                  .withValues(alpha: 0.6),
                                        )
                                      : Rhythm(
                                          cue,
                                          width: 96,
                                          color: selected == cue.id
                                              ? p.onBrand
                                              : null,
                                        ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 12),
                BigButton(
                  'Use this vibration',
                  onPressed: () => Navigator.of(context).pop(selected),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

/// Small circled "i" that opens [showInfo].
class InfoDot extends StatelessWidget {
  final String title;
  final String body;
  final Color? color;
  const InfoDot(this.title, this.body, {super.key, this.color});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'About $title',
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
      onPressed: () => showInfo(context, title, body),
      icon: Icon(
        Icons.info_outline,
        size: 19,
        color: color ?? context.pal.grey,
      ),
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

/// Row of solid blocks for single or multiple choice.
/// [onField] draws it for use on top of the cobalt colour field.
class Segments<V> extends StatelessWidget {
  final List<V> values;
  final String Function(V) label;
  final bool Function(V) selected;
  final ValueChanged<V> onTap;

  /// Values that are selected but have no effect (drawn struck through).
  final bool Function(V)? dimmed;
  final bool onField;
  const Segments({
    super.key,
    required this.values,
    required this.label,
    required this.selected,
    required this.onTap,
    this.dimmed,
    this.onField = false,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Row(
      children: [
        for (var i = 0; i < values.length; i++) ...[
          if (i > 0) const SizedBox(width: 6),
          Expanded(child: _cell(p, values[i])),
        ],
      ],
    );
  }

  Widget _cell(Pal p, V v) {
    final on = selected(v);
    final Color bg, fg;
    if (onField) {
      bg = on ? p.onBrand : p.onBrand.withValues(alpha: 0.14);
      fg = on ? p.brand : p.onBrand;
    } else {
      bg = on ? p.brand : p.tint;
      fg = on ? p.onBrand : p.ink;
    }
    return Semantics(
      button: true,
      selected: on,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          onTap(v);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          height: 50,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: bg, borderRadius: _radius),
          child: Text(
            label(v),
            maxLines: 1,
            style: Type.small(fg, w: FontWeight.w700).copyWith(
              fontSize: 15,
              decoration: dimmed?.call(v) == true
                  ? TextDecoration.lineThrough
                  : null,
              decorationColor: fg,
              decorationThickness: 2,
            ),
          ),
        ),
      ),
    );
  }
}

/// A vibration rhythm drawn as bars, like a line of notation.
/// Cobalt for information, red for time pressure. All cues share one scale.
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
    final c = color ?? (cue.urgent ? p.red : p.brand);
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
                decoration: BoxDecoration(
                  color: c,
                  borderRadius: BorderRadius.circular(height / 2),
                ),
              ),
        ],
      ),
    );
  }
}

/// One cue in the library: name, rhythm, info and a Feel button.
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
        padding: const EdgeInsets.symmetric(vertical: 14),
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
            const SizedBox(width: 6),
            GestureDetector(
              onTap: feel,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                width: 84,
                height: 46,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: felt ? p.brand : p.tint,
                  borderRadius: _radius,
                ),
                child: Text(
                  felt ? 'Again' : 'Feel',
                  style: Type.small(
                    felt ? p.onBrand : p.brand,
                    w: FontWeight.w700,
                  ).copyWith(fontSize: 15),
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

  /// Optional names that replace a cue's name at a given time
  /// (used to show which section starts).
  final Map<int, String> labels;
  const CueSheet({
    super.key,
    required this.cues,
    this.highlightUpToMs = -1,
    this.labels = const {},
  });

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Column(
      children: [
        for (final c in cues)
          Builder(
            builder: (context) {
              final done = highlightUpToMs >= c.atMs;
              return Container(
                padding: const EdgeInsets.symmetric(vertical: 11),
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: p.rule)),
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: 96,
                      child: Text(
                        clockFloor(c.atMs),
                        style: Type.figure(
                          22,
                          done ? p.grey : (c.cue.urgent ? p.red : p.brand),
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        isSectionCue(c.cue.id)
                            ? (labels[c.atMs] ?? c.cue.name)
                            : c.cue.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Type.body(done ? p.grey : p.ink)
                            .copyWith(fontWeight: FontWeight.w600),
                      ),
                    ),
                    // Fixed column, centred, so the rhythms line up.
                    SizedBox(
                      width: 84,
                      child: Center(
                        child: Rhythm(
                          c.cue,
                          width: 84,
                          height: 7,
                          color: done ? p.rule : null,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
      ],
    );
  }
}

/// Colours for [ClockDial], on paper or on a colour field.
class DialStyle {
  final Color rim, sector, tick, mark, urgent, hand, hole;
  const DialStyle({
    required this.rim,
    required this.sector,
    required this.tick,
    required this.mark,
    required this.urgent,
    required this.hand,
    required this.hole,
  });

  factory DialStyle.paper(Pal p) => DialStyle(
    rim: p.ink,
    sector: p.tint,
    tick: p.grey,
    mark: p.brand,
    urgent: p.red,
    hand: p.red,
    hole: p.paper,
  );

  factory DialStyle.field(Color field) => DialStyle(
    rim: Colors.white,
    sector: Colors.white.withValues(alpha: 0.16),
    tick: Colors.white.withValues(alpha: 0.55),
    mark: Colors.white,
    urgent: Colors.white,
    hand: Colors.white,
    hole: field,
  );
}

/// The talk drawn as a clock face. One turn of the hand is the whole talk.
class ClockDial extends StatelessWidget {
  final int totalMs;
  final int elapsedMs;
  final List<PlannedCue> cues;
  final DialStyle? style;
  final Widget? center;

  /// Section start times; drawn as an inner ring split into arcs.
  final List<int> sectionStarts;
  const ClockDial({
    super.key,
    required this.totalMs,
    required this.elapsedMs,
    required this.cues,
    this.style,
    this.center,
    this.sectionStarts = const [],
  });

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1,
      child: CustomPaint(
        painter: _DialPainter(
          totalMs,
          elapsedMs,
          cues,
          style ?? DialStyle.paper(context.pal),
          sectionStarts,
        ),
        child: center == null ? null : Center(child: center),
      ),
    );
  }
}

class _DialPainter extends CustomPainter {
  final int total;
  final int elapsed;
  final List<PlannedCue> cues;
  final DialStyle s;
  final List<int> sections;
  _DialPainter(this.total, this.elapsed, this.cues, this.s, this.sections);

  double _angle(int ms) => -math.pi / 2 + 2 * math.pi * (ms / total);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2 - 3;
    Offset at(double a, double rad) =>
        c + Offset(math.cos(a) * rad, math.sin(a) * rad);

    if (elapsed > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: r),
        -math.pi / 2,
        2 * math.pi * (elapsed / total).clamp(0.0, 1.0),
        true,
        Paint()..color = s.sector,
      );
    }

    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = s.rim,
    );

    final minutes = total ~/ 60000;
    final step = minutes <= 30 ? 1 : (minutes <= 90 ? 5 : 10);
    for (var m = 0; m < minutes; m += step) {
      final a = _angle(m * 60000);
      final major = step == 1 && m % 5 == 0;
      canvas.drawLine(
        at(a, r - (major ? 14 : 9)),
        at(a, r - 3),
        Paint()
          ..strokeWidth = major ? 2.5 : 1.5
          ..color = s.tick,
      );
    }

    for (final q in cues) {
      final a = _angle(q.atMs);
      final pulse = q.cue.id == 'pulse';
      canvas.drawLine(
        at(a, r - (pulse ? 34 : (q.cue.urgent ? 48 : 42))),
        at(a, r - 18),
        Paint()
          ..strokeWidth = pulse ? 4 : 7
          ..strokeCap = StrokeCap.round
          ..color = q.cue.urgent ? s.urgent : s.mark,
      );
    }

    // Sections: an inner ring of arcs, the current one solid.
    if (sections.length > 1) {
      final rr = r - 62;
      for (var i = 0; i < sections.length; i++) {
        final from = sections[i];
        final to = i + 1 < sections.length ? sections[i + 1] : total;
        final current = elapsed >= from && elapsed < to;
        const gap = 0.06;
        final a0 = _angle(from) + gap / 2;
        final sweep = 2 * math.pi * ((to - from) / total) - gap;
        if (sweep <= 0) continue;
        canvas.drawArc(
          Rect.fromCircle(center: c, radius: rr),
          a0,
          sweep,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeWidth = current ? 6 : 3
            ..color = current ? s.mark : s.tick,
        );
      }
    }

    if (elapsed < 0) return; // count-in: a number sits in the middle
    final a = _angle(elapsed.clamp(0, total));
    canvas.drawLine(
      at(a + math.pi, r * 0.14),
      at(a, r - 8),
      Paint()
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round
        ..color = s.hand,
    );
    canvas.drawCircle(c, 8, Paint()..color = s.hand);
    canvas.drawCircle(c, 2.5, Paint()..color = s.hole);
  }

  @override
  bool shouldRepaint(_DialPainter o) =>
      o.elapsed != elapsed ||
      o.total != total ||
      o.cues != cues ||
      o.s.rim != s.rim ||
      o.s.mark != s.mark ||
      o.s.sector != s.sector ||
      o.s.hole != s.hole;
}

/// Full-width button. Solid cobalt by default; [soft] is a tinted block.
/// [background]/[foreground] override both, e.g. on a colour field.
class BigButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool soft;
  final Color? background;
  final Color? foreground;
  const BigButton(
    this.label, {
    super.key,
    this.onPressed,
    this.soft = false,
    this.background,
    this.foreground,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final bg = background ?? (soft ? p.tint : p.brand);
    final fg = foreground ?? (soft ? p.brand : p.onBrand);
    return SizedBox(
      height: 58,
      width: double.infinity,
      child: TextButton(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          backgroundColor: bg,
          foregroundColor: fg,
          overlayColor: fg,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(14)),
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
  final Color line;
  final Color fill;
  final Color fillText;
  const HoldToConfirm(
    this.label, {
    super.key,
    required this.onConfirmed,
    required this.line,
    required this.fill,
    required this.fillText,
  });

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
    return GestureDetector(
      onTapDown: (_) => _c.forward(),
      onTapUp: (_) => _c.reverse(),
      onTapCancel: () => _c.reverse(),
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => Container(
          height: 58,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: widget.line, width: 2),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              FractionallySizedBox(
                widthFactor: _c.value,
                child: Container(color: widget.fill),
              ),
              Center(
                child: Text(
                  _c.value > 0 ? 'Keep holding' : widget.label,
                  maxLines: 1,
                  style: Type.body(
                    _c.value > 0.5 ? widget.fillText : widget.line,
                  ).copyWith(fontWeight: FontWeight.w700, fontSize: 17),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
