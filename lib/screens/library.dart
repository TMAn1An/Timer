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
            Text(
              'Each cue has its own rhythm. Tap one to feel it. Cues come through in silent mode.',
              style: Type.body(p.grey),
            ),
            const SizedBox(height: 12),
            Container(height: 4, color: p.ink),
            for (final c in allCues) ...[CueRow(c), const Divider()],
            const SizedBox(height: 28),
            BigButton(
              'Replay the introduction',
              outlined: true,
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
