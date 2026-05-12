import 'dart:convert';

import 'package:dio/dio.dart';

/// User-friendly wrapper around `DioException`.
///
/// FastAPI surfaces upstream Supabase errors via `HTTPException(detail=...)`,
/// where `detail` is sometimes a plain string and sometimes a JSON-encoded
/// payload like `{"msg": "Invalid login credentials"}` or
/// `{"error_description": "..."}`. This class digs through both shapes and
/// produces a single human-readable message.
class ApiException implements Exception {
  ApiException({
    required this.message,
    this.statusCode,
    this.code,
    this.isNetwork = false,
  });

  final String message;
  final int? statusCode;
  final String? code;
  final bool isNetwork;

  @override
  String toString() => 'ApiException($statusCode): $message';

  /// Convert any error thrown by Dio into a friendly `ApiException`.
  static ApiException from(Object error) {
    if (error is ApiException) return error;
    if (error is! DioException) {
      return ApiException(message: error.toString());
    }

    // Network / timeout / connection errors.
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return ApiException(
          message: 'The server took too long to respond. Check your connection and try again.',
          isNetwork: true,
        );
      case DioExceptionType.connectionError:
      case DioExceptionType.unknown:
        return ApiException(
          message: 'Could not reach the server. Make sure the backend is running and your device is online.',
          isNetwork: true,
        );
      case DioExceptionType.cancel:
        return ApiException(message: 'Request was cancelled.');
      case DioExceptionType.badCertificate:
        return ApiException(message: 'The server certificate is not trusted.');
      case DioExceptionType.badResponse:
        break;
    }

    final response = error.response;
    final status = response?.statusCode;
    final detail = _extractDetail(response?.data);

    return ApiException(
      message: detail ?? _defaultMessageForStatus(status),
      statusCode: status,
    );
  }

  static String? _extractDetail(Object? body) {
    if (body == null) return null;
    if (body is String) {
      // Try to parse as JSON in case it is a stringified error.
      final parsed = _tryDecode(body);
      if (parsed != null) return _extractDetail(parsed);
      return body.isEmpty ? null : body;
    }
    if (body is Map) {
      // FastAPI: { "detail": ... }
      final detail = body['detail'] ?? body['message'] ?? body['msg'];
      if (detail is String) {
        final parsed = _tryDecode(detail);
        if (parsed != null) return _extractDetail(parsed);
        return detail;
      }
      if (detail is Map) {
        return _extractDetail(detail);
      }
      // Direct Supabase shapes.
      final supa = body['msg'] ??
          body['message'] ??
          body['error_description'] ??
          body['error'];
      if (supa is String) return supa;
      return null;
    }
    return body.toString();
  }

  static dynamic _tryDecode(String s) {
    final t = s.trim();
    if (!(t.startsWith('{') || t.startsWith('['))) return null;
    try {
      return jsonDecode(t);
    } catch (_) {
      return null;
    }
  }

  static String _defaultMessageForStatus(int? status) {
    switch (status) {
      case 400:
        return 'Invalid request.';
      case 401:
        return 'Email or password is incorrect.';
      case 403:
        return 'You do not have permission to perform this action.';
      case 404:
        return 'The requested resource was not found.';
      case 409:
        return 'This account already exists.';
      case 422:
        return 'Some fields are invalid. Please review and try again.';
      case 429:
        return 'Too many attempts. Please wait a moment and try again.';
      case 500:
      case 502:
      case 503:
        return 'The server is having trouble. Please try again shortly.';
      default:
        return 'Something went wrong. Please try again.';
    }
  }
}
