import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'cues.dart';
import 'engine.dart';
import 'screens/home.dart';
import 'screens/onboarding.dart';
import 'screens/session.dart';
import 'settings.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  final prefs = await SharedPreferences.getInstance();
  await talk.load();
  await cueStyles.load();
  final state = await Engine.state();
  await appSettings.load();
  runApp(
    TactusApp(
      onboarded: prefs.getBool('onboarded') ?? false,
      config: talk.config,
      resume: state.running,
    ),
  );
}

class TactusApp extends StatefulWidget {
  final bool onboarded;
  final SessionConfig config;
  final bool resume;
  const TactusApp({
    super.key,
    required this.onboarded,
    required this.config,
    required this.resume,
  });

  @override
  State<TactusApp> createState() => _TactusAppState();
}

class _TactusAppState extends State<TactusApp> {
  late bool _onboarded = widget.onboarded;
  bool _firstSetup = false;
  final _nav = GlobalKey<NavigatorState>();

  @override
  void initState() {
    super.initState();
    // Re-attach to a session that is still running (app was closed mid-talk).
    if (widget.resume && widget.onboarded) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _nav.currentState?.push(
          MaterialPageRoute(
            builder: (_) => SessionScreen(config: widget.config),
          ),
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appSettings,
      builder: (context, _) => _app(),
    );
  }

  Widget _app() {
    return MaterialApp(
      title: 'Tactus',
      navigatorKey: _nav,
      debugShowCheckedModeBanner: false,
      themeMode: appSettings.mode,
      theme: buildTheme(Brightness.light, appSettings.accent),
      darkTheme: buildTheme(Brightness.dark, appSettings.accent),
      builder: (context, child) {
        final p = context.pal;
        final dark = Theme.of(context).brightness == Brightness.dark;
        final icons = dark ? Brightness.light : Brightness.dark;
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle(
            statusBarColor: p.paper,
            statusBarIconBrightness: icons,
            statusBarBrightness: dark ? Brightness.dark : Brightness.light,
            systemNavigationBarColor: p.paper,
            systemNavigationBarIconBrightness: icons,
          ),
          child: child!,
        );
      },
      home: _onboarded
          ? HomeShell(openSetup: _firstSetup)
          : OnboardingScreen(
              onDone: () => setState(() {
                _onboarded = true;
                _firstSetup = true;
              }),
            ),
    );
  }
}
