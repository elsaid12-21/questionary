import 'auth_api.dart';
import 'token_storage.dart';

/// Lightweight identity model exposed to the UI layer.
class AuthUser {
  const AuthUser({
    required this.id,
    required this.email,
    this.username,
    this.avatarUrl,
  });

  factory AuthUser.fromSession(StoredSession session) => AuthUser(
        id: session.userId,
        email: session.email,
        username: session.username,
      );

  final String id;
  final String email;
  final String? username;
  final String? avatarUrl;

  String get displayName =>
      (username != null && username!.isNotEmpty) ? username! : email;

  String get initials {
    final source = (username?.isNotEmpty ?? false) ? username! : email;
    return source.isEmpty ? '?' : source[0].toUpperCase();
  }
}

/// Result of a register call. When the backend is configured to require
/// email confirmation, `user.id`/`user.email` are still populated but
/// [needsEmailConfirmation] is `true` and no tokens are stored.
class AuthSignupResult {
  const AuthSignupResult({
    required this.user,
    required this.needsEmailConfirmation,
  });

  final AuthUser user;
  final bool needsEmailConfirmation;
}

abstract class AuthRepository {
  /// POST `/test/signin` — persists tokens on success.
  Future<AuthUser> login({required String email, required String password});

  /// POST `/test/signup` — persists tokens on success, OR returns
  /// `needsEmailConfirmation: true` when the backend returns no tokens.
  Future<AuthSignupResult> register({
    required String email,
    required String password,
    required String username,
  });

  /// Clears stored credentials. Does not call the backend.
  Future<void> logout();

  /// Reads any persisted credentials and returns the user, or `null` if
  /// none. Does NOT validate the token over the network — the auth
  /// interceptor will refresh on first 401.
  Future<AuthUser?> restoreSession();

  /// POST `/test/reset-password`. Always succeeds from the caller's
  /// perspective; returns a user-friendly status string.
  Future<String> requestPasswordReset({required String email});
}

/// `Dio` + `flutter_secure_storage`-backed implementation.
class DioAuthRepository implements AuthRepository {
  DioAuthRepository({
    required AuthApi api,
    required TokenStorage tokenStorage,
  })  : _api = api,
        _storage = tokenStorage;

  final AuthApi _api;
  final TokenStorage _storage;

  @override
  Future<AuthUser> login({
    required String email,
    required String password,
  }) async {
    final res = await _api.signin(email: email, password: password);
    if (!res.hasTokens) {
      // Should not happen for /test/signin in practice, but guard anyway.
      throw StateError('Server did not return an access token.');
    }
    final session = StoredSession(
      accessToken: res.accessToken,
      refreshToken: res.refreshToken,
      userId: res.userId,
      email: res.email.isNotEmpty ? res.email : email,
    );
    await _storage.saveSession(session);
    return AuthUser.fromSession(session);
  }

  @override
  Future<AuthSignupResult> register({
    required String email,
    required String password,
    required String username,
  }) async {
    final res = await _api.signup(
      email: email,
      password: password,
      username: username,
      displayName: username,
    );

    if (!res.hasTokens) {
      // Email confirmation required — DO NOT persist tokens.
      return AuthSignupResult(
        user: AuthUser(
          id: res.userId,
          email: res.email.isNotEmpty ? res.email : email,
          username: username,
        ),
        needsEmailConfirmation: true,
      );
    }

    final session = StoredSession(
      accessToken: res.accessToken,
      refreshToken: res.refreshToken,
      userId: res.userId,
      email: res.email.isNotEmpty ? res.email : email,
      username: username,
    );
    await _storage.saveSession(session);
    return AuthSignupResult(
      user: AuthUser.fromSession(session),
      needsEmailConfirmation: false,
    );
  }

  @override
  Future<void> logout() => _storage.clear();

  @override
  Future<AuthUser?> restoreSession() async {
    final session = await _storage.readSession();
    if (session == null) return null;
    return AuthUser.fromSession(session);
  }

  @override
  Future<String> requestPasswordReset({required String email}) {
    return _api.resetPassword(email: email);
  }
}
