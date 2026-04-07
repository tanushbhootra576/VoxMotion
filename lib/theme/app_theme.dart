import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppTheme {
  static const Color background = Color(0xFF0F111A);
  static const Color panel = Color(0xFF1C1F26);
  static const Color border = Color(0xFF2A2F3A);

  static const Color textPrimary = Color(0xFFE6EAF2);
  static const Color textSecondary = Color(0xFFA9B1C0);

  static const Color safeGreen = Color(0xFF35C46B);
  static const Color warningOrange = Color(0xFFF08C2E);
  static const Color criticalCrimson = Color(0xFFDC143C);

  static const Radius panelRadius = Radius.circular(4);

  static ThemeData get darkTheme {
    final base = ThemeData.dark(useMaterial3: true);
    return base.copyWith(
      scaffoldBackgroundColor: background,
      colorScheme: base.colorScheme.copyWith(
        surface: panel,
        primary: safeGreen,
        secondary: warningOrange,
      ),
      textTheme: GoogleFonts.robotoTextTheme(base.textTheme).apply(
        bodyColor: textPrimary,
        displayColor: textPrimary,
      ),
      appBarTheme: const AppBarTheme(backgroundColor: background, elevation: 0),
      cardTheme: const CardThemeData(
        color: panel,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(panelRadius),
          side: BorderSide(color: border, width: 1),
        ),
      ),
    );
  }

  static TextStyle metricTextStyle({
    required double fontSize,
    FontWeight weight = FontWeight.w600,
    Color color = textPrimary,
  }) {
    return GoogleFonts.robotoMono(
      fontSize: fontSize,
      fontWeight: weight,
      color: color,
      height: 1.0,
    );
  }
}
