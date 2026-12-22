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

  @override
  Future<LoginResult> login({
    required String email,
    required String password,
  }) async {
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
    );
  }

  @override
  Future<ParentProfile> me(String token) async {
    final account = _accounts.values.firstWhere(
      (account) => token == 'test-token-${account.id}',
    );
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
