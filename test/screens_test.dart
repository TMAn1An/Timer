import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tactus/cues.dart';
import 'package:tactus/engine.dart';
import 'package:tactus/screens/home.dart';
import 'package:tactus/screens/onboarding.dart';
import 'package:tactus/screens/appearance.dart';
import 'package:tactus/screens/library.dart';
import 'package:tactus/settings.dart';
import 'package:tactus/screens/session.dart';
import 'package:tactus/screens/setup.dart';
import 'package:tactus/theme.dart';

void main() {
  int elapsed = 0;
  final calls = <MethodCall>[];
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    calls.clear();
    talk.config = const SessionConfig();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('tactus/engine'), (
          call,
        ) async {
          calls.add(call);
          if (call.method == 'permissions') {
            return {'notifications': true, 'battery': true, 'dnd': true};
          }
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
      overtimeEverySec: 120,
      countIn: 10,
      sections: [Section('Intro', 2), Section('Demo', 5)],
      volumeControl: false,
      dnd: true,
    );
    final d = SessionConfig.fromJson(
      jsonDecode(jsonEncode(c.toJson())) as Map<String, dynamic>,
    );
    expect(d.toJson(), c.toJson());
  });

  test('old saved overtime on/off still loads', () {
    expect(SessionConfig.fromJson({'overtime': false}).overtimeEverySec, 0);
    expect(SessionConfig.fromJson({'overtime': true}).overtimeEverySec, 30);
    expect(SessionConfig.fromJson({}).overtimeEverySec, 30);
  });

  test('long talks, custom warnings and checkpoints', () {
    const c = SessionConfig(minutes: 150, checkpoint: 25, warnings: {30, 15});
    final ids = c.plan().map((p) => '${p.atMs ~/ 60000}:${p.cue.id}').toList();
    expect(ids, [
      '0:go',
      '25:pulse',
      '50:pulse',
      '75:pulse',
      '100:pulse',
      '120:headsup',
      '125:pulse',
      '135:headsup',
      '150:wrap',
    ]);
    expect(minutesLabel(150), '2 h 30 min');
    expect(minutesLabel(45), '45 min');
    expect(minutesLabel(120), '2 h');
    expect(c.copyWith(minutes: 9999).minutes, SessionConfig.maxMinutes);
  });

  test('cue styles: repeat, strength and custom rhythms', () {
    const s = CueStyle(shape: 'pulse', strength: 0, repeat: 2);
    expect(s.segments, [0, 80, 160, 80, 350, 80, 160, 80]);
    expect(s.amplitude, strengthAmps[0]);
    const custom = CueStyle(shape: 'custom', custom: [0, 100, 50, 300]);
    expect(custom.segments, [0, 100, 50, 300]);
    final back = CueStyle.fromJson(
      jsonDecode(jsonEncode(custom.toJson())) as Map<String, dynamic>,
      CueStyle.defaultFor('go'),
    );
    expect(back, custom);
    // An unknown rhythm falls back to the default.
    expect(
      CueStyle.fromJson({'shape': 'nope'}, CueStyle.defaultFor('go')).shape,
      'go',
    );
  });

  test('custom cue styles are sent to the engine', () async {
    await cueStyles.set('pulse', const CueStyle(shape: 'wave', repeat: 1));
    final defs = cueStyles.patternDefs();
    expect((defs['pulse'] as Map)['timings'], shapeById('wave')!.segments);
    expect(defs.containsKey('silent'), isFalse);
    await cueStyles.resetAll();
    expect(cueStyles.anyChanged, isFalse);
  });

  test('volume control and DND reach the engine', () async {
    await Engine.startSession(
      const SessionConfig(volumeControl: true, dnd: true),
    );
    final start = calls.firstWhere((c) => c.method == 'start');
    expect(start.arguments['volumeControl'], isTrue);
    expect(start.arguments['dnd'], isTrue);
    expect(start.arguments['patterns'], isA<String>());
  });

  testWidgets('home shell: tabs and talk overview', (t) async {
    await pump(t, const HomeShell());
    expect(find.text('Your talk'), findsOneWidget);
    expect(find.text('Start 10 min talk'), findsOneWidget);
    await t.tap(find.text('Presets'));
    await t.pumpAndSettle();
    expect(find.text('Save current setup'), findsOneWidget);
    await t.tap(find.text('Lightning talk'));
    await t.pumpAndSettle();
    expect(talk.config.minutes, 5);
    expect(find.text('Start 5 min talk'), findsOneWidget);
    await t.tap(find.text('Cues').last);
    await t.pumpAndSettle();
    expect(find.text('Checkpoint'), findsOneWidget);
    await t.tap(find.text('Settings').last);
    await t.pumpAndSettle();
    expect(find.text('Reliability'), findsOneWidget);
  });

  testWidgets('guided setup walks through every step', (t) async {
    await pump(t, const SetupFlow());
    expect(find.text('How long is your talk?'), findsOneWidget);
    await t.tap(find.text('30'));
    await t.pump();
    expect(talk.config.minutes, 30);
    await t.tap(find.text('Next: During the talk'));
    await t.pumpAndSettle();
    expect(find.text('Checkpoints'), findsOneWidget);
    await t.tap(find.text('10 min').first);
    await t.pump();
    expect(talk.config.checkpoint, 10);
    await t.tap(find.text('Next: Start and finish'));
    await t.pumpAndSettle();
    expect(find.text('Count-in'), findsOneWidget);
    await t.tap(find.text('Next: Review'));
    await t.pumpAndSettle();
    expect(find.text('Start 30 min talk'), findsOneWidget);
  });

  testWidgets('cue editor changes a cue', (t) async {
    await pump(t, const CueEditor(cue: cuePulse));
    await t.tap(find.text('3 times'));
    await t.pump();
    expect(cueStyles.styleFor('pulse').repeat, 3);
    expect(find.text('Reset'), findsOneWidget);
    await cueStyles.resetAll();
  });

  testWidgets('onboarding pages render', (t) async {
    await pump(t, const OnboardingScreen());
    for (var i = 0; i < 3; i++) {
      await t.tap(find.text('Continue'));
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
    await pump(t, const CuesScreen(standalone: true));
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
