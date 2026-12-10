import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../cues.dart';
import '../engine.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// Four short steps: what it is, feel the cues, a pocket test, stage tips.
class OnboardingScreen extends StatefulWidget {
  final bool replay;
  final VoidCallback? onDone;
  const OnboardingScreen({super.key, this.replay = false, this.onDone});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _pages = PageController();
  int _page = 0;
  final Set<String> _felt = {};

  static const _count = 4;

  Future<void> _finish() async {
    await Engine.stop();
    final p = await SharedPreferences.getInstance();
    await p.setBool('onboarded', true);
    if (!mounted) return;
    if (widget.replay) {
      Navigator.of(context).pop();
    } else {
      widget.onDone?.call();
    }
  }

  void _next() {
    if (_page == _count - 1) {
      _finish();
    } else {
      _pages.nextPage(
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Row(
              children: [
                for (var i = 0; i < _count; i++)
                  Expanded(
                    child: Container(
                      height: 4,
                      margin: EdgeInsets.only(right: i < _count - 1 ? 3 : 0),
                      color: i <= _page ? p.ink : p.rule,
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 8, 0),
              child: Row(
                children: [
                  Text(
                    'Step ${_page + 1} of $_count',
                    style: Type.small(p.grey),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: _finish,
                    style: TextButton.styleFrom(foregroundColor: p.ink),
                    child: const Text('Skip'),
                  ),
                ],
              ),
            ),
            Expanded(
              child: PageView(
                controller: _pages,
                onPageChanged: (i) => setState(() => _page = i),
                children: [
                  const _Intro(),
                  _FeelPage(
                    felt: _felt,
                    onFelt: (id) => setState(() => _felt.add(id)),
                  ),
                  const _PocketTest(),
                  const _Tips(),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: BigButton(
                _page == _count - 1 ? 'Set up my first talk' : 'Continue',
                onPressed: _next,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Page extends StatelessWidget {
  final String title;
  final String body;
  final Widget? child;
  const _Page({required this.title, required this.body, this.child});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      children: [
        Text(title, style: Type.title(p.ink)),
        const SizedBox(height: 12),
        Text(body, style: Type.body(p.grey)),
        if (child != null) ...[const SizedBox(height: 24), child!],
      ],
    );
  }
}

class _Intro extends StatelessWidget {
  const _Intro();

  static const _sample = SessionConfig(
    minutes: 20,
    checkpoint: -1,
    warnings: {5, 1},
  );

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return _Page(
      title: 'Feel your time. Keep your eyes on the room.',
      body: 'Tactus marks the milestones of your talk with vibrations. Your phone stays in your pocket or hand, and you never need to look at a clock.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClockDial(
            totalMs: _sample.totalMs,
            elapsedMs: 7 * 60000,
            cues: _sample.plan(),
          ),
          const SizedBox(height: 12),
          Text(
            'A 20-minute talk, 7 minutes in. Each mark on the rim is a cue you will feel. Red marks mean time is running short.',
            style: Type.small(p.grey),
          ),
        ],
      ),
    );
  }
}

class _FeelPage extends StatelessWidget {
  final Set<String> felt;
  final ValueChanged<String> onFelt;
  const _FeelPage({required this.felt, required this.onFelt});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return _Page(
      title: 'Learn the six cues.',
      body: 'They differ in rhythm, not just strength, so you can tell them apart through fabric. Tap each one.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(height: 4, color: p.ink),
          for (final c in allCues) ...[
            CueRow(c, felt: felt.contains(c.id), onFelt: () => onFelt(c.id)),
            const Divider(),
          ],
          const SizedBox(height: 12),
          Text(
            felt.length == allCues.length
                ? 'You have felt all six.'
                : '${felt.length} of ${allCues.length} felt.',
            style: Type.small(p.grey),
          ),
        ],
      ),
    );
  }
}

/// A compressed 30-second talk so the user feels the cues in sequence.
class _PocketTest extends StatefulWidget {
  const _PocketTest();

  @override
  State<_PocketTest> createState() => _PocketTestState();
}

class _PocketTestState extends State<_PocketTest> {
  static const _total = 30000;
  static const _plan = [
    PlannedCue(0, cueGo),
    PlannedCue(8000, cuePulse),
    PlannedCue(15000, cueHeadsUp),
    PlannedCue(22000, cueLastCall),
    PlannedCue(_total, cueWrap),
  ];
  Timer? _poll;
  EngineState _s = const EngineState();
  bool _active = false;

  Future<void> _run() async {
    await Engine.start(totalMs: _total, cues: _plan, countInMs: 3000);
    setState(() => _active = true);
    _poll?.cancel();
    _poll = Timer.periodic(const Duration(milliseconds: 150), (_) async {
      final s = await Engine.state();
      if (!mounted) return;
      if (s.elapsedMs > _total + 2500) {
        await Engine.stop();
        _poll?.cancel();
        setState(() => _active = false);
        return;
      }
      setState(() => _s = s);
    });
  }

  Future<void> _cancel() async {
    _poll?.cancel();
    await Engine.stop();
    setState(() => _active = false);
  }

  @override
  void dispose() {
    _poll?.cancel();
    if (_active) Engine.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final elapsed = _active ? _s.elapsedMs : 0;
    return _Page(
      title: 'Try it in your pocket.',
      body: 'A 30-second practice talk. Put the phone where it will be on stage and notice each cue as it arrives.',
      child: Column(
        children: [
          Center(
            child: SizedBox(
              width: 220,
              child: ClockDial(
                totalMs: _total,
                elapsedMs: elapsed,
                cues: _plan,
                center: _active && elapsed < 0
                    ? Text(
                        '${(-elapsed + 999) ~/ 1000}',
                        style: Type.figure(56, p.ink),
                      )
                    : null,
              ),
            ),
          ),
          const SizedBox(height: 20),
          CueSheet(cues: _plan, highlightUpToMs: _active ? elapsed : -1),
          const SizedBox(height: 20),
          BigButton(
            _active ? 'Stop the practice' : 'Start the practice talk',
            outlined: true,
            onPressed: _active ? _cancel : _run,
          ),
        ],
      ),
    );
  }
}

class _Tips extends StatelessWidget {
  const _Tips();

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    Widget tip(String t, String b) => Container(
      padding: const EdgeInsets.symmetric(vertical: 16),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: p.rule)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t, style: Type.head(p.ink)),
          const SizedBox(height: 4),
          Text(b, style: Type.body(p.grey)),
        ],
      ),
    );
    return _Page(
      title: 'Before you present.',
      body: 'Three things that make it work every time.',
      child: Column(
        children: [
          tip(
            'Allow the notification',
            'It keeps the timer running while the screen is off, and puts a countdown on your lock screen.',
          ),
          tip(
            'Silent mode is fine',
            'Cues are sent as alarm vibrations, so they come through when the phone is muted.',
          ),
          tip(
            'Keep it against you',
            'A front pocket or your hand works best. A loose jacket or a bag softens the cues.',
          ),
          Container(height: 1, color: p.rule),
          const SizedBox(height: 20),
          BigButton(
            'Allow notifications',
            outlined: true,
            onPressed: Engine.requestNotifications,
          ),
        ],
      ),
    );
  }
}
