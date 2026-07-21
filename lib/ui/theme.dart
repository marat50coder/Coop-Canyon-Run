import 'package:flutter/material.dart';

/// Central palette and reusable text styles for the cartoon canyon look.
class AppColors {
  static const sky = Color(0xFF57C1F0);
  static const skyDeep = Color(0xFF2E9BD6);
  static const rock = Color(0xFFC0703C);
  static const rockDark = Color(0xFF8A4B23);
  static const grass = Color(0xFF6FBE3A);
  static const grassDark = Color(0xFF4E9127);
  static const wood = Color(0xFF9A6532);
  static const woodDark = Color(0xFF6E441F);
  static const gold = Color(0xFFFFC531);
  static const goldDark = Color(0xFFE39A0E);
  static const cream = Color(0xFFFFF3D6);
  static const panel = Color(0xFFFFF6E4);
  static const danger = Color(0xFFE0533B);
  static const ink = Color(0xFF4A2E17);
}

class AppText {
  static TextStyle title(double size, {Color color = Colors.white}) => TextStyle(
        fontSize: size,
        fontWeight: FontWeight.w900,
        color: color,
        height: 1.05,
        letterSpacing: 0.5,
        shadows: const [
          Shadow(color: Color(0x66000000), blurRadius: 4, offset: Offset(0, 2)),
        ],
      );

  static TextStyle body(double size,
          {Color color = AppColors.ink, FontWeight weight = FontWeight.w700}) =>
      TextStyle(fontSize: size, fontWeight: weight, color: color, height: 1.15);
}

/// Standard full-screen background gradient used behind menu screens.
BoxDecoration skyGradient() => const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [AppColors.sky, Color(0xFFBDE9FB)],
      ),
    );
