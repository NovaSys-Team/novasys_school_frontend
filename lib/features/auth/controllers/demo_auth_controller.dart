import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../app/messenger.dart';
import '../../../app/routes.dart';
import '../../../core/api/session_refresher.dart';
import '../../driver/controllers/verification_controller.dart';
import '../../driver/models/verification.dart';
import '../models/email_verification.dart';
import '../services/auth_api.dart';
import '../services/google_auth.dart';
import '../services/token_store.dart';

/// State for the authentication UI. Sign-in and sign-up call the real
/// backend through [AuthApi]. A parent's login token is also saved in secure
/// storage ([TokenStore]) so the app stays signed in after it is closed.
///
/// The access token lasts 24 hours, so the saved sign-in also carries a
/// refresh token. When the access token has run out, the sign-in is renewed
/// instead of the parent being sent back to the sign-in screen - at start-up
/// by [restoreSession], and mid-use by [SessionRefresher] from whichever API
/// call hit the 401.
class DemoAuthController extends ChangeNotifier {
  DemoAuthController({AuthApi? api, TokenStore? tokenStore, GoogleAuth? google})
    : _api = api ?? AuthApi(),
      _tokenStore = tokenStore ?? TokenStore(),
      _google = google ?? GoogleAuth() {
    // A refresh can be started by any screen's API call, not just by this
    // controller, so follow what the shared refresher does to the session.
    sessionRefresher
      ..onRefreshed = _applyRefreshedToken
      ..onSignedOut = _endSessionAfterRefusedRefresh;
  }

  AuthApi _api;
  TokenStore _tokenStore;
  GoogleAuth _google;

  /// Lets widget tests use a stand-in for Google's sign-in window.
  @visibleForTesting
  set google(GoogleAuth value) => _google = value;

  /// Lets widget tests use a stand-in backend instead of the real server.
  @visibleForTesting
  set api(AuthApi value) => _api = value;

  /// Lets widget tests keep the saved token in memory instead of the phone's
  /// secure storage.
  @visibleForTesting
  set tokenStore(TokenStore value) => _tokenStore = value;
  String email = '';
  String name = '';
  String mobile = '';
  ProfileRole? role;
  Uint8List? photo;
  bool _hasSession = false;
  String? _token;

  /// The password typed on the sign-up screen, kept only until
  /// "Save profile" is pressed on the last sign-up screen.
  String? _pendingPassword;

  /// The Google ID token of a new Google user, kept in memory only until
  /// "Save profile" sends it again with the role. Never saved to storage.
  String? _pendingGoogleIdToken;

  /// The backend login token for this session.
  String? get token => _token;
  bool get hasSession => _hasSession;
  bool get canAccessDriver =>
      hasSession && role == ProfileRole.driver;
  String get landingRoute => !hasSession
      ? AppRoutes.welcome
      : role == ProfileRole.parent
      ? AppRoutes.home
      : canAccessDriver
      ? (verificationController.status == VerificationStatus.approved
            ? AppRoutes.driverHome
            : AppRoutes.driverVerifyDocuments)
      : AppRoutes.driverUnavailable;

  void demoLogin(GoRouter router, ProfileRole selectedRole) {
    if (!kDebugMode) return;
    email = '${selectedRole.name}@example.test';
    name = selectedRole == ProfileRole.parent ? 'Demo Parent' : 'Demo Driver';
    mobile = '';
    photo = null;
    role = selectedRole;
    _hasSession = true;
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

  /// "Send reset code": asks the backend to email a reset code, then opens
  /// "Check your email". Returns the message to show: the backend's reply
  /// (the same for every email, on purpose), or the error if the call failed
  /// (then the screen stays open).
  Future<String> startRecovery(GoRouter router, String email) async {
    final reply = await sendResetCode(email);
    if (reply.sent) {
      router.push<void>(
        AppRoutes.verify,
        extra: EmailVerification(
          email: email.trim(),
          purpose: EmailVerificationPurpose.passwordRecovery,
        ),
      );
    }
    return reply.message;
  }

  /// POST /api/auth/forgot-password. [sent] is false when the call failed;
  /// [message] is then the error, otherwise the backend's reply.
  Future<({bool sent, String message})> sendResetCode(String email) async {
    try {
      final message = await _api.forgotPassword(email.trim());
      return (sent: true, message: message);
    } on AuthApiException catch (error) {
      return (sent: false, message: error.message);
    }
  }

  /// "Reset password": POST /api/auth/reset-password with the code from
  /// "Check your email". On success it opens sign-in and shows the backend's
  /// message there. Otherwise returns the backend's error (for example
  /// "Wrong code. You have 4 attempts left.").
  Future<String?> resetPassword(
    GoRouter router,
    PasswordResetCode details,
    String newPassword,
  ) async {
    final String message;
    try {
      message = await _api.resetPassword(
        email: details.email,
        code: details.code,
        newPassword: newPassword,
      );
    } on AuthApiException catch (error) {
      return error.message;
    }
    router.go(AppRoutes.login);
    appMessenger.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            message.isEmpty
                ? 'Your password has been changed. You can now sign in with it.'
                : message,
          ),
        ),
      );
    return null;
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

  /// Starts the session after login. Parents also load their profile from
  /// GET /api/parent/me, so the home screen shows their real name, and their
  /// token is saved so the next app start skips the sign-in screen.
  Future<void> _startSession(LoginResult login) async {
    final isParent = login.role == 'PARENT';
    if (!isParent) {
      _applySession(
        token: login.token,
        fullName: login.fullName,
        userEmail: login.email,
        phone: '',
        isParent: false,
      );
      return;
    }
    final profile = await _api.me(login.token);
    // Drivers are not saved: GET /api/parent/me is the only "who am I"
    // check there is, so a saved driver token could not be checked at start.
    if (login.expiresAt case final expiresAt?) {
      await _saveToken(
        login.token,
        expiresAt,
        refreshToken: login.refreshToken,
        refreshExpiresAt: login.refreshExpiresAt,
      );
    }
    _applySession(
      token: login.token,
      fullName: profile.fullName,
      userEmail: profile.email,
      phone: profile.phone ?? '',
      isParent: true,
    );
  }

  void _applySession({
    required String token,
    required String fullName,
    required String userEmail,
    required String phone,
    required bool isParent,
  }) {
    _token = token;
    email = userEmail;
    name = fullName;
    mobile = phone;
    role = isParent ? ProfileRole.parent : ProfileRole.driver;
    _hasSession = true;
    notifyListeners();
  }

  /// How long the start-up check waits for the server before giving up.
  static const startupCheckTimeout = Duration(seconds: 3);

  /// Shown when a renewal is refused while the parent is using the app, so
  /// they are told why the screen went back to sign-in.
  static const sessionEndedNotice =
      'Your session has ended. Please sign in again.';

  /// Shown when the app opens with a saved sign-in but no server.
  static const offlineNotice =
      "Can't reach the NovaSys server. You're still signed in, "
      'but your details may be out of date.';

  /// Run once when the app starts. Returns the screen to open, and a message
  /// to show there (or null):
  /// - a saved, unexpired token that GET /api/parent/me accepts: home;
  /// - a saved token that is expired, or that the backend rejects
  ///   (401/403): it is deleted, sign-in;
  /// - a saved token but no answer (no internet, server down, or no reply
  ///   within [startupCheckTimeout]): the token is KEPT, home, plus
  ///   [offlineNotice];
  /// - nothing saved: the welcome screen, as before.
  Future<StartupResult> restoreSession() async {
    final StoredSession? saved;
    try {
      saved = await _tokenStore.read();
    } on Exception catch (error) {
      debugPrint('Could not read the saved sign-in: $error');
      return (route: AppRoutes.welcome, notice: null);
    }
    if (saved == null) return (route: AppRoutes.welcome, notice: null);

    var token = saved.token;
    if (saved.isExpiredAt(DateTime.now())) {
      // The usual case after a day away: the access token has run out, but
      // the refresh token has not. Renewing it here is what keeps the parent
      // out of the sign-in screen the next morning.
      if (!saved.canRefreshAt(DateTime.now())) {
        await _forgetToken();
        return (route: AppRoutes.login, notice: null);
      }
      final renewed = await sessionRefresher.refresh().timeout(
        startupCheckTimeout,
        onTimeout: () => null,
      );
      if (renewed == null) {
        // Refused, or the server could not be reached. Either way there is no
        // token to work with, so ask for the password. A refused refresh has
        // already deleted the saved sign-in; this clears a kept one too.
        await _forgetToken();
        return (route: AppRoutes.login, notice: null);
      }
      token = renewed;
    }

    photo = null;
    final ParentProfile profile;
    try {
      profile = await _api.me(token).timeout(startupCheckTimeout);
    } catch (error) {
      if (error is AuthApiException &&
          (error.statusCode == 401 || error.statusCode == 403)) {
        // The backend itself refused the token: it is no longer valid.
        await _forgetToken();
        return (route: AppRoutes.login, notice: null);
      }
      // Not a refusal: no internet, a timeout, or a server problem. Keep
      // the token and let the parent in; the details load next time.
      debugPrint('Could not check the saved sign-in: $error');
      _applySession(
        token: token,
        fullName: '',
        userEmail: '',
        phone: '',
        isParent: true,
      );
      return (route: landingRoute, notice: offlineNotice);
    }
    _applySession(
      token: token,
      fullName: profile.fullName,
      userEmail: profile.email,
      phone: profile.phone ?? '',
      isParent: true,
    );
    return (route: landingRoute, notice: null);
  }

  /// Signs out: tells the backend to revoke this device's refresh token,
  /// then ends the session and deletes the saved tokens.
  ///
  /// Revoking is what makes signing out mean something on the server: without
  /// it, deleting the tokens here only hides them, and anyone holding a copy
  /// could carry on using them. Other devices stay signed in.
  ///
  /// The local part happens even when the server cannot be reached, because a
  /// parent who taps Log out must end up signed out of this phone either way.
  /// The refresh token then stays valid on the server until it expires, which
  /// is the honest trade-off for not stranding them on a signed-in screen.
  Future<void> signOut() async {
    await _revokeRefreshToken();
    reset();
    await _forgetToken();
  }

  Future<void> _revokeRefreshToken() async {
    final String? refreshToken;
    try {
      refreshToken = (await _tokenStore.read())?.refreshToken;
    } on Exception catch (error) {
      debugPrint('Could not read the saved sign-in to sign out: $error');
      return;
    }
    if (refreshToken == null || refreshToken.isEmpty) return;
    try {
      await _api.logout(refreshToken);
    } on AuthApiException catch (error) {
      debugPrint('Could not tell the server to sign out: ${error.message}');
    }
  }

  /// Keeps the token held in memory in step with a renewal made elsewhere.
  void _applyRefreshedToken(String token) {
    if (!_hasSession) return;
    _token = token;
  }

  /// Runs when a refresh token is refused: the saved sign-in is already gone,
  /// so end the session in memory too and let the router show sign-in.
  Future<void> _endSessionAfterRefusedRefresh() async {
    if (!_hasSession) return;
    reset();
    appMessenger.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text(sessionEndedNotice)));
  }

  /// Saving is best effort: if secure storage fails, this session still
  /// works; the app just asks to sign in again next time.
  Future<void> _saveToken(
    String token,
    DateTime expiresAt, {
    String? refreshToken,
    DateTime? refreshExpiresAt,
  }) async {
    try {
      await _tokenStore.save(
        token: token,
        expiresAt: expiresAt,
        refreshToken: refreshToken,
        refreshExpiresAt: refreshExpiresAt,
      );
    } on Exception catch (error) {
      debugPrint('Could not save the sign-in: $error');
    }
  }

  Future<void> _forgetToken() async {
    try {
      await _tokenStore.clear();
    } on Exception catch (error) {
      debugPrint('Could not delete the saved sign-in: $error');
    }
  }

  void openRecovery(GoRouter router) =>
      router.push<void>(AppRoutes.forgotPassword);

  /// "Continue with Google". Returns an error message for the UI, or null
  /// when it worked or the user closed the Google window (no message then).
  /// - Existing account: signed in, like a password login.
  /// - No account yet: opens Complete profile with the Google name and
  ///   email; [completeGoogleProfile] then sends the chosen role.
  Future<String?> continueWithGoogle(GoRouter router) async {
    final String? idToken;
    try {
      idToken = await _google.signIn();
    } on GoogleAuthException catch (error) {
      return error.message;
    }
    if (idToken == null) return null;
    try {
      switch (await _api.google(idToken: idToken)) {
        case GoogleLoggedIn(:final login):
          photo = null;
          await _startSession(login);
        case GoogleRoleRequired(:final email, :final fullName):
          _pendingGoogleIdToken = idToken;
          router.push<void>(
            AppRoutes.completeProfile,
            extra: EmailVerification(
              email: email,
              name: fullName,
              purpose: EmailVerificationPurpose.registration,
              viaGoogle: true,
            ),
          );
          return null;
      }
    } on AuthApiException catch (error) {
      return error.message;
    }
    router.go(landingRoute);
    return null;
  }

  /// Last step of a new Google sign-up: sends the same Google ID token again,
  /// now with the role. Returns an error message for the UI, or null.
  Future<String?> completeGoogleProfile(
    GoRouter router, {
    required ProfileRole role,
    required Uint8List? photo,
  }) async {
    final idToken = _pendingGoogleIdToken;
    if (idToken == null) {
      return 'Your Google sign-in has ended. Go back and tap '
          'Continue with Google again.';
    }
    try {
      final reply = await _api.google(
        idToken: idToken,
        role: role == ProfileRole.parent ? 'PARENT' : 'DRIVER',
      );
      if (reply is! GoogleLoggedIn) {
        return 'The server did not create the account. Please try again.';
      }
      _pendingGoogleIdToken = null;
      this.photo = photo;
      await _startSession(reply.login);
    } on AuthApiException catch (error) {
      return error.message;
    }
    router.go(landingRoute);
    return null;
  }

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

  /// Clears the session in memory only. To sign out, use [signOut], which
  /// also deletes the saved token.
  void reset() {
    _hasSession = false;
    _token = null;
    _pendingPassword = null;
    _pendingGoogleIdToken = null;
    email = '';
    name = '';
    mobile = '';
    role = null;
    photo = null;
    notifyListeners();
  }
}

/// Where the app opens after the start-up check, and an optional message to
/// show there.
typedef StartupResult = ({String route, String? notice});

final demoAuth = DemoAuthController();
