import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../../core/api/api_config.dart';

/// Asks Google who the user is and returns a Google ID token for the backend
/// (POST /api/auth/google). No Google session is kept: the backend's own
/// login token is what keeps the user signed in.
///
/// - Android: Google's account picker. The Web client ID is passed as
///   serverClientId, so the ID token is made for the backend.
/// - Chrome: Google's "One Tap" panel. Google does not let an app's own
///   button open its sign-in window on the web, so the existing button asks
///   Google to show One Tap instead.
class GoogleAuth {
  GoogleAuth({String serverClientId = ApiConfig.googleServerClientId})
    : _clientId = serverClientId.trim();

  final String _clientId;
  Future<void>? _initialized;

  /// How long to wait on the web for the user to finish One Tap.
  static const webTimeout = Duration(minutes: 2);

  static const notConfigured =
      'Google sign-in is not set up in this build of the app. Run it with '
      '--dart-define=NOVA_GOOGLE_SERVER_CLIENT_ID=<your Google Web client ID>.';

  /// Every Google client ID ends with this.
  static const _clientIdSuffix = '.apps.googleusercontent.com';

  static const invalidClientId =
      'The Google client ID in this build of the app is not valid. The value '
      'of --dart-define=NOVA_GOOGLE_SERVER_CLIENT_ID must end in '
      '$_clientIdSuffix.';

  /// Returns a Google ID token, or null when the user cancelled (closed the
  /// Google window). Throws a [GoogleAuthException] with a message for the
  /// user when Google sign-in did not work.
  Future<String?> signIn() async {
    if (_clientId.isEmpty) throw GoogleAuthException(notConfigured);
    // Catches a mistyped shell variable, which would otherwise reach Google
    // and come back as "invalid_client".
    if (!_clientId.endsWith(_clientIdSuffix)) {
      throw GoogleAuthException(invalidClientId);
    }
    final google = GoogleSignIn.instance;
    try {
      await (_initialized ??= google.initialize(
        clientId: kIsWeb ? _clientId : null,
        serverClientId: kIsWeb ? null : _clientId,
      ));
      final account = google.supportsAuthenticate()
          ? await google.authenticate()
          : await _waitForOneTap(google);
      if (account == null) return null;
      final idToken = account.authentication.idToken;
      if (idToken == null || idToken.isEmpty) {
        throw GoogleAuthException(
          'Google did not return an ID token. Check that '
          'NOVA_GOOGLE_SERVER_CLIENT_ID is the Web client ID.',
        );
      }
      // Forget the Google account choice, so next time Google asks again.
      unawaited(google.signOut().catchError((Object _) {}));
      return idToken;
    } on GoogleSignInException catch (error) {
      if (error.code == GoogleSignInExceptionCode.canceled) return null;
      debugPrint('Google sign-in failed: $error');
      throw GoogleAuthException(_messageFor(error));
    } on GoogleAuthException {
      rethrow;
    } catch (error) {
      // Anything else (for example a PlatformException) must not escape:
      // the button would keep spinning and no message would be shown.
      debugPrint('Google sign-in failed: $error');
      throw GoogleAuthException(
        'Google sign-in did not work. Please try again.',
      );
    }
  }

  /// Web: show One Tap and wait for the account the user picks.
  Future<GoogleSignInAccount?> _waitForOneTap(GoogleSignIn google) async {
    final picked = google.authenticationEvents
        .where((event) => event is GoogleSignInAuthenticationEventSignIn)
        .map((event) => (event as GoogleSignInAuthenticationEventSignIn).user)
        .first;
    unawaited(google.attemptLightweightAuthentication());
    try {
      return await picked.timeout(webTimeout);
    } on TimeoutException {
      // Google may decide not to show One Tap at all (for example for a
      // while after it was closed). Stop waiting without an error.
      return null;
    }
  }

  static String _messageFor(GoogleSignInException error) =>
      switch (error.code) {
        GoogleSignInExceptionCode.clientConfigurationError ||
        GoogleSignInExceptionCode.providerConfigurationError =>
          'Google sign-in is not set up correctly for this app. '
              'Check the Google client IDs.',
        GoogleSignInExceptionCode.uiUnavailable =>
          'Google sign-in could not open on this device.',
        _ => 'Google sign-in did not work. Please try again.',
      };
}

/// A Google sign-in problem. [message] is safe to show to the user.
class GoogleAuthException implements Exception {
  GoogleAuthException(this.message);

  final String message;

  @override
  String toString() => message;
}
