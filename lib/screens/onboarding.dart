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
                      margin: EdgeInsets.only(right: i < _count - 1 ? 4 : 0),
                      color: i <= _page ? p.brand : p.tint,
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
  final Widget? hero;
  final Widget? child;
  const _Page({required this.title, required this.body, this.hero, this.child});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Type.title(p.ink)),
              const SizedBox(height: 10),
              Text(body, style: Type.body(p.grey)),
            ],
          ),
        ),
        if (hero != null) ...[
          const SizedBox(height: 24),
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 20),
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: p.brand,
              borderRadius: BorderRadius.circular(20),
            ),
            child: hero,
          ),
        ],
        if (child != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
            child: child,
          ),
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
    return _Page(
      title: 'Feel your time. Keep your eyes on the room.',
      body: 'Your talk\u2019s milestones arrive as vibrations. One turn of this dial is one talk.',
      hero: ClockDial(
        totalMs: _sample.totalMs,
        elapsedMs: 7 * 60000,
        cues: _sample.plan(),
        style: DialStyle.field(context.pal.brand),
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
    return _Page(
      title: 'Learn the six cues.',
      body: 'Tap Feel on each one.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final c in allCues) ...[
            CueRow(c, felt: felt.contains(c.id), onFelt: () => onFelt(c.id)),
            const Divider(),
          ],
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
      body: 'A 30-second practice talk. Phone in pocket.',
      hero: Center(
        child: SizedBox(
          width: 200,
          child: ClockDial(
            totalMs: _total,
            elapsedMs: elapsed,
            cues: _plan,
            style: DialStyle.field(p.brand),
            center: _active && elapsed < 0
                ? Text(
                    '${(-elapsed + 999) ~/ 1000}',
                    style: Type.figure(56, Colors.white),
                  )
                : null,
          ),
        ),
      ),
      child: Column(
        children: [
          CueSheet(cues: _plan, highlightUpToMs: _active ? elapsed : -1),
          const SizedBox(height: 20),
          BigButton(
            _active ? 'Stop the practice' : 'Start the practice talk',
            soft: _active,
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
    Widget tip(IconData icon, String t, String b) => Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(16, 8, 6, 8),
      decoration: BoxDecoration(
        color: p.tint,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(icon, color: p.brand, size: 22),
          const SizedBox(width: 14),
          Expanded(child: Text(t, style: Type.head(p.ink))),
          InfoDot(t, b),
        ],
      ),
    );
    return _Page(
      title: 'Before you present.',
      body: 'Three things that make it reliable.',
      child: Column(
        children: [
          tip(
            Icons.notifications_active_outlined,
            'Allow the notification',
            'It keeps the timer running while the screen is off, and puts a countdown on your lock screen.',
          ),
          tip(
            Icons.volume_off_outlined,
            'Silent mode is fine',
            'Cues are sent as alarm vibrations, so they come through when the phone is muted.',
          ),
          tip(
            Icons.back_hand_outlined,
            'Keep the phone against you',
            'A front pocket or your hand works best. A loose jacket or a bag softens the cues.',
          ),
          const SizedBox(height: 14),
          BigButton(
            'Allow notifications',
            soft: true,
            onPressed: Engine.requestNotifications,
          ),
        ],
      ),
    );
  }
}
