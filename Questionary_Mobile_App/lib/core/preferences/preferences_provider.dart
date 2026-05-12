import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// App-wide [SharedPreferences] singleton.
///
/// Bootstrapped in `main()` and overridden into `ProviderScope` so every
/// downstream provider can read it synchronously. NEVER call this provider
/// without first overriding it.
final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError(
    'sharedPreferencesProvider must be overridden in main()',
  );
});
