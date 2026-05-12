import 'dart:ui';

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// Glassmorphism card — translucent white tint, soft border, rounded corners.
/// Equivalent to the web app's `bg-white/[0.02] border border-white/10 rounded-2xl`.
class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.lg),
    this.radius = AppRadii.lg,
    this.borderColor,
    this.glow = false,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color? borderColor;
  final bool glow;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final border = Border.all(
      color: borderColor ?? AppColors.borderDefault,
      width: 1,
    );

    final paddedChild = Padding(padding: padding, child: child);

    // The InkWell is parented around the content (rather than overlaid on
    // top via a `Stack`) so child gesture detectors — e.g. the three-dot
    // `IconButton` on file/folder/quiz/deck tiles — get first crack at the
    // tap. An overlay InkWell would always absorb the tap and fire the
    // card-level `onTap` instead of letting the menu open.
    final interactive = onTap == null
        ? paddedChild
        : Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(radius),
              splashColor: AppColors.indigoAlpha10,
              highlightColor: AppColors.whiteAlpha05,
              child: paddedChild,
            ),
          );

    final card = ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          color: AppColors.whiteAlpha02,
          child: interactive,
        ),
      ),
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        border: border,
        boxShadow: glow
            ? [
                const BoxShadow(
                  color: AppColors.indigoAlpha25,
                  blurRadius: 24,
                  spreadRadius: 0,
                ),
              ]
            : null,
      ),
      child: card,
    );
  }
}
