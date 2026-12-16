import 'dart:math' as math;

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

  /// Brand-coloured text and icons on paper or tint (links, text buttons).
  /// Lighter than [brand] in dark mode so it stays readable.
  final Color link;

  /// Dialogs and bottom sheets: a step above the paper.
  final Color raised;

  const Pal({
    required this.link,
    required this.raised,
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
    link: Color(0xFF2536E8),
    raised: Color(0xFFFFFFFF),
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
    link: Color(0xFF9AA4FF),
    raised: Color(0xFF181A25),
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

/// A main colour the user can pick. Red is never offered: it is kept for
/// time pressure in every theme.
class Accent {
  final String id;
  final String name;
  final Color day;
  final Color night;

  /// Paused field for this accent (must differ from the accent itself).
  final Color? dusk;

  /// Optional warm paper for the soft themes.
  final Color? paperDay;
  final Color? paperNight;
  const Accent(
    this.id,
    this.name,
    this.day,
    this.night, {
    this.dusk,
    this.paperDay,
    this.paperNight,
  });

  static const cobalt = Accent(
    'cobalt',
    'Cobalt',
    Color(0xFF2536E8),
    Color(0xFF3346F5),
  );
  static const forest = Accent(
    'forest',
    'Forest',
    Color(0xFF0B7A55),
    Color(0xFF12935F),
  );
  static const teal = Accent(
    'teal',
    'Teal',
    Color(0xFF00707E),
    Color(0xFF00899A),
  );
  static const plum = Accent(
    'plum',
    'Plum',
    Color(0xFF6B1FB0),
    Color(0xFF8233CC),
  );
  static const graphite = Accent(
    'graphite',
    'Graphite',
    Color(0xFF24262F),
    Color(0xFF3A3D4A),
    dusk: Color(0xFF6B6F80),
  );

  // Soft collection: dusty, muted tones on a warm paper. Kept well away from
  // signal red so the last-minute change stays unmistakable.
  static const rose = Accent(
    'rose',
    'Rose',
    Color(0xFFAD4A72),
    Color(0xFFC25E88),
    paperDay: Color(0xFFFFF8FA),
    paperNight: Color(0xFF140D11),
  );
  static const mauve = Accent(
    'mauve',
    'Mauve',
    Color(0xFF85507E),
    Color(0xFFA0689A),
    paperDay: Color(0xFFFCF8FB),
    paperNight: Color(0xFF130E13),
  );
  static const lavender = Accent(
    'lavender',
    'Lavender',
    Color(0xFF6A55C8),
    Color(0xFF8571E0),
    paperDay: Color(0xFFFAF9FF),
    paperNight: Color(0xFF0F0E17),
  );
  static const sage = Accent(
    'sage',
    'Sage',
    Color(0xFF4F7565),
    Color(0xFF67907E),
    paperDay: Color(0xFFF9FBF8),
    paperNight: Color(0xFF0D110F),
  );

  static const classic = [cobalt, forest, teal, plum, graphite];
  static const soft = [rose, mauve, lavender, sage];
  static const all = [...classic, ...soft];

  static Accent byId(String? id) =>
      all.firstWhere((a) => a.id == id, orElse: () => cobalt);
}

/// WCAG contrast ratio between two colours (1 to 21).
double contrast(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

/// Moves [fg] toward [toward] until it reaches [ratio] against every
/// colour in [bgs]. Keeps the hue as far as it can.
Color ensureContrast(
  Color fg,
  List<Color> bgs,
  Color toward, {
  double ratio = 4.5,
}) {
  var c = fg;
  for (var t = 0.0; t <= 1.0; t += 0.02) {
    c = Color.lerp(fg, toward, t)!;
    if (bgs.every((bg) => contrast(c, bg) >= ratio)) return c;
  }
  return toward;
}

Pal palFor(Brightness b, Accent a) {
  final dark = b == Brightness.dark;
  final base = dark ? Pal.night : Pal.day;
  final paper = (dark ? a.paperNight : a.paperDay) ?? base.paper;
  // Solid fields carry white text, so the brand is deepened where needed
  // to keep that text readable (4.5:1).
  final brand = ensureContrast(dark ? a.night : a.day, [
    base.onBrand,
  ], Colors.black);
  final tint = Color.lerp(paper, brand, dark ? 0.2 : 0.09)!;
  final raised = dark ? Color.lerp(paper, Colors.white, 0.07)! : paper;
  final light = dark ? Colors.white : Colors.black;
  return Pal(
    paper: paper,
    ink: base.ink,
    grey: ensureContrast(base.grey, [paper, tint, raised], light),
    rule: base.rule,
    tint: tint,
    red: base.red,
    onInk: base.onInk,
    brand: brand,
    onBrand: base.onBrand,
    dusk: a.dusk ?? base.dusk,
    link: ensureContrast(brand, [paper, tint, raised], light),
    raised: raised,
  );
}

ThemeData buildTheme(Brightness b, [Accent accent = Accent.cobalt]) {
  final p = palFor(b, accent);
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
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: p.link,
        textStyle: const TextStyle(
          fontFamily: 'Archivo',
          fontSize: 15,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.raised,
      surfaceTintColor: Colors.transparent,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.raised,
      surfaceTintColor: Colors.transparent,
      modalBackgroundColor: p.raised,
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: p.raised,
      surfaceTintColor: Colors.transparent,
      textStyle: Type.body(p.ink),
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: p.link,
      selectionHandleColor: p.link,
      selectionColor: p.link.withValues(alpha: 0.35),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: p.paper,
      surfaceTintColor: p.paper,
      elevation: 0,
      height: 68,
      indicatorColor: p.tint,
      indicatorShape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(12)),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(
          color: s.contains(WidgetState.selected) ? p.brand : p.grey,
        ),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => TextStyle(
          fontFamily: 'Archivo',
          fontSize: 12.5,
          fontWeight: s.contains(WidgetState.selected)
              ? FontWeight.w700
              : FontWeight.w600,
          color: s.contains(WidgetState.selected) ? p.ink : p.grey,
        ),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? p.onBrand : p.grey,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? p.brand : p.paper,
      ),
      trackOutlineColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? p.brand : p.rule,
      ),
    ),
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
