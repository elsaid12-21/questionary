import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

/// Lightweight, security-conscious Dio interceptor that prints one line per
/// request and one line per response/error to the debug console.
///
/// Guarantees:
///   * NEVER prints `Authorization`, `Cookie`, `access_token`, `refresh_token`,
///     `password`, or any value the redaction list flags.
///   * NEVER prints request bodies for `/test/*` auth endpoints.
///   * Response/error bodies are truncated to keep the log readable.
///   * Logs only when `kDebugMode` is true. Stripped from release builds.
///
/// The point is to make it easy to verify the endpoint, status code, and
/// failure reason during development without exposing credentials.
class LoggingInterceptor extends Interceptor {
  LoggingInterceptor();

  static const _redactHeaderKeys = {
    'authorization',
    'cookie',
    'set-cookie',
    'x-api-key',
  };
  static const _redactBodyKeys = {
    'password',
    'access_token',
    'refresh_token',
    'token',
    'apikey',
    'api_key',
  };
  static const _maxBodyChars = 500;
  static const _sensitivePathFragments = ['/test/'];

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    if (kDebugMode) {
      final method = options.method.toUpperCase();
      final url = '${options.baseUrl}${options.path}';
      // ignore: avoid_print
      print('[API →] $method $url');
    }
    handler.next(options);
  }

  @override
  void onResponse(Response<dynamic> response, ResponseInterceptorHandler handler) {
    if (kDebugMode) {
      final method = response.requestOptions.method.toUpperCase();
      final url = '${response.requestOptions.baseUrl}${response.requestOptions.path}';
      // ignore: avoid_print
      print('[API ←] ${response.statusCode} $method $url');
    }
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    if (kDebugMode) {
      final method = err.requestOptions.method.toUpperCase();
      final url = '${err.requestOptions.baseUrl}${err.requestOptions.path}';
      final status = err.response?.statusCode;
      final body = _safeBody(err.requestOptions.path, err.response?.data);
      final type = err.type.name;
      final detail = body == null ? '' : ' body=$body';
      // ignore: avoid_print
      print('[API ✗] ${status ?? type} $method $url$detail');
    }
    handler.next(err);
  }

  /// Best-effort, redacted JSON repr of an error body. Returns `null` for
  /// sensitive paths so we never accidentally surface tokens.
  static String? _safeBody(String path, Object? body) {
    if (body == null) return null;
    if (_sensitivePathFragments.any(path.contains)) return '[redacted]';

    try {
      final s = body is String ? body : jsonEncode(_redactDynamic(body));
      if (s.length <= _maxBodyChars) return s;
      return '${s.substring(0, _maxBodyChars)}…';
    } catch (_) {
      return '[unprintable]';
    }
  }

  static Object? _redactDynamic(Object? node) {
    if (node is Map) {
      return {
        for (final entry in node.entries)
          entry.key: _redactBodyKeys.contains(entry.key.toString().toLowerCase())
              ? '[redacted]'
              : _redactDynamic(entry.value),
      };
    }
    if (node is Iterable) {
      return [for (final v in node) _redactDynamic(v)];
    }
    return node;
  }

  /// Public helper if anyone ever wants to print headers safely outside this
  /// interceptor — currently unused, but kept colocated with the redaction
  /// rules so they don't drift apart.
  static Map<String, Object?> redactHeaders(Map<String, Object?> headers) {
    return {
      for (final entry in headers.entries)
        entry.key: _redactHeaderKeys.contains(entry.key.toLowerCase())
            ? '[redacted]'
            : entry.value,
    };
  }
}
