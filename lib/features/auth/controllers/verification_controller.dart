import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../models/email_verification.dart';

class VerificationController extends ChangeNotifier {
  VerificationController(this._router, this.details) {
    _startCountdown();
  }

  static const codeLength = 6;
  static const _resendDelay = 30;
  final GoRouter _router;
  final EmailVerification details;
  Timer? _timer;
  String _code = '';
  int _secondsRemaining = 0;

  String get code => _code;
  int get secondsRemaining => _secondsRemaining;
  bool get canVerify => _code.length == codeLength;

  void updateCode(String value) {
    _code = value;
    notifyListeners();
  }

  void changeEmail() => _router.pop();

  void resend() {
    if (_secondsRemaining != 0) return;
    _startCountdown();
    notifyListeners();
  }

  void _startCountdown() {
    _secondsRemaining = _resendDelay;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      _secondsRemaining--;
      if (_secondsRemaining == 0) timer.cancel();
      notifyListeners();
    });
  }

  void verify() {
    // Only the input format is checked in this UI preview.
    if (!canVerify) return;
    final destination = switch (details.purpose) {
      EmailVerificationPurpose.registration => AppRoutes.completeProfile,
      EmailVerificationPurpose.passwordRecovery => AppRoutes.resetPassword,
    };
    _router.pushReplacement<void>(destination, extra: details);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
