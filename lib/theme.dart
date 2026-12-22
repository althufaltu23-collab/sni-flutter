import 'package:flutter/material.dart';

class T {
  static const navy = Color(0xFF1E3A8A);   // deep royal blue
  static const navy2 = Color(0xFF172F6E);
  static const canvas = Color(0xFFF8FAFC);  // soft cool grey
  static const teal = Color(0xFF0D9488);   // secondary accent
  static const line2 = Color(0xFFE2E8F0);  // card border
  static const ink = Color(0xFF16233A);
  static const dim = Color(0xFF8A94A6);
  static const indigo = Color(0xFF5B4BE0);
  static const green = Color(0xFF1FA45B);
  static const greenSoft = Color(0xFFE7F6EE);
  static const red = Color(0xFFE5484D);
  static const redSoft = Color(0xFFFDECEC);
  static const line = Color(0xFFEDF0F5);

  static const rose = Color(0xFFFDECEF);
  static const roseInk = Color(0xFFE11D48);
  static const violet = Color(0xFFF1EBFE);
  static const violetInk = Color(0xFF7C3AED);
  static const blue = Color(0xFFE8F1FE);
  static const mint = Color(0xFFE6F7EF);
  static const amber = Color(0xFFFEF3E2);
  static const amberInk = Color(0xFFD97706);
  static const slate = Color(0xFFEEF1F6);

  static const roseIc = Color(0xFFE0485E);
  static const violetIc = Color(0xFF7B5CE5);
  static const blueIc = Color(0xFF3B82F6);
  static const mintIc = Color(0xFF1FA45B);
  static const amberIc = Color(0xFFE0912B);
  static const slateIc = Color(0xFF64748B);

  static ThemeData get theme => ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: canvas,
        colorScheme: ColorScheme.fromSeed(seedColor: navy, primary: navy),
        fontFamily: 'Roboto',
        appBarTheme: const AppBarTheme(
          backgroundColor: navy,
          foregroundColor: Colors.white,
          elevation: 0,
          centerTitle: false,
        ),
      );

  static BoxDecoration get card => BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF101828).withOpacity(0.06),
            blurRadius: 12,
            offset: const Offset(0, 2),
          )
        ],
      );
}
