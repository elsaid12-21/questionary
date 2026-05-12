import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import 'glass_card.dart';

/// Square-ish glass card with an icon tile, title, description.
/// Used on the landing/home screen for feature highlights and
/// mirrors the feature grid from `routes/index.tsx`.
class FeatureCard extends StatelessWidget {
  const FeatureCard({
    super.key,
    required this.icon,
    required this.title,
    required this.description,
    this.onTap,
    this.accent = AppColors.indigo400,
  });

  final IconData icon;
  final String title;
  final String description;
  final VoidCallback? onTap;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      onTap: onTap,
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppColors.indigoAlpha10,
              borderRadius: BorderRadius.circular(AppRadii.md),
              border: Border.all(color: AppColors.indigoAlpha25),
            ),
            alignment: Alignment.center,
            child: Icon(icon, size: 22, color: accent),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(title, style: AppTypography.titleLg),
          const SizedBox(height: AppSpacing.xs),
          Text(
            description,
            style: AppTypography.bodySm
                .copyWith(color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}

/// Compact stat display inside a glass card.
class StatCard extends StatelessWidget {
  const StatCard({
    super.key,
    required this.label,
    required this.value,
    this.icon,
    this.iconColor,
    this.trend,
  });

  final String label;
  final String value;
  final IconData? icon;
  final Color? iconColor;
  final String? trend;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (icon != null) ...[
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: AppColors.indigoAlpha10,
                    borderRadius: BorderRadius.circular(AppRadii.sm),
                    border: Border.all(color: AppColors.indigoAlpha25),
                  ),
                  alignment: Alignment.center,
                  child: Icon(icon, size: 18, color: iconColor ?? AppColors.indigo400),
                ),
                const SizedBox(width: AppSpacing.md),
              ],
              Expanded(
                child: Text(
                  label,
                  style: AppTypography.captionMd
                      .copyWith(color: AppColors.textSecondary),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            value,
            style: AppTypography.headingLg,
          ),
          if (trend != null) ...[
            const SizedBox(height: AppSpacing.xxs),
            Text(
              trend!,
              style: AppTypography.captionSm
                  .copyWith(color: AppColors.success),
            ),
          ],
        ],
      ),
    );
  }
}
