import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../controllers/demo_auth_controller.dart';

/// Dependency notice only; this is not a verification or approval flow.
class DriverIntegrationUnavailablePage extends StatelessWidget {
  const DriverIntegrationUnavailablePage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Driver integration unavailable')),
    body: ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const Text(
          'Driver verification, approval and dashboard integration '
          'are not available in this checkout. Completing a profile does '
          'not grant Driver access.',
        ),
        TextButton(
          onPressed: () {
            demoAuth.signOut();
            context.go(AppRoutes.welcome);
          },
          child: const Text('Return to Welcome'),
        ),
      ],
    ),
  );
}
