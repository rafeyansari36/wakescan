import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  static const Color primary = Color(0xFF7C5CFF);
  static const Color primaryDark = Color(0xFF5839E0);
  static const Color accent = Color(0xFF00E0C7);
  static const Color danger = Color(0xFFFF4D6D);
  static const Color warning = Color(0xFFFFB020);
  static const Color success = Color(0xFF20D98C);

  static const Color bgDark = Color(0xFF0B0E1A);
  static const Color surfaceDark = Color(0xFF151A2D);
  static const Color cardDark = Color(0xFF1E243C);

  static const Color bgLight = Color(0xFFF6F7FB);
  static const Color surfaceLight = Color(0xFFFFFFFF);

  static const Color textPrimary = Color(0xFFEAEEFB);
  static const Color textSecondary = Color(0xFF9AA3C2);

  static const LinearGradient primaryGradient = LinearGradient(
    colors: <Color>[primary, accent],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient alarmGradient = LinearGradient(
    colors: <Color>[Color(0xFFFF4D6D), Color(0xFF7C5CFF)],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );
}
