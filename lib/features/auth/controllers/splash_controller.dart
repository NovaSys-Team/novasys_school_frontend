import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/messenger.dart';
import '../../../app/routes.dart';
import 'demo_auth_controller.dart';

/// Shows the splash for at least two seconds while the saved sign-in (if
/// any) is checked, then opens home, sign-in or welcome. The check gives up
/// after [DemoAuthController.startupCheckTimeout] (3 seconds), so the splash
/// never stays longer than that.
class SplashController {
  SplashController(
    GoRouter router, {
    Future<StartupResult> Function()? restore,
  }) {
    _timer = Timer(minimumDisplay, _shownLongEnough.complete);
    _open(router, (restore ?? demoAuth.restoreSession)());
  }

  static const minimumDisplay = Duration(seconds: 2);

  late final Timer _timer;
  final _shownLongEnough = Completer<void>();
  bool _disposed = false;

  Future<void> _open(GoRouter router, Future<StartupResult> check) async {
    StartupResult result;
    try {
      result = await check;
    } catch (error) {
      debugPrint('Could not restore the sign-in: $error');
      result = (route: AppRoutes.welcome, notice: null);
    }
    await _shownLongEnough.future;
    if (_disposed) return;
    router.go(result.route);
    final notice = result.notice;
    if (notice != null) {
      appMessenger.currentState?.showSnackBar(SnackBar(content: Text(notice)));
    }
  }

  void dispose() {
    _disposed = true;
    _timer.cancel();
  }
}
