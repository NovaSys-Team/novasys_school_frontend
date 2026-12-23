import 'dart:async';

import 'package:novasys_school_frontend/features/auth/services/auth_api.dart';

/// A stand-in for the backend in widget tests: keeps accounts in memory and
/// answers like the real /api/auth and /api/parent/me endpoints.
class FakeAuthApi extends AuthApi {
  final _accounts = <String, _Account>{};

  /// The code every "email" contains in tests.
  static const code = '904752';

  /// Emails that were sent a code, in order.
  final codesSentTo = <String>[];
  final _wrongAttempts = <String, int>{};

  @override
  Future<void> sendCode(String email) async {
    codesSentTo.add(email.toLowerCase());
    _wrongAttempts[email.toLowerCase()] = 0;
  }

  @override
  Future<void> verifyCode({required String email, required String code}) async {
    final key = email.toLowerCase();
    if (!codesSentTo.contains(key)) {
      throw AuthApiException(
        'No code was sent to this email. Please request a new code.',
        statusCode: 400,
      );
    }
    if (code != FakeAuthApi.code) {
      final wrong = _wrongAttempts[key] = (_wrongAttempts[key] ?? 0) + 1;
      throw AuthApiException(
        'Wrong code. You have ${5 - wrong} attempts left.',
        statusCode: 400,
      );
    }
  }

  void addAccount({
    required String email,
    required String password,
    required String fullName,
    String role = 'PARENT',
    String? phone,
  }) {
    _accounts[email.toLowerCase()] = _Account(
      id: _accounts.length + 1,
      email: email.toLowerCase(),
      password: password,
      fullName: fullName,
      role: role,
      phone: phone,
    );
  }

  @override
  Future<void> register({
    required String fullName,
    required String email,
    required String password,
    required String role,
    String? phone,
  }) async {
    if (_accounts.containsKey(email.toLowerCase())) {
      throw AuthApiException('Email already in use', statusCode: 409);
    }
    addAccount(
      email: email,
      password: password,
      fullName: fullName,
      role: role,
      phone: phone == null || phone.trim().isEmpty ? null : phone.trim(),
    );
  }

  /// How many times sign-in was called.
  int loginCalls = 0;

  /// When set, sign-in waits for it, so tests can see the loading state.
  Completer<void>? loginGate;

  @override
  Future<LoginResult> login({
    required String email,
    required String password,
  }) async {
    loginCalls++;
    await loginGate?.future;
    final account = _accounts[email.toLowerCase()];
    if (account == null || account.password != password) {
      throw AuthApiException('Invalid email or password', statusCode: 401);
    }
    return LoginResult(
      token: 'test-token-${account.id}',
      id: account.id,
      fullName: account.fullName,
      email: account.email,
      role: account.role,
      // Like the backend: tokens last 24 hours.
      expiresAt: DateTime.now().add(const Duration(hours: 24)),
    );
  }

  /// Google ID tokens this fake "Google" knows: token -> (email, name).
  final googleTokens = <String, ({String email, String name})>{};

  /// Every POST /api/auth/google call, in order.
  final googleCalls = <({String idToken, String? role})>[];

  /// When set, POST /api/auth/google fails with this.
  AuthApiException? googleError;

  @override
  Future<GoogleSignInReply> google({
    required String idToken,
    String? role,
  }) async {
    googleCalls.add((idToken: idToken, role: role));
    if (googleError case final error?) throw error;
    final google = googleTokens[idToken];
    if (google == null) {
      throw AuthApiException(
        'Google sign-in failed: the Google token is not valid. '
        'Please try again.',
        statusCode: 401,
      );
    }
    var account = _accounts[google.email];
    if (account == null) {
      if (role == null) {
        return GoogleRoleRequired(email: google.email, fullName: google.name);
      }
      addAccount(
        email: google.email,
        password: 'no-password-${_accounts.length}',
        fullName: google.name,
        role: role,
      );
      account = _accounts[google.email]!;
    }
    if (account.role == 'ADMIN') {
      throw AuthApiException(
        'Admin accounts must sign in on the admin web page.',
        statusCode: 403,
      );
    }
    return GoogleLoggedIn(
      LoginResult(
        token: 'test-token-${account.id}',
        id: account.id,
        fullName: account.fullName,
        email: account.email,
        role: account.role,
        expiresAt: DateTime.now().add(const Duration(hours: 24)),
      ),
    );
  }

  /// When set, GET /api/parent/me fails with this instead of answering:
  /// e.g. "no internet" (no status code) or a 403.
  Object? meError;

  /// When set, GET /api/parent/me waits for it: a server that is very slow.
  Completer<void>? meGate;

  @override
  Future<ParentProfile> me(String token) async {
    await meGate?.future;
    final error = meError;
    if (error != null) throw error;
    final account = _accounts.values
        .where((account) => token == 'test-token-${account.id}')
        .firstOrNull;
    if (account == null) {
      throw AuthApiException('Unauthorized', statusCode: 401);
    }
    return ParentProfile(
      id: account.id,
      fullName: account.fullName,
      email: account.email,
      phone: account.phone,
    );
  }
}

class _Account {
  const _Account({
    required this.id,
    required this.email,
    required this.password,
    required this.fullName,
    required this.role,
    this.phone,
  });

  final int id;
  final String email;
  final String password;
  final String fullName;
  final String role;
  final String? phone;
}
