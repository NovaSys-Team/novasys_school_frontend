import 'dart:async';

import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';

class SplashController {
  SplashController(GoRouter router)
    : _timer = Timer(const Duration(seconds: 2), () {
        router.go(AppRoutes.welcome);
      });

  final Timer _timer;

  void dispose() => _timer.cancel();
}
