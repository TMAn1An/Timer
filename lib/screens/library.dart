import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../cues.dart';
import '../engine.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// Every cue, how it feels now, and a way to change it.
class CuesScreen extends StatelessWidget {
  /// Pushed as its own page (from setup) rather than shown as a tab.
  final bool standalone;
  const CuesScreen({super.key, this.standalone = false});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final body = ListenableBuilder(
      listenable: cueStyles,
      builder: (context, _) => CustomScrollView(
        slivers: [
          if (!standalone)
            const TabHeader(
              'Cues',
              hint: 'Tap a cue to feel it and make it your own.',
            ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(20, standalone ? 8 : 0, 20, 28),
            sliver: SliverList.list(
              children: [
                for (final c in customisableCues)
                  _CueTile(
                    cue: c,
                    onOpen: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => CueEditor(cue: c)),
                    ),
                  ),
                const SizedBox(height: 22),
                Text('Section vibrations', style: Type.head(p.ink)),
                const SizedBox(height: 2),
                Text(
                  'Extra rhythms a section can start with. Choose them per section in setup.',
                  style: Type.small(p.grey),
                ),
                const SizedBox(height: 4),
                for (final c in sectionCues.where(
                  (c) => c.id != 'silent' && c.id != 'section',
                )) ...[
                  CueRow(c),
                  const Divider(),
                ],
                if (cueStyles.anyChanged) ...[
                  const SizedBox(height: 24),
                  BigButton(
                    'Reset all cues to default',
                    soft: true,
                    onPressed: cueStyles.resetAll,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
    if (!standalone) return body;
    return Scaffold(
      appBar: AppBar(title: Text('Cues', style: Type.figure(22, p.ink))),
      body: SafeArea(top: false, child: body),
    );
  }
}

class _CueTile extends StatelessWidget {
  final CueInfo cue;
  final VoidCallback onOpen;
  const _CueTile({required this.cue, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final changed = cueStyles.isChanged(cue.id);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: p.tint,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              cue.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Type.head(p.ink),
                            ),
                          ),
                          if (changed) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: p.brand,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                'Yours',
                                style: Type.small(
                                  p.onBrand,
                                  w: FontWeight.w700,
                                ).copyWith(fontSize: 11.5),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(cue.meaning, style: Type.small(p.grey)),
                      const SizedBox(height: 10),
                      Rhythm(cue, width: 150),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                _FeelButton(onTap: () => Engine.preview(cue.id)),
                Icon(Icons.chevron_right, color: p.grey),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FeelButton extends StatelessWidget {
  final VoidCallback onTap;
  final String label;
  const _FeelButton({required this.onTap, this.label = 'Feel'});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return SizedBox(
      height: 42,
      child: TextButton(
        onPressed: onTap,
        style: TextButton.styleFrom(
          backgroundColor: p.paper,
          foregroundColor: p.brand,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
      ),
    );
  }
}

/// Changes one cue: its rhythm, strength and how many times it plays.
/// Every change is saved and played at once, so you feel what you pick.
class CueEditor extends StatelessWidget {
  final CueInfo cue;
  const CueEditor({super.key, required this.cue});

  void _apply(CueStyle s) {
    cueStyles.set(cue.id, s);
    Engine.previewRaw(s.segments, s.amplitude);
  }

  /// Another cue that would feel the same, if any.
  CueInfo? _twin(CueStyle s) {
    for (final o in customisableCues) {
      if (o.id == cue.id) continue;
      final os = cueStyles.styleFor(o.id);
      if (listEquals(os.segments, s.segments) && os.amplitude == s.amplitude) {
        return o;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return ListenableBuilder(
      listenable: cueStyles,
      builder: (context, _) {
        final s = cueStyles.styleFor(cue.id);
        final twin = _twin(s);
        final color = cue.urgent ? p.red : p.brand;
        return Scaffold(
          appBar: AppBar(
            title: Text(cue.name, style: Type.figure(22, p.ink)),
            actions: [
              if (cueStyles.isChanged(cue.id))
                TextButton(
                  onPressed: () {
                    cueStyles.reset(cue.id);
                    Engine.preview(cue.id);
                  },
                  child: const Text('Reset'),
                ),
              const SizedBox(width: 8),
            ],
          ),
          body: SafeArea(
            top: false,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
              children: [
                Text(cue.meaning, style: Type.body(p.grey)),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.fromLTRB(18, 18, 14, 18),
                  decoration: BoxDecoration(
                    color: p.tint,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: RhythmBars(
                          segments: s.segments,
                          amplitude: s.amplitude,
                          color: color,
                          height: 18,
                          width: 200,
                        ),
                      ),
                      const SizedBox(width: 12),
                      _FeelButton(
                        label: 'Feel it',
                        onTap: () => Engine.previewRaw(s.segments, s.amplitude),
                      ),
                    ],
                  ),
                ),
                if (twin != null) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Icon(Icons.warning_amber_rounded, size: 18, color: p.red),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Feels the same as ${twin.name}. Pick something different so you can tell them apart.',
                          style: Type.small(p.ink),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 26),
                const FieldLabel('Strength'),
                Chips<int>(
                  values: const [0, 1, 2],
                  label: (i) => strengthNames[i],
                  selected: (i) => s.strength == i,
                  onTap: (i) => _apply(s.copyWith(strength: i)),
                ),
                const SizedBox(height: 22),
                const FieldLabel(
                  'Plays',
                  hint: 'Repeat the rhythm to make it harder to miss.',
                ),
                Chips<int>(
                  values: const [1, 2, 3],
                  label: (i) => i == 1 ? 'Once' : '$i times',
                  selected: (i) => s.repeat == i,
                  onTap: (i) => _apply(s.copyWith(repeat: i)),
                ),
                const SizedBox(height: 22),
                const FieldLabel(
                  'Rhythm',
                  hint: 'Tap one to feel it. It is used straight away.',
                ),
                _ShapeTile(
                  name: 'Tap your own',
                  segments: s.shape == 'custom' ? s.custom : null,
                  selected: s.shape == 'custom',
                  color: color,
                  icon: Icons.touch_app_outlined,
                  onTap: () async {
                    final rec = await recordRhythm(context, color: color);
                    if (rec != null) {
                      _apply(s.copyWith(shape: 'custom', custom: rec));
                    } else if (s.custom.length >= 2) {
                      _apply(s.copyWith(shape: 'custom'));
                    }
                  },
                ),
                for (final sh in shapes)
                  _ShapeTile(
                    name: sh.name,
                    segments: sh.segments,
                    selected: s.shape == sh.id,
                    isDefault: CueStyle.defaultFor(cue.id).shape == sh.id,
                    color: color,
                    onTap: () => _apply(s.copyWith(shape: sh.id)),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ShapeTile extends StatelessWidget {
  final String name;
  final List<int>? segments;
  final bool selected;
  final bool isDefault;
  final Color color;
  final IconData? icon;
  final VoidCallback onTap;
  const _ShapeTile({
    required this.name,
    required this.segments,
    required this.selected,
    required this.color,
    required this.onTap,
    this.isDefault = false,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final fg = selected ? p.onBrand : p.ink;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        selected: selected,
        child: Material(
          color: selected ? p.brand : p.tint,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () {
              HapticFeedback.selectionClick();
              onTap();
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 20, color: selected ? p.onBrand : p.brand),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        text: name,
                        children: [
                          if (isDefault)
                            TextSpan(
                              text: '  default',
                              style: Type.small(
                                selected
                                    ? p.onBrand.withValues(alpha: 0.75)
                                    : p.grey,
                              ),
                            ),
                        ],
                      ),
                      style: Type.head(fg).copyWith(fontSize: 16),
                    ),
                  ),
                  if (segments != null && segments!.length >= 2)
                    RhythmBars(
                      segments: segments!,
                      color: selected ? p.onBrand : color,
                      width: 110,
                      height: 8,
                    )
                  else
                    Icon(Icons.chevron_right, color: fg),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A pad you press like a buzzer: hold for a buzz, let go for a gap.
/// Returns the rhythm as gap/buzz timings, or null if cancelled.
Future<List<int>?> recordRhythm(BuildContext context, {required Color color}) {
  return showModalBottomSheet<List<int>>(
    context: context,
    isScrollControlled: true,
    backgroundColor: context.pal.paper,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => _Recorder(color: color),
  );
}

class _Recorder extends StatefulWidget {
  final Color color;
  const _Recorder({required this.color});

  @override
  State<_Recorder> createState() => _RecorderState();
}

class _RecorderState extends State<_Recorder> {
  /// Gap/buzz timings so far, starting with a 0 gap.
  List<int> _seg = [];
  DateTime? _since; // start of the current buzz or gap
  bool _down = false;
  Timer? _tick;

  int get _total => _seg.fold(0, (a, b) => a + b);

  void _press() {
    final now = DateTime.now();
    if (_total >= maxCustomMs) return;
    if (_seg.isEmpty) {
      _seg = [0];
    } else if (_since != null) {
      _seg.add(now.difference(_since!).inMilliseconds); // the gap
    }
    _since = now;
    _down = true;
    Engine.buzz(true);
    _tick?.cancel();
    _tick = Timer.periodic(const Duration(milliseconds: 50), (_) {
      if (_live >= maxCustomMs) _release();
      setState(() {});
    });
    setState(() {});
  }

  void _release() {
    if (!_down) return;
    final now = DateTime.now();
    _down = false;
    Engine.buzz(false);
    _tick?.cancel();
    // At least 30 ms, so every press can be felt.
    _seg.add(now.difference(_since!).inMilliseconds.clamp(30, maxCustomMs));
    _since = now;
    setState(() {});
  }

  /// Total including the buzz being held right now.
  int get _live =>
      _total +
      (_down && _since != null
          ? DateTime.now().difference(_since!).inMilliseconds
          : 0);

  void _clear() {
    _tick?.cancel();
    Engine.buzz(false);
    setState(() {
      _seg = [];
      _since = null;
      _down = false;
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    if (_down) Engine.buzz(false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final shown = [
      ..._seg,
      if (_down && _since != null)
        DateTime.now().difference(_since!).inMilliseconds,
    ];
    final ready = _seg.length >= 2 && !_down;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SheetHandle(),
            const SizedBox(height: 20),
            Text(
              'Tap your own rhythm',
              style: Type.title(p.ink).copyWith(fontSize: 26),
            ),
            const SizedBox(height: 6),
            Text(
              'Hold the pad to buzz, let go for a pause. Up to ${maxCustomMs ~/ 1000} seconds.',
              style: Type.body(p.grey),
            ),
            const SizedBox(height: 16),
            Container(
              height: 40,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              alignment: Alignment.centerLeft,
              decoration: BoxDecoration(
                color: p.tint,
                borderRadius: BorderRadius.circular(12),
              ),
              child: shown.length >= 2
                  ? LayoutBuilder(
                      builder: (context, box) => RhythmBars(
                        segments: shown,
                        color: widget.color,
                        width: box.maxWidth,
                        height: 14,
                      ),
                    )
                  : Text('Nothing yet', style: Type.small(p.grey)),
            ),
            const SizedBox(height: 12),
            Listener(
              onPointerDown: (_) => _press(),
              onPointerUp: (_) => _release(),
              onPointerCancel: (_) => _release(),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 80),
                height: 180,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: _down ? widget.color : p.brand.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  _live >= maxCustomMs ? 'That’s the limit' : 'Hold here',
                  style: Type.figure(24, _down ? Colors.white : p.brand),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: BigButton(
                    'Clear',
                    soft: true,
                    onPressed: _seg.isEmpty ? null : _clear,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: BigButton(
                    'Use it',
                    onPressed: ready
                        ? () => Navigator.of(context).pop(List<int>.of(_seg))
                        : null,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
