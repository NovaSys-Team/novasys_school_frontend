import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';

class WelcomeController {
  const WelcomeController(this._router);

  final GoRouter _router;

  void startRegistration() => _router.push<void>(AppRoutes.signup);

  void openLogin() => _router.push<void>(AppRoutes.login);
}
