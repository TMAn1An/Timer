import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'theme.dart';

/// Appearance choices, saved between launches.
class AppSettings extends ChangeNotifier {
  Accent accent = Accent.cobalt;
  ThemeMode mode = ThemeMode.system;

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    accent = Accent.byId(p.getString('accent'));
    mode = ThemeMode.values.firstWhere(
      (m) => m.name == p.getString('themeMode'),
      orElse: () => ThemeMode.system,
    );
  }

  Future<void> setAccent(Accent a) async {
    accent = a;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setString('accent', a.id);
  }

  Future<void> setMode(ThemeMode m) async {
    mode = m;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setString('themeMode', m.name);
  }
}

final appSettings = AppSettings();
