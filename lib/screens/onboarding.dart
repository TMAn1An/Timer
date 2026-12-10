import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../cues.dart';
import '../engine.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// Four short pages: what it is, feel the cues, a pocket test, stage tips.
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
    final nextLabel = switch (_page) {
      0 => 'Show me',
      1 => _felt.length >= 3 ? 'Next' : 'Next',
      2 => 'Next',
      _ => 'Get started',
    };
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 12, 0),
              child: Row(
                children: [
                  for (var i = 0; i < _count; i++)
                    Expanded(
                      child: Container(
                        height: 4,
                        margin: const EdgeInsets.only(right: 6),
                        decoration: BoxDecoration(
                          color: i <= _page ? T.accent : T.line,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                  TextButton(
                    onPressed: _finish,
                    child: const Text('Skip', style: TextStyle(color: T.muted)),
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
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
              child: BigButton(nextLabel, onPressed: _next),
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
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 40, 24, 24),
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 38,
            height: 1.05,
            fontWeight: FontWeight.w800,
            letterSpacing: -1,
          ),
        ),
        const SizedBox(height: 16),
        Text(
          body,
          style: const TextStyle(color: T.muted, fontSize: 17, height: 1.45),
        ),
        if (child != null) ...[const SizedBox(height: 28), child!],
      ],
    );
  }
}

class _Intro extends StatelessWidget {
  const _Intro();

  @override
  Widget build(BuildContext context) {
    return _Page(
      title: 'Feel your time.\nKeep your eyes\non the room.',
      body: 'Tactus taps out the milestones of your talk as vibrations. Your phone stays in your pocket or palm. You never have to look at a clock.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final c in [cueGo, cuePulse, cueHeadsUp, cueLastCall, cueWrap])
            Padding(
              padding: const EdgeInsets.only(bottom: 18),
              child: Row(
                children: [
                  SizedBox(
                    width: 110,
                    child: Text(
                      c.name,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  Rhythm(c, color: T.accent, height: 12),
                ],
              ),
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
    return _Page(
      title: 'Learn the\nlanguage.',
      body: 'Each cue has its own rhythm, so you can tell them apart without thinking. Tap each one and feel it.',
      child: Column(
        children: [
          for (final c in allCues) ...[
            CueTile(c, felt: felt.contains(c.id), onFelt: () => onFelt(c.id)),
            const Divider(height: 1),
          ],
          const SizedBox(height: 12),
          Text(
            '${felt.length} of ${allCues.length} felt',
            style: TextStyle(
              color: felt.length == allCues.length ? T.accent : T.muted,
            ),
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
    PlannedCue? last;
    for (final p in _plan) {
      if (_s.elapsedMs >= p.atMs) last = p;
    }
    final status = !_active
        ? null
        : _s.elapsedMs < 0
        ? 'Pocket it now… ${(-_s.elapsedMs + 999) ~/ 1000}'
        : 'Just felt: ${last?.cue.name ?? '-'}';

    return _Page(
      title: 'Try it in\nyour pocket.',
      body: 'Run a 30-second demo talk. Put the phone where it will be on stage and notice each cue as it arrives. You can lock the screen.',
      child: Column(
        children: [
          CueTimeline(
            cues: _plan,
            totalMs: _total,
            progress: _active ? (_s.elapsedMs / _total).clamp(0.0, 1.0) : 0,
          ),
          const SizedBox(height: 10),
          for (final p in _plan)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  SizedBox(
                    width: 44,
                    child: Text(
                      '${p.atMs ~/ 1000}s',
                      style: const TextStyle(
                        color: T.muted,
                        fontFeatures: T.tabular,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      p.cue.name,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: _active && _s.elapsedMs >= p.atMs
                            ? T.accent
                            : T.text,
                      ),
                    ),
                  ),
                  Rhythm(p.cue, height: 8, width: 90),
                ],
              ),
            ),
          const SizedBox(height: 20),
          SizedBox(
            height: 24,
            child: status == null
                ? null
                : Text(
                    status,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
          ),
          const SizedBox(height: 12),
          BigButton(
            _active ? 'Stop demo' : 'Run 30-second demo',
            outlined: true,
            icon: _active ? Icons.stop : Icons.play_arrow_rounded,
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
    Widget tip(IconData i, String t, String b) => Padding(
      padding: const EdgeInsets.only(bottom: 22),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(i, color: T.accent),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  t,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  b,
                  style: const TextStyle(
                    color: T.muted,
                    fontSize: 14.5,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    return _Page(
      title: 'Before you\ngo on stage.',
      body: 'Three things that make it work every time.',
      child: Column(
        children: [
          tip(
            Icons.notifications_none,
            'Allow the notification',
            'It keeps the timer alive while the screen is off and shows a live countdown on your lock screen.',
          ),
          tip(
            Icons.do_not_disturb_on_outlined,
            'Silent mode is fine',
            'Cues are sent as alarm vibrations, so they still come through when your phone is muted.',
          ),
          tip(
            Icons.back_hand_outlined,
            'Keep it against you',
            'A front pocket or your palm works best. A bag or jacket hanging loose will soften the cues.',
          ),
          const SizedBox(height: 4),
          BigButton(
            'Allow notifications',
            outlined: true,
            icon: Icons.notifications_active_outlined,
            onPressed: Engine.requestNotifications,
          ),
        ],
      ),
    );
  }
}
