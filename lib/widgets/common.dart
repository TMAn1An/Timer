import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../cues.dart';
import '../engine.dart';
import '../theme.dart';

const _radius = BorderRadius.all(Radius.circular(12));

/// The small bar at the top of a bottom sheet.
class SheetHandle extends StatelessWidget {
  const SheetHandle({super.key});

  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      width: 36,
      height: 4,
      decoration: BoxDecoration(
        color: context.pal.rule,
        borderRadius: BorderRadius.circular(2),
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

/// A setting heading with a one-line explanation under it, so nothing
/// hides behind an info icon.
class FieldLabel extends StatelessWidget {
  final String title;
  final String? hint;
  final Widget? trailing;
  const FieldLabel(this.title, {super.key, this.hint, this.trailing});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Type.head(p.ink)),
                if (hint != null) ...[
                  const SizedBox(height: 2),
                  Text(hint!, style: Type.small(p.grey)),
                ],
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// A block of choices that wraps onto more lines when it needs to, with an
/// optional last "Custom" chip for values outside the list.
class Chips<V> extends StatelessWidget {
  final List<V> values;
  final String Function(V) label;
  final bool Function(V) selected;
  final ValueChanged<V> onTap;

  /// Shown as a last chip; selected when no listed value is.
  final String? customLabel;
  final bool customSelected;
  final VoidCallback? onCustom;
  const Chips({
    super.key,
    required this.values,
    required this.label,
    required this.selected,
    required this.onTap,
    this.customLabel,
    this.customSelected = false,
    this.onCustom,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final count = values.length + (customLabel != null ? 1 : 0);
        // Up to five per line; long lists wrap into even rows.
        final perRow = count <= 5 ? count : (count / ((count + 4) ~/ 5)).ceil();
        const gap = 6.0;
        final w = (box.maxWidth - gap * (perRow - 1)) / perRow;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final v in values)
              SizedBox(
                width: w,
                child: _Chip(
                  label: label(v),
                  on: selected(v),
                  onTap: () => onTap(v),
                ),
              ),
            if (customLabel != null)
              SizedBox(
                width: w,
                child: _Chip(
                  label: customLabel!,
                  on: customSelected,
                  icon: customSelected ? null : Icons.edit_outlined,
                  onTap: onCustom ?? () {},
                ),
              ),
          ],
        );
      },
    );
  }
}

class _Chip extends StatelessWidget {
  final String label;
  final bool on;
  final IconData? icon;
  final VoidCallback onTap;
  const _Chip({
    required this.label,
    required this.on,
    required this.onTap,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final fg = on ? p.onBrand : p.ink;
    return Semantics(
      button: true,
      selected: on,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: on ? p.brand : p.tint,
            borderRadius: _radius,
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 15, color: fg),
                  const SizedBox(width: 4),
                ],
                Text(
                  label,
                  maxLines: 1,
                  style: Type.small(fg, w: FontWeight.w700).copyWith(
                    fontSize: 15,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A row with a title, a one-line explanation and a switch.
class SwitchRow extends StatelessWidget {
  final String title;
  final String hint;
  final bool value;
  final ValueChanged<bool> onChanged;
  final Widget? below;
  const SwitchRow({
    super.key,
    required this.title,
    required this.hint,
    required this.value,
    required this.onChanged,
    this.below,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 10, 12),
      decoration: BoxDecoration(color: p.tint, borderRadius: _radius),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          MergeSemantics(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onChanged(!value),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: Type.head(p.ink)),
                        const SizedBox(height: 2),
                        Text(hint, style: Type.small(p.grey)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Switch(value: value, onChanged: onChanged),
                ],
              ),
            ),
          ),
          ?below,
        ],
      ),
    );
  }
}

/// Asks for a whole number, e.g. a custom number of minutes.
Future<int?> askNumber(
  BuildContext context, {
  required String title,
  required String unit,
  int? initial,
  int min = 1,
  int max = 600,
}) {
  final p = context.pal;
  final ctrl = TextEditingController(text: initial?.toString() ?? '');
  return showDialog<int>(
    context: context,
    builder: (context) {
      String? error;
      return StatefulBuilder(
        builder: (context, setDialog) {
          void done() {
            final v = int.tryParse(ctrl.text.trim());
            if (v == null || v < min || v > max) {
              setDialog(() => error = 'Enter $min to $max');
              return;
            }
            Navigator.of(context).pop(v);
          }

          return AlertDialog(
            backgroundColor: p.paper,
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.all(Radius.circular(20)),
            ),
            title: Text(title, style: Type.head(p.ink).copyWith(fontSize: 20)),
            content: TextField(
              controller: ctrl,
              autofocus: true,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              style: Type.figure(28, p.ink),
              onSubmitted: (_) => done(),
              decoration: InputDecoration(
                suffixText: unit,
                suffixStyle: Type.head(p.grey),
                errorText: error,
                filled: true,
                fillColor: p.tint,
                border: const OutlineInputBorder(
                  borderSide: BorderSide.none,
                  borderRadius: _radius,
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: done,
                child: const Text(
                  'Set',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          );
        },
      );
    },
  );
}

/// Asks for a length in hours and minutes. Returns total minutes.
Future<int?> askDuration(
  BuildContext context, {
  required String title,
  required int initial,
  int max = 600,
}) {
  final p = context.pal;
  final hCtrl = TextEditingController(text: '${initial ~/ 60}');
  final mCtrl = TextEditingController(text: '${initial % 60}');
  return showDialog<int>(
    context: context,
    builder: (context) {
      String? error;
      return StatefulBuilder(
        builder: (context, setDialog) {
          void done() {
            final h = int.tryParse(hCtrl.text.trim()) ?? 0;
            final m = int.tryParse(mCtrl.text.trim()) ?? 0;
            final total = h * 60 + m;
            if (total < 1 || total > max) {
              setDialog(() => error = 'Between 1 min and ${max ~/ 60} h');
              return;
            }
            Navigator.of(context).pop(total);
          }

          InputDecoration deco(String unit) => InputDecoration(
            suffixText: unit,
            suffixStyle: Type.head(p.grey),
            filled: true,
            fillColor: p.tint,
            border: const OutlineInputBorder(
              borderSide: BorderSide.none,
              borderRadius: _radius,
            ),
          );

          return AlertDialog(
            backgroundColor: p.paper,
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.all(Radius.circular(20)),
            ),
            title: Text(title, style: Type.head(p.ink).copyWith(fontSize: 20)),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: hCtrl,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        style: Type.figure(28, p.ink),
                        decoration: deco('h'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: mCtrl,
                        autofocus: true,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        style: Type.figure(28, p.ink),
                        onSubmitted: (_) => done(),
                        decoration: deco('min'),
                      ),
                    ),
                  ],
                ),
                if (error != null) ...[
                  const SizedBox(height: 8),
                  Text(error!, style: Type.small(p.red)),
                ],
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: done,
                child: const Text(
                  'Set',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          );
        },
      );
    },
  );
}

/// Shows what the phone allows, with a button to fix each missing item.
/// Re-checks whenever the app comes back from a system dialog or settings.
class PermissionList extends StatefulWidget {
  /// Ask for the notification permission as soon as this appears.
  final bool promptOnShow;
  const PermissionList({super.key, this.promptOnShow = false});

  @override
  State<PermissionList> createState() => _PermissionListState();
}

class _PermissionListState extends State<PermissionList>
    with WidgetsBindingObserver {
  Permissions? _perm;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _check().then((_) {
      if (widget.promptOnShow && _perm?.notifications == false) {
        _ask(Engine.requestNotifications);
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _check();
  }

  Future<void> _check() async {
    final perm = await Engine.permissions();
    if (mounted) setState(() => _perm = perm);
  }

  Future<void> _ask(Future<void> Function() request) async {
    try {
      await request();
    } catch (_) {}
    // Some prompts don't pause the app; check again shortly anyway.
    await Future<void>.delayed(const Duration(milliseconds: 800));
    await _check();
  }

  @override
  Widget build(BuildContext context) {
    final perm = _perm;
    if (perm == null) return const SizedBox(height: 240);
    return Column(
      children: [
        _PermissionRow(
          icon: Icons.notifications_active_outlined,
          title: 'Notifications',
          hint:
              'Keeps the timer alive with the screen off and puts a countdown on your lock screen.',
          ok: perm.notifications,
          onFix: () => _ask(Engine.requestNotifications),
        ),
        _PermissionRow(
          icon: Icons.battery_charging_full_outlined,
          title: 'No battery limits',
          hint:
              'Stops the phone from putting Tactus to sleep during a long talk.',
          ok: perm.battery,
          onFix: () => _ask(Engine.requestBattery),
        ),
        _PermissionRow(
          icon: Icons.do_not_disturb_on_outlined,
          title: 'Do Not Disturb access',
          hint:
              'Optional. Lets Tactus silence calls and messages while you talk. Find Tactus in the list and switch it on.',
          ok: perm.dnd,
          onFix: () => _ask(Engine.requestDnd),
        ),
      ],
    );
  }
}

class _PermissionRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String hint;
  final bool ok;
  final VoidCallback onFix;
  const _PermissionRow({
    required this.icon,
    required this.title,
    required this.hint,
    required this.ok,
    required this.onFix,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
      decoration: BoxDecoration(color: p.tint, borderRadius: _radius),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(icon, color: p.brand, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Type.head(p.ink)),
                const SizedBox(height: 2),
                Text(hint, style: Type.small(p.grey)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          if (ok)
            Container(
              height: 38,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              alignment: Alignment.center,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.check_circle, size: 18, color: p.brand),
                  const SizedBox(width: 4),
                  Text('On', style: Type.small(p.brand, w: FontWeight.w700)),
                ],
              ),
            )
          else
            SizedBox(
              height: 38,
              child: TextButton(
                onPressed: onFix,
                style: TextButton.styleFrom(
                  backgroundColor: p.brand,
                  foregroundColor: p.onBrand,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  shape: const RoundedRectangleBorder(borderRadius: _radius),
                ),
                child: const Text(
                  'Allow',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A thin progress bar made of one segment per step.
class StepBar extends StatelessWidget {
  final int count;
  final int current;
  const StepBar({super.key, required this.count, required this.current});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Row(
      children: [
        for (var i = 0; i < count; i++)
          Expanded(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              height: 4,
              margin: EdgeInsets.only(right: i < count - 1 ? 4 : 0),
              decoration: BoxDecoration(
                color: i <= current ? p.brand : p.tint,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
      ],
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
    return ListenableBuilder(
      listenable: cueStyles,
      builder: (context, _) => RhythmBars(
        segments: cueStyles.segments(cue.id),
        amplitude: cueStyles.amplitude(cue.id),
        color: color ?? (cue.urgent ? context.pal.red : context.pal.brand),
        height: height,
        width: width,
      ),
    );
  }
}

/// Bars for any gap/buzz list. Weaker vibrations are drawn shorter.
/// Rhythms longer than [Rhythm.longestMs] are squeezed to fit [width].
class RhythmBars extends StatelessWidget {
  final List<int> segments;
  final int amplitude;
  final Color color;
  final double height;
  final double width;
  const RhythmBars({
    super.key,
    required this.segments,
    required this.color,
    this.amplitude = 255,
    this.height = 8,
    this.width = 120,
  });

  @override
  Widget build(BuildContext context) {
    final s = segments;
    final total = s.fold<int>(0, (a, b) => a + b);
    final msPerPx = math.max(Rhythm.longestMs, total) / width;
    final h = height * (0.45 + 0.55 * (amplitude / 255)).clamp(0.45, 1.0);
    return SizedBox(
      height: height,
      width: width,
      child: ClipRect(
        child: OverflowBox(
          alignment: Alignment.centerLeft,
          maxWidth: double.infinity,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < s.length; i++)
                if (i.isEven)
                  SizedBox(width: s[i] / msPerPx)
                else
                  Container(
                    width: math.max(3, s[i] / msPerPx),
                    height: h,
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(height / 2),
                    ),
                  ),
            ],
          ),
        ),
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
                  const SizedBox(height: 2),
                  Text(cue.meaning, style: Type.small(p.grey)),
                  const SizedBox(height: 10),
                  Rhythm(cue),
                ],
              ),
            ),
            const SizedBox(width: 12),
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

  /// Draw the hand. Off for static previews of a talk not yet started.
  final bool hand;
  const ClockDial({
    super.key,
    required this.totalMs,
    required this.elapsedMs,
    required this.cues,
    this.style,
    this.center,
    this.sectionStarts = const [],
    this.hand = true,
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
          hand,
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
  final bool hand;
  _DialPainter(
    this.total,
    this.elapsed,
    this.cues,
    this.s,
    this.sections,
    this.hand,
  );

  double _angle(int ms) => -math.pi / 2 + 2 * math.pi * (ms / total);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    // Every length below was designed for a dial of radius 150 and is
    // scaled with k, so small previews keep the same proportions.
    final k = (size.shortestSide / 2) / 150;
    final r = size.shortestSide / 2 - 3 * k;
    double w(double v) => math.max(1, v * k); // stroke widths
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
        ..strokeWidth = w(3)
        ..color = s.rim,
    );

    // Minute ticks; fewer on small dials so they don't turn into a blur.
    final minutes = total ~/ 60000;
    final small = k < 0.6;
    final step = minutes <= 30
        ? (small ? 5 : 1)
        : (minutes <= 90 ? (small ? 15 : 5) : (small ? 30 : 10));
    for (var m = 0; m < minutes; m += step) {
      final a = _angle(m * 60000);
      final major = step == 1 && m % 5 == 0;
      canvas.drawLine(
        at(a, r - (major ? 14 : 9) * k),
        at(a, r - 3 * k),
        Paint()
          ..strokeWidth = w(major ? 2.5 : 1.5)
          ..color = s.tick,
      );
    }

    for (final q in cues) {
      final a = _angle(q.atMs);
      final pulse = q.cue.id == 'pulse';
      canvas.drawLine(
        at(a, r - (pulse ? 34 : (q.cue.urgent ? 48 : 42)) * k),
        at(a, r - 18 * k),
        Paint()
          ..strokeWidth = w(pulse ? 4 : 7)
          ..strokeCap = StrokeCap.round
          ..color = q.cue.urgent ? s.urgent : s.mark,
      );
    }

    // Sections: an inner ring of arcs, the current one solid.
    if (sections.length > 1) {
      final rr = r - 62 * k;
      for (var i = 0; i < sections.length; i++) {
        final from = sections[i];
        final to = i + 1 < sections.length ? sections[i + 1] : total;
        final current = hand && elapsed >= from && elapsed < to;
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
            ..strokeWidth = w(current ? 6 : 3)
            ..color = current ? s.mark : s.tick,
        );
      }
    }

    if (!hand || elapsed < 0) return; // count-in: a number sits in the middle
    final a = _angle(elapsed.clamp(0, total));
    canvas.drawLine(
      at(a + math.pi, r * 0.14),
      at(a, r - 8 * k),
      Paint()
        // The hand stays bold on small dials so it reads as a clock.
        ..strokeWidth = math.max(3, 4 * k)
        ..strokeCap = StrokeCap.round
        ..color = s.hand,
    );
    canvas.drawCircle(c, math.max(5, 8 * k), Paint()..color = s.hand);
    canvas.drawCircle(c, math.max(1.8, 2.5 * k), Paint()..color = s.hole);
  }

  @override
  bool shouldRepaint(_DialPainter o) =>
      o.elapsed != elapsed ||
      o.hand != hand ||
      o.sections != sections ||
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

/// Large title at the top of a tab, scrolling with its content.
class TabHeader extends StatelessWidget {
  final String title;
  final String? hint;
  final Widget? trailing;
  const TabHeader(this.title, {super.key, this.hint, this.trailing});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return SliverToBoxAdapter(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          MediaQuery.paddingOf(context).top + 18,
          12,
          18,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Type.title(p.ink)),
                  if (hint != null) ...[
                    const SizedBox(height: 6),
                    Text(hint!, style: Type.body(p.grey)),
                  ],
                ],
              ),
            ),
            ?trailing,
          ],
        ),
      ),
    );
  }
}
