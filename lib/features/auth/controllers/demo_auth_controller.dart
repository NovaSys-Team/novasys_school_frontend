import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../app/routes.dart';
import '../models/email_verification.dart';
import '../services/auth_api.dart';

/// In-memory state for the authentication UI. Sign-in and sign-up call the
/// real backend through [AuthApi]; the login token is kept in memory only.
class DemoAuthController extends ChangeNotifier {
  DemoAuthController({AuthApi? api}) : _api = api ?? AuthApi();

  AuthApi _api;

  /// Lets widget tests use a stand-in backend instead of the real server.
  @visibleForTesting
  set api(AuthApi value) => _api = value;
  String email = '';
  String name = '';
  String mobile = '';
  ProfileRole? role;
  Uint8List? photo;
  bool _hasSession = false;
  bool _simulatedDriverVerified = false;
  String? _token;

  /// The password typed on the sign-up screen, kept only until
  /// "Save profile" is pressed on the last sign-up screen.
  String? _pendingPassword;

  /// The backend login token (memory only, gone when the app closes).
  String? get token => _token;
  bool get hasSession => _hasSession;
  bool get canAccessDriver =>
      hasSession && role == ProfileRole.driver && _simulatedDriverVerified;
  String get landingRoute => !hasSession
      ? AppRoutes.welcome
      : role == ProfileRole.parent
      ? AppRoutes.home
      : canAccessDriver
      ? AppRoutes.driverVerifyDocuments
      : AppRoutes.driverUnavailable;

  void demoLogin(GoRouter router, ProfileRole selectedRole) {
    if (!kDebugMode) return;
    email = '${selectedRole.name}@example.test';
    name = selectedRole == ProfileRole.parent ? 'Demo Parent' : 'Demo Driver';
    mobile = '';
    photo = null;
    role = selectedRole;
    _hasSession = true;
    _simulatedDriverVerified = selectedRole == ProfileRole.driver;
    notifyListeners();
    router.go(landingRoute);
  }

  /// Asks the backend to email a code, then opens "Check your email".
  /// Returns an error message for the UI, or null when it worked.
  Future<String?> startRegistration(
    GoRouter router,
    String name,
    String email,
    String password,
  ) async {
    final error = await sendVerificationCode(email);
    if (error != null) return error;
    _pendingPassword = password;
    router.push<void>(
      AppRoutes.verify,
      extra: EmailVerification(
        email: email.trim(),
        name: name.trim(),
        purpose: EmailVerificationPurpose.registration,
      ),
    );
    return null;
  }

  /// POST /api/auth/send-code. Returns an error message, or null.
  Future<String?> sendVerificationCode(String email) async {
    try {
      await _api.sendCode(email.trim());
      return null;
    } on AuthApiException catch (error) {
      return error.message;
    }
  }

  /// POST /api/auth/verify-code. Returns the backend's error message
  /// (for example "Wrong code. You have 4 attempts left."), or null.
  Future<String?> verifyEmailCode(String email, String code) async {
    try {
      await _api.verifyCode(email: email.trim(), code: code);
      return null;
    } on AuthApiException catch (error) {
      return error.message;
    }
  }

  void startRecovery(GoRouter router, String email) {
    router.push<void>(
      AppRoutes.verify,
      extra: EmailVerification(
        email: email.trim(),
        purpose: EmailVerificationPurpose.passwordRecovery,
      ),
    );
  }

  /// Signs in with the backend. Returns an error message for the UI, or null
  /// when it worked.
  Future<String?> signIn(
    GoRouter router,
    String address,
    String password,
  ) async {
    try {
      final login = await _api.login(email: address.trim(), password: password);
      photo = null;
      await _startSession(login);
    } on AuthApiException catch (error) {
      return error.message;
    }
    router.go(landingRoute);
    return null;
  }

  /// Stores the login in memory. Parents also load their profile from
  /// GET /api/parent/me, so the home screen shows their real name.
  Future<void> _startSession(LoginResult login) async {
    final isParent = login.role == 'PARENT';
    var fullName = login.fullName;
    var userEmail = login.email;
    var phone = '';
    if (isParent) {
      final profile = await _api.me(login.token);
      fullName = profile.fullName;
      userEmail = profile.email;
      phone = profile.phone ?? '';
    }
    _token = login.token;
    email = userEmail;
    name = fullName;
    mobile = phone;
    role = isParent ? ProfileRole.parent : ProfileRole.driver;
    _hasSession = true;
    _simulatedDriverVerified = false;
    notifyListeners();
  }

  void openRecovery(GoRouter router) =>
      router.push<void>(AppRoutes.forgotPassword);

  /// Entry point for future Google authentication. Returns feedback for the UI.
  Future<String?> continueWithGoogle() async =>
      'Google sign-in is not connected yet.';

  void switchForm(GoRouter router, {required bool isSignup}) {
    router.pushReplacement<void>(isSignup ? AppRoutes.login : AppRoutes.signup);
  }

  void finishReset(GoRouter router) => router.go(AppRoutes.login);

  Future<Uint8List?> pickProfilePhoto(ImageSource source) async {
    final image = await ImagePicker().pickImage(source: source, maxWidth: 512);
    return image?.readAsBytes();
  }

  /// Creates the account in the backend, then signs in. Returns an error
  /// message for the UI, or null when it worked. The photo stays on this
  /// device only; it is not sent to the backend.
  Future<String?> completeProfile(
    GoRouter router,
    EmailVerification details, {
    required String name,
    required String mobile,
    required ProfileRole role,
    required Uint8List? photo,
  }) async {
    // The password leaves memory as soon as "Save profile" is pressed.
    final password = _pendingPassword;
    _pendingPassword = null;
    if (password == null) {
      return 'For your security the password was cleared. '
          'Go back to sign up and enter it again.';
    }
    try {
      await _api.register(
        fullName: name.trim(),
        email: details.email,
        password: password,
        phone: mobile.trim(),
        role: role == ProfileRole.parent ? 'PARENT' : 'DRIVER',
      );
      final login = await _api.login(email: details.email, password: password);
      this.photo = photo;
      await _startSession(login);
    } on AuthApiException catch (error) {
      return error.message;
    }
    router.go(landingRoute);
    return null;
  }

  void reset() {
    _hasSession = false;
    _simulatedDriverVerified = false;
    _token = null;
    _pendingPassword = null;
    email = '';
    name = '';
    mobile = '';
    role = null;
    photo = null;
    notifyListeners();
  }
}

final demoAuth = DemoAuthController();
