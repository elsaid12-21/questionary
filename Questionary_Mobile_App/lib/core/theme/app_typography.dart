import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';

/// Inter-based type ramp matching the web frontend.
class AppTypography {
  AppTypography._();

  static TextStyle _base(double size, FontWeight weight, double height,
      {double letterSpacing = 0, Color? color}) {
    return GoogleFonts.inter(
      fontSize: size,
      fontWeight: weight,
      height: height / size,
      letterSpacing: letterSpacing,
      color: color ?? AppColors.textPrimary,
    );
  }

  // Display — used for hero headlines (gradient text typically applied).
  static TextStyle get displayXl =>
      _base(40, FontWeight.w700, 48, letterSpacing: -1.6);
  static TextStyle get displayLg =>
      _base(32, FontWeight.w700, 40, letterSpacing: -1.2);

  // Headings
  static TextStyle get headingXl =>
      _base(28, FontWeight.w700, 36, letterSpacing: -0.8);
  static TextStyle get headingLg =>
      _base(24, FontWeight.w700, 32, letterSpacing: -0.5);
  static TextStyle get headingMd =>
      _base(20, FontWeight.w600, 28, letterSpacing: -0.3);
  static TextStyle get headingSm => _base(18, FontWeight.w600, 26);

  // Titles (card titles, section headers)
  static TextStyle get titleLg => _base(16, FontWeight.w600, 24);
  static TextStyle get titleMd => _base(15, FontWeight.w500, 22);

  // Body
  static TextStyle get bodyLg => _base(16, FontWeight.w400, 24);
  static TextStyle get bodyMd => _base(14, FontWeight.w400, 22);
  static TextStyle get bodySm => _base(13, FontWeight.w400, 20);

  // Captions / overlines
  static TextStyle get captionMd =>
      _base(12, FontWeight.w500, 16, letterSpacing: 0.1);
  static TextStyle get captionSm =>
      _base(11, FontWeight.w500, 14, letterSpacing: 0.4);

  // Buttons
  static TextStyle get buttonLg => _base(16, FontWeight.w600, 24);
  static TextStyle get buttonMd => _base(14, FontWeight.w600, 20);

  // Labels (inputs, fields)
  static TextStyle get labelMd => _base(13, FontWeight.w500, 18);
}
