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
  final Color brand; // cobalt: the main colour field
  final Color onBrand;
  final Color dusk; // paused field

  const Pal({
    required this.brand,
    required this.onBrand,
    required this.dusk,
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
    ink: Color(0xFF0C0D1A),
    grey: Color(0xFF686C82),
    rule: Color(0xFFE2E4EE),
    tint: Color(0xFFEDEFFD),
    red: Color(0xFFE8102E),
    onInk: Color(0xFFFFFFFF),
    brand: Color(0xFF2536E8),
    onBrand: Color(0xFFFFFFFF),
    dusk: Color(0xFF2A2C3A),
  );

  static const night = Pal(
    paper: Color(0xFF0B0C14),
    ink: Color(0xFFF2F3FA),
    grey: Color(0xFF8F94AB),
    rule: Color(0xFF252838),
    tint: Color(0xFF181B2E),
    red: Color(0xFFF0213F),
    onInk: Color(0xFF0B0C14),
    brand: Color(0xFF3346F5),
    onBrand: Color(0xFFFFFFFF),
    dusk: Color(0xFF22242F),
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
      primary: p.brand,
      onPrimary: p.onBrand,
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
      insetPadding: const EdgeInsets.all(16),
      behavior: SnackBarBehavior.floating,
      shape: const RoundedRectangleBorder(),
    ),
    textTheme: base.textTheme.apply(bodyColor: p.ink, displayColor: p.ink),
  );
}
