import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_typography.dart';

/// Circular glowing AI assistant button — replaces the web app's sticky
/// chatbot widget. Sits above the bottom navigation, offset to the right.
class FloatingAiButton extends StatefulWidget {
  const FloatingAiButton({super.key, this.onTap});

  final VoidCallback? onTap;

  @override
  State<FloatingAiButton> createState() => _FloatingAiButtonState();
}

class _FloatingAiButtonState extends State<FloatingAiButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctl;
  late final Animation<double> _pulse;

  @override
  void initState() {
    super.initState();
    _ctl = AnimationController(
      duration: const Duration(milliseconds: 2200),
      vsync: this,
    )..repeat(reverse: true);
    _pulse = Tween<double>(begin: 0.85, end: 1.05)
        .chain(CurveTween(curve: Curves.easeInOut))
        .animate(_ctl);
  }

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _pulse,
      builder: (context, child) {
        return Transform.scale(scale: _pulse.value, child: child);
      },
      child: Material(
        color: Colors.transparent,
        shape: const CircleBorder(),
        child: InkWell(
          onTap: widget.onTap,
          customBorder: const CircleBorder(),
          splashColor: AppColors.indigoAlpha25,
          highlightColor: AppColors.purpleAlpha20,
          child: Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.borderStrong, width: 1.5),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AppColors.indigo500, AppColors.purple500],
              ),
              boxShadow: const [
                BoxShadow(
                  color: AppColors.indigoAlpha40,
                  blurRadius: 28,
                  spreadRadius: 4,
                ),
                BoxShadow(
                  color: AppColors.purpleAlpha20,
                  blurRadius: 36,
                  spreadRadius: 2,
                ),
              ],
            ),
            alignment: Alignment.center,
            child: const _AiIcon(),
          ),
        ),
      ),
    );
  }
}

class _AiIcon extends StatelessWidget {
  const _AiIcon();

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        const Icon(
          Icons.auto_awesome_rounded,
          size: 28,
          color: AppColors.textPrimary,
        ),
        Positioned(
          right: 8,
          top: 8,
          child: Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.success,
              boxShadow: [
                BoxShadow(
                  color: AppColors.success.withValues(alpha: 0.6),
                  blurRadius: 8,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Tiny convenience badge style used inside the FAB tooltip / labels.
class AiBadge extends StatelessWidget {
  const AiBadge({super.key, this.label = 'AI'});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        gradient: AppColors.brandGradient,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: AppTypography.captionSm.copyWith(
          color: AppColors.textPrimary,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
