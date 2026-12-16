import 'dart:async';
import 'dart:math' as math;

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
            style: Type.small(
              p.grey,
              w: FontWeight.w600,
            ).copyWith(fontSize: 15),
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
              child: StepBar(count: SetupStep.values.length, current: _step),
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
                          'Start ${durationLabel(c.seconds)} talk',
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
        onStep: (d) => _set(c.copyWith(seconds: c.baseSeconds + d)),
        onType: _typeLength,
      ),
      const SizedBox(height: 12),
      if (!c.hasSections) ...[
        Chips<int>(
          values: SessionConfig.lengthChoices,
          label: shortDuration,
          selected: (v) => c.seconds == v,
          onTap: (v) => _set(c.copyWith(seconds: v)),
          customLabel: 'Other',
          customSelected: !SessionConfig.lengthChoices.contains(c.seconds),
          onCustom: _typeLength,
        ),
        const SizedBox(height: 8),
        Text(
          'Tap the time or Other to type hours, minutes and seconds. Hold + or − to change faster.',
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
            onSeconds: (v) =>
                _editSection(i, c.sections[i].copyWith(seconds: v)),
            onType: () => _typeSection(i),
            onDelete: c.sections.length > 1
                ? () => _editSection(i, null)
                : null,
          ),
        if (c.sections.length < SessionConfig.maxSections)
          BigButton('Add section', soft: true, onPressed: _addSection),
        const SizedBox(height: 8),
        Text(
          'Tap a name to rename it, the time to type minutes and seconds, or the vibration to change how that part starts.',
          style: Type.small(p.grey),
        ),
      ],
    ];
  }

  Future<void> _typeLength() async {
    final v = await askDuration(
      context,
      title: 'Talk length',
      initial: c.seconds,
      min: SessionConfig.minSeconds,
      max: SessionConfig.maxSeconds,
      hours: true,
    );
    if (v != null) _set(c.copyWith(seconds: v));
  }

  void _toggleSections(bool on) {
    if (on == c.hasSections) return;
    if (!on) {
      _set(c.copyWith(seconds: c.seconds, sections: const []));
      return;
    }
    // Split the current length 20 / 60 / 20, in whole minutes where it can.
    final t = c.baseSeconds;
    int part(double f) {
      final raw = (t * f).round();
      return raw >= 120 ? (raw / 60).round() * 60 : raw.clamp(5, t);
    }

    final open = part(0.2), close = part(0.2);
    final main = (t - open - close).clamp(5, SessionConfig.maxSectionSeconds);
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
        sections: [
          ...c.sections,
          Section('Part ${c.sections.length + 1}', 300),
        ],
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

  Future<void> _typeSection(int i) async {
    final v = await askDuration(
      context,
      title: c.sections[i].name,
      initial: c.sections[i].seconds,
      min: 5,
      max: SessionConfig.maxSectionSeconds,
      hours: true,
    );
    if (v != null) _editSection(i, c.sections[i].copyWith(seconds: v));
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
    // Suggested warnings that fit the talk, plus any chosen ones.
    final warnValues = {
      ...SessionConfig.warningChoices.where((w) => w < c.seconds),
      ...c.warnings,
    }.toList()..sort();
    final cpCustom = !SessionConfig.checkpointChoices.contains(c.checkpoint);
    final skipped = c.warnings.where((w) => w >= c.seconds).toList();
    return [
      const FieldLabel(
        'Checkpoints',
        hint: 'Two quick taps, so you know where you are.',
      ),
      Chips<int>(
        values: SessionConfig.checkpointChoices
            .where((v) => v <= 0 || v < c.seconds)
            .toList(),
        label: (v) => switch (v) {
          0 => 'Off',
          -1 => 'Half',
          _ => shortDuration(v),
        },
        selected: (v) => c.checkpoint == v,
        onTap: (v) => _set(c.copyWith(checkpoint: v)),
        customLabel: cpCustom ? shortDuration(c.checkpoint) : 'Other',
        customSelected: cpCustom,
        onCustom: () async {
          final v = await askDuration(
            context,
            title: 'A checkpoint every',
            initial: c.checkpoint > 0 ? c.checkpoint : null,
            min: 10,
            max: (c.seconds - 1).clamp(10, SessionConfig.maxSeconds),
            hours: c.seconds >= 3600,
          );
          if (v != null) _set(c.copyWith(checkpoint: v));
        },
      ),
      const SizedBox(height: 8),
      Text(switch (c.checkpoint) {
        0 => 'No checkpoints.',
        -1 => 'One at the halfway point.',
        _ =>
          'Every ${durationLabel(c.checkpoint)}. Skipped when another cue is near.',
      }, style: Type.small(p.grey)),
      const SizedBox(height: 28),
      const FieldLabel(
        'Time-left warnings',
        hint: 'Three firm beats when this much time is left. Pick any.',
      ),
      Chips<int>(
        values: warnValues,
        label: shortDuration,
        selected: (w) => c.warnings.contains(w),
        dimmed: (w) => w >= c.seconds,
        onTap: (w) {
          final next = {...c.warnings};
          next.contains(w) ? next.remove(w) : next.add(w);
          _set(c.copyWith(warnings: next));
        },
        customLabel: 'Add',
        onCustom: () async {
          final v = await askDuration(
            context,
            title: 'Warn me with this much left',
            min: 5,
            max: (c.seconds - 1).clamp(5, SessionConfig.maxSeconds),
            hours: c.seconds > 3600,
          );
          if (v != null) _set(c.copyWith(warnings: {...c.warnings, v}));
        },
      ),
      const SizedBox(height: 8),
      Text(
        [
          if (c.activeWarnings.isEmpty)
            'No warnings yet. You will still feel Time’s up.',
          if (c.activeWarnings.contains(SessionConfig.lastCallSec))
            'The 1 min warning plays Last call.',
          if (skipped.isNotEmpty)
            '${skipped.map(shortDuration).join(', ')} ${skipped.length == 1 ? 'is' : 'are'} as long as the talk or longer, so ${skipped.length == 1 ? 'it is' : 'they are'} skipped. Tap to remove.',
        ].join(' '),
        style: Type.small(skipped.isEmpty ? p.grey : p.ink),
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
    final otCustom = !SessionConfig.overtimeChoices.contains(
      c.overtimeEverySec,
    );
    return [
      const FieldLabel(
        'Count-in',
        hint: 'Time to pocket the phone after you press Start.',
      ),
      Chips<int>(
        values: SessionConfig.countInChoices,
        label: (s) => s == 0 ? 'None' : shortDuration(s),
        selected: (s) => c.countIn == s,
        onTap: (s) => _set(c.copyWith(countIn: s)),
        customLabel: countCustom ? shortDuration(c.countIn) : 'Other',
        customSelected: countCustom,
        onCustom: () async {
          final v = await askDuration(
            context,
            title: 'Count-in',
            initial: c.countIn,
            min: 0,
            max: 300,
          );
          if (v != null) _set(c.copyWith(countIn: v));
        },
      ),
      const SizedBox(height: 28),
      const FieldLabel(
        'Overtime nudges',
        hint: 'After Time’s up, two long buzzes repeat until you end.',
      ),
      Chips<int>(
        values: SessionConfig.overtimeChoices,
        label: (s) => s == 0 ? 'Off' : shortDuration(s),
        selected: (s) => c.overtimeEverySec == s,
        onTap: (s) => _set(c.copyWith(overtimeEverySec: s)),
        customLabel: otCustom ? shortDuration(c.overtimeEverySec) : 'Other',
        customSelected: otCustom,
        onCustom: () async {
          final v = await askDuration(
            context,
            title: 'Nudge me every',
            initial: c.overtimeEverySec > 0 ? c.overtimeEverySec : null,
            min: 10,
            max: 1800,
          );
          if (v != null) _set(c.copyWith(overtimeEverySec: v));
        },
      ),
      const SizedBox(height: 28),
      Text('While you present', style: Type.head(p.ink)),
      const SizedBox(height: 10),
      SwitchRow(
        title: 'Volume buttons',
        hint: 'Press a volume button twice quickly to pause or resume, even with the screen locked.',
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
                      durationLabel(c.seconds),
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
            'Then Overtime every ${durationLabel(c.overtimeEverySec)} until you end.',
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
/// Tap the figure to type an exact time.
class _LengthCard extends StatefulWidget {
  final SessionConfig config;

  /// Change the length by this many seconds.
  final ValueChanged<int> onStep;
  final VoidCallback onType;
  const _LengthCard({
    required this.config,
    required this.onStep,
    required this.onType,
  });

  @override
  State<_LengthCard> createState() => _LengthCardState();
}

class _LengthCardState extends State<_LengthCard> {
  Timer? _repeat;
  int _ticks = 0;

  /// One step: 5 s under a minute, 1 min above, 5 min while held long.
  int _amount(int dir, {bool big = false}) {
    final base = widget.config.baseSeconds;
    if (base < 60 || (base == 60 && dir < 0)) return 5 * dir;
    if (!big) {
      final off = base % 60; // snap odd seconds to the minute first
      if (off != 0) return dir > 0 ? 60 - off : -off;
      return 60 * dir;
    }
    final off = base % 300;
    if (off != 0) return dir > 0 ? 300 - off : -off;
    return 300 * dir;
  }

  void _step(int dir, {bool big = false}) {
    final next = widget.config.baseSeconds + _amount(dir, big: big);
    if (next < SessionConfig.minSeconds || next > SessionConfig.maxSeconds) {
      return;
    }
    HapticFeedback.selectionClick();
    widget.onStep(next - widget.config.baseSeconds);
  }

  void _hold(int dir) {
    _repeat?.cancel();
    _ticks = 0;
    _repeat = Timer.periodic(const Duration(milliseconds: 110), (_) {
      _ticks++;
      _step(dir, big: _ticks > 12);
    });
  }

  void _release() => _repeat?.cancel();

  @override
  void dispose() {
    _repeat?.cancel();
    super.dispose();
  }

  /// The big figure and its unit.
  static (String, String) _figure(int t) {
    final h = t ~/ 3600, m = (t % 3600) ~/ 60, s = t % 60;
    String two(int v) => v.toString().padLeft(2, '0');
    if (t < 60) return ('$s', 'sec');
    if (h == 0) return s == 0 ? ('$m', 'min') : ('$m:${two(s)}', 'min');
    return s == 0 ? ('$h:${two(m)}', 'h') : ('$h:${two(m)}:${two(s)}', 'h');
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final c = widget.config;
    final (figure, unit) = _figure(c.seconds);
    final soft = p.onBrand.withValues(alpha: 0.82);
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
                child: Semantics(
                  button: !c.hasSections,
                  label: 'Talk length ${durationLabel(c.seconds)}',
                  child: GestureDetector(
                    onTap: c.hasSections ? null : widget.onType,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.bottomLeft,
                            child: Text(
                              figure,
                              style: Type.figure(88, p.onBrand),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Text(unit, style: Type.head(soft)),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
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
    label: d < 0 ? 'Shorter' : 'Longer',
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
      hint: 'Silences calls and messages while the talk runs. Your cues still come through.',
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
              Icon(icon, color: p.link),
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
              flex: math.max(1, sections[i].seconds),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: p.onBrand.withValues(alpha: i.isEven ? 0.22 : 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: LayoutBuilder(
                  builder: (context, box) {
                    final style = Type.small(p.onBrand, w: FontWeight.w700);
                    bool fits(String t) =>
                        (TextPainter(
                          text: TextSpan(text: t, style: style),
                          maxLines: 1,
                          textDirection: TextDirection.ltr,
                        )..layout()).width <=
                        box.maxWidth;
                    // Too narrow for the name: fall back to the length,
                    // then a compact length, then nothing.
                    final len = shortDuration(sections[i].seconds);
                    final tight = len
                        .replaceAll(' min', 'm')
                        .replaceAll(' s', 's')
                        .replaceAll(' ', '');
                    final label = [
                      sections[i].name,
                      len,
                      tight,
                    ].firstWhere(fits, orElse: () => '');
                    return Text(
                      label,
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
  final ValueChanged<int> onSeconds;
  final VoidCallback onType;
  final VoidCallback? onDelete;
  const _SectionRow({
    required this.section,
    required this.onRename,
    required this.onCue,
    required this.onSeconds,
    required this.onType,
    required this.onDelete,
  });

  /// One − / + step: 5 s under a minute, otherwise to the next whole minute.
  int _next(int dir) {
    final t = section.seconds;
    if (t < 60 || (t == 60 && dir < 0)) return t + 5 * dir;
    final off = t % 60;
    if (off != 0) return dir > 0 ? t + 60 - off : t - off;
    return t + 60 * dir;
  }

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
          child: Icon(
            icon,
            size: 20,
            color: onTap == null ? p.grey.withValues(alpha: 0.4) : p.link,
          ),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: onRename,
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Text(
                      section.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Type.head(p.ink),
                    ),
                  ),
                ),
              ),
              btn(
                Icons.remove,
                _next(-1) >= 5 ? () => onSeconds(_next(-1)) : null,
                'Shorter',
              ),
              Semantics(
                button: true,
                label: 'Type the length, ${durationLabel(section.seconds)}',
                child: GestureDetector(
                  onTap: onType,
                  child: Container(
                    width: 62,
                    height: 40,
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(
                          color: p.link.withValues(alpha: 0.6),
                        ),
                      ),
                    ),
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          clockFloor(section.seconds * 1000),
                          style: Type.figure(17, p.ink),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              btn(
                Icons.add,
                _next(1) <= SessionConfig.maxSectionSeconds
                    ? () => onSeconds(_next(1))
                    : null,
                'Longer',
              ),
              const SizedBox(width: 6),
              btn(Icons.close, onDelete, 'Remove section'),
            ],
          ),
          _CueChip(section: section, onTap: onCue),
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
                  style: Type.small(p.link, w: FontWeight.w700),
                ),
              ),
              Icon(Icons.expand_more, size: 18, color: p.link),
            ],
          ),
        ),
      ),
    );
  }
}
