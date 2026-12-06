import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../../parent/widgets/payment_widgets.dart';
import '../widgets/driver_widgets.dart';

/// Temporary navigation harness, registered only in debug builds.
/// Replace the route builder with the real Account view; keep Support pushed
/// on the stack so both the app bar and system Back return to Account.
class DebugDriverAccountPage extends StatelessWidget {
  const DebugDriverAccountPage({super.key});

  @override
  Widget build(BuildContext context) => PaymentTheme(
    child: Builder(
      builder: (context) => Scaffold(
        appBar: AppBar(title: const Text('Account')),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const Text('Temporary Account placeholder — debug only'),
              const SizedBox(height: 16),
              Material(
                color: Theme.of(context).colorScheme.surface,
                borderRadius: BorderRadius.circular(18),
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  leading: const Icon(Icons.chat_bubble_outline),
                  title: const Text('Help & support'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push(AppRoutes.driverSupport),
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: const DriverNavigation(selected: 3),
      ),
    ),
  );
}
