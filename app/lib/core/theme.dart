import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// الهوية: أزرق اللازورد (طابوق بابل المزجّج) + ذهبي للمكافآت.
class Palette {
  static const lapis = Color(0xFF123C73);
  static const lapisDeep = Color(0xFF0B2548);
  static const gold = Color(0xFFF2B84B);
  static const ok = Color(0xFF1E9E6A);
  static const warn = Color(0xFFD9922B);
  static const bad = Color(0xFFD64545);
}

class AppTheme {
  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness b) {
    final dark = b == Brightness.dark;
    final scheme = ColorScheme.fromSeed(
      seedColor: Palette.lapis,
      brightness: b,
      surface: dark ? const Color(0xFF111B2C) : Colors.white,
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
      colorScheme: scheme,
      textTheme: text,
      scaffoldBackgroundColor: dark ? const Color(0xFF0A1424) : const Color(0xFFF1F5FA),
      appBarTheme: AppBarTheme(
        centerTitle: false,
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: text.titleLarge?.copyWith(color: scheme.onSurface, fontSize: 22),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(54),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: dark ? const Color(0xFF16233A) : const Color(0xFFEAF0F7),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: scheme.primary, width: 1.6),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 68,
        backgroundColor: scheme.surface,
        indicatorColor: Palette.gold.withOpacity(dark ? 0.25 : 0.35),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}
