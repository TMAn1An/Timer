import 'package:material_ui/material_ui.dart';

import '../engine.dart';
import '../settings.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'appearance.dart';
import 'library.dart';
import 'onboarding.dart';
import 'presets.dart';
import 'session.dart';
import 'setup.dart';

/// The app's main frame: four tabs on a bottom navigation bar.
class HomeShell extends StatefulWidget {
  /// Open the guided setup straight away (after the first-run guide).
  final bool openSetup;
  const HomeShell({super.key, this.openSetup = false});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    if (widget.openSetup) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => const SetupFlow()));
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Scaffold(
      body: IndexedStack(
        index: _tab,
        children: [
          const TalkTab(),
          PresetsTab(onLoaded: () => setState(() => _tab = 0)),
          const CuesScreen(),
          const SettingsTab(),
        ],
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: p.rule)),
        ),
        child: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (i) => setState(() => _tab = i),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.timer_outlined),
              selectedIcon: Icon(Icons.timer),
              label: 'Talk',
            ),
            NavigationDestination(
              icon: Icon(Icons.bookmarks_outlined),
              selectedIcon: Icon(Icons.bookmarks),
              label: 'Presets',
            ),
            NavigationDestination(
              icon: Icon(Icons.vibration),
              label: 'Cues',
            ),
            NavigationDestination(
              icon: Icon(Icons.settings_outlined),
              selectedIcon: Icon(Icons.settings),
              label: 'Settings',
            ),
          ],
        ),
      ),
    );
  }
}

/// The next talk at a glance: one card per setup step, and Start.
class TalkTab extends StatelessWidget {
  const TalkTab({super.key});

  void _open(BuildContext context, SetupStep step) => Navigator.of(
    context,
  ).push(MaterialPageRoute(builder: (_) => SetupFlow(start: step)));

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return ListenableBuilder(
      listenable: talk,
      builder: (context, _) {
        final c = talk.config;
        final plan = c.plan();
        final soft = p.onBrand.withValues(alpha: 0.78);
        return Column(
          children: [
            Expanded(
              child: CustomScrollView(
                slivers: [
                  TabHeader(
                    'Your talk',
                    trailing: TextButton.icon(
                      onPressed: () => _open(context, SetupStep.length),
                      icon: const Icon(Icons.auto_fix_high_outlined, size: 18),
                      label: const Text('Guided setup'),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                    sliver: SliverList.list(
                      children: [
                        // The talk at a glance; tap to change the length.
                        Material(
                          color: p.brand,
                          borderRadius: BorderRadius.circular(20),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(20),
                            onTap: () => _open(context, SetupStep.length),
                            child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Length',
                                          style: Type.head(soft),
                                        ),
                                        const SizedBox(height: 6),
                                        FittedBox(
                                          fit: BoxFit.scaleDown,
                                          alignment: Alignment.centerLeft,
                                          child: Text(
                                            minutesLabel(c.minutes),
                                            style: Type.figure(
                                              44,
                                              p.onBrand,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 10),
                                        Text(
                                          '${plan.length} cues'
                                          '${c.hasSections ? ' · ${c.sections.length} sections' : ''}',
                                          style: Type.small(
                                            soft,
                                            w: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 16),
                                  SizedBox(
                                    width: 104,
                                    child: ClockDial(
                                      totalMs: c.totalMs,
                                      elapsedMs: 0,
                                      cues: plan,
                                      style: DialStyle.field(p.brand),
                                      sectionStarts: c.sectionStarts,
                                      hand: false,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),
                        _StepCard(
                          n: 1,
                          title: 'Length and sections',
                          summary: c.hasSections
                              ? c.sections
                                    .map((s) => '${s.name} ${s.minutes}m')
                                    .join(' · ')
                              : '${minutesLabel(c.minutes)}, no sections',
                          onTap: () => _open(context, SetupStep.length),
                        ),
                        _StepCard(
                          n: 2,
                          title: 'During the talk',
                          summary: _duringSummary(c),
                          onTap: () => _open(context, SetupStep.cues),
                        ),
                        _StepCard(
                          n: 3,
                          title: 'Start and finish',
                          summary: _endsSummary(c),
                          onTap: () => _open(context, SetupStep.ends),
                        ),
                        _StepCard(
                          n: 4,
                          title: 'Review the cue sheet',
                          summary: 'Every vibration, in order',
                          onTap: () => _open(context, SetupStep.review),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
              decoration: BoxDecoration(
                color: p.paper,
                border: Border(top: BorderSide(color: p.rule)),
              ),
              child: BigButton(
                'Start ${minutesLabel(c.minutes)} talk',
                onPressed: () => startTalk(context, c),
              ),
            ),
          ],
        );
      },
    );
  }

  static String _duringSummary(SessionConfig c) {
    final cp = switch (c.checkpoint) {
      0 => 'No checkpoints',
      -1 => 'Checkpoint at half',
      _ => 'Checkpoint every ${c.checkpoint} min',
    };
    final w = c.activeWarnings;
    final warn = w.isEmpty
        ? 'no warnings'
        : 'warnings at ${w.join(', ')} min left';
    return '$cp · $warn';
  }

  static String _endsSummary(SessionConfig c) {
    final parts = <String>[
      c.countIn == 0 ? 'No count-in' : '${c.countIn} s count-in',
      c.overtime
          ? 'overtime every ${c.overtimeEverySec < 60 ? '${c.overtimeEverySec} s' : '${c.overtimeEverySec ~/ 60} min'}'
          : 'no overtime nudges',
      if (c.volumeControl) 'volume buttons',
      if (c.dnd) 'Do Not Disturb',
    ];
    return parts.join(' · ');
  }
}

class _StepCard extends StatelessWidget {
  final int n;
  final String title;
  final String summary;
  final VoidCallback onTap;
  const _StepCard({
    required this.n,
    required this.title,
    required this.summary,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: p.tint,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 10, 14),
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: p.paper,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text('$n', style: Type.figure(15, p.brand)),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: Type.head(p.ink)),
                      const SizedBox(height: 2),
                      Text(
                        summary,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Type.small(p.grey),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right, color: p.grey),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Reliability checks, appearance and help.
class SettingsTab extends StatelessWidget {
  const SettingsTab({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    Widget heading(String t, [String? hint]) => Padding(
      padding: const EdgeInsets.only(top: 26, bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t, style: Type.head(p.ink).copyWith(fontSize: 19)),
          if (hint != null) ...[
            const SizedBox(height: 2),
            Text(hint, style: Type.small(p.grey)),
          ],
        ],
      ),
    );
    Widget howTo(IconData icon, String text) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: p.brand),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: Type.body(p.ink))),
        ],
      ),
    );
    return CustomScrollView(
      slivers: [
        const TabHeader('Settings'),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
          sliver: SliverList.list(
            children: [
              heading(
                'Reliability',
                'So the timer keeps going with the phone locked in a pocket.',
              ),
              const PermissionList(),
              heading('Appearance'),
              ListenableBuilder(
                listenable: appSettings,
                builder: (context, _) => _NavRow(
                  icon: Icons.palette_outlined,
                  title: 'Colour and mode',
                  summary:
                      '${appSettings.accent.name} · ${switch (appSettings.mode) {
                        ThemeMode.system => 'Follows the phone',
                        ThemeMode.light => 'Light',
                        ThemeMode.dark => 'Dark',
                      }}',
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const AppearanceScreen()),
                  ),
                ),
              ),
              heading('During a talk'),
              howTo(
                Icons.lock_outline,
                'Lock the screen and pocket the phone. The timer keeps running.',
              ),
              howTo(
                Icons.volume_down_outlined,
                'Press a volume button twice quickly to pause or resume.',
              ),
              howTo(
                Icons.notifications_none,
                'Pause and resume from the notification too.',
              ),
              howTo(
                Icons.touch_app_outlined,
                'To end, press and hold the end button.',
              ),
              heading('Help'),
              _NavRow(
                icon: Icons.school_outlined,
                title: 'Replay the introduction',
                summary: 'Feel the cues and try a 30-second practice talk',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const OnboardingScreen(replay: true),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Center(
                child: Text('Tactus 1.9.0', style: Type.small(p.grey)),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _NavRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String summary;
  final VoidCallback onTap;
  const _NavRow({
    required this.icon,
    required this.title,
    required this.summary,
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
                    Text(summary, style: Type.small(p.grey)),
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
