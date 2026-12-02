import 'package:flutter/material.dart';

/// A pool at dusk: sea glass and deep petrol, coral for warmth, apricot for light.
/// Coral marks muscles at work. See docs/DESIGN.md; contrast is checked in tests.
class Palette extends ThemeExtension<Palette> {
  final Color ground, surface, raised, ink, soft, line, main, onMain, mainWash, warm, warmWash, glow, onGlow, green, onGreen, greenWash, red;
  final Color skyTop, skyLow; // behind the figure
  final Color skin, hair, shirt, shorts, shoe;
  const Palette({
    required this.ground, required this.surface, required this.raised, required this.ink, required this.soft,
    required this.line, required this.main, required this.onMain, required this.mainWash, required this.warm, required this.warmWash,
    required this.glow, required this.onGlow, required this.green, required this.onGreen, required this.greenWash, required this.red,
    required this.skyTop, required this.skyLow, required this.skin, required this.hair, required this.shirt, required this.shorts, required this.shoe,
  });

  static const light = Palette(
    ground: Color(0xFFE6F1EF), surface: Color(0xFFFCFFFE), raised: Color(0xFFF0F7F5),
    ink: Color(0xFF0C2E33), soft: Color(0xFF46666A), line: Color(0xFFC3DAD7),
    main: Color(0xFF0B666C), onMain: Color(0xFFFFFFFF), mainWash: Color(0xFFCDE9E5),
    warm: Color(0xFFEE5A49), warmWash: Color(0xFFFFE1DA),
    glow: Color(0xFFFFBE7D), onGlow: Color(0xFF3B1E0C),
    green: Color(0xFF3C7417), onGreen: Color(0xFFFFFFFF), greenWash: Color(0xFFE2F1D2),
    red: Color(0xFFAF1D57),
    skyTop: Color(0xFFBFE4DF), skyLow: Color(0xFFFFE0CF),
    skin: Color(0xFFC98C68), hair: Color(0xFF2B1B18), shirt: Color(0xFF2F7F86), shorts: Color(0xFF123F46), shoe: Color(0xFF0C2E33),
  );
  static const dark = Palette(
    ground: Color(0xFF09262C), surface: Color(0xFF10343B), raised: Color(0xFF174249),
    ink: Color(0xFFEAF7F3), soft: Color(0xFFA8C8C6), line: Color(0xFF2A5961),
    main: Color(0xFF82E0D1), onMain: Color(0xFF04262A), mainWash: Color(0xFF1C535A),
    warm: Color(0xFFFF8A75), warmWash: Color(0xFF51363A),
    glow: Color(0xFFFFC890), onGlow: Color(0xFF3B1E0C),
    green: Color(0xFFB4DF7E), onGreen: Color(0xFF17300A), greenWash: Color(0xFF2A4C36),
    red: Color(0xFFFF9FBF),
    skyTop: Color(0xFF123E4A), skyLow: Color(0xFF5A3D4B),
    skin: Color(0xFFD9A07B), hair: Color(0xFF1B1211), shirt: Color(0xFF6FC2BC), shorts: Color(0xFF2C6A73), shoe: Color(0xFFEAF7F3),
  );

  @override
  Palette copyWith() => this;
  @override
  Palette lerp(Palette? other, double t) => t < .5 ? this : (other ?? this);
}

extension Ctx on BuildContext {
  Palette get c => Theme.of(this).extension<Palette>()!;
  TextTheme get t => Theme.of(this).textTheme;
}

TextStyle ar(double size, double wght, {double wdth = 100, double? h, Color? color, bool tab = false}) => TextStyle(
      fontFamily: 'Archivo',
      fontSize: size,
      height: h,
      color: color,
      fontWeight: FontWeight.values[((wght / 100).round() - 1).clamp(0, 8)],
      fontVariations: [FontVariation('wght', wght), FontVariation('wdth', wdth)],
      fontFeatures: tab ? const [FontFeature.tabularFigures()] : null,
    );

ThemeData buildTheme(Palette p, Brightness b) {
  final scheme = ColorScheme.fromSeed(seedColor: p.main, brightness: b).copyWith(
    primary: p.main, onPrimary: p.onMain, primaryContainer: p.mainWash, onPrimaryContainer: p.ink,
    secondaryContainer: p.mainWash, onSecondaryContainer: p.ink,
    surface: p.surface, onSurface: p.ink, onSurfaceVariant: p.soft, outline: p.soft, outlineVariant: p.line,
    error: p.red, surfaceContainerHighest: p.raised, surfaceContainerLow: p.surface, surfaceContainer: p.surface,
    surfaceContainerHigh: p.surface,
  );
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(18));
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: 'Archivo',
    scaffoldBackgroundColor: p.ground,
    extensions: [p],
    textTheme: TextTheme(
      displayLarge: ar(52, 800, wdth: 118, h: 1.0, color: p.ink, tab: true),
      displaySmall: ar(32, 800, wdth: 115, h: 1.1, color: p.ink),
      headlineSmall: ar(23, 750, wdth: 110, h: 1.2, color: p.ink),
      titleMedium: ar(17, 650, wdth: 103, h: 1.25, color: p.ink),
      titleSmall: ar(15, 600, color: p.ink),
      bodyLarge: ar(16, 430, h: 1.45, color: p.ink),
      bodyMedium: ar(15, 430, h: 1.4, color: p.ink),
      bodySmall: ar(13.5, 450, h: 1.35, color: p.soft),
      labelLarge: ar(16, 650, wdth: 103),
      labelMedium: ar(13, 600),
    ),
    appBarTheme: AppBarTheme(
        backgroundColor: p.ground, surfaceTintColor: Colors.transparent, elevation: 0, scrolledUnderElevation: 0,
        foregroundColor: p.ink, titleTextStyle: ar(20, 700, wdth: 108, color: p.ink)),
    filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(minimumSize: const Size(64, 54), shape: shape, textStyle: ar(16, 650, wdth: 103))),
    outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
            minimumSize: const Size(64, 50), shape: shape, side: BorderSide(color: p.line, width: 1.5), textStyle: ar(15, 620))),
    textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(minimumSize: const Size(48, 48), textStyle: ar(15, 620))),
    chipTheme: ChipThemeData(
        showCheckmark: false, backgroundColor: p.surface, selectedColor: p.main, side: BorderSide(color: p.line),
        labelStyle: ar(14, 560).copyWith(color: WidgetStateColor.resolveWith((s) => s.contains(WidgetState.selected) ? p.onMain : p.ink)), secondaryLabelStyle: ar(14, 600, color: p.onMain),
        shape: const StadiumBorder(), padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8)),
    inputDecorationTheme: InputDecorationTheme(
        filled: true, fillColor: p.surface, labelStyle: ar(15, 450, color: p.soft), hintStyle: ar(15, 450, color: p.soft),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: p.line)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: p.line))),
    navigationBarTheme: NavigationBarThemeData(
        backgroundColor: p.surface, indicatorColor: p.mainWash, elevation: 0, height: 70,
        labelTextStyle: WidgetStatePropertyAll(ar(12.5, 600, color: p.ink))),
    bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: p.surface, showDragHandle: true,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24)))),
    snackBarTheme: SnackBarThemeData(behavior: SnackBarBehavior.floating, contentTextStyle: ar(15, 500, color: p.ground)),
    dividerTheme: DividerThemeData(color: p.line, space: 1),
  );
}

String plural(int n, String word) => '$n $word${n == 1 ? '' : 's'}';
