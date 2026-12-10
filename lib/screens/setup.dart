import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../cues.dart';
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
    final m = (c.baseMinutes + d).clamp(1, 180);
    if (m != c.baseMinutes) {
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

  // ---- sections ----

  void _toggleSections(bool on) {
    if (on == c.hasSections) return;
    if (!on) {
      _set(c.copyWith(minutes: c.minutes, sections: const []));
      return;
    }
    final m = c.baseMinutes;
    final open = (m * 0.2).round().clamp(1, 60);
    final close = (m * 0.2).round().clamp(1, 60);
    final main = (m - open - close).clamp(1, 180);
    _set(
      c.copyWith(
        sections: [
          Section('Opening', open),
          Section('Main points', main),
          Section('Close', close),
        ],
      ),
    );
  }

  void _editSection(int i, Section? s) {
    final list = [...c.sections];
    if (s == null) {
      list.removeAt(i);
    } else {
      list[i] = s;
    }
    _set(c.copyWith(sections: list));
  }

  void _addSection() {
    _set(
      c.copyWith(
        sections: [...c.sections, Section('Part ${c.sections.length + 1}', 5)],
      ),
    );
  }

  Future<void> _rename(int i) async {
    final name = await askName(
      context,
      title: 'Section name',
      initial: c.sections[i].name,
    );
    if (name != null) _editSection(i, c.sections[i].copyWith(name: name));
  }

  Future<void> _pickCue(int i) async {
    final id = await pickSectionCue(
      context,
      sectionName: c.sections[i].name,
      current: c.sections[i].cue,
    );
    if (id != null) _editSection(i, c.sections[i].copyWith(cue: id));
  }

  // ---- presets ----

  Future<void> _openPresets() async {
    final picked = await showModalBottomSheet<SessionConfig>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.pal.paper,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _PresetSheet(current: c),
    );
    if (picked != null) _set(picked);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final plan = c.plan();
    const gap = SizedBox(height: 22);
    final white70 = p.onBrand.withValues(alpha: 0.72);
    final sectionNames = {
      for (var i = 1; i < c.sections.length; i++)
        c.sectionStarts[i]: c.sections[i].name,
    };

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
                            icon: Icons.bookmarks_outlined,
                            tooltip: 'Presets',
                            onTap: _openPresets,
                          ),
                          const SizedBox(width: 8),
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
                          if (!c.hasSections) ...[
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
                        ],
                      ),
                      const SizedBox(height: 18),
                      if (c.hasSections)
                        _SectionStrip(sections: c.sections)
                      else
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
                  'Sections',
                  info: 'Split the talk into named parts. You feel short, short, long when it is time to move on, and the live screen shows the part you are in. With sections on, the talk length is the sum of the parts.',
                ),
                Segments<bool>(
                  values: const [false, true],
                  label: (v) => v ? 'On' : 'Off',
                  selected: (v) => c.hasSections == v,
                  onTap: _toggleSections,
                ),
                if (c.hasSections) ...[
                  const SizedBox(height: 10),
                  for (var i = 0; i < c.sections.length; i++)
                    _SectionRow(
                      section: c.sections[i],
                      onRename: () => _rename(i),
                      onCue: i == 0 ? null : () => _pickCue(i),
                      onMinutes: (m) =>
                          _editSection(i, c.sections[i].copyWith(minutes: m)),
                      onDelete: c.sections.length > 1
                          ? () => _editSection(i, null)
                          : null,
                    ),
                  if (c.sections.length < 8)
                    BigButton(
                      'Add section',
                      soft: true,
                      onPressed: _addSection,
                    ),
                ],
                gap,
                const FieldLabel(
                  'Checkpoints',
                  info: 'Two quick taps tell you a checkpoint has passed. Choose Half for a single cue at the midpoint, or a number for a cue every that many minutes. A checkpoint that lands within 20 seconds of another cue is left out so the two never blur.',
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
                  info: 'After Time’s up, two long buzzes repeat every 30 seconds until you end the session.',
                ),
                Segments<bool>(
                  values: const [false, true],
                  label: (v) => v ? 'On' : 'Off',
                  selected: (v) => c.overtime == v,
                  onTap: (v) => _set(c.copyWith(overtime: v)),
                ),
                gap,
                const FieldLabel(
                  'Volume buttons',
                  info: 'Press volume down twice quickly to pause or resume, without taking the phone out. On most phones this also works with the screen locked. While a talk runs, the volume buttons control Tactus instead of the volume.',
                ),
                Segments<bool>(
                  values: const [false, true],
                  label: (v) => v ? 'On' : 'Off',
                  selected: (v) => c.volumeControl == v,
                  onTap: (v) => _set(c.copyWith(volumeControl: v)),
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
                CueSheet(cues: plan, labels: sectionNames),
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

/// Proportional strip of the sections, drawn on the colour field.
class _SectionStrip extends StatelessWidget {
  final List<Section> sections;
  const _SectionStrip({required this.sections});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return SizedBox(
      height: 50,
      child: Row(
        children: [
          for (var i = 0; i < sections.length; i++) ...[
            if (i > 0) const SizedBox(width: 4),
            Expanded(
              flex: sections[i].minutes,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: p.onBrand.withValues(alpha: i.isEven ? 0.22 : 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: LayoutBuilder(
                  builder: (context, box) {
                    final style = Type.small(p.onBrand, w: FontWeight.w700);
                    final tp = TextPainter(
                      text: TextSpan(text: sections[i].name, style: style),
                      maxLines: 1,
                      textDirection: TextDirection.ltr,
                    )..layout();
                    // Too narrow for the name: show the minutes instead.
                    final fits = tp.width <= box.maxWidth;
                    return Text(
                      fits ? sections[i].name : '${sections[i].minutes}m',
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.clip,
                      style: style,
                    );
                  },
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SectionRow extends StatelessWidget {
  final Section section;
  final VoidCallback onRename;

  /// Opens the vibration picker; null for the first section, which starts
  /// with the Go tap.
  final VoidCallback? onCue;
  final ValueChanged<int> onMinutes;
  final VoidCallback? onDelete;
  const _SectionRow({
    required this.section,
    required this.onRename,
    required this.onCue,
    required this.onMinutes,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    Widget btn(IconData icon, VoidCallback? onTap, String label) => Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        onTap: onTap == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                onTap();
              },
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: p.paper,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 20, color: onTap == null ? p.rule : p.brand),
        ),
      ),
    );
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
      decoration: BoxDecoration(
        color: p.tint,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                InkWell(
                  onTap: onRename,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 6, bottom: 4),
                    child: Text(
                      section.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Type.head(p.ink),
                    ),
                  ),
                ),
                _CueChip(section: section, onTap: onCue),
              ],
            ),
          ),
          btn(
            Icons.remove,
            section.minutes > 1 ? () => onMinutes(section.minutes - 1) : null,
            'One minute less',
          ),
          SizedBox(
            width: 52,
            child: Text(
              '${section.minutes}m',
              textAlign: TextAlign.center,
              style: Type.figure(17, p.ink),
            ),
          ),
          btn(
            Icons.add,
            section.minutes < 120 ? () => onMinutes(section.minutes + 1) : null,
            'One minute more',
          ),
          const SizedBox(width: 6),
          btn(Icons.close, onDelete, 'Remove section'),
        ],
      ),
    );
  }
}

/// Bottom sheet listing saved presets, with save-current.
class _PresetSheet extends StatefulWidget {
  final SessionConfig current;
  const _PresetSheet({required this.current});

  @override
  State<_PresetSheet> createState() => _PresetSheetState();
}

class _PresetSheetState extends State<_PresetSheet> {
  List<Preset>? _list;

  @override
  void initState() {
    super.initState();
    Preset.load().then((l) => setState(() => _list = l));
  }

  Future<void> _saveCurrent() async {
    final name = await askName(context, title: 'Name this preset');
    if (name == null || _list == null) return;
    final list = [..._list!, Preset(name, widget.current)];
    await Preset.saveAll(list);
    setState(() => _list = list);
  }

  Future<void> _delete(int i) async {
    final list = [..._list!]..removeAt(i);
    await Preset.saveAll(list);
    setState(() => _list = list);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final list = _list;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          12,
          20,
          16 + MediaQuery.of(context).viewInsets.bottom,
        ),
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
            Text('Presets', style: Type.title(p.ink).copyWith(fontSize: 26)),
            const SizedBox(height: 14),
            if (list == null)
              const SizedBox(height: 120)
            else
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.5,
                ),
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (var i = 0; i < list.length; i++)
                      Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        decoration: BoxDecoration(
                          color: p.tint,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () =>
                              Navigator.of(context).pop(list[i].config),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 6, 6, 6),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    list[i].name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Type.head(p.ink),
                                  ),
                                ),
                                if (list[i].config.hasSections)
                                  Padding(
                                    padding: const EdgeInsets.only(right: 8),
                                    child: Icon(
                                      Icons.view_week_outlined,
                                      size: 18,
                                      color: p.grey,
                                    ),
                                  ),
                                Text(
                                  '${list[i].config.minutes} min',
                                  style: Type.figure(16, p.brand),
                                ),
                                IconButton(
                                  tooltip: 'Delete ${list[i].name}',
                                  onPressed: () => _delete(i),
                                  icon: Icon(
                                    Icons.close,
                                    size: 20,
                                    color: p.grey,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 12),
            BigButton('Save current setup', onPressed: _saveCurrent),
          ],
        ),
      ),
    );
  }
}

/// Square white-on-colour icon button for the colour header.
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

/// Shows a section's start vibration; tap to change it.
class _CueChip extends StatelessWidget {
  final Section section;
  final VoidCallback? onTap;
  const _CueChip({required this.section, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    if (onTap == null) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(
          children: [
            Rhythm(cueGo, width: 70, height: 6),
            const SizedBox(width: 8),
            Text('Go', style: Type.small(p.grey)),
          ],
        ),
      );
    }
    final cue = cueById(section.cue);
    return Semantics(
      button: true,
      label: 'Vibration: ${cue.name}. Change',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.only(top: 2, bottom: 6, right: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (cue.id == 'silent')
                Icon(Icons.vibration, size: 14, color: p.grey)
              else
                Rhythm(cue, width: 70, height: 6),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  cue.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Type.small(p.brand, w: FontWeight.w700),
                ),
              ),
              Icon(Icons.expand_more, size: 18, color: p.brand),
            ],
          ),
        ),
      ),
    );
  }
}
