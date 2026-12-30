import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// A sign-in saved on this device: the backend tokens and when they expire.
///
/// [refreshToken] is null for a sign-in saved before refresh tokens existed,
/// and for one the backend did not send one with. Such a session still works
/// until its access token expires; it simply cannot be renewed.
class StoredSession {
  const StoredSession({
    required this.token,
    required this.expiresAt,
    this.refreshToken,
    this.refreshExpiresAt,
  });

  final String token;
  final DateTime expiresAt;

  /// Sent to POST /api/auth/refresh for a new access token, and to
  /// POST /api/auth/logout to sign this device out.
  final String? refreshToken;
  final DateTime? refreshExpiresAt;

  bool isExpiredAt(DateTime now) => !now.isBefore(expiresAt);

  /// True when this session has a refresh token that has not run out, so the
  /// access token can be renewed without asking for the password again.
  bool canRefreshAt(DateTime now) {
    final token = refreshToken;
    if (token == null || token.isEmpty) return false;
    final expiry = refreshExpiresAt;
    return expiry == null || now.isBefore(expiry);
  }
}

/// Keeps the login tokens in the phone's secure storage (Android Keystore,
/// iOS Keychain), so the app stays signed in after it is closed.
///
/// Only the tokens and their expiry are saved. The password is never saved.
class TokenStore {
  TokenStore({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  static const _tokenKey = 'auth_token';
  static const _expiresAtKey = 'auth_token_expires_at';
  static const _refreshTokenKey = 'auth_refresh_token';
  static const _refreshExpiresAtKey = 'auth_refresh_token_expires_at';

  /// The saved sign-in, or null when the access token or its expiry is
  /// missing. A missing refresh token is not a reason to return null: see
  /// [StoredSession].
  Future<StoredSession?> read() async {
    final token = await _storage.read(key: _tokenKey);
    final expiresAt = DateTime.tryParse(
      await _storage.read(key: _expiresAtKey) ?? '',
    );
    if (token == null || token.isEmpty || expiresAt == null) return null;
    final refreshToken = await _storage.read(key: _refreshTokenKey);
    return StoredSession(
      token: token,
      expiresAt: expiresAt,
      refreshToken: refreshToken == null || refreshToken.isEmpty
          ? null
          : refreshToken,
      refreshExpiresAt: DateTime.tryParse(
        await _storage.read(key: _refreshExpiresAtKey) ?? '',
      ),
    );
  }

  /// Saves the whole sign-in. The refresh token changes every time it is
  /// used, so it is always written together with the access token it came
  /// with; passing none clears any previously saved one, so a stale refresh
  /// token can never be left behind.
  Future<void> save({
    required String token,
    required DateTime expiresAt,
    String? refreshToken,
    DateTime? refreshExpiresAt,
  }) async {
    await _storage.write(key: _tokenKey, value: token);
    await _storage.write(
      key: _expiresAtKey,
      value: expiresAt.toUtc().toIso8601String(),
    );
    if (refreshToken == null || refreshToken.isEmpty) {
      await _storage.delete(key: _refreshTokenKey);
      await _storage.delete(key: _refreshExpiresAtKey);
      return;
    }
    await _storage.write(key: _refreshTokenKey, value: refreshToken);
    if (refreshExpiresAt == null) {
      await _storage.delete(key: _refreshExpiresAtKey);
    } else {
      await _storage.write(
        key: _refreshExpiresAtKey,
        value: refreshExpiresAt.toUtc().toIso8601String(),
      );
    }
  }

  Future<void> clear() async {
    await _storage.delete(key: _tokenKey);
    await _storage.delete(key: _expiresAtKey);
    await _storage.delete(key: _refreshTokenKey);
    await _storage.delete(key: _refreshExpiresAtKey);
  }
}
