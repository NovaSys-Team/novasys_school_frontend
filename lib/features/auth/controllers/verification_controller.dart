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
      _resending = true;
      notifyListeners();
      final error = await demoAuth.sendVerificationCode(details.email);
      if (_disposed) return null;
      _resending = false;
      notifyListeners();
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
    if (!canVerify) return null;
    if (_checkedByBackend) {
      _verifying = true;
      notifyListeners();
      final error = await demoAuth.verifyEmailCode(details.email, _code);
      if (_disposed) return null;
      _verifying = false;
      notifyListeners();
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
