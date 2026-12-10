import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tactus/engine.dart';
import 'package:tactus/screens/onboarding.dart';
import 'package:tactus/screens/appearance.dart';
import 'package:tactus/screens/library.dart';
import 'package:tactus/settings.dart';
import 'package:tactus/screens/session.dart';
import 'package:tactus/screens/setup.dart';
import 'package:tactus/theme.dart';

void main() {
  int elapsed = 0;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('tactus/engine'), (
          call,
        ) async {
          if (call.method == 'state') {
            return {
              'running': true,
              'paused': false,
              'elapsedMs': elapsed,
              'totalMs': 600000,
              'nextCueAtMs': 480000,
              'nextCuePattern': 'headsup',
            };
          }
          return true;
        });
  });

  Future<void> pump(WidgetTester t, Widget w) async {
    t.view.physicalSize = const Size(360 * 3, 640 * 3); // small phone
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(theme: buildTheme(Brightness.light), home: w),
    );
    await t.pump(const Duration(milliseconds: 300));
  }

  test('plan: warnings, checkpoints and clash removal', () {
    const c = SessionConfig(minutes: 10, checkpoint: 5, warnings: {5, 1});
    final ids = c.plan().map((p) => '${p.atMs ~/ 1000}:${p.cue.id}').toList();
    // 5-min checkpoint collides with the 5-min-left warning and is dropped.
    expect(ids, ['0:go', '300:headsup', '540:lastcall', '600:wrap']);
    const h = SessionConfig(minutes: 20, checkpoint: -1, warnings: {30});
    expect(h.plan().map((p) => p.cue.id), ['go', 'pulse', 'wrap']);
  });

  test('sections set the length and add section cues', () {
    const c = SessionConfig(
      checkpoint: 0,
      warnings: {1},
      sections: [Section('A', 3), Section('B', 5), Section('C', 2)],
    );
    expect(c.minutes, 10);
    final ids = c.plan().map((p) => '${p.atMs ~/ 1000}:${p.cue.id}').toList();
    expect(ids, [
      '0:go',
      '180:section',
      '480:section',
      '540:lastcall',
      '600:wrap',
    ]);
    expect(c.sectionAt(200000), 1);
    expect(c.sectionAt(599000), 2);
  });

  test('each section can choose its own vibration', () {
    const c = SessionConfig(
      checkpoint: 0,
      warnings: {},
      sections: [
        Section('A', 3),
        Section('B', 3, cue: 'heartbeat'),
        Section('C', 2, cue: 'silent'),
        Section('D', 2, cue: 'ladder'),
      ],
    );
    final ids = c.plan().map((p) => '${p.atMs ~/ 1000}:${p.cue.id}').toList();
    expect(ids, ['0:go', '180:heartbeat', '480:ladder', '600:wrap']);
    final back = SessionConfig.fromJson(jsonDecode(jsonEncode(c.toJson())));
    expect(back.sections.map((s) => s.cue), [
      'section',
      'heartbeat',
      'silent',
      'ladder',
    ]);
    // Old saved sections without a cue fall back to the default.
    expect(Section.fromJson({'name': 'X', 'minutes': 4}).cue, 'section');
  });

  test('config survives a JSON round trip', () {
    const c = SessionConfig(
      minutes: 7,
      checkpoint: 2,
      warnings: {3, 1},
      overtime: false,
      countIn: 10,
      sections: [Section('Intro', 2), Section('Demo', 5)],
      volumeControl: false,
    );
    final d = SessionConfig.fromJson(
      jsonDecode(jsonEncode(c.toJson())) as Map<String, dynamic>,
    );
    expect(d.toJson(), c.toJson());
  });

  testWidgets('setup renders', (t) async {
    await pump(t, const SetupScreen(initial: SessionConfig()));
    expect(find.text('Tactus'), findsOneWidget);
    await t.tap(find.text('30'));
    await t.pump();
    expect(find.text('Start 30-minute talk'), findsOneWidget);
  });

  testWidgets('onboarding pages render', (t) async {
    await pump(t, const OnboardingScreen());
    for (var i = 0; i < 3; i++) {
      await t.tap(find.byType(TextButton).last);
      await t.pumpAndSettle();
    }
    expect(find.text('Set up my first talk'), findsOneWidget);
  });

  testWidgets('appearance renders and switches colour', (t) async {
    await pump(t, const AppearanceScreen());
    await t.tap(find.text('Forest'));
    await t.pump();
    expect(appSettings.accent.id, 'forest');
    await t.tap(find.text('Dark'));
    await t.pump();
    expect(appSettings.mode, ThemeMode.dark);
  });

  testWidgets('library renders', (t) async {
    await pump(t, const LibraryScreen());
    expect(find.text('Go'), findsOneWidget);
  });

  testWidgets('session renders count-in, running and overtime', (t) async {
    for (final e in [-3000, 125000, 640000]) {
      elapsed = e;
      await pump(t, const SessionScreen(config: SessionConfig()));
      await t.pump(const Duration(milliseconds: 250));
    }
    expect(find.text('Overtime'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });
}
