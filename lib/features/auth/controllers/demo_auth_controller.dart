import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../app/routes.dart';
import '../models/email_verification.dart';

/// In-memory state for navigating the authentication UI.
class DemoAuthController extends ChangeNotifier {
  String email = '';
  String name = '';
  String mobile = '';
  ProfileRole? role;
  Uint8List? photo;
  bool _hasSession = false;
  bool _simulatedDriverVerified = false;

  // Mock sessions must never authorize routes in profile or release builds.
  bool get hasSession => kDebugMode && _hasSession;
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

  void startRegistration(GoRouter router, String name, String email) {
    router.push<void>(
      AppRoutes.verify,
      extra: EmailVerification(
        email: email.trim(),
        name: name.trim(),
        purpose: EmailVerificationPurpose.registration,
      ),
    );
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

  void signIn(GoRouter router, String address) {
    if (!kDebugMode) return;
    email = address.trim();
    name = '';
    mobile = '';
    role = ProfileRole.parent;
    _hasSession = true;
    _simulatedDriverVerified = false;
    photo = null;
    notifyListeners();
    router.go(AppRoutes.home);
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

  void completeProfile(
    GoRouter router,
    EmailVerification details, {
    required String name,
    required String mobile,
    required ProfileRole role,
    required Uint8List? photo,
  }) {
    if (!kDebugMode) return;
    email = details.email;
    this.name = name.trim();
    this.mobile = mobile.trim();
    this.role = role;
    this.photo = photo;
    _hasSession = true;
    _simulatedDriverVerified = false;
    notifyListeners();
    router.go(landingRoute);
  }

  void reset() {
    _hasSession = false;
    _simulatedDriverVerified = false;
    email = '';
    name = '';
    mobile = '';
    role = null;
    photo = null;
    notifyListeners();
  }
}

final demoAuth = DemoAuthController();
