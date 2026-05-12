import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

/// Outlined / ghost button — for secondary actions like "Cancel", "Sign In",
/// "Continue with Google", etc. Mirrors `<Button variant="outline">` from the web.
class SecondaryButton extends StatelessWidget {
  const SecondaryButton({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.expand = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final disabled = onPressed == null;

    final button = SizedBox(
      height: 56,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(AppRadii.lg),
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(AppRadii.lg),
          splashColor: AppColors.whiteAlpha10,
          highlightColor: AppColors.whiteAlpha05,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl2),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadii.lg),
              border: Border.all(color: AppColors.borderStrong, width: 1.5),
              color: AppColors.whiteAlpha05,
            ),
            child: Row(
              mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 20, color: AppColors.textPrimary),
                  const SizedBox(width: AppSpacing.sm),
                ],
                Text(
                  label,
                  style: AppTypography.buttonLg
                      .copyWith(color: AppColors.textPrimary),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    return Opacity(
      opacity: disabled ? 0.5 : 1,
      child: expand ? SizedBox(width: double.infinity, child: button) : button,
    );
  }
}
