import 'dart:async';

import 'package:dio/dio.dart';

import '../../features/auth/data/auth_api.dart';
import '../../features/auth/data/token_storage.dart';

/// Marker key on `RequestOptions.extra` used to:
///   • opt OUT of attaching the Bearer token (e.g. for `/test/signin`).
///   • mark a request as already-retried after a refresh, so a second 401
///     does not loop.
class AuthRequestExtras {
  const AuthRequestExtras._();
  static const skipAuth = 'skipAuth';
  static const retried = 'authRetried';
}

/// Dio interceptor that:
///   1. Attaches `Authorization: Bearer <accessToken>` when one is stored
///      and the request is not opted out via `extra[skipAuth] == true`.
///   2. On a 401 response, exchanges the stored refresh token for a fresh
///      pair via `/test/refresh`, persists them, and retries the original
///      request once.
///   3. Coalesces concurrent refreshes so multiple in-flight requests share
///      a single refresh roundtrip.
///   4. If refresh fails, clears storage and invokes `onAuthFailure` so the
///      app can sign the user out.
class AuthInterceptor extends Interceptor {
  AuthInterceptor({
    required this.tokenStorage,
    required this.refreshApi,
    required this.dio,
    required this.onAuthFailure,
  });

  /// Where the access + refresh tokens live.
  final TokenStorage tokenStorage;

  /// `AuthApi` bound to a Dio instance WITHOUT this interceptor — used to
  /// hit `/test/refresh` without recursive interception.
  final AuthApi refreshApi;

  /// The Dio instance this interceptor is attached to. Used to replay the
  /// original request after a successful refresh.
  final Dio dio;

  /// Callback fired when the session is no longer recoverable. Wired in the
  /// router/provider layer to clear app state and route to `/login`.
  final FutureOr<void> Function() onAuthFailure;

  Completer<bool>? _refreshInflight;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final skip = options.extra[AuthRequestExtras.skipAuth] == true;
    if (!skip) {
      final token = await tokenStorage.readAccessToken();
      if (token != null && token.isNotEmpty) {
        options.headers['Authorization'] = 'Bearer $token';
      }
    }
    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final status = err.response?.statusCode;
    final retried = err.requestOptions.extra[AuthRequestExtras.retried] == true;
    final skip = err.requestOptions.extra[AuthRequestExtras.skipAuth] == true;

    if (status != 401 || retried || skip) {
      return handler.next(err);
    }

    final refreshed = await _refreshOnce();
    if (!refreshed) {
      await onAuthFailure();
      return handler.next(err);
    }

    final newToken = await tokenStorage.readAccessToken();
    if (newToken == null || newToken.isEmpty) {
      await onAuthFailure();
      return handler.next(err);
    }

    final retryOptions = err.requestOptions
      ..extra[AuthRequestExtras.retried] = true
      ..headers['Authorization'] = 'Bearer $newToken';

    try {
      final response = await dio.fetch<dynamic>(retryOptions);
      handler.resolve(response);
    } on DioException catch (e) {
      handler.next(e);
    }
  }

  /// Performs a refresh roundtrip. Concurrent callers share the same future,
  /// so only one `/test/refresh` request goes out at a time.
  Future<bool> _refreshOnce() async {
    final existing = _refreshInflight;
    if (existing != null) return existing.future;

    final completer = Completer<bool>();
    _refreshInflight = completer;

    () async {
      try {
        final refreshToken = await tokenStorage.readRefreshToken();
        if (refreshToken == null || refreshToken.isEmpty) {
          completer.complete(false);
          return;
        }
        final res = await refreshApi.refresh(refreshToken: refreshToken);
        if (res.accessToken.isEmpty) {
          completer.complete(false);
          return;
        }
        await tokenStorage.updateTokens(
          accessToken: res.accessToken,
          refreshToken: res.refreshToken,
        );
        completer.complete(true);
      } catch (_) {
        await tokenStorage.clear();
        completer.complete(false);
      } finally {
        _refreshInflight = null;
      }
    }();

    return completer.future;
  }
}
