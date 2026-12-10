import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'engine.dart';
import 'theme.dart';

/// Appearance choices, saved between launches.
class AppSettings extends ChangeNotifier {
  Accent accent = Accent.cobalt;
  ThemeMode mode = ThemeMode.system;

  /// Whether the home-screen icon follows the chosen colour.
  bool matchIcon = true;

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    accent = Accent.byId(p.getString('accent'));
    mode = ThemeMode.values.firstWhere(
      (m) => m.name == p.getString('themeMode'),
      orElse: () => ThemeMode.system,
    );
    matchIcon = p.getBool('matchIcon') ?? true;
  }

  Future<void> _applyIcon() async {
    try {
      await Engine.setIcon(matchIcon ? accent.id : Accent.cobalt.id);
    } catch (_) {
      // Not available (e.g. in tests); the in-app theme still applies.
    }
  }

  Future<void> setMatchIcon(bool v) async {
    matchIcon = v;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setBool('matchIcon', v);
    await _applyIcon();
  }

  Future<void> setAccent(Accent a) async {
    accent = a;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setString('accent', a.id);
    if (matchIcon) await _applyIcon();
  }

  Future<void> setMode(ThemeMode m) async {
    mode = m;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setString('themeMode', m.name);
  }
}

final appSettings = AppSettings();
