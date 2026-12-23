import 'dart:async';

import 'package:novasys_school_frontend/features/auth/services/google_auth.dart';

/// A stand-in for Google's sign-in window in widget tests.
class FakeGoogleAuth extends GoogleAuth {
  FakeGoogleAuth() : super(serverClientId: 'test-client-id');

  /// The ID token "Google" returns. Null means the user closed the window.
  String? idToken = 'google-id-token';

  /// When set, sign-in fails with this.
  GoogleAuthException? error;

  /// When set, sign-in waits for it, so tests can see the spinner.
  Completer<void>? gate;

  int calls = 0;

  @override
  Future<String?> signIn() async {
    calls++;
    await gate?.future;
    if (error case final error?) throw error;
    return idToken;
  }
}
