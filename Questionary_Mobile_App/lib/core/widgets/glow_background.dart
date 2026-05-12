import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Ambient indigo/purple glow rendered behind screen content. Recreates the
/// `radial-gradient(ellipse_at_center, ...) from-indigo-900/20` effect from
/// `routes/login.tsx` and the landing page.
class GlowBackground extends StatelessWidget {
  const GlowBackground({
    super.key,
    required this.child,
    this.indigoIntensity = 0.6,
    this.purpleIntensity = 0.3,
  });

  final Widget child;
  final double indigoIntensity;
  final double purpleIntensity;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        const Positioned.fill(
          child: ColoredBox(color: AppColors.background),
        ),
        Positioned(
          top: -120,
          left: -80,
          child: _Blob(
            size: 320,
            color: AppColors.indigo500.withValues(alpha: indigoIntensity),
          ),
        ),
        Positioned(
          bottom: -160,
          right: -100,
          child: _Blob(
            size: 360,
            color: AppColors.purple500.withValues(alpha: purpleIntensity),
          ),
        ),
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  AppColors.background.withValues(alpha: 0.0),
                  AppColors.background.withValues(alpha: 0.7),
                  AppColors.background,
                ],
                stops: const [0.0, 0.6, 1.0],
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

class _Blob extends StatelessWidget {
  const _Blob({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [color, Colors.transparent],
            stops: const [0.0, 1.0],
          ),
        ),
      ),
    );
  }
}
