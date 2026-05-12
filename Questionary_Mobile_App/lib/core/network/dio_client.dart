import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/data/auth_api.dart';
import '../../features/auth/data/token_storage.dart';
import '../config/api_config.dart';
import 'auth_event_bus.dart';
import 'auth_interceptor.dart';
import 'logging_interceptor.dart';

/// `flutter_secure_storage`-backed token store, shared app-wide.
final tokenStorageProvider = Provider<TokenStorage>((ref) {
  return SecureTokenStorage();
});

BaseOptions _baseOptions() => BaseOptions(
      baseUrl: ApiConfig.baseUrl,
      connectTimeout: ApiConfig.connectTimeout,
      receiveTimeout: ApiConfig.receiveTimeout,
      contentType: 'application/json',
      responseType: ResponseType.json,
      headers: {'Accept': 'application/json'},
    );

/// "Raw" Dio with NO interceptors — used to hit `/test/refresh` from inside
/// the auth interceptor without recursing.
final refreshDioProvider = Provider<Dio>((ref) {
  return Dio(_baseOptions());
});

/// `AuthApi` bound to the raw Dio. Safe to call inside the interceptor.
final refreshAuthApiProvider = Provider<AuthApi>((ref) {
  return AuthApi(ref.watch(refreshDioProvider));
});

/// The main Dio every feature should use. Has the auth interceptor attached.
///
/// Note: this provider intentionally does NOT depend on `authController` —
/// auth-failure notifications go through `authEventBusProvider` instead, to
/// keep dependencies acyclic between Dio and AuthController.
final dioProvider = Provider<Dio>((ref) {
  final dio = Dio(_baseOptions());
  final bus = ref.watch(authEventBusProvider);
  dio.interceptors.addAll([
    AuthInterceptor(
      tokenStorage: ref.watch(tokenStorageProvider),
      refreshApi: ref.watch(refreshAuthApiProvider),
      dio: dio,
      onAuthFailure: bus.emitAuthExpired,
    ),
    LoggingInterceptor(),
  ]);
  return dio;
});

/// `AuthApi` bound to the main Dio. Use this for everything except refresh.
final authApiProvider = Provider<AuthApi>((ref) {
  return AuthApi(ref.watch(dioProvider));
});
