import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../models/email_verification.dart';
import 'demo_auth_controller.dart';

class VerificationController extends ChangeNotifier {
  VerificationController(this._router, this.details) {
    _startCountdown();
  }

  static const codeLength = 6;
  // Matches the backend: at most one code per email every 60 seconds.
  static const _resendDelay = 60;
  final GoRouter _router;
  final EmailVerification details;
  Timer? _timer;
  String _code = '';
  int _secondsRemaining = 0;
  bool _verifying = false;
  bool _resending = false;
  bool _disposed = false;

  String get code => _code;
  int get secondsRemaining => _secondsRemaining;

  /// True while the backend checks the code.
  bool get verifying => _verifying;

  /// True while the backend sends a new code.
  bool get resending => _resending;
  bool get _busy => _verifying || _resending;
  bool get canVerify => _code.length == codeLength && !_busy;

  bool get _isRecovery =>
      details.purpose == EmailVerificationPurpose.passwordRecovery;

  void updateCode(String value) {
    _code = value;
    notifyListeners();
  }

  void changeEmail() => _router.pop();

  /// Sends a new code. Returns a message for the UI, or null: an error, or
  /// for password recovery the backend's reply (the same for every email).
  Future<String?> resend() async {
    if (_secondsRemaining != 0 || _busy) return null;
    _resending = true;
    notifyListeners();
    final String? message;
    final bool sent;
    if (_isRecovery) {
      final reply = await demoAuth.sendResetCode(details.email);
      (sent, message) = (reply.sent, reply.message);
    } else {
      message = await demoAuth.sendVerificationCode(details.email);
      sent = message == null;
    }
    if (_disposed) return null;
    _resending = false;
    if (sent) _startCountdown();
    notifyListeners();
    return message;
  }

  void _startCountdown() {
    _timer?.cancel();
    _secondsRemaining = _resendDelay;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      _secondsRemaining--;
      if (_secondsRemaining == 0) timer.cancel();
      notifyListeners();
    });
  }

  /// Checks the code and moves on. Returns the backend's error message
  /// (for example "Wrong code. You have 4 attempts left."), or null.
  ///
  /// A password reset code is checked by the backend together with the new
  /// password (POST /api/auth/reset-password), so it goes on to "Set a new
  /// password". That screen is opened on top of this one: if the backend
  /// says the code is wrong, Back returns here to correct it.
  Future<String?> verify() async {
    if (!canVerify) return null;
    if (_isRecovery) {
      _router.push<void>(
        AppRoutes.resetPassword,
        extra: PasswordResetCode(email: details.email, code: _code),
      );
      return null;
    }
    _verifying = true;
    notifyListeners();
    final error = await demoAuth.verifyEmailCode(details.email, _code);
    if (_disposed) return null;
    _verifying = false;
    notifyListeners();
    if (error != null) return error;
    _router.pushReplacement<void>(AppRoutes.completeProfile, extra: details);
    return null;
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    super.dispose();
  }
}
