import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppTheme {
  static const Color primaryOrange = Color(0xFFF57C00);
  static const Color softOrange = Color(0xFFFFF3E0);
  static const Color surfaceWhite = Color(0xFFFFFFFF);
  static const Color appBackground = Color(0xFFFFFBF7);

  static ThemeData light() {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: primaryOrange,
      brightness: Brightness.light,
      primary: primaryOrange,
      secondary: const Color(0xFFFFA726),
      surface: surfaceWhite,
    );

    final textTheme = GoogleFonts.nunitoSansTextTheme().copyWith(
      headlineMedium: GoogleFonts.nunitoSans(
        fontWeight: FontWeight.w800,
        color: const Color(0xFF222222),
      ),
      titleLarge: GoogleFonts.nunitoSans(
        fontWeight: FontWeight.w700,
        color: const Color(0xFF222222),
      ),
      bodyLarge: GoogleFonts.nunitoSans(
        fontWeight: FontWeight.w600,
        color: const Color(0xFF333333),
      ),
      bodyMedium: GoogleFonts.nunitoSans(
        fontWeight: FontWeight.w500,
        color: const Color(0xFF444444),
      ),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: appBackground,
      textTheme: textTheme,
      appBarTheme: const AppBarTheme(
        backgroundColor: surfaceWhite,
        foregroundColor: Color(0xFF222222),
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      cardTheme: CardThemeData(
        color: surfaceWhite,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: Color(0xFFFFE1BF)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFFFD2A1)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFFFD2A1)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: primaryOrange, width: 1.3),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primaryOrange,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: softOrange,
        selectedColor: primaryOrange,
        disabledColor: const Color(0xFFFFE5C8),
        side: const BorderSide(color: Color(0xFFFFCE99)),
        labelStyle: GoogleFonts.nunitoSans(
          color: const Color(0xFF7A4B00),
          fontWeight: FontWeight.w700,
        ),
        secondaryLabelStyle: GoogleFonts.nunitoSans(
          color: Colors.white,
          fontWeight: FontWeight.w700,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      ),
    );
  }
}
