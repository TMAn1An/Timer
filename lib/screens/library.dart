import 'package:material_ui/material_ui.dart';

import '../cues.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'onboarding.dart';

class LibraryScreen extends StatelessWidget {
  const LibraryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Cue library')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          children: [
            const Text(
              'Every cue has its own rhythm. Tap one to feel it. Cues vibrate even in silent mode.',
              style: TextStyle(color: T.muted, fontSize: 15, height: 1.4),
            ),
            const SizedBox(height: 8),
            for (final c in allCues) ...[CueTile(c), const Divider(height: 1)],
            const SizedBox(height: 24),
            BigButton(
              'Replay the intro',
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
