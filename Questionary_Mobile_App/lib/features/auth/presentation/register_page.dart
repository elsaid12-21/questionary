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

class RegisterPage extends ConsumerStatefulWidget {
  const RegisterPage({super.key});

  @override
  ConsumerState<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends ConsumerState<RegisterPage> {
  final _formKey = GlobalKey<FormState>();
  final _username = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _obscure = true;
  bool _agree = false;

  @override
  void dispose() {
    _username.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (!_agree) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please accept the terms to continue.')),
      );
      return;
    }
    FocusScope.of(context).unfocus();

    final result = await ref.read(authControllerProvider.notifier).register(
          email: _email.text.trim(),
          password: _password.text,
          username: _username.text.trim(),
        );

    if (!mounted || result == null) return;

    if (result.needsEmailConfirmation) {
      // Backend returned no tokens — Supabase requires email confirmation.
      // The success banner is already set on the auth state; just route
      // the user back to the login page so they can sign in once verified.
      context.go('/login');
      return;
    }
    // On token-bearing signup the router redirect will move us to /home.
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(authControllerProvider);

    return GlowBackground(
      indigoIntensity: 0.40,
      purpleIntensity: 0.30,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.pageHorizontal,
              vertical: AppSpacing.lg,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    IconButton(
                      onPressed: state.isLoading
                          ? null
                          : () {
                              ref
                                  .read(authControllerProvider.notifier)
                                  .clearMessages();
                              if (context.canPop()) {
                                context.pop();
                              } else {
                                context.go('/login');
                              }
                            },
                      icon: const Icon(Icons.arrow_back_ios_new_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xl2),
                Center(
                  child: Column(
                    children: [
                      const GlowLogo(size: 64, glowRadius: 28),
                      const SizedBox(height: AppSpacing.lg),
                      GradientText(
                        'Create account',
                        style: AppTypography.headingLg,
                        gradient: AppColors.headlineGradient,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'Start mastering anything with AI',
                        style: AppTypography.bodyMd
                            .copyWith(color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ).animate().fadeIn(duration: 400.ms),
                const SizedBox(height: AppSpacing.xl2),
                if (state.error != null) ...[
                  _RegisterBanner(
                    tone: _RegisterBannerTone.error,
                    message: state.error!,
                    onDismiss: () => ref
                        .read(authControllerProvider.notifier)
                        .clearMessages(),
                  ).animate().fadeIn(duration: 250.ms),
                  const SizedBox(height: AppSpacing.lg),
                ],
                GlassCard(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        AppTextField(
                          label: 'Username',
                          hint: 'Your name',
                          icon: Icons.person_outline_rounded,
                          controller: _username,
                          textInputAction: TextInputAction.next,
                          enabled: !state.isLoading,
                          validator: (v) {
                            if ((v ?? '').trim().length < 2) {
                              return 'Enter your name';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: AppSpacing.lg),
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
                          hint: 'At least 8 characters',
                          icon: Icons.lock_outline_rounded,
                          controller: _password,
                          obscureText: _obscure,
                          textInputAction: TextInputAction.next,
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
                            if ((v ?? '').length < 8) {
                              return 'Use at least 8 characters';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        AppTextField(
                          label: 'Confirm password',
                          hint: 'Re-enter password',
                          icon: Icons.lock_reset_rounded,
                          controller: _confirm,
                          obscureText: _obscure,
                          textInputAction: TextInputAction.done,
                          enabled: !state.isLoading,
                          validator: (v) {
                            if (v != _password.text) {
                              return 'Passwords do not match';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Checkbox(
                              value: _agree,
                              onChanged: state.isLoading
                                  ? null
                                  : (v) =>
                                      setState(() => _agree = v ?? false),
                              activeColor: AppColors.indigo500,
                              side: const BorderSide(
                                  color: AppColors.borderStrong),
                            ),
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.only(top: 12),
                                child: Text(
                                  'I agree to the Terms of Service and Privacy Policy.',
                                  style: AppTypography.bodySm.copyWith(
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.md),
                        PrimaryButton(
                          label: state.isLoading
                              ? 'Creating account…'
                              : 'Create account',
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
                    children: [
                      Text(
                        'Already have an account?  ',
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
                                context.go('/login');
                              },
                        child: Text(
                          'Sign in',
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
    );
  }
}

enum _RegisterBannerTone { success, error }

class _RegisterBanner extends StatelessWidget {
  const _RegisterBanner({
    required this.tone,
    required this.message,
    this.onDismiss,
  });

  final _RegisterBannerTone tone;
  final String message;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    final (bg, border, fg, icon) = switch (tone) {
      _RegisterBannerTone.success => (
        AppColors.success.withValues(alpha: 0.10),
        AppColors.success.withValues(alpha: 0.40),
        AppColors.success,
        Icons.check_circle_outline_rounded,
      ),
      _RegisterBannerTone.error => (
        AppColors.error.withValues(alpha: 0.10),
        AppColors.error.withValues(alpha: 0.40),
        AppColors.error,
        Icons.error_outline_rounded,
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
