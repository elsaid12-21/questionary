import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_spacing.dart';
import '../core/theme/app_typography.dart';
import '../core/widgets/glow_logo.dart';
import '../features/auth/providers/auth_provider.dart';

/// Mobile top app bar — glowing Q logo on the left, page title centered,
/// and an avatar/profile button on the right. Always sits inside SafeArea.
///
/// The avatar:
///   * picks up its initial from [AuthController] automatically,
///   * navigates to `/profile` on tap by default.
///
/// Pages can still pass [avatarLabel] / [onAvatarTap] to override either
/// behaviour.
class AppTopBar extends ConsumerWidget implements PreferredSizeWidget {
  const AppTopBar({
    super.key,
    this.title,
    this.showLogo = true,
    this.showAvatar = true,
    this.actions,
    this.avatarLabel,
    this.onAvatarTap,
    this.onBackTap,
  });

  final String? title;
  final bool showLogo;
  final bool showAvatar;
  final List<Widget>? actions;
  final String? avatarLabel;
  final VoidCallback? onAvatarTap;
  final VoidCallback? onBackTap;

  @override
  Size get preferredSize => const Size.fromHeight(64);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authControllerProvider);
    final resolvedLabel = avatarLabel ?? auth.user?.initials ?? 'A';

    return SafeArea(
      bottom: false,
      child: Container(
        height: 64,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        decoration: const BoxDecoration(
          border: Border(
            bottom: BorderSide(color: AppColors.borderSubtle),
          ),
        ),
        child: Row(
          children: [
            if (onBackTap != null)
              _IconChip(icon: Icons.arrow_back_ios_new_rounded, onTap: onBackTap!)
            else if (showLogo)
              const GlowLogo(size: 36, glowRadius: 14),
            if (title != null) ...[
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  title!,
                  style: AppTypography.titleLg,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ] else
              const Spacer(),
            if (actions != null) ...[
              for (final action in actions!) ...[
                action,
                const SizedBox(width: AppSpacing.sm),
              ],
            ],
            if (showAvatar)
              _AvatarButton(
                label: resolvedLabel,
                onTap: onAvatarTap ?? () => context.push('/profile'),
              ),
          ],
        ),
      ),
    );
  }
}

class _IconChip extends StatelessWidget {
  const _IconChip({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.whiteAlpha05,
      shape: const CircleBorder(side: BorderSide(color: AppColors.borderDefault)),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 40,
          height: 40,
          child: Icon(icon,
              size: 18, color: AppColors.textPrimary),
        ),
      ),
    );
  }
}

class _AvatarButton extends StatelessWidget {
  const _AvatarButton({required this.label, this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.borderStrong, width: 1.2),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [AppColors.indigo500, AppColors.purple500],
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            label.isEmpty ? '?' : label[0].toUpperCase(),
            style: AppTypography.titleMd
                .copyWith(color: AppColors.textPrimary, fontWeight: FontWeight.w700),
          ),
        ),
      ),
    );
  }
}
