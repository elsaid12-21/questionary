import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/glass_card.dart';
import '../../../core/widgets/glow_background.dart';
import '../../../core/widgets/glow_logo.dart';
import '../../../core/widgets/gradient_text.dart';
import '../../../core/widgets/primary_button.dart';
import '../providers/auth_provider.dart';

class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _obscure = true;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    await ref.read(authControllerProvider.notifier).login(
          email: _email.text.trim(),
          password: _password.text,
        );
    // Navigation on success is handled by the router redirect.
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(authControllerProvider);

    return GlowBackground(
      indigoIntensity: 0.45,
      purpleIntensity: 0.20,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.pageHorizontal,
              vertical: AppSpacing.lg,
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: MediaQuery.of(context).size.height -
                    MediaQuery.of(context).padding.vertical,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      IconButton(
                        onPressed: () {
                          if (context.canPop()) {
                            context.pop();
                          } else {
                            context.go('/splash');
                          }
                        },
                        icon: const Icon(Icons.arrow_back_ios_new_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xl3),
                  Center(
                    child: Column(
                      children: [
                        const GlowLogo(size: 64, glowRadius: 28),
                        const SizedBox(height: AppSpacing.lg),
                        GradientText(
                          'Welcome back',
                          style: AppTypography.headingLg,
                          gradient: AppColors.headlineGradient,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'Sign in to continue learning',
                          style: AppTypography.bodyMd
                              .copyWith(color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ).animate().fadeIn(duration: 400.ms),
                  const SizedBox(height: AppSpacing.xl3),
                  if (state.successMessage != null)
                    _AuthBanner(
                      tone: _BannerTone.success,
                      message: state.successMessage!,
                      onDismiss: () => ref
                          .read(authControllerProvider.notifier)
                          .clearMessages(),
                    ).animate().fadeIn(duration: 250.ms),
                  if (state.error != null) ...[
                    if (state.successMessage != null)
                      const SizedBox(height: AppSpacing.sm),
                    _AuthBanner(
                      tone: _BannerTone.error,
                      message: state.error!,
                      onDismiss: () => ref
                          .read(authControllerProvider.notifier)
                          .clearMessages(),
                    ).animate().fadeIn(duration: 250.ms),
                  ],
                  if (state.successMessage != null || state.error != null)
                    const SizedBox(height: AppSpacing.lg),
                  GlassCard(
                    padding: const EdgeInsets.all(AppSpacing.xl),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          AppTextField(
                            label: 'Email',
                            hint: 'you@example.com',
                            icon: Icons.mail_outline_rounded,
                            controller: _email,
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: TextInputAction.next,
                            enabled: !state.isLoading,
                            validator: (v) {
                              final value = v?.trim() ?? '';
                              if (value.isEmpty) return 'Email is required';
                              if (!value.contains('@')) {
                                return 'Enter a valid email';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          AppTextField(
                            label: 'Password',
                            hint: '••••••••',
                            icon: Icons.lock_outline_rounded,
                            controller: _password,
                            obscureText: _obscure,
                            textInputAction: TextInputAction.done,
                            enabled: !state.isLoading,
                            suffix: IconButton(
                              icon: Icon(
                                _obscure
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                                color: AppColors.textMuted,
                              ),
                              onPressed: () =>
                                  setState(() => _obscure = !_obscure),
                            ),
                            validator: (v) {
                              if ((v ?? '').length < 6) {
                                return 'Password must be at least 6 characters';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: state.isLoading ? null : () {},
                              style: TextButton.styleFrom(
                                foregroundColor: AppColors.indigo300,
                              ),
                              child: const Text('Forgot password?'),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          PrimaryButton(
                            label: state.isLoading
                                ? 'Signing in…'
                                : 'Sign In',
                            isLoading: state.isLoading,
                            onPressed: state.isLoading ? null : _submit,
                          ),
                        ],
                      ),
                    ),
                  ).animate(delay: 150.ms).fadeIn(duration: 400.ms).moveY(
                      begin: 12, end: 0, duration: 400.ms),
                  const SizedBox(height: AppSpacing.xl),
                  Center(
                    child: Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          "Don't have an account?  ",
                          style: AppTypography.bodyMd
                              .copyWith(color: AppColors.textSecondary),
                        ),
                        GestureDetector(
                          onTap: state.isLoading
                              ? null
                              : () {
                                  ref
                                      .read(authControllerProvider.notifier)
                                      .clearMessages();
                                  context.go('/register');
                                },
                          child: Text(
                            'Sign up',
                            style: AppTypography.bodyMd.copyWith(
                              color: AppColors.indigo300,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

enum _BannerTone { success, error, info }

class _AuthBanner extends StatelessWidget {
  const _AuthBanner({
    required this.tone,
    required this.message,
    this.onDismiss,
  });

  final _BannerTone tone;
  final String message;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    final (bg, border, fg, icon) = switch (tone) {
      _BannerTone.success => (
        AppColors.success.withValues(alpha: 0.10),
        AppColors.success.withValues(alpha: 0.40),
        AppColors.success,
        Icons.check_circle_outline_rounded,
      ),
      _BannerTone.error => (
        AppColors.error.withValues(alpha: 0.10),
        AppColors.error.withValues(alpha: 0.40),
        AppColors.error,
        Icons.error_outline_rounded,
      ),
      _BannerTone.info => (
        AppColors.indigoAlpha10,
        AppColors.indigoAlpha25,
        AppColors.indigo300,
        Icons.info_outline_rounded,
      ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadii.md),
        border: Border.all(color: border),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: fg),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              message,
              style: AppTypography.bodySm.copyWith(color: fg),
            ),
          ),
          if (onDismiss != null)
            GestureDetector(
              onTap: onDismiss,
              behavior: HitTestBehavior.opaque,
              child: Padding(
                padding: const EdgeInsets.only(left: AppSpacing.sm),
                child: Icon(Icons.close_rounded,
                    size: 16, color: fg.withValues(alpha: 0.7)),
              ),
            ),
        ],
      ),
    );
  }
}
