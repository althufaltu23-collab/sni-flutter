import 'package:flutter/material.dart';

class AppColors {
  static const Color pitch = Color(0xFF0FA36B);
  static const Color pitchDark = Color(0xFF0B7A50);
  static const Color gold = Color(0xFFF5B301);
  static const Color danger = Color(0xFFE5484D);
  static const Color ink = Color(0xFF0B1220);
  static const Color inkSoft = Color(0xFF121B2B);
  static const Color card = Color(0xFF172033);
  static const Color line = Color(0xFF243149);

  static const List<Color> teamPalette = <Color>[
    Color(0xFF0FA36B),
    Color(0xFF2E7DF7),
    Color(0xFFE5484D),
    Color(0xFFF5B301),
    Color(0xFF9B5DE5),
    Color(0xFF00B8D9),
    Color(0xFFFF7A45),
    Color(0xFF34C759),
  ];
}

ThemeData buildTheme(Brightness brightness) {
  final isDark = brightness == Brightness.dark;
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.pitch,
    brightness: brightness,
  );

  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    brightness: brightness,
    scaffoldBackgroundColor: isDark ? AppColors.ink : const Color(0xFFF4F6FA),
    fontFamily: null,
  );

  return base.copyWith(
    appBarTheme: AppBarTheme(
      backgroundColor: isDark ? AppColors.ink : const Color(0xFFF4F6FA),
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        color: isDark ? Colors.white : AppColors.ink,
      ),
      iconTheme: IconThemeData(
        color: isDark ? Colors.white : AppColors.ink,
      ),
    ),
    cardTheme: CardThemeData(
      color: isDark ? AppColors.card : Colors.white,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: isDark ? AppColors.line : const Color(0xFFE3E8F0),
        ),
      ),
    ),
    dividerTheme: DividerThemeData(
      color: isDark ? AppColors.line : const Color(0xFFE3E8F0),
      thickness: 1,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: isDark ? AppColors.inkSoft : Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(
          color: isDark ? AppColors.line : const Color(0xFFE3E8F0),
        ),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(
          color: isDark ? AppColors.line : const Color(0xFFE3E8F0),
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.pitch, width: 1.6),
      ),
      labelStyle: TextStyle(
        color: isDark ? const Color(0xFF9AA7BD) : const Color(0xFF5A6478),
      ),
      hintStyle: TextStyle(
        color: isDark ? const Color(0xFF6C7A93) : const Color(0xFF9AA3B2),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.pitch,
        foregroundColor: Colors.white,
        minimumSize: const Size.fromHeight(50),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(48),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        side: BorderSide(
          color: isDark ? AppColors.line : const Color(0xFFD5DCE8),
        ),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: isDark ? AppColors.inkSoft : const Color(0xFFEDF1F7),
      selectedColor: AppColors.pitch.withOpacity(0.22),
      side: BorderSide.none,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(30),
      ),
      labelStyle: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: isDark ? Colors.white : AppColors.ink,
      ),
    ),
    bottomNavigationBarTheme: BottomNavigationBarThemeData(
      backgroundColor: isDark ? AppColors.inkSoft : Colors.white,
      selectedItemColor: AppColors.pitch,
      unselectedItemColor: isDark ? const Color(0xFF7A879E) : const Color(0xFF8A94A6),
      type: BottomNavigationBarType.fixed,
      elevation: 0,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: isDark ? AppColors.card : AppColors.ink,
      contentTextStyle: const TextStyle(color: Colors.white),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
    ),
  );
}
