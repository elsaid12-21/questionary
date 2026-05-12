import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../preferences/preferences_provider.dart';

/// Languages the app advertises in its language picker.
class AppLocaleOption {
  const AppLocaleOption({
    required this.locale,
    required this.englishName,
    required this.nativeName,
  });

  /// `null` means "follow system locale".
  final Locale? locale;
  final String englishName;
  final String nativeName;

  bool get isSystem => locale == null;

  String get code => locale?.toLanguageTag() ?? 'system';
}

const supportedLocaleOptions = <AppLocaleOption>[
  AppLocaleOption(
    locale: null,
    englishName: 'System default',
    nativeName: 'System default',
  ),
  AppLocaleOption(
    locale: Locale('en'),
    englishName: 'English',
    nativeName: 'English',
  ),
  AppLocaleOption(
    locale: Locale('ar'),
    englishName: 'Arabic',
    nativeName: 'العربية',
  ),
];

/// The locales `MaterialApp` advertises as supported. Keep in sync with the
/// list above (excluding the "system default" entry).
const appSupportedLocales = <Locale>[
  Locale('en'),
  Locale('ar'),
];

/// Persisted, app-wide [Locale] override.
class LocaleController extends StateNotifier<Locale?> {
  LocaleController(this._prefs) : super(_load(_prefs));

  static const _key = 'app.locale';

  final SharedPreferences _prefs;

  static Locale? _load(SharedPreferences prefs) {
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty || raw == 'system') return null;
    final parts = raw.split('-');
    if (parts.length == 1) return Locale(parts[0]);
    return Locale(parts[0], parts[1]);
  }

  Future<void> setLocale(Locale? locale) async {
    state = locale;
    if (locale == null) {
      await _prefs.setString(_key, 'system');
    } else {
      await _prefs.setString(_key, locale.toLanguageTag());
    }
  }
}

final localeControllerProvider =
    StateNotifierProvider<LocaleController, Locale?>((ref) {
  return LocaleController(ref.watch(sharedPreferencesProvider));
});
