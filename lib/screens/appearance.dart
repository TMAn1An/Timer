import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../engine.dart';
import '../settings.dart';
import '../theme.dart';
import '../widgets/common.dart';

class AppearanceScreen extends StatelessWidget {
  const AppearanceScreen({super.key});

  static const _preview = SessionConfig(
    minutes: 20,
    checkpoint: -1,
    warnings: {5, 1},
  );

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return ListenableBuilder(
      listenable: appSettings,
      builder: (context, _) => Scaffold(
        appBar: AppBar(
          title: Text('Appearance', style: Type.figure(22, p.ink)),
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
            children: [
              _Preview(config: _preview),
              const SizedBox(height: 28),
              const FieldLabel('Mode'),
              Segments<ThemeMode>(
                values: const [
                  ThemeMode.system,
                  ThemeMode.light,
                  ThemeMode.dark,
                ],
                label: (m) => switch (m) {
                  ThemeMode.system => 'System',
                  ThemeMode.light => 'Light',
                  ThemeMode.dark => 'Dark',
                },
                selected: (m) => appSettings.mode == m,
                onTap: appSettings.setMode,
              ),
              const SizedBox(height: 28),
              const FieldLabel(
                'Colour',
                info: 'The main colour of the app and of the live screen while you are on time. Soft themes also warm the background. Red is kept for the last minute and overtime in every theme, so it always means hurry.',
              ),
              _SwatchRow(label: 'Classic', accents: Accent.classic),
              const SizedBox(height: 18),
              _SwatchRow(label: 'Soft', accents: Accent.soft),
              const SizedBox(height: 28),
              const FieldLabel(
                'App icon',
                info: 'Match colour gives the home-screen icon the colour you picked above. The icon shape always follows your launcher. On Android 13 and later, turn on Themed icons in your wallpaper settings and the icon takes on your phone\u2019s colours instead. Some launchers take a few seconds to show a changed icon.',
              ),
              Segments<bool>(
                values: const [false, true],
                label: (v) => v ? 'Match colour' : 'Cobalt',
                selected: (v) => appSettings.matchIcon == v,
                onTap: appSettings.setMatchIcon,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A labelled row of five swatch slots; shorter rows keep the same size.
class _SwatchRow extends StatelessWidget {
  final String label;
  final List<Accent> accents;
  const _SwatchRow({required this.label, required this.accents});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Type.small(p.grey, w: FontWeight.w600)),
        const SizedBox(height: 8),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < 5; i++) ...[
              if (i > 0) const SizedBox(width: 10),
              Expanded(
                child: i < accents.length
                    ? _Swatch(accents[i])
                    : const SizedBox.shrink(),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

/// A miniature live screen in the chosen colour.
class _Preview extends StatelessWidget {
  final SessionConfig config;
  const _Preview({required this.config});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
      decoration: BoxDecoration(
        color: p.brand,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 112,
            child: ClockDial(
              totalMs: config.totalMs,
              elapsedMs: 7 * 60000,
              cues: config.plan(),
              style: DialStyle.field(p.brand),
            ),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Remaining', style: Type.head(Colors.white)),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text('13:00', style: Type.figure(48, Colors.white)),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: p.red,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'Last minute',
                    style: Type.small(Colors.white, w: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  final Accent accent;
  const _Swatch(this.accent);

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final color = dark ? accent.night : accent.day;
    final on = appSettings.accent.id == accent.id;
    return Semantics(
      button: true,
      selected: on,
      label: accent.name,
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          appSettings.setAccent(accent);
        },
        child: Column(
          children: [
            AspectRatio(
              aspectRatio: 1,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                padding: EdgeInsets.all(on ? 4 : 0),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: on ? p.ink : Colors.transparent,
                    width: 2,
                  ),
                ),
                child: Container(
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(on ? 11 : 16),
                  ),
                  child: on
                      ? const Icon(Icons.check, color: Colors.white, size: 22)
                      : null,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              accent.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Type.small(
                on ? p.ink : p.grey,
                w: on ? FontWeight.w700 : FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
