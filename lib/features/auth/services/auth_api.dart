import 'package:dio/dio.dart';

import '../../../core/api/api_config.dart';

/// Calls the backend's sign-up, sign-in and "who am I" endpoints.
///
/// Every backend reply looks like {success, message, data, timestamp}.
/// When a call fails, an [AuthApiException] carries the backend's own
/// message (for example "Email already in use"), so the UI can show it.
class AuthApi {
  AuthApi({Dio? dio})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              baseUrl: ApiConfig.baseUrl,
              connectTimeout: const Duration(seconds: 10),
              receiveTimeout: const Duration(seconds: 20),
              contentType: Headers.jsonContentType,
              responseType: ResponseType.json,
            ),
          );

  final Dio _dio;

  /// POST /api/auth/register. [role] is 'PARENT' or 'DRIVER'.
  /// An empty [phone] is left out (the backend treats phone as optional).
  Future<void> register({
    required String fullName,
    required String email,
    required String password,
    required String role,
    String? phone,
  }) => _send(
    () => _dio.post<Object?>(
      '/api/auth/register',
      data: {
        'fullName': fullName,
        'email': email,
        'password': password,
        'role': role,
        if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
      },
    ),
  );

  /// POST /api/auth/send-code: emails a 6-digit code. The backend always
  /// answers "success" for a valid email address (it never reveals more).
  Future<void> sendCode(String email) => _send(
    () => _dio.post<Object?>('/api/auth/send-code', data: {'email': email}),
  );

  /// POST /api/auth/verify-code. A wrong, expired or used code throws an
  /// [AuthApiException] with the backend's message.
  Future<void> verifyCode({required String email, required String code}) =>
      _send(
        () => _dio.post<Object?>(
          '/api/auth/verify-code',
          data: {'email': email, 'code': code},
        ),
      );

  /// POST /api/auth/forgot-password: asks for a password reset code by
  /// email. Returns the backend's message, which is deliberately the same
  /// for every email address (it never reveals whether an account exists).
  Future<String> forgotPassword(String email) => _sendForMessage(
    () =>
        _dio.post<Object?>('/api/auth/forgot-password', data: {'email': email}),
  );

  /// POST /api/auth/reset-password. Returns the backend's success message.
  /// A wrong, expired or used code, or a refused password, throws an
  /// [AuthApiException] with the backend's message.
  Future<String> resetPassword({
    required String email,
    required String code,
    required String newPassword,
  }) => _sendForMessage(
    () => _dio.post<Object?>(
      '/api/auth/reset-password',
      data: {'email': email, 'code': code, 'newPassword': newPassword},
    ),
  );

  /// POST /api/auth/login.
  Future<LoginResult> login({
    required String email,
    required String password,
  }) async {
    final data = await _send(
      () => _dio.post<Object?>(
        '/api/auth/login',
        data: {'email': email, 'password': password},
      ),
    );
    return LoginResult.fromJson(data);
  }

  /// POST /api/auth/google with a Google ID token. Without [role], a person
  /// who has no account yet gets [GoogleRoleRequired] (nothing is created);
  /// with [role] ('PARENT' or 'DRIVER') the account is created and signed in.
  Future<GoogleSignInReply> google({
    required String idToken,
    String? role,
  }) async {
    final data = await _send(
      () => _dio.post<Object?>(
        '/api/auth/google',
        data: {'idToken': idToken, 'role': ?role},
      ),
    );
    if (data['roleRequired'] == true) {
      return GoogleRoleRequired(
        email: data['email'] as String? ?? '',
        fullName: data['fullName'] as String? ?? '',
      );
    }
    return GoogleLoggedIn(LoginResult.fromJson(data));
  }

  /// POST /api/auth/refresh: swaps the refresh token for a new access token
  /// and the next refresh token. The one sent here stops working, so both
  /// returned values must be saved together.
  ///
  /// Sends no Authorization header on purpose: the refresh token in the body
  /// is the proof of identity, which is what lets this be called once the
  /// access token has already expired. A refused token (401) means the parent
  /// must sign in again.
  Future<TokenPair> refresh(String refreshToken) async {
    final data = await _send(
      () => _dio.post<Object?>(
        '/api/auth/refresh',
        data: {'refreshToken': refreshToken},
      ),
    );
    return TokenPair.fromJson(data);
  }

  /// POST /api/auth/logout: revokes this device's refresh token, so it can
  /// never be used again. Other devices stay signed in.
  ///
  /// The backend answers 200 even for a token it does not know, so this
  /// normally fails only when the server cannot be reached.
  Future<void> logout(String refreshToken) => _send(
    () => _dio.post<Object?>(
      '/api/auth/logout',
      data: {'refreshToken': refreshToken},
    ),
  );

  /// GET /api/parent/me with the login token.
  Future<ParentProfile> me(String token) async {
    final data = await _send(
      () => _dio.get<Object?>(
        '/api/parent/me',
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      ),
    );
    return ParentProfile.fromJson(data);
  }

  /// Runs one call and returns the reply's "data" object, or throws an
  /// [AuthApiException] with the backend's message.
  Future<Map<String, dynamic>> _send(
    Future<Response<Object?>> Function() call,
  ) async {
    final data = (await _reply(call))['data'];
    return data is Map<String, dynamic> ? data : const {};
  }

  /// Runs one call and returns the reply's "message" (empty if it has none),
  /// or throws an [AuthApiException] with the backend's message.
  Future<String> _sendForMessage(
    Future<Response<Object?>> Function() call,
  ) async => _messageOf(await _reply(call)) ?? '';

  /// Runs one call and returns the whole successful reply, or throws an
  /// [AuthApiException] with the backend's message.
  Future<Map<String, dynamic>> _reply(
    Future<Response<Object?>> Function() call,
  ) async {
    final Response<Object?> response;
    try {
      response = await call();
    } on DioException catch (error) {
      final reply = error.response;
      if (reply == null) {
        // No reply at all: backend not running, wrong address, or the
        // browser blocked the call (CORS).
        throw AuthApiException(
          'Could not reach the NovaSys server at ${ApiConfig.baseUrl}. '
          'Check that the backend is running.',
        );
      }
      throw AuthApiException(
        _messageOf(reply.data) ??
            'Request failed (HTTP ${reply.statusCode ?? 'error'}).',
        statusCode: reply.statusCode,
      );
    }

    final body = response.data;
    if (body is! Map<String, dynamic> || body['success'] != true) {
      throw AuthApiException(
        _messageOf(body) ?? 'The server sent an unexpected reply.',
        statusCode: response.statusCode,
      );
    }
    return body;
  }

  static String? _messageOf(Object? body) {
    if (body is Map && body['message'] is String) {
      final message = (body['message'] as String).trim();
      if (message.isNotEmpty) return message;
    }
    return null;
  }
}

/// A failed backend call. [message] is safe to show to the user.
class AuthApiException implements Exception {
  AuthApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

/// The "data" of a successful login.
class LoginResult {
  const LoginResult({
    required this.token,
    required this.id,
    required this.fullName,
    required this.email,
    required this.role,
    this.expiresAt,
    this.refreshToken,
    this.refreshExpiresAt,
  });

  factory LoginResult.fromJson(Map<String, dynamic> json) => LoginResult(
    token: json['token'] as String? ?? '',
    id: (json['id'] as num?)?.toInt() ?? 0,
    fullName: json['fullName'] as String? ?? '',
    email: json['email'] as String? ?? '',
    role: json['role'] as String? ?? '',
    expiresAt: DateTime.tryParse(json['expiresAt']?.toString() ?? ''),
    refreshToken: json['refreshToken'] as String?,
    refreshExpiresAt: DateTime.tryParse(
      json['refreshExpiresAt']?.toString() ?? '',
    ),
  );

  final String token;
  final int id;
  final String fullName;
  final String email;

  /// 'PARENT' or 'DRIVER'.
  final String role;
  final DateTime? expiresAt;

  /// Null when the backend sent none, for example an older build of it. The
  /// sign-in then works until the access token expires and cannot be renewed.
  final String? refreshToken;
  final DateTime? refreshExpiresAt;
}

/// The "data" of POST /api/auth/refresh: a new access token and the refresh
/// token that replaces the one just used.
class TokenPair {
  const TokenPair({
    required this.token,
    required this.expiresAt,
    required this.refreshToken,
    required this.refreshExpiresAt,
  });

  factory TokenPair.fromJson(Map<String, dynamic> json) => TokenPair(
    token: json['token'] as String? ?? '',
    expiresAt:
        DateTime.tryParse(json['expiresAt']?.toString() ?? '') ??
        DateTime.now().toUtc(),
    refreshToken: json['refreshToken'] as String? ?? '',
    refreshExpiresAt: DateTime.tryParse(
      json['refreshExpiresAt']?.toString() ?? '',
    ),
  );

  final String token;
  final DateTime expiresAt;
  final String refreshToken;
  final DateTime? refreshExpiresAt;

  /// True when the reply was complete enough to keep the parent signed in.
  bool get isUsable => token.isNotEmpty && refreshToken.isNotEmpty;
}

/// The answer of POST /api/auth/google.
sealed class GoogleSignInReply {
  const GoogleSignInReply();
}

/// Signed in (existing account, or a new one was just created): the same
/// data as a password login.
class GoogleLoggedIn extends GoogleSignInReply {
  const GoogleLoggedIn(this.login);

  final LoginResult login;
}

/// No account yet: the app must ask "parent or driver?" and call again.
class GoogleRoleRequired extends GoogleSignInReply {
  const GoogleRoleRequired({required this.email, required this.fullName});

  final String email;
  final String fullName;
}

/// The "data" of GET /api/parent/me.
class ParentProfile {
  const ParentProfile({
    required this.id,
    required this.fullName,
    required this.email,
    this.phone,
  });

  factory ParentProfile.fromJson(Map<String, dynamic> json) => ParentProfile(
    id: (json['id'] as num?)?.toInt() ?? 0,
    fullName: json['fullName'] as String? ?? '',
    email: json['email'] as String? ?? '',
    phone: json['phone'] as String?,
  );

  final int id;
  final String fullName;
  final String email;
  final String? phone;
}
