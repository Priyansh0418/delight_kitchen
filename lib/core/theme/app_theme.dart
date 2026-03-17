import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppTheme {
  // Warm Earth Palette
  static const Color _terracotta = Color(0xFFD45D3A); // Primary
  static const Color _deepSage = Color(0xFF2E4F4F); // Text / Secondary
  // static const Color _sage = Color(0xFFA7C9A7); // Accents
  static const Color _cream = Color(0xFFF9F7F2); // Background
  static const Color _surface = Color(0xFFFFFFFF); // Cards

  static final lightTheme = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: _terracotta,
      primary: _terracotta,
      onPrimary: Colors.white,
      secondary: _deepSage,
      onSecondary: Colors.white,
      surface: const Color(0xFFFFF9F0),
      onSurface: const Color(0xFF2D3436),
      brightness: Brightness.light,
    ),
    scaffoldBackgroundColor: _cream,
    // cardTheme: CardTheme(
    //   color: _surface,
    //   elevation: 0,
    //   shape: RoundedRectangleBorder(
    //     borderRadius: BorderRadius.circular(16),
    //     side: BorderSide(color: Colors.grey.withValues(alpha: 0.1)),
    //   ),
    // ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: _surface,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: _terracotta, width: 1.5),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      hintStyle: GoogleFonts.outfit(color: Colors.grey[400]),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: _terracotta,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        padding: const EdgeInsets.symmetric(vertical: 16),
        textStyle: GoogleFonts.outfit(
          fontSize: 16,
          fontWeight: FontWeight.w600,
        ),
        elevation: 0,
      ),
    ),
    textTheme: GoogleFonts.outfitTextTheme().apply(
      bodyColor: _deepSage,
      displayColor: _deepSage,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: _cream,
      elevation: 0,
      centerTitle: true,
      iconTheme: const IconThemeData(color: _deepSage),
      titleTextStyle: GoogleFonts.outfit(
        color: _deepSage,
        fontSize: 20,
        fontWeight: FontWeight.w600,
      ),
    ),
  );

  static final darkTheme = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: _terracotta,
      brightness: Brightness.dark,
      surface: const Color(0xFF1E1E1E),
    ),
    textTheme: GoogleFonts.outfitTextTheme(ThemeData.dark().textTheme),
  );
}
