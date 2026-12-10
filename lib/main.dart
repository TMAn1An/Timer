import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'engine.dart';
import 'screens/onboarding.dart';
import 'screens/session.dart';
import 'screens/setup.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: T.bg,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: T.bg,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );
  final prefs = await SharedPreferences.getInstance();
  final config = await SessionConfig.load();
  final state = await Engine.state();
  runApp(
    TactusApp(
      onboarded: prefs.getBool('onboarded') ?? false,
      config: config,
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
    return MaterialApp(
      title: 'Tactus',
      navigatorKey: _nav,
      debugShowCheckedModeBanner: false,
      theme: T.theme(),
      home: _onboarded
          ? SetupScreen(initial: widget.config)
          : OnboardingScreen(onDone: () => setState(() => _onboarded = true)),
    );
  }
}
