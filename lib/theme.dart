import 'package:material_ui/material_ui.dart';

/// Tactus look: a station timetable. White paper, black type, and signal red
/// used only for time pressure. Square corners, rules instead of boxes.
@immutable
class Pal extends ThemeExtension<Pal> {
  final Color paper;
  final Color ink;
  final Color grey; // secondary text
  final Color rule; // hairlines and inactive outlines
  final Color tint; // faint fill for the clock face / pressed states
  final Color red;
  final Color onInk; // text on a solid ink fill

  const Pal({
    required this.paper,
    required this.ink,
    required this.grey,
    required this.rule,
    required this.tint,
    required this.red,
    required this.onInk,
  });

  static const day = Pal(
    paper: Color(0xFFFFFFFF),
    ink: Color(0xFF111111),
    grey: Color(0xFF6B6B6B),
    rule: Color(0xFFD4D4D4),
    tint: Color(0xFFEDEDED),
    red: Color(0xFFE4002B),
    onInk: Color(0xFFFFFFFF),
  );

  static const night = Pal(
    paper: Color(0xFF0E0E0E),
    ink: Color(0xFFF2F2F2),
    grey: Color(0xFF9A9A9A),
    rule: Color(0xFF333333),
    tint: Color(0xFF1A1A1A),
    red: Color(0xFFFF2E4C),
    onInk: Color(0xFF0E0E0E),
  );

  @override
  Pal copyWith() => this;

  @override
  Pal lerp(Pal? other, double t) => t < 0.5 ? this : (other ?? this);
}

extension PalX on BuildContext {
  Pal get pal => Theme.of(this).extension<Pal>()!;
}

/// Type scale: four sizes. Wide Archivo for figures and titles, regular
/// Archivo for reading.
class Type {
  static const tabular = [FontFeature.tabularFigures()];

  static TextStyle figure(double size, Color c) => TextStyle(
    fontFamily: 'ArchivoWide',
    fontWeight: FontWeight.w800,
    fontSize: size,
    height: 1,
    letterSpacing: -0.02 * size,
    color: c,
    fontFeatures: tabular,
  );

  static TextStyle title(Color c) => TextStyle(
    fontFamily: 'ArchivoWide',
    fontWeight: FontWeight.w800,
    fontSize: 34,
    height: 1.05,
    letterSpacing: -0.7,
    color: c,
  );

  static TextStyle head(Color c) => TextStyle(
    fontFamily: 'Archivo',
    fontWeight: FontWeight.w700,
    fontSize: 17,
    height: 1.25,
    color: c,
  );

  static TextStyle body(Color c) => TextStyle(
    fontFamily: 'Archivo',
    fontWeight: FontWeight.w400,
    fontSize: 16,
    height: 1.45,
    color: c,
  );

  static TextStyle small(Color c, {FontWeight w = FontWeight.w400}) =>
      TextStyle(
        fontFamily: 'Archivo',
        fontWeight: w,
        fontSize: 13.5,
        height: 1.35,
        color: c,
        fontFeatures: tabular,
      );
}

ThemeData buildTheme(Brightness b) {
  final p = b == Brightness.dark ? Pal.night : Pal.day;
  final base = ThemeData(
    useMaterial3: true,
    brightness: b,
    fontFamily: 'Archivo',
    scaffoldBackgroundColor: p.paper,
    colorScheme: ColorScheme(
      brightness: b,
      primary: p.ink,
      onPrimary: p.onInk,
      secondary: p.red,
      onSecondary: Colors.white,
      error: p.red,
      onError: Colors.white,
      surface: p.paper,
      onSurface: p.ink,
      outline: p.rule,
    ),
    splashFactory: NoSplash.splashFactory,
    highlightColor: p.tint,
    extensions: [p],
  );
  return base.copyWith(
    appBarTheme: AppBarTheme(
      backgroundColor: p.paper,
      surfaceTintColor: p.paper,
      foregroundColor: p.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
    ),
    dividerTheme: DividerThemeData(color: p.rule, thickness: 1, space: 1),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: p.ink,
      contentTextStyle: Type.body(p.onInk),
      behavior: SnackBarBehavior.floating,
      shape: const RoundedRectangleBorder(),
    ),
    textTheme: base.textTheme.apply(bodyColor: p.ink, displayColor: p.ink),
  );
}
