import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// MAKSAAB brand palette: obsidian, midnight navy and emerald.
class Palette {
  static const obsidian = Color(0xFF080D16);
  static const navy = Color(0xFF101B2D);
  static const navyCard = Color(0xFF17243A);
  static const emerald = Color(0xFF10B981);
  static const emeraldDeep = Color(0xFF047857);
  static const mint = Color(0xFF6EE7B7);
  static const gold = Color(0xFFF4C76B);
  static const ok = Color(0xFF10B981);
  static const warn = Color(0xFFF59E0B);
  static const bad = Color(0xFFEF4444);
}

class AppTheme {
  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness b) {
    final dark = b == Brightness.dark;
    final scheme = ColorScheme.fromSeed(
      seedColor: Palette.emerald,
      brightness: b,
      surface: dark ? Palette.navy : Colors.white,
    ).copyWith(
      primary: Palette.emerald,
      secondary: Palette.mint,
      tertiary: Palette.gold,
    );
    final base = ThemeData(brightness: b).textTheme;
    final body = GoogleFonts.tajawalTextTheme(base);
    final text = body.copyWith(
      displayLarge: GoogleFonts.reemKufi(textStyle: body.displayLarge),
      displayMedium: GoogleFonts.reemKufi(textStyle: body.displayMedium),
      displaySmall: GoogleFonts.reemKufi(textStyle: body.displaySmall),
      headlineLarge: GoogleFonts.reemKufi(textStyle: body.headlineLarge),
      headlineMedium: GoogleFonts.reemKufi(textStyle: body.headlineMedium),
      headlineSmall: GoogleFonts.reemKufi(textStyle: body.headlineSmall),
      titleLarge: GoogleFonts.reemKufi(textStyle: body.titleLarge),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: b,
      colorScheme: scheme,
      textTheme: text,
      scaffoldBackgroundColor: dark ? Palette.obsidian : const Color(0xFFF3F7F5),
      appBarTheme: AppBarTheme(
        centerTitle: false,
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: text.titleLarge?.copyWith(color: scheme.onSurface, fontSize: 22),
      ),
      cardTheme: CardThemeData(
        color: dark ? Palette.navy : Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        margin: EdgeInsets.zero,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: Palette.emeraldDeep,
          foregroundColor: Colors.white,
          minimumSize: const Size.fromHeight(54),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          textStyle: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: dark ? Palette.navyCard : const Color(0xFFEAF1ED),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Palette.emerald, width: 1.6),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 70,
        backgroundColor: dark ? Palette.navy : Colors.white,
        indicatorColor: Palette.emerald.withOpacity(dark ? 0.22 : 0.15),
        labelTextStyle: WidgetStatePropertyAll(
          text.labelSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}
