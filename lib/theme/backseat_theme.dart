import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Backseat design tokens (see the Backseat design system artifact).
class Bk {
  static const ground = Color(0xFFFFF6E5);
  static const groundNight = Color(0xFF14162B);
  static const surface = Color(0xFFFFFFFF);
  static const surfaceNight = Color(0xFF23264A);
  static const ink = Color(0xFF1B1F3B);
  static const inkNight = Color(0xFFFFF6E5);
  static const inkMuted = Color(0xFF5A5E7A);
  static const inkMutedNight = Color(0xFFB9BCD6);
  static const outline = Color(0xFF1B1F3B);
  static const outlineNight = Color(0xFF0A0B18);

  static const sun = Color(0xFFFFC93C);
  static const tomato = Color(0xFFFF6B4A); // ink text only, never white
  static const sky = Color(0xFF4D8DFF);
  static const mint = Color(0xFF2EC4B6);

  static const s1 = 4.0, s2 = 8.0, s3 = 12.0, s4 = 16.0, s6 = 24.0, s8 = 32.0;
  static const tapMin = 56.0;
  static const rSm = 10.0, rMd = 16.0, rLg = 24.0;
  static const strokeThick = 3.0, strokeThin = 2.0;

  static TextStyle display(double size, Color color) =>
      GoogleFonts.lilitaOne(fontSize: size, height: 1.1, color: color);

  static TextStyle sans(double size, FontWeight w, Color color,
          {double height = 1.3}) =>
      GoogleFonts.nunito(
          fontSize: size, fontWeight: w, color: color, height: height);
}

/// Colours that switch between day and night.
class BkColors extends ThemeExtension<BkColors> {
  const BkColors({
    required this.ground,
    required this.surface,
    required this.ink,
    required this.inkMuted,
    required this.outline,
  });

  final Color ground, surface, ink, inkMuted, outline;

  static const day = BkColors(
    ground: Bk.ground,
    surface: Bk.surface,
    ink: Bk.ink,
    inkMuted: Bk.inkMuted,
    outline: Bk.outline,
  );

  static const night = BkColors(
    ground: Bk.groundNight,
    surface: Bk.surfaceNight,
    ink: Bk.inkNight,
    inkMuted: Bk.inkMutedNight,
    outline: Bk.outlineNight,
  );

  static BkColors of(BuildContext context) =>
      Theme.of(context).extension<BkColors>() ?? day;

  @override
  BkColors copyWith({
    Color? ground,
    Color? surface,
    Color? ink,
    Color? inkMuted,
    Color? outline,
  }) =>
      BkColors(
        ground: ground ?? this.ground,
        surface: surface ?? this.surface,
        ink: ink ?? this.ink,
        inkMuted: inkMuted ?? this.inkMuted,
        outline: outline ?? this.outline,
      );

  @override
  BkColors lerp(BkColors? other, double t) {
    if (other == null) return this;
    return BkColors(
      ground: Color.lerp(ground, other.ground, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      inkMuted: Color.lerp(inkMuted, other.inkMuted, t)!,
      outline: Color.lerp(outline, other.outline, t)!,
    );
  }
}

ThemeData backseatTheme(Brightness b) {
  final c = b == Brightness.dark ? BkColors.night : BkColors.day;
  final base = ThemeData(
    useMaterial3: true,
    brightness: b,
    scaffoldBackgroundColor: c.ground,
    colorScheme: ColorScheme.fromSeed(
      seedColor: Bk.sun,
      brightness: b,
      primary: Bk.sun,
      onPrimary: Bk.ink,
      surface: c.surface,
      onSurface: c.ink,
      error: Bk.tomato,
      onError: Bk.ink,
    ),
    extensions: [c],
  );
  return base.copyWith(
    textTheme: GoogleFonts.nunitoTextTheme(base.textTheme)
        .apply(bodyColor: c.ink, displayColor: c.ink),
    appBarTheme: AppBarTheme(
      backgroundColor: c.ground,
      foregroundColor: c.ink,
      elevation: 0,
      titleTextStyle: Bk.display(28, c.ink),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: c.ink,
      contentTextStyle: Bk.sans(16, FontWeight.w700, c.ground),
      behavior: SnackBarBehavior.floating,
    ),
  );
}
