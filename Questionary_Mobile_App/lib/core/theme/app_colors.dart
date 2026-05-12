import 'package:flutter/material.dart';

/// Color tokens for Questionary mobile.
///
/// Mirrors the web frontend's `index.css` HSL design tokens
/// and the Tailwind indigo / purple accents used throughout.
class AppColors {
  AppColors._();

  // Backgrounds — derived from `--background: 240 10% 3.9%`
  static const Color background = Color(0xFF08080C);
  static const Color surface = Color(0xFF0F0F14);
  static const Color surfaceElevated = Color(0xFF16161D);
  static const Color glass = Color(0xFF1A1A24);

  // Borders — soft white tints (web uses `border-white/10` etc.)
  static const Color borderSubtle = Color(0x14FFFFFF); // white @ 8%
  static const Color borderDefault = Color(0x1AFFFFFF); // white @ 10%
  static const Color borderStrong = Color(0x33FFFFFF); // white @ 20%
  static const Color borderIndigo = Color(0x804F46E5); // indigo-600 @ 50%

  // Text
  static const Color textPrimary = Color(0xFFFAFAFA);
  static const Color textSecondary = Color(0xB3FAFAFA); // 70%
  static const Color textMuted = Color(0x99FAFAFA); // 60%
  static const Color textDisabled = Color(0x66FAFAFA); // 40%

  // Brand — Tailwind indigo / purple
  static const Color indigo300 = Color(0xFFA5B4FC);
  static const Color indigo400 = Color(0xFF818CF8);
  static const Color indigo500 = Color(0xFF6366F1);
  static const Color indigo600 = Color(0xFF4F46E5);

  static const Color purple300 = Color(0xFFD8B4FE);
  static const Color purple400 = Color(0xFFC084FC);
  static const Color purple500 = Color(0xFFA855F7);
  static const Color purple600 = Color(0xFF9333EA);

  // Semantic states
  static const Color success = Color(0xFF22C55E);
  static const Color warning = Color(0xFFF59E0B);
  static const Color error = Color(0xFFEF4444);
  static const Color info = Color(0xFF3B82F6);

  // Translucent fills (used for glass cards, pill backgrounds)
  static const Color whiteAlpha02 = Color(0x05FFFFFF); // 2%
  static const Color whiteAlpha05 = Color(0x0DFFFFFF); // 5%
  static const Color whiteAlpha08 = Color(0x14FFFFFF); // 8%
  static const Color whiteAlpha10 = Color(0x1AFFFFFF); // 10%

  static const Color indigoAlpha10 = Color(0x1A6366F1);
  static const Color indigoAlpha15 = Color(0x266366F1);
  static const Color indigoAlpha25 = Color(0x406366F1);
  static const Color indigoAlpha40 = Color(0x666366F1);

  static const Color purpleAlpha10 = Color(0x1AA855F7);
  static const Color purpleAlpha20 = Color(0x33A855F7);

  // Signature gradients
  static const LinearGradient brandGradient = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [indigo400, purple500],
  );

  static const LinearGradient headlineGradient = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [Color(0xFFE0E7FF), purple500],
  );

  static const RadialGradient ambientGlow = RadialGradient(
    center: Alignment.center,
    radius: 0.9,
    colors: [indigoAlpha25, Colors.transparent],
  );
}
