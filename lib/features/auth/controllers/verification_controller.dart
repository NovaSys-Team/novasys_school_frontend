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
  bool _busy = false;
  bool _disposed = false;

  String get code => _code;
  int get secondsRemaining => _secondsRemaining;
  bool get canVerify => _code.length == codeLength;

  /// Sign-up codes are checked by the backend. Password recovery has no
  /// backend yet, so it still only checks the input format.
  bool get _checkedByBackend =>
      details.purpose == EmailVerificationPurpose.registration;

  void updateCode(String value) {
    _code = value;
    notifyListeners();
  }

  void changeEmail() => _router.pop();

  /// Sends a new code. Returns an error message for the UI, or null.
  Future<String?> resend() async {
    if (_secondsRemaining != 0 || _busy) return null;
    if (_checkedByBackend) {
      _busy = true;
      final error = await demoAuth.sendVerificationCode(details.email);
      _busy = false;
      if (_disposed) return null;
      if (error != null) return error;
    }
    _startCountdown();
    notifyListeners();
    return null;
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
  Future<String?> verify() async {
    if (!canVerify || _busy) return null;
    if (_checkedByBackend) {
      _busy = true;
      final error = await demoAuth.verifyEmailCode(details.email, _code);
      _busy = false;
      if (_disposed) return null;
      if (error != null) return error;
    }
    final destination = switch (details.purpose) {
      EmailVerificationPurpose.registration => AppRoutes.completeProfile,
      EmailVerificationPurpose.passwordRecovery => AppRoutes.resetPassword,
    };
    _router.pushReplacement<void>(destination, extra: details);
    return null;
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    super.dispose();
  }
}
