import 'package:flutter/material.dart';

/// A gym's program card: white and near-black, red-orange for lifting, green for
/// walks, violet for rest and plate yellow. Red-orange marks muscles at work. See docs/DESIGN.md; contrast is checked in tests.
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
    ground: Color(0xFFF5F3EF), surface: Color(0xFFFFFFFF), raised: Color(0xFFF5F3EF),
    ink: Color(0xFF17181B), soft: Color(0xFF5D5F66), line: Color(0xFFE4E2DE),
    main: Color(0xFFC83413), onMain: Color(0xFFFFFFFF), mainWash: Color(0xFFFFE2D8),
    warm: Color(0xFFE8431F), warmWash: Color(0xFFFFE7DF),
    glow: Color(0xFFFFC21A), onGlow: Color(0xFF2A1F00),
    green: Color(0xFF0B7A48), onGreen: Color(0xFFFFFFFF), greenWash: Color(0xFFDDF2E6),
    red: Color(0xFFA3123F),
    skyTop: Color(0xFFF5F3EF), skyLow: Color(0xFFFFE9E1),
    skin: Color(0xFFC98C68), hair: Color(0xFF2B1B18), shirt: Color(0xFF5B5F69), shorts: Color(0xFF22242A), shoe: Color(0xFF17181B),
  );
  static const dark = Palette(
    ground: Color(0xFF121316), surface: Color(0xFF1A1C20), raised: Color(0xFF26292F),
    ink: Color(0xFFECEAE6), soft: Color(0xFFA9ABB1), line: Color(0xFF34373E),
    main: Color(0xFFFF8E70), onMain: Color(0xFF2B0B02), mainWash: Color(0xFF4A2418),
    warm: Color(0xFFFF6A45), warmWash: Color(0xFF45231A),
    glow: Color(0xFFFFC21A), onGlow: Color(0xFF2A1F00),
    green: Color(0xFF63D39A), onGreen: Color(0xFF04210F), greenWash: Color(0xFF15372A),
    red: Color(0xFFFF8FB1),
    skyTop: Color(0xFF1F2126), skyLow: Color(0xFF3A251F),
    skin: Color(0xFFD9A07B), hair: Color(0xFF1B1211), shirt: Color(0xFF8B909B), shorts: Color(0xFF4A4E57), shoe: Color(0xFFECEAE6),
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
      displayLarge: ar(56, 800, wdth: 68, h: 1.0, color: p.ink, tab: true),
      displaySmall: ar(36, 800, wdth: 68, h: 1.05, color: p.ink),
      headlineSmall: ar(26, 800, wdth: 70, h: 1.1, color: p.ink),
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
