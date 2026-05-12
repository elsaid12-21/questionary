import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// The Questionary "Q" logo — a black square with a soft white border
/// outline and an indigo halo. Mirrors `Navbar.tsx` and `login.tsx` from
/// the web frontend (`outline outline-2 outline-white/10 shadow-...`).
class GlowLogo extends StatelessWidget {
  const GlowLogo({
    super.key,
    this.size = 40,
    this.glowRadius = 20,
    this.showLetter = true,
  });

  final double size;
  final double glowRadius;
  final bool showLetter;

  @override
  Widget build(BuildContext context) {
    final letterSize = size * 0.55;
    final borderRadius = size * 0.3;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.black,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: AppColors.borderStrong, width: 1.5),
        boxShadow: [
          BoxShadow(
            color: AppColors.indigoAlpha40,
            blurRadius: glowRadius,
            spreadRadius: glowRadius / 6,
          ),
        ],
      ),
      alignment: Alignment.center,
      child: showLetter
          ? Text(
              'Q',
              style: TextStyle(
                fontSize: letterSize,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
                height: 1,
              ),
            )
          : null,
    );
  }
}

/// Logo + wordmark used in the splash/auth screens.
class LogoWordmark extends StatelessWidget {
  const LogoWordmark({super.key, this.logoSize = 36, this.fontSize = 20});

  final double logoSize;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        GlowLogo(size: logoSize),
        const SizedBox(width: AppSpacing.md),
        Text(
          'Questionary',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: fontSize,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.2,
          ),
        ),
      ],
    );
  }
}
