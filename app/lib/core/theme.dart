import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// MAKSAAB identity: azure blue with gold reward accents.
class Palette {
  static const azure = Color(0xFF168BFF);
  static const azureDeep = Color(0xFF0756A8);
  static const azureSoft = Color(0xFF78BDFF);
  static const gold = Color(0xFFF5C451);
  static const goldDeep = Color(0xFFD99B18);
  static const darkBackground = Color(0xFF071321);
  static const darkSurface = Color(0xFF10243A);
  static const lightBackground = Color(0xFFF3F8FF);
  static const ok = Color(0xFF22A06B);
  static const warn = Color(0xFFF59E0B);
  static const bad = Color(0xFFEF4444);
}

class AppTheme {
  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness b) {
    final dark = b == Brightness.dark;
    final scheme = ColorScheme.fromSeed(
      seedColor: Palette.azure,
      brightness: b,
      surface: dark ? Palette.darkSurface : Colors.white,
    ).copyWith(
      primary: Palette.azure,
      secondary: Palette.gold,
      tertiary: Palette.azureSoft,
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
      scaffoldBackgroundColor:
          dark ? Palette.darkBackground : Palette.lightBackground,
      appBarTheme: AppBarTheme(
        centerTitle: false,
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle:
            text.titleLarge?.copyWith(color: scheme.onSurface, fontSize: 22),
      ),
      cardTheme: CardThemeData(
        color: dark ? Palette.darkSurface : Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        margin: EdgeInsets.zero,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: Palette.azureDeep,
          foregroundColor: Colors.white,
          minimumSize: const Size.fromHeight(54),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          textStyle: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor:
            dark ? Palette.darkSurface : const Color(0xFFEAF4FF),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Palette.azure, width: 1.6),
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 70,
        backgroundColor: dark ? Palette.darkSurface : Colors.white,
        indicatorColor: Palette.azure.withOpacity(dark ? 0.22 : 0.12),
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
