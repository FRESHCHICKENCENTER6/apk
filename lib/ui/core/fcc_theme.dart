import 'package:flutter/material.dart';

class FccTheme {
  FccTheme._();

  static const Color primaryGreen = Color(0xFF1A6B3A);
  static const Color primaryGreen2 = Color(0xFF2D8A52);
  static const Color greenPale = Color(0xFFE8F5EE);
  static const Color greenBg = Color(0xFFF3FAF6);
  static const Color deepForest = Color(0xFF082415);
  // Accessible high-contrast amber/gold (>= 4.5:1 on white and goldBg)
  static const Color gold = Color(0xFF8A5E00);
  static const Color goldBg = Color(0xFFFFF8E6);
  static const Color darkText = Color(0xFF0E1A11);
  static const Color mutedGray = Color(0xFF4B6353);
  static const Color inputBorder = Color(0xFF5D7665);
  static const Color borderColor = Color(0xFFCDE2D4);
  static const Color dangerRed = Color(0xFFC62828);
  static const Color dangerBg = Color(0xFFFFEBEE);
  static const Color infoBlue = Color(0xFF1565C0);
  static const Color infoBg = Color(0xFFE8F1FB);

  static ThemeData buildLightTheme() {
    final scheme = ColorScheme.fromSeed(
      seedColor: primaryGreen,
      primary: primaryGreen,
      secondary: gold,
      surface: Colors.white,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: greenBg,
      appBarTheme: const AppBarTheme(
        backgroundColor: deepForest,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: borderColor),
        ),
        margin: EdgeInsets.zero,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: inputBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: inputBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: primaryGreen, width: 1.8),
        ),
      ),
    );
  }
}
