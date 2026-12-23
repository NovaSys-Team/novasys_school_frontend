import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// A sign-in saved on this device: the backend token and when it expires.
class StoredSession {
  const StoredSession({required this.token, required this.expiresAt});

  final String token;
  final DateTime expiresAt;

  bool isExpiredAt(DateTime now) => !now.isBefore(expiresAt);
}

/// Keeps the login token in the phone's secure storage (Android Keystore,
/// iOS Keychain), so the app stays signed in after it is closed.
///
/// Only the token and its expiry are saved. The password is never saved.
class TokenStore {
  TokenStore({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  static const _tokenKey = 'auth_token';
  static const _expiresAtKey = 'auth_token_expires_at';

  /// The saved sign-in, or null when nothing (or only part of it) is saved.
  Future<StoredSession?> read() async {
    final token = await _storage.read(key: _tokenKey);
    final expiresAt = DateTime.tryParse(
      await _storage.read(key: _expiresAtKey) ?? '',
    );
    if (token == null || token.isEmpty || expiresAt == null) return null;
    return StoredSession(token: token, expiresAt: expiresAt);
  }

  Future<void> save({
    required String token,
    required DateTime expiresAt,
  }) async {
    await _storage.write(key: _tokenKey, value: token);
    await _storage.write(
      key: _expiresAtKey,
      value: expiresAt.toUtc().toIso8601String(),
    );
  }

  Future<void> clear() async {
    await _storage.delete(key: _tokenKey);
    await _storage.delete(key: _expiresAtKey);
  }
}
