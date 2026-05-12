import 'dart:developer' as developer;

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/api_config.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/services/activity_log.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/locale_provider.dart';
import '../../../core/theme/theme_mode_provider.dart';
import '../../../core/widgets/glass_card.dart';
import '../../../core/widgets/name_input_dialog.dart';
import '../../../shell/app_top_bar.dart';
import '../../flashcards/providers/flashcards_providers.dart';
import '../../quiz/providers/quiz_providers.dart';
import '../providers/auth_provider.dart';

/// Full-screen profile / account page.
///
/// Shown via the top-bar avatar everywhere (Home, Quiz, Files, etc.).
/// Sections:
///   * identity (display name + email + avatar)
///   * account (reset password)
///   * appearance (theme: system / light / dark)
///   * language (system / English / Arabic)
///   * connection (one-tap probe of GET /test/me)
///   * danger zone (log out)
class ProfilePage extends ConsumerStatefulWidget {
  const ProfilePage({super.key});

  @override
  ConsumerState<ProfilePage> createState() => _ProfilePageState();
}

enum _ConnectionState { unknown, checking, ok, error }

class _ProfilePageState extends ConsumerState<ProfilePage> {
  _ConnectionState _connection = _ConnectionState.unknown;
  String? _connectionDetail;
  bool _loggingOut = false;
  bool _resettingPassword = false;

  Future<void> _checkConnection() async {
    setState(() {
      _connection = _ConnectionState.checking;
      _connectionDetail = null;
    });
    try {
      final dio = ref.read(dioProvider);
      final res = await dio.get<Map<String, dynamic>>(
        '/test/me',
        options: Options(
          receiveTimeout: const Duration(seconds: 8),
          sendTimeout: const Duration(seconds: 8),
        ),
      );
      developer.log(
        'connection-check ok: status=${res.statusCode}',
        name: 'ProfilePage',
      );
      if (!mounted) return;
      setState(() {
        _connection = _ConnectionState.ok;
        _connectionDetail = 'HTTP ${res.statusCode ?? 200}';
      });
    } on DioException catch (e) {
      developer.log(
        'connection-check failed: type=${e.type} status=${e.response?.statusCode}',
        name: 'ProfilePage',
      );
      if (!mounted) return;
      setState(() {
        _connection = _ConnectionState.error;
        _connectionDetail = e.response?.statusCode != null
            ? 'HTTP ${e.response!.statusCode}'
            : e.type.name;
      });
    } catch (e) {
      developer.log('connection-check error: $e', name: 'ProfilePage');
      if (!mounted) return;
      setState(() {
        _connection = _ConnectionState.error;
        _connectionDetail = 'Unknown error';
      });
    }
  }

  Future<void> _logout() async {
    if (_loggingOut) return;
    setState(() => _loggingOut = true);
    try {
      await ref.read(authControllerProvider.notifier).logout();
      if (!mounted) return;
      context.go('/login');
    } finally {
      if (mounted) setState(() => _loggingOut = false);
    }
  }

  Future<void> _openThemeSheet() async {
    final current = ref.read(themeModeControllerProvider);
    final picked = await showModalBottomSheet<ThemeMode>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) => _ThemeSheet(current: current),
    );
    if (picked != null && mounted) {
      await ref.read(themeModeControllerProvider.notifier).setMode(picked);
    }
  }

  Future<void> _openLocaleSheet() async {
    final current = ref.read(localeControllerProvider);
    final picked = await showModalBottomSheet<AppLocaleOption>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) => _LocaleSheet(currentLocale: current),
    );
    if (picked != null && mounted) {
      await ref
          .read(localeControllerProvider.notifier)
          .setLocale(picked.locale);
    }
  }

  Future<void> _openResetPasswordDialog() async {
    final user = ref.read(authControllerProvider).user;
    final email = await NameInputDialog.show(
      context,
      title: 'Reset password',
      fieldLabel: 'Email',
      initialValue: user?.email ?? '',
      description: "We'll email you a secure link to reset your password.",
      confirmLabel: 'Send link',
      keyboardType: TextInputType.emailAddress,
      disallowSlashes: false,
      maxLength: 200,
      validator: (value) {
        if (value.isEmpty) return 'Email is required.';
        if (!value.contains('@') || !value.contains('.')) {
          return 'Enter a valid email.';
        }
        return null;
      },
    );
    if (email == null || email.isEmpty || !mounted) return;

    setState(() => _resettingPassword = true);
    final message = await ref
        .read(authControllerProvider.notifier)
        .requestPasswordReset(email: email);
    if (!mounted) return;
    setState(() => _resettingPassword = false);
    final scaffold = ScaffoldMessenger.of(context);
    if (message != null) {
      scaffold.showSnackBar(
        SnackBar(
          backgroundColor: AppColors.surface,
          content: Row(
            children: [
              const Icon(Icons.mark_email_read_rounded,
                  color: AppColors.success, size: 18),
              const SizedBox(width: 8),
              Expanded(child: Text(message)),
            ],
          ),
        ),
      );
    } else {
      final err = ref.read(authControllerProvider).error ??
          'Could not send reset email.';
      scaffold.showSnackBar(
        SnackBar(
          backgroundColor: AppColors.surface,
          content: Row(
            children: [
              const Icon(Icons.error_outline,
                  color: AppColors.error, size: 18),
              const SizedBox(width: 8),
              Expanded(child: Text(err)),
            ],
          ),
        ),
      );
    }
    ref.read(authControllerProvider.notifier).clearMessages();
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);
    final user = auth.user;
    final theme = ref.watch(themeModeControllerProvider);
    final locale = ref.watch(localeControllerProvider);
    final activity = ref.watch(activityControllerProvider);
    // The profile "Decks" / "Quizzes" stats reflect the user's actual
    // library — the number of flashcard decks and quiz sets they own —
    // not the activity-log counters (which track reviews/completions and
    // tend to confuse people on a profile screen).
    final decksState = ref.watch(flashcardsListControllerProvider);
    final quizState = ref.watch(quizListControllerProvider);

    final localeOption = supportedLocaleOptions.firstWhere(
      (o) => (o.locale?.toLanguageTag() ?? 'system') ==
          (locale?.toLanguageTag() ?? 'system'),
      orElse: () => supportedLocaleOptions.first,
    );

    return Scaffold(
      appBar: AppTopBar(
        title: 'Profile',
        showAvatar: false,
        onBackTap: () {
          if (context.canPop()) {
            context.pop();
          } else {
            context.go('/home');
          }
        },
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.pageHorizontal,
            AppSpacing.lg,
            AppSpacing.pageHorizontal,
            AppSpacing.xl2,
          ),
          children: [
            _IdentityCard(
              displayName: user?.displayName ?? 'Guest',
              email: user?.email,
              initials: user?.initials ?? 'G',
              streakDays: activity.streakDays,
              decksCount: decksState.decks.length,
              decksLoading:
                  decksState.isLoading && decksState.decks.isEmpty,
              quizSetsCount: quizState.sets.length,
              quizSetsLoading:
                  quizState.isLoading && quizState.sets.isEmpty,
            ),
            const SizedBox(height: AppSpacing.xl),
            const _SectionLabel(label: 'Account'),
            _ActionRow(
              icon: Icons.lock_reset_rounded,
              title: 'Reset password',
              subtitle: 'Get a secure recovery link by email.',
              trailing: _resettingPassword
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : null,
              onTap: _resettingPassword ? null : _openResetPasswordDialog,
            ),
            const SizedBox(height: AppSpacing.lg),
            const _SectionLabel(label: 'Appearance'),
            _ActionRow(
              icon: _iconForTheme(theme),
              title: 'Theme',
              subtitle: _labelForTheme(theme),
              onTap: _openThemeSheet,
            ),
            const SizedBox(height: AppSpacing.lg),
            const _SectionLabel(label: 'Language'),
            _ActionRow(
              icon: Icons.translate_rounded,
              title: 'App language',
              subtitle:
                  '${localeOption.englishName} · ${localeOption.nativeName}',
              onTap: _openLocaleSheet,
            ),
            const SizedBox(height: AppSpacing.lg),
            const _SectionLabel(label: 'Backend'),
            _ConnectionCard(
              state: _connection,
              detail: _connectionDetail,
              baseUrl: ApiConfig.baseUrl,
              onCheck: _checkConnection,
            ),
            const SizedBox(height: AppSpacing.xl),
            const _SectionLabel(label: 'Danger zone'),
            _DangerRow(
              loading: _loggingOut,
              onTap: _loggingOut ? null : _logout,
            ),
          ],
        ),
      ),
    );
  }

  static IconData _iconForTheme(ThemeMode mode) {
    return switch (mode) {
      ThemeMode.light => Icons.light_mode_rounded,
      ThemeMode.dark => Icons.dark_mode_rounded,
      ThemeMode.system => Icons.brightness_auto_rounded,
    };
  }

  static String _labelForTheme(ThemeMode mode) {
    return switch (mode) {
      ThemeMode.light => 'Light · always light',
      ThemeMode.dark => 'Dark · always dark',
      ThemeMode.system => 'System · matches device',
    };
  }
}

class _IdentityCard extends StatelessWidget {
  const _IdentityCard({
    required this.displayName,
    required this.email,
    required this.initials,
    required this.streakDays,
    required this.decksCount,
    required this.decksLoading,
    required this.quizSetsCount,
    required this.quizSetsLoading,
  });

  final String displayName;
  final String? email;
  final String initials;
  final int streakDays;
  final int decksCount;
  final bool decksLoading;
  final int quizSetsCount;
  final bool quizSetsLoading;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      glow: true,
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                      color: AppColors.borderStrong, width: 1.2),
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [AppColors.indigo500, AppColors.purple500],
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  initials.toUpperCase(),
                  style: AppTypography.titleLg.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(displayName, style: AppTypography.titleLg),
                    const SizedBox(height: 2),
                    Text(
                      email ?? 'Not signed in',
                      style: AppTypography.bodySm
                          .copyWith(color: AppColors.textMuted),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          Row(
            children: [
              Expanded(
                child: _MiniStat(
                  icon: Icons.local_fire_department_rounded,
                  label: 'Streak',
                  value: '$streakDays ${streakDays == 1 ? 'day' : 'days'}',
                  color: AppColors.warning,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: _MiniStat(
                  icon: Icons.style_rounded,
                  label: 'Decks',
                  value: decksLoading ? '—' : '$decksCount',
                  color: AppColors.indigo300,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: _MiniStat(
                  icon: Icons.psychology_alt_rounded,
                  label: 'Quizzes',
                  value: quizSetsLoading ? '—' : '$quizSetsCount',
                  color: AppColors.purple300,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm, vertical: AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.whiteAlpha02,
        borderRadius: BorderRadius.circular(AppRadii.sm),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 14),
              const SizedBox(width: 6),
              Text(label,
                  style: AppTypography.captionSm
                      .copyWith(color: AppColors.textMuted)),
            ],
          ),
          const SizedBox(height: 4),
          Text(value, style: AppTypography.titleMd),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.xs,
        AppSpacing.sm,
        0,
        AppSpacing.sm,
      ),
      child: Text(
        label.toUpperCase(),
        style: AppTypography.captionSm.copyWith(
          color: AppColors.textMuted,
          letterSpacing: 1.2,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.trailing,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      onTap: onTap,
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.indigoAlpha10,
              borderRadius: BorderRadius.circular(AppRadii.sm),
              border: Border.all(color: AppColors.indigoAlpha25),
            ),
            alignment: Alignment.center,
            child: Icon(icon, color: AppColors.indigo300, size: 20),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppTypography.titleMd),
                const SizedBox(height: 2),
                Text(subtitle,
                    style: AppTypography.captionMd
                        .copyWith(color: AppColors.textMuted),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
          if (trailing != null)
            trailing!
          else
            const Icon(Icons.chevron_right_rounded,
                color: AppColors.textMuted),
        ],
      ),
    );
  }
}

class _ConnectionCard extends StatelessWidget {
  const _ConnectionCard({
    required this.state,
    required this.detail,
    required this.baseUrl,
    required this.onCheck,
  });

  final _ConnectionState state;
  final String? detail;
  final String baseUrl;
  final VoidCallback onCheck;

  @override
  Widget build(BuildContext context) {
    final (icon, label, color) = switch (state) {
      _ConnectionState.unknown => (
          Icons.cloud_outlined,
          'Tap to check connection',
          AppColors.textSecondary,
        ),
      _ConnectionState.checking => (
          Icons.refresh_rounded,
          'Checking…',
          AppColors.indigo300,
        ),
      _ConnectionState.ok => (
          Icons.cloud_done_rounded,
          'Connected${detail != null ? ' · $detail' : ''}',
          AppColors.success,
        ),
      _ConnectionState.error => (
          Icons.cloud_off_rounded,
          'No connection${detail != null ? ' · $detail' : ''}',
          AppColors.error,
        ),
    };

    return GlassCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      onTap: state == _ConnectionState.checking ? null : onCheck,
      child: Row(
        children: [
          if (state == _ConnectionState.checking)
            const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.indigo300,
              ),
            )
          else
            Icon(icon, color: color, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: AppTypography.bodyMd.copyWith(color: color)),
                const SizedBox(height: 2),
                Text(
                  baseUrl,
                  style: AppTypography.captionMd
                      .copyWith(color: AppColors.textMuted),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
        ],
      ),
    );
  }
}

class _DangerRow extends StatelessWidget {
  const _DangerRow({required this.loading, required this.onTap});

  final bool loading;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      onTap: onTap,
      padding: const EdgeInsets.all(AppSpacing.md),
      borderColor: AppColors.error.withValues(alpha: 0.4),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.error.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(AppRadii.sm),
              border:
                  Border.all(color: AppColors.error.withValues(alpha: 0.35)),
            ),
            alignment: Alignment.center,
            child: const Icon(Icons.logout_rounded,
                color: AppColors.error, size: 20),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Log out',
                    style: AppTypography.titleMd
                        .copyWith(color: AppColors.error)),
                const SizedBox(height: 2),
                Text('Sign out and clear local credentials.',
                    style: AppTypography.captionMd
                        .copyWith(color: AppColors.textMuted)),
              ],
            ),
          ),
          if (loading)
            const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.error,
              ),
            )
          else
            const Icon(Icons.chevron_right_rounded,
                color: AppColors.textMuted),
        ],
      ),
    );
  }
}

class _ThemeSheet extends StatelessWidget {
  const _ThemeSheet({required this.current});

  final ThemeMode current;

  @override
  Widget build(BuildContext context) {
    Widget tile(ThemeMode mode, IconData icon, String title, String subtitle) {
      final isCurrent = mode == current;
      return ListTile(
        leading: Icon(icon, color: AppColors.indigo300),
        title: Text(title, style: AppTypography.bodyMd),
        subtitle: Text(subtitle,
            style: AppTypography.captionMd
                .copyWith(color: AppColors.textMuted)),
        trailing: isCurrent
            ? const Icon(Icons.check_rounded, color: AppColors.indigo300)
            : null,
        onTap: () => Navigator.of(context).pop(mode),
      );
    }

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(0, 12, 0, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.borderDefault,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 12),
            tile(ThemeMode.system, Icons.brightness_auto_rounded,
                'System default', 'Match your device'),
            tile(ThemeMode.light, Icons.light_mode_rounded, 'Light',
                'Always light'),
            tile(ThemeMode.dark, Icons.dark_mode_rounded, 'Dark',
                'Always dark · brand default'),
          ],
        ),
      ),
    );
  }
}

class _LocaleSheet extends StatelessWidget {
  const _LocaleSheet({required this.currentLocale});

  final Locale? currentLocale;

  @override
  Widget build(BuildContext context) {
    final currentTag = currentLocale?.toLanguageTag() ?? 'system';
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(0, 12, 0, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.borderDefault,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 12),
            for (final option in supportedLocaleOptions)
              ListTile(
                leading: const Icon(Icons.translate_rounded,
                    color: AppColors.indigo300),
                title: Text(
                  option.nativeName,
                  style: AppTypography.bodyMd,
                ),
                subtitle: Text(option.englishName,
                    style: AppTypography.captionMd
                        .copyWith(color: AppColors.textMuted)),
                trailing: option.code == currentTag
                    ? const Icon(Icons.check_rounded,
                        color: AppColors.indigo300)
                    : null,
                onTap: () => Navigator.of(context).pop(option),
              ),
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
              child: Text(
                'Material widgets and the layout direction (LTR / RTL) follow your choice. App copy is currently English; Arabic translations are coming.',
                style: AppTypography.captionSm
                    .copyWith(color: AppColors.textMuted),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

