import 'package:material_ui/material_ui.dart';

/// Tactus palette: pure black, white type, one signal colour.
/// No gradients, no shadows, no decoration that does not carry meaning.
class T {
  static const bg = Color(0xFF000000);
  static const surface = Color(0xFF121212);
  static const line = Color(0xFF2B2B2B);
  static const text = Color(0xFFFFFFFF);
  static const muted = Color(0xFF9B9B9B);
  static const accent = Color(0xFFD4FF3A); // "signal" volt
  static const onAccent = Color(0xFF000000);
  static const danger = Color(0xFFFF5A4E);

  static const tabular = [FontFeature.tabularFigures()];

  static ThemeData theme() {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: bg,
      colorScheme: const ColorScheme.dark(
        surface: bg,
        primary: accent,
        onPrimary: onAccent,
        secondary: accent,
        onSecondary: onAccent,
        error: danger,
        onSurface: text,
        outline: line,
      ),
      splashFactory: InkSparkle.splashFactory,
    );
    return base.copyWith(
      appBarTheme: const AppBarTheme(
        backgroundColor: bg,
        surfaceTintColor: bg,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      dividerColor: line,
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? onAccent : muted,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? accent : surface,
        ),
        trackOutlineColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? accent : line,
        ),
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: surface,
        contentTextStyle: TextStyle(color: text),
        behavior: SnackBarBehavior.floating,
      ),
      textTheme: base.textTheme.apply(bodyColor: text, displayColor: text),
    );
  }
}
