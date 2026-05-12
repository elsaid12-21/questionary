import 'package:dio/dio.dart';

import '../../../core/network/api_exception.dart';

/// Raw response shape returned by `/test/signin`, `/test/signup`,
/// `/test/refresh`. `accessToken` may be empty on signup when Supabase
/// requires email confirmation — callers must check.
class AuthResponseDto {
  const AuthResponseDto({
    required this.accessToken,
    required this.refreshToken,
    required this.userId,
    required this.email,
  });

  factory AuthResponseDto.fromJson(Map<String, dynamic> json) {
    return AuthResponseDto(
      accessToken: (json['access_token'] as String?) ?? '',
      refreshToken: (json['refresh_token'] as String?) ?? '',
      userId: (json['user_id'] as String?) ?? '',
      email: (json['email'] as String?) ?? '',
    );
  }

  final String accessToken;
  final String refreshToken;
  final String userId;
  final String email;

  bool get hasTokens => accessToken.isNotEmpty;
}

/// Thin client for the FastAPI `/test/*` auth endpoints.
///
/// Holds NO state — token reads/writes are handled by `TokenStorage`.
/// The `Dio` instance passed in determines whether the request is subject
/// to the auth interceptor (the refresh path uses a separate "raw" Dio).
class AuthApi {
  AuthApi(this._dio);

  final Dio _dio;

  Future<AuthResponseDto> signin({
    required String email,
    required String password,
  }) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        '/test/signin',
        data: {'email': email, 'password': password},
      );
      return AuthResponseDto.fromJson(res.data ?? const {});
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  Future<AuthResponseDto> signup({
    required String email,
    required String password,
    required String username,
    String? displayName,
  }) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        '/test/signup',
        data: {
          'email': email,
          'password': password,
          'username': username,
          if (displayName != null && displayName.isNotEmpty)
            'display_name': displayName,
        },
      );
      return AuthResponseDto.fromJson(res.data ?? const {});
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  Future<AuthResponseDto> refresh({required String refreshToken}) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        '/test/refresh',
        data: {'refresh_token': refreshToken},
      );
      return AuthResponseDto.fromJson(res.data ?? const {});
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  Future<Map<String, dynamic>> me() async {
    try {
      final res = await _dio.get<Map<String, dynamic>>('/test/me');
      return res.data ?? const {};
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  /// `POST /test/reset-password` — triggers a Supabase recovery email.
  ///
  /// The backend always returns 200 with a generic message regardless of
  /// whether the email exists. Callers should treat this as a fire-and-
  /// forget action and tell the user to check their inbox.
  Future<String> resetPassword({required String email}) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        '/test/reset-password',
        data: {'email': email},
      );
      final data = res.data ?? const {};
      return (data['message'] as String?) ??
          'If that email is registered, a password reset link has been sent.';
    } catch (e) {
      throw ApiException.from(e);
    }
  }
}
