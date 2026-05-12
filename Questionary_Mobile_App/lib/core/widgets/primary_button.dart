import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

enum PrimaryButtonSize { md, lg }

/// The signature primary button: black bg, white text, indigo halo glow,
/// thin white outline. Matches `<Button>` styling used across the web app.
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.trailingIcon,
    this.size = PrimaryButtonSize.lg,
    this.expand = true,
    this.isLoading = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final IconData? trailingIcon;
  final PrimaryButtonSize size;
  final bool expand;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final isLg = size == PrimaryButtonSize.lg;
    final height = isLg ? 56.0 : 48.0;
    final radius = isLg ? AppRadii.lg : AppRadii.md;
    final textStyle = isLg ? AppTypography.buttonLg : AppTypography.buttonMd;
    final padding = EdgeInsets.symmetric(horizontal: isLg ? 24 : 18);
    final disabled = onPressed == null || isLoading;

    final button = Container(
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: disabled
            ? null
            : const [
                BoxShadow(
                  color: AppColors.indigoAlpha25,
                  blurRadius: 20,
                  spreadRadius: 4,
                ),
              ],
      ),
      child: Material(
        color: Colors.black,
        borderRadius: BorderRadius.circular(radius),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: disabled ? null : onPressed,
          splashColor: AppColors.indigoAlpha15,
          highlightColor: AppColors.whiteAlpha05,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(radius),
              border: Border.all(
                color: AppColors.borderStrong,
                width: 1.5,
              ),
            ),
            padding: padding,
            child: Row(
              mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (isLoading)
                  const SizedBox(
                    height: 18,
                    width: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.indigo300,
                    ),
                  )
                else if (icon != null)
                  Icon(icon, size: isLg ? 20 : 18, color: AppColors.textPrimary),
                if ((isLoading || icon != null)) const SizedBox(width: AppSpacing.sm),
                Flexible(
                  child: Text(
                    label,
                    style: textStyle.copyWith(color: AppColors.textPrimary),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (trailingIcon != null && !isLoading) ...[
                  const SizedBox(width: AppSpacing.sm),
                  Icon(trailingIcon,
                      size: isLg ? 20 : 18, color: AppColors.textPrimary),
                ],
              ],
            ),
          ),
        ),
      ),
    );

    return Opacity(
      opacity: disabled ? 0.6 : 1,
      child: expand ? SizedBox(width: double.infinity, child: button) : button,
    );
  }
}
