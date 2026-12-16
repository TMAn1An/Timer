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
    const c = SessionConfig(seconds: 600, checkpoint: 300, warnings: {300, 60});
    final ids = c.plan().map((p) => '${p.atMs ~/ 1000}:${p.cue.id}').toList();
    // 5-min checkpoint collides with the 5-min-left warning and is dropped.
    expect(ids, ['0:go', '300:headsup', '540:lastcall', '600:wrap']);
    const h = SessionConfig(seconds: 1200, checkpoint: -1, warnings: {1800});
    expect(h.plan().map((p) => p.cue.id), ['go', 'pulse', 'wrap']);
  });

  test('sections set the length and add section cues', () {
    const c = SessionConfig(
      checkpoint: 0,
      warnings: {60},
      sections: [Section('A', 180), Section('B', 300), Section('C', 120)],
    );
    expect(c.seconds, 600);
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
        Section('A', 180),
        Section('B', 180, cue: 'heartbeat'),
        Section('C', 120, cue: 'silent'),
        Section('D', 120, cue: 'ladder'),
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
    // ...and their minutes become seconds.
    expect(Section.fromJson({'name': 'X', 'minutes': 4}).seconds, 240);
  });

  test('config survives a JSON round trip', () {
    const c = SessionConfig(
      seconds: 425,
      checkpoint: 90,
      warnings: {180, 45},
      overtimeEverySec: 120,
      countIn: 10,
      sections: [Section('Intro', 75), Section('Demo', 300)],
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

  test('settings saved in minutes (1.9 and earlier) load as seconds', () {
    final c = SessionConfig.fromJson({
      'minutes': 20,
      'checkpoint': 5,
      'warnings': [5, 1],
      'sections': [
        {'name': 'A', 'minutes': 8},
      ],
    });
    expect(c.baseSeconds, 1200);
    expect(c.checkpoint, 300);
    expect(c.warnings, {300, 60});
    expect(c.sections.single.seconds, 480);
    expect(
      SessionConfig.fromJson({'minutes': 20, 'checkpoint': -1}).checkpoint,
      -1,
    );
  });

  test('seconds: short talks, 30 s warnings and second-level lengths', () {
    const c = SessionConfig(seconds: 150, checkpoint: 30, warnings: {60, 30});
    final ids = c.plan().map((p) => '${p.atMs ~/ 1000}:${p.cue.id}').toList();
    expect(ids, [
      '0:go',
      '30:pulse',
      '60:pulse',
      '90:lastcall',
      '120:headsup',
      '150:wrap',
    ]);
    expect(durationLabel(150), '2 min 30 s');
    expect(durationLabel(45), '45 s');
    expect(durationLabel(5400), '1 h 30 min');
    expect(shortDuration(30), '30 s');
    expect(shortDuration(300), '5 min');
    expect(shortDuration(150), '2:30');
    expect(shortDuration(5400), '1h 30');
    expect(
      const SessionConfig(seconds: 150).copyWith(seconds: 1).seconds,
      SessionConfig.minSeconds,
    );
  });

  test('every theme keeps text readable (WCAG 4.5:1)', () {
    for (final b in Brightness.values) {
      for (final a in Accent.all) {
        final p = palFor(b, a);
        final where = '${a.name} ${b.name}';
        for (final bg in [p.paper, p.tint, p.raised]) {
          expect(contrast(p.ink, bg), greaterThanOrEqualTo(4.5), reason: where);
          expect(
            contrast(p.grey, bg),
            greaterThanOrEqualTo(4.5),
            reason: where,
          );
          expect(
            contrast(p.link, bg),
            greaterThanOrEqualTo(4.5),
            reason: where,
          );
        }
        expect(
          contrast(p.onBrand, p.brand),
          greaterThanOrEqualTo(4.5),
          reason: where,
        );
      }
    }
  });

  test('long talks, custom warnings and checkpoints', () {
    const c = SessionConfig(
      seconds: 9000,
      checkpoint: 1500,
      warnings: {1800, 900},
    );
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
    expect(durationLabel(9000), '2 h 30 min');
    expect(durationLabel(7200), '2 h');
    expect(c.copyWith(seconds: 99999).seconds, SessionConfig.maxSeconds);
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
    expect(talk.config.seconds, 300);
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
    await t.tap(find.text('30 min'));
    await t.pump();
    expect(talk.config.seconds, 1800);
    await t.tap(find.text('Next: During the talk'));
    await t.pumpAndSettle();
    expect(find.text('Checkpoints'), findsOneWidget);
    await t.tap(find.text('10 min').first);
    await t.pump();
    expect(talk.config.checkpoint, 600);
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
