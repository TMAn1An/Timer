import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../cues.dart';
import '../engine.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'library.dart';
import 'presets.dart';
import 'session.dart';

/// The steps of the guided setup, in order.
enum SetupStep {
  length('Length', 'How long is your talk?'),
  cues('During the talk', 'What should you feel?'),
  ends('Start and finish', 'Before and after'),
  review('Review', 'Your cue sheet');

  final String short;
  final String title;
  const SetupStep(this.short, this.title);
}

/// Guided setup: one topic per screen, with Back and Next. Every change is
/// saved straight away, so leaving early never loses anything.
class SetupFlow extends StatefulWidget {
  final SetupStep start;
  const SetupFlow({super.key, this.start = SetupStep.length});

  @override
  State<SetupFlow> createState() => _SetupFlowState();
}

class _SetupFlowState extends State<SetupFlow> {
  late int _step = widget.start.index;
  final _scroll = ScrollController();

  SessionConfig get c => talk.config;
  void _set(SessionConfig next) => talk.set(next);

  void _go(int step) {
    if (step < 0) {
      Navigator.of(context).pop();
      return;
    }
    setState(() => _step = step);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final step = SetupStep.values[_step];
    final last = _step == SetupStep.values.length - 1;
    return ListenableBuilder(
      listenable: talk,
      builder: (context, _) => Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'Close',
            icon: const Icon(Icons.close),
            onPressed: () => Navigator.of(context).pop(),
          ),
          title: Text(
            'Step ${_step + 1} of ${SetupStep.values.length}',
            style: Type.small(p.grey, w: FontWeight.w600).copyWith(
              fontSize: 15,
            ),
          ),
          actions: [
            if (!last)
              TextButton(
                onPressed: () => _go(SetupStep.values.length - 1),
                child: const Text('Skip to review'),
              ),
            const SizedBox(width: 8),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(12),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: StepBar(
                count: SetupStep.values.length,
                current: _step,
              ),
            ),
          ),
        ),
        body: AnimatedSwitcher(
          duration: const Duration(milliseconds: 180),
          child: ListView(
            key: ValueKey(_step),
            controller: _scroll,
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
            children: [
              Text(step.title, style: Type.title(p.ink)),
              const SizedBox(height: 20),
              ...switch (step) {
                SetupStep.length => _lengthStep(),
                SetupStep.cues => _cuesStep(),
                SetupStep.ends => _endsStep(),
                SetupStep.review => _reviewStep(),
              },
            ],
          ),
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          child: Container(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
            decoration: BoxDecoration(
              color: p.paper,
              border: Border(top: BorderSide(color: p.rule)),
            ),
            child: Row(
              children: [
                if (_step > 0) ...[
                  SizedBox(
                    width: 110,
                    child: BigButton(
                      'Back',
                      soft: true,
                      onPressed: () => _go(_step - 1),
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: last
                      ? BigButton(
                          'Start ${minutesLabel(c.minutes)} talk',
                          onPressed: () => startTalk(context, c),
                        )
                      : BigButton(
                          'Next: ${SetupStep.values[_step + 1].short}',
                          onPressed: () => _go(_step + 1),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ---- Step 1: length and sections ----------------------------------------

  List<Widget> _lengthStep() {
    final p = context.pal;
    return [
      _LengthCard(
        config: c,
        onStep: (d) => _set(c.copyWith(minutes: c.baseMinutes + d)),
      ),
      const SizedBox(height: 12),
      if (!c.hasSections) ...[
        Chips<int>(
          values: SessionConfig.lengthChoices,
          label: (m) => m < 60 ? '$m' : '${m ~/ 60}h${m % 60 == 0 ? '' : ' ${m % 60}'}',
          selected: (m) => c.minutes == m,
          onTap: (m) => _set(c.copyWith(minutes: m)),
          customLabel: 'Other',
          customSelected: !SessionConfig.lengthChoices.contains(c.minutes),
          onCustom: () async {
            final m = await askDuration(
              context,
              title: 'Talk length',
              initial: c.minutes,
              max: SessionConfig.maxMinutes,
            );
            if (m != null) _set(c.copyWith(minutes: m));
          },
        ),
        const SizedBox(height: 6),
        Text(
          'Up to ${SessionConfig.maxMinutes ~/ 60} hours. Hold + or − to change faster.',
          style: Type.small(p.grey),
        ),
      ],
      const SizedBox(height: 24),
      SwitchRow(
        title: 'Split into sections',
        hint: c.hasSections
            ? 'The talk length is the sum of the parts.'
            : 'Name the parts of your talk and feel when to move on.',
        value: c.hasSections,
        onChanged: _toggleSections,
      ),
      if (c.hasSections) ...[
        const SizedBox(height: 12),
        for (var i = 0; i < c.sections.length; i++)
          _SectionRow(
            section: c.sections[i],
            onRename: () => _rename(i),
            onCue: i == 0 ? null : () => _pickCue(i),
            onMinutes: (m) =>
                _editSection(i, c.sections[i].copyWith(minutes: m)),
            onCustomMinutes: () => _customSectionMinutes(i),
            onDelete: c.sections.length > 1 ? () => _editSection(i, null) : null,
          ),
        if (c.sections.length < SessionConfig.maxSections)
          BigButton('Add section', soft: true, onPressed: _addSection),
        const SizedBox(height: 6),
        Text(
          'Tap a name to rename it, or the vibration under it to change how that part starts.',
          style: Type.small(p.grey),
        ),
      ],
    ];
  }

  void _toggleSections(bool on) {
    if (on == c.hasSections) return;
    if (!on) {
      _set(c.copyWith(minutes: c.minutes, sections: const []));
      return;
    }
    final m = c.baseMinutes;
    final open = (m * 0.2).round().clamp(1, 60);
    final close = (m * 0.2).round().clamp(1, 60);
    final main = (m - open - close).clamp(1, SessionConfig.maxMinutes);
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

  Future<void> _customSectionMinutes(int i) async {
    final m = await askNumber(
      context,
      title: c.sections[i].name,
      unit: 'min',
      initial: c.sections[i].minutes,
      max: 300,
    );
    if (m != null) _editSection(i, c.sections[i].copyWith(minutes: m));
  }

  Future<void> _pickCue(int i) async {
    final id = await pickSectionCue(
      context,
      sectionName: c.sections[i].name,
      current: c.sections[i].cue,
    );
    if (id != null) _editSection(i, c.sections[i].copyWith(cue: id));
  }

  // ---- Step 2: checkpoints and warnings -----------------------------------

  List<Widget> _cuesStep() {
    final p = context.pal;
    // Suggested warnings that fit the talk, plus any custom ones chosen.
    final warnValues = {
      ...SessionConfig.warningChoices.where((m) => m < c.minutes),
      ...c.warnings,
    }.toList()..sort();
    final cpCustom = !SessionConfig.checkpointChoices.contains(c.checkpoint);
    return [
      const FieldLabel(
        'Checkpoints',
        hint: 'Two quick taps, so you know where you are.',
      ),
      Chips<int>(
        values: SessionConfig.checkpointChoices
            .where((v) => v <= 0 || v < c.minutes)
            .toList(),
        label: (v) => switch (v) {
          0 => 'Off',
          -1 => 'Half',
          _ => '$v min',
        },
        selected: (v) => c.checkpoint == v,
        onTap: (v) => _set(c.copyWith(checkpoint: v)),
        customLabel: cpCustom ? '${c.checkpoint} min' : 'Other',
        customSelected: cpCustom,
        onCustom: () async {
          final m = await askNumber(
            context,
            title: 'A checkpoint every',
            unit: 'min',
            initial: c.checkpoint > 0 ? c.checkpoint : null,
            max: SessionConfig.maxMinutes,
          );
          if (m != null) _set(c.copyWith(checkpoint: m));
        },
      ),
      const SizedBox(height: 6),
      Text(
        switch (c.checkpoint) {
          0 => 'No checkpoints.',
          -1 => 'One at the halfway point.',
          _ => 'Every ${c.checkpoint} min. Skipped when another cue is near.',
        },
        style: Type.small(p.grey),
      ),
      const SizedBox(height: 28),
      const FieldLabel(
        'Time-left warnings',
        hint: 'Three firm beats when this many minutes are left. Pick any.',
      ),
      Chips<int>(
        values: warnValues,
        label: (m) => '$m min',
        selected: (m) => c.warnings.contains(m),
        onTap: (m) {
          final w = {...c.warnings};
          w.contains(m) ? w.remove(m) : w.add(m);
          _set(c.copyWith(warnings: w));
        },
        customLabel: 'Add',
        onCustom: () async {
          final m = await askNumber(
            context,
            title: 'Warn me with this much left',
            unit: 'min',
            max: (c.minutes - 1).clamp(1, SessionConfig.maxMinutes),
          );
          if (m != null) _set(c.copyWith(warnings: {...c.warnings, m}));
        },
      ),
      const SizedBox(height: 6),
      Text(
        c.activeWarnings.isEmpty
            ? 'No warnings. You will still feel Time’s up.'
            : '${c.activeWarnings.contains(1) ? 'The 1 min warning plays Last call. ' : ''}'
                  '${c.warnings.length > c.activeWarnings.length ? 'Warnings longer than the talk are skipped.' : ''}',
        style: Type.small(p.grey),
      ),
      const SizedBox(height: 28),
      _LinkRow(
        icon: Icons.tune,
        title: 'Change how cues feel',
        hint: 'Pick a rhythm, strength and repeat for each cue.',
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const CuesScreen(standalone: true)),
        ),
      ),
    ];
  }

  // ---- Step 3: count-in, overtime and controls ----------------------------

  List<Widget> _endsStep() {
    final p = context.pal;
    final countCustom = !SessionConfig.countInChoices.contains(c.countIn);
    final otCustom = !SessionConfig.overtimeChoices.contains(c.overtimeEverySec);
    String secs(int s) => s < 60 ? '$s s' : '${s ~/ 60} min';
    return [
      const FieldLabel(
        'Count-in',
        hint: 'Time to pocket the phone after you press Start.',
      ),
      Chips<int>(
        values: SessionConfig.countInChoices,
        label: (s) => s == 0 ? 'None' : '$s s',
        selected: (s) => c.countIn == s,
        onTap: (s) => _set(c.copyWith(countIn: s)),
        customLabel: countCustom ? '${c.countIn} s' : null,
        customSelected: countCustom,
      ),
      const SizedBox(height: 28),
      const FieldLabel(
        'Overtime nudges',
        hint: 'After Time’s up, two long buzzes repeat until you end.',
      ),
      Chips<int>(
        values: SessionConfig.overtimeChoices,
        label: (s) => s == 0 ? 'Off' : secs(s),
        selected: (s) => c.overtimeEverySec == s,
        onTap: (s) => _set(c.copyWith(overtimeEverySec: s)),
        customLabel: otCustom ? secs(c.overtimeEverySec) : null,
        customSelected: otCustom,
      ),
      const SizedBox(height: 28),
      Text('While you present', style: Type.head(p.ink)),
      const SizedBox(height: 10),
      SwitchRow(
        title: 'Volume buttons',
        hint:
            'Press a volume button twice quickly to pause or resume, even with the screen locked.',
        value: c.volumeControl,
        onChanged: (v) => _set(c.copyWith(volumeControl: v)),
      ),
      const SizedBox(height: 10),
      _DndRow(
        value: c.dnd,
        onChanged: (v) => _set(c.copyWith(dnd: v)),
      ),
    ];
  }

  // ---- Step 4: review ------------------------------------------------------

  List<Widget> _reviewStep() {
    final p = context.pal;
    final plan = c.plan();
    final names = {
      for (var i = 1; i < c.sections.length; i++)
        c.sectionStarts[i]: c.sections[i].name,
    };
    return [
      Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: p.brand,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 120,
              child: ClockDial(
                totalMs: c.totalMs,
                elapsedMs: 0,
                cues: plan,
                style: DialStyle.field(p.brand),
                sectionStarts: c.sectionStarts,
                hand: false,
              ),
            ),
            const SizedBox(width: 20),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      minutesLabel(c.minutes),
                      style: Type.figure(34, p.onBrand),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${plan.length} cues'
                    '${c.hasSections ? ' · ${c.sections.length} sections' : ''}',
                    style: Type.small(
                      p.onBrand.withValues(alpha: 0.8),
                      w: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 20),
      Text(
        'Every vibration you will feel, in order.',
        style: Type.small(p.grey),
      ),
      const SizedBox(height: 4),
      CueSheet(cues: plan, labels: names),
      if (c.overtime)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Text(
            'Then Overtime every ${c.overtimeEverySec < 60 ? '${c.overtimeEverySec} s' : '${c.overtimeEverySec ~/ 60} min'} until you end.',
            style: Type.small(p.grey),
          ),
        ),
      const SizedBox(height: 24),
      BigButton(
        'Save as preset',
        soft: true,
        onPressed: () => savePreset(context, c),
      ),
    ];
  }
}

/// The talk length on the colour field, with a − / + stepper.
class _LengthCard extends StatefulWidget {
  final SessionConfig config;
  final ValueChanged<int> onStep;
  const _LengthCard({required this.config, required this.onStep});

  @override
  State<_LengthCard> createState() => _LengthCardState();
}

class _LengthCardState extends State<_LengthCard> {
  Timer? _repeat;
  int _ticks = 0;

  void _step(int d) {
    final m = widget.config.baseMinutes + d;
    if (m < 1 || m > SessionConfig.maxMinutes) return;
    HapticFeedback.selectionClick();
    widget.onStep(d);
  }

  // Holding speeds up: 1 min steps at first, then 5 min steps.
  void _hold(int d) {
    _repeat?.cancel();
    _ticks = 0;
    _repeat = Timer.periodic(const Duration(milliseconds: 110), (_) {
      _ticks++;
      final big = _ticks > 12;
      final base = widget.config.baseMinutes;
      if (big && base % 5 != 0) {
        _step(d > 0 ? 5 - base % 5 : -(base % 5));
      } else {
        _step(big ? d * 5 : d);
      }
    });
  }

  void _release() => _repeat?.cancel();

  @override
  void dispose() {
    _repeat?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final c = widget.config;
    final m = c.minutes;
    final soft = p.onBrand.withValues(alpha: 0.75);
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 16, 18),
      decoration: BoxDecoration(
        color: p.brand,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Talk length', style: Type.head(soft)),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.bottomLeft,
                  child: Text(
                    m < 60
                        ? '$m'
                        : '${m ~/ 60}:${(m % 60).toString().padLeft(2, '0')}',
                    style: Type.figure(88, p.onBrand),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(m < 60 ? 'min' : 'h', style: Type.head(soft)),
              ),
              const Spacer(),
              if (!c.hasSections)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _cell(-1, Icons.remove, p),
                      const SizedBox(width: 8),
                      _cell(1, Icons.add, p),
                    ],
                  ),
                ),
            ],
          ),
          if (c.hasSections) ...[
            const SizedBox(height: 14),
            _SectionStrip(sections: c.sections),
          ],
        ],
      ),
    );
  }

  Widget _cell(int d, IconData icon, Pal p) => Semantics(
    button: true,
    label: d < 0 ? 'One minute less' : 'One minute more',
    child: GestureDetector(
      onTap: () => _step(d),
      onLongPressStart: (_) => _hold(d),
      onLongPressEnd: (_) => _release(),
      onLongPressCancel: _release,
      child: Container(
        width: 52,
        height: 52,
        decoration: BoxDecoration(
          color: p.onBrand,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Icon(icon, color: p.brand, size: 26),
      ),
    ),
  );
}

/// Do Not Disturb switch that asks for access when it is missing.
class _DndRow extends StatefulWidget {
  final bool value;
  final ValueChanged<bool> onChanged;
  const _DndRow({required this.value, required this.onChanged});

  @override
  State<_DndRow> createState() => _DndRowState();
}

class _DndRowState extends State<_DndRow> with WidgetsBindingObserver {
  bool _access = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _check();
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
    if (mounted) setState(() => _access = perm.dnd);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return SwitchRow(
      title: 'Do Not Disturb',
      hint:
          'Silences calls and messages while the talk runs. Your cues still come through.',
      value: widget.value,
      onChanged: (v) {
        widget.onChanged(v);
        if (v && !_access) Engine.requestDnd();
      },
      below: widget.value && !_access
          ? Padding(
              padding: const EdgeInsets.only(top: 10, right: 6),
              child: Row(
                children: [
                  Icon(Icons.error_outline, size: 18, color: p.red),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Tactus needs access first.',
                      style: Type.small(p.ink),
                    ),
                  ),
                  TextButton(
                    onPressed: Engine.requestDnd,
                    child: const Text('Allow'),
                  ),
                ],
              ),
            )
          : null,
    );
  }
}

/// A tappable row that leads to another screen.
class _LinkRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String hint;
  final VoidCallback onTap;
  const _LinkRow({
    required this.icon,
    required this.title,
    required this.hint,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Material(
      color: p.tint,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
          child: Row(
            children: [
              Icon(icon, color: p.brand),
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
              Icon(Icons.chevron_right, color: p.grey),
            ],
          ),
        ),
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
  final VoidCallback onCustomMinutes;
  final VoidCallback? onDelete;
  const _SectionRow({
    required this.section,
    required this.onRename,
    required this.onCue,
    required this.onMinutes,
    required this.onCustomMinutes,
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
          Semantics(
            button: true,
            label: 'Type minutes',
            child: GestureDetector(
              onTap: onCustomMinutes,
              child: SizedBox(
                width: 52,
                height: 40,
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '${section.minutes}m',
                      style: Type.figure(17, p.ink),
                    ),
                  ),
                ),
              ),
            ),
          ),
          btn(
            Icons.add,
            section.minutes < 300 ? () => onMinutes(section.minutes + 1) : null,
            'One minute more',
          ),
          const SizedBox(width: 6),
          btn(Icons.close, onDelete, 'Remove section'),
        ],
      ),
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
            Rhythm(cueGo, width: 44, height: 6),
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
                Rhythm(cue, width: 44, height: 6),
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
