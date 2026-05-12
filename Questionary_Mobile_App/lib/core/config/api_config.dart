import 'package:flutter/foundation.dart';

/// Resolves the FastAPI backend base URL.
///
/// Priority:
///   1. `--dart-define=API_BASE_URL=...` (compile-time override; always wins)
///   2. Android emulator → `http://10.0.2.2:8000`
///   3. Web / iOS simulator / desktop → `http://localhost:8000`
class ApiConfig {
  const ApiConfig._();

  static const String _overrideBaseUrl =
      String.fromEnvironment('API_BASE_URL');

  static String get baseUrl {
    if (_overrideBaseUrl.isNotEmpty) return _overrideBaseUrl;
    if (kIsWeb) return 'http://localhost:8000';
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return 'http://10.0.2.2:8000';
      case TargetPlatform.iOS:
      case TargetPlatform.macOS:
      case TargetPlatform.linux:
      case TargetPlatform.windows:
      case TargetPlatform.fuchsia:
        return 'http://localhost:8000';
    }
  }

  /// Connect timeout for outgoing HTTP requests.
  static const connectTimeout = Duration(seconds: 15);

  /// Receive timeout for outgoing HTTP requests (longer for AI endpoints).
  static const receiveTimeout = Duration(seconds: 60);

  /// True when the current build is using a custom backend URL.
  static bool get hasOverride => _overrideBaseUrl.isNotEmpty;
}
