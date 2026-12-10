import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../cues.dart';
import '../engine.dart';
import '../theme.dart';

/// Selectable pill. Selected = solid signal colour, otherwise outlined.
class Pill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const Pill(
    this.label, {
    super.key,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: IntrinsicWidth(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? T.accent : T.bg,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: selected ? T.accent : T.line,
                width: 1.5,
              ),
            ),
            child: Text(
              label,
              style: TextStyle(
                color: selected ? T.onAccent : T.text,
                fontWeight: FontWeight.w600,
                fontSize: 15,
                fontFeatures: T.tabular,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class SectionLabel extends StatelessWidget {
  final String title;
  final String? hint;
  const SectionLabel(this.title, {super.key, this.hint});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Text(
            title.toUpperCase(),
            style: const TextStyle(
              color: T.text,
              fontSize: 12,
              letterSpacing: 1.6,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (hint != null) ...[
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                hint!,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: T.muted, fontSize: 13),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Draws a vibration rhythm as flat bars: bar length = buzz length.
class Rhythm extends StatelessWidget {
  final CueInfo cue;
  final Color color;
  final double height;

  /// Width used by the longest cue; every cue shares this scale so their
  /// lengths compare honestly.
  final double width;
  const Rhythm(
    this.cue, {
    super.key,
    this.color = T.text,
    this.height = 10,
    this.width = 150,
  });

  static const longestMs = 3200;

  @override
  Widget build(BuildContext context) {
    final msPerPx = longestMs / width;
    final children = <Widget>[];
    final s = cue.segments;
    for (var i = 0; i < s.length; i++) {
      final w = s[i] / msPerPx;
      if (i.isEven) {
        if (w > 0) children.add(SizedBox(width: w));
      } else {
        children.add(
          Container(
            width: w,
            height: height * (0.45 + 0.55 * cue.strength),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(height / 2),
            ),
          ),
        );
      }
    }
    return SizedBox(
      height: height,
      child: Row(mainAxisSize: MainAxisSize.min, children: children),
    );
  }
}

/// One row of the cue library with a "Feel" button.
class CueTile extends StatelessWidget {
  final CueInfo cue;
  final bool felt;
  final VoidCallback? onFelt;
  const CueTile(this.cue, {super.key, this.felt = false, this.onFelt});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () {
        Engine.preview(cue.id);
        onFelt?.call();
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    cue.name,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${cue.feel} · ${cue.meaning}',
                    style: const TextStyle(color: T.muted, fontSize: 13.5),
                  ),
                  const SizedBox(height: 10),
                  Rhythm(cue, color: felt ? T.accent : T.text, width: 140),
                ],
              ),
            ),
            const SizedBox(width: 16),
            Container(
              height: 44,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: felt ? T.accent : T.line, width: 1.5),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    felt ? Icons.check : Icons.vibration,
                    size: 18,
                    color: felt ? T.accent : T.text,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Feel',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: felt ? T.accent : T.text,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Horizontal strip of the talk with a tick for each planned cue.
class CueTimeline extends StatelessWidget {
  final List<PlannedCue> cues;
  final int totalMs;
  final double progress; // 0..1, or -1 to hide
  const CueTimeline({
    super.key,
    required this.cues,
    required this.totalMs,
    this.progress = -1,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth;
        double x(int ms) => (ms / totalMs).clamp(0.0, 1.0) * w;
        return SizedBox(
          height: 28,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: 0,
                right: 0,
                top: 13,
                child: Container(height: 2, color: T.line),
              ),
              if (progress >= 0)
                Positioned(
                  left: 0,
                  top: 12,
                  child: Container(
                    height: 4,
                    width: w * progress.clamp(0.0, 1.0),
                    color: T.accent,
                  ),
                ),
              for (final c in cues)
                Positioned(
                  left: x(c.atMs) - _tickW(c) / 2,
                  top: 14 - _tickH(c) / 2,
                  child: Container(
                    width: _tickW(c),
                    height: _tickH(c),
                    decoration: BoxDecoration(
                      color: progress >= 0 && c.atMs <= progress * totalMs
                          ? T.accent
                          : T.text,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  double _tickH(PlannedCue c) => switch (c.cue.id) {
    'wrap' || 'go' => 24,
    'pulse' => 12,
    _ => 18,
  };
  double _tickW(PlannedCue c) => c.cue.id == 'pulse' ? 3 : 4;
}

/// Primary full-width action.
class BigButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool outlined;
  final IconData? icon;
  const BigButton(
    this.label, {
    super.key,
    this.onPressed,
    this.outlined = false,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final fg = outlined ? T.text : T.onAccent;
    return SizedBox(
      height: 60,
      width: double.infinity,
      child: TextButton(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          backgroundColor: outlined ? T.bg : T.accent,
          foregroundColor: fg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(30),
            side: outlined
                ? const BorderSide(color: T.line, width: 1.5)
                : BorderSide.none,
          ),
          textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, color: fg),
              const SizedBox(width: 10),
            ],
            Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
          ],
        ),
      ),
    );
  }
}

/// Press-and-hold to confirm, so a pocket brush can never end a talk.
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
    return GestureDetector(
      onTapDown: (_) => _c.forward(),
      onTapUp: (_) => _c.reverse(),
      onTapCancel: () => _c.reverse(),
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => Container(
          height: 60,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: T.line, width: 1.5),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              FractionallySizedBox(
                widthFactor: _c.value,
                child: Container(color: T.danger),
              ),
              Center(
                child: Text(
                  _c.value > 0 ? 'Keep holding…' : widget.label,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: T.text,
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
