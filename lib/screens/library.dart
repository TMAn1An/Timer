import 'package:material_ui/material_ui.dart';

import '../cues.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'onboarding.dart';

class LibraryScreen extends StatelessWidget {
  const LibraryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Scaffold(
      appBar: AppBar(title: Text('Cue library', style: Type.figure(22, p.ink))),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          children: [
            for (final c in allCues) ...[CueRow(c), const Divider()],
            const SizedBox(height: 28),
            Text('Section starts', style: Type.title(p.ink)),
            const SizedBox(height: 4),
            for (final c in sectionCues.where((c) => c.id != 'silent')) ...[
              CueRow(c),
              const Divider(),
            ],
            const SizedBox(height: 28),
            BigButton(
              'Replay the introduction',
              soft: true,
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const OnboardingScreen(replay: true),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
