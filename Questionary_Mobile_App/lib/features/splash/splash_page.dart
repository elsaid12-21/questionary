import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/glow_background.dart';
import '../../core/widgets/glow_logo.dart';
import '../../core/widgets/gradient_text.dart';

/// Purely visual splash. Navigation is driven by `app_router.dart` —
/// once `AuthController._bootstrap` finishes, the router redirects to
/// `/home` or `/login` automatically.
class SplashPage extends StatelessWidget {
  const SplashPage({super.key});

  @override
  Widget build(BuildContext context) {
    return GlowBackground(
      indigoIntensity: 0.55,
      purpleIntensity: 0.30,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const GlowLogo(size: 96, glowRadius: 50)
                  .animate()
                  .scale(
                    begin: const Offset(0.4, 0.4),
                    end: const Offset(1, 1),
                    duration: 600.ms,
                    curve: Curves.easeOutBack,
                  )
                  .fadeIn(duration: 500.ms),
              const SizedBox(height: AppSpacing.xl),
              GradientText(
                'Questionary',
                style: AppTypography.headingXl,
                gradient: AppColors.headlineGradient,
              )
                  .animate(delay: 250.ms)
                  .fadeIn(duration: 700.ms)
                  .moveY(begin: 8, end: 0, duration: 700.ms),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'AI-Powered Learning',
                style: AppTypography.bodyMd.copyWith(
                  color: AppColors.textSecondary,
                ),
              )
                  .animate(delay: 450.ms)
                  .fadeIn(duration: 700.ms)
                  .moveY(begin: 8, end: 0, duration: 700.ms),
              const SizedBox(height: AppSpacing.xl4),
              const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppColors.indigo300,
                ),
              )
                  .animate(delay: 700.ms)
                  .fadeIn(duration: 500.ms),
            ],
          ),
        ),
      ),
    );
  }
}
