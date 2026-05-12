import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Snapshot of all credentials & cached identity stored on the device.
class StoredSession {
  const StoredSession({
    required this.accessToken,
    required this.refreshToken,
    required this.userId,
    required this.email,
    this.username,
  });

  final String accessToken;
  final String refreshToken;
  final String userId;
  final String email;
  final String? username;
}

/// Persists & retrieves the auth tokens + minimal user identity.
abstract class TokenStorage {
  Future<String?> readAccessToken();
  Future<String?> readRefreshToken();
  Future<StoredSession?> readSession();
  Future<void> saveSession(StoredSession session);
  Future<void> updateTokens({
    required String accessToken,
    required String refreshToken,
  });
  Future<void> clear();
}

/// `flutter_secure_storage`-backed implementation.
///
/// On iOS uses Keychain, on Android uses EncryptedSharedPreferences,
/// on Windows uses DPAPI, on Web uses an encrypted localStorage shim.
class SecureTokenStorage implements TokenStorage {
  SecureTokenStorage([FlutterSecureStorage? storage])
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
            );

  final FlutterSecureStorage _storage;

  static const _kAccessToken = 'qa.access_token';
  static const _kRefreshToken = 'qa.refresh_token';
  static const _kUserId = 'qa.user_id';
  static const _kEmail = 'qa.email';
  static const _kUsername = 'qa.username';

  @override
  Future<String?> readAccessToken() => _safe(() => _storage.read(key: _kAccessToken));

  @override
  Future<String?> readRefreshToken() =>
      _safe(() => _storage.read(key: _kRefreshToken));

  @override
  Future<StoredSession?> readSession() async {
    final access = await readAccessToken();
    final refresh = await readRefreshToken();
    final id = await _safe(() => _storage.read(key: _kUserId));
    final email = await _safe(() => _storage.read(key: _kEmail));
    final username = await _safe(() => _storage.read(key: _kUsername));

    if (access == null || access.isEmpty) return null;
    if (id == null || email == null) return null;
    return StoredSession(
      accessToken: access,
      refreshToken: refresh ?? '',
      userId: id,
      email: email,
      username: username,
    );
  }

  @override
  Future<void> saveSession(StoredSession session) async {
    await _safeWrite(_kAccessToken, session.accessToken);
    await _safeWrite(_kRefreshToken, session.refreshToken);
    await _safeWrite(_kUserId, session.userId);
    await _safeWrite(_kEmail, session.email);
    if (session.username != null) {
      await _safeWrite(_kUsername, session.username!);
    }
  }

  @override
  Future<void> updateTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    await _safeWrite(_kAccessToken, accessToken);
    if (refreshToken.isNotEmpty) {
      await _safeWrite(_kRefreshToken, refreshToken);
    }
  }

  @override
  Future<void> clear() async {
    for (final k in const [_kAccessToken, _kRefreshToken, _kUserId, _kEmail, _kUsername]) {
      await _safe(() => _storage.delete(key: k));
    }
  }

  Future<T?> _safe<T>(Future<T?> Function() op) async {
    try {
      return await op();
    } catch (_) {
      return null;
    }
  }

  Future<void> _safeWrite(String key, String value) async {
    try {
      await _storage.write(key: key, value: value);
    } catch (_) {
      // Swallow — storage failures shouldn't crash the app; the user just
      // won't get persisted credentials this run.
    }
  }
}
