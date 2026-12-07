import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'routes.dart';
import '../features/auth/controllers/demo_auth_controller.dart';
import '../features/parent/controllers/driver_search_controller.dart';
import '../features/parent/controllers/notification_controller.dart';
import '../features/parent/widgets/payment_widgets.dart';

class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.child, required this.location});

  final Widget child;
  final String location;

  static const _paths = [
    AppRoutes.home,
    AppRoutes.findDriver,
    AppRoutes.payments,
    AppRoutes.notifications,
    AppRoutes.more,
  ];
  static const _titles = ['Home', 'Find', 'Payments', 'Notifications', 'More'];

  @override
  Widget build(BuildContext context) {
    final shell = ListenableBuilder(
      listenable: Listenable.merge([
        parentNotifications,
        parentDriverSearch,
        demoAuth,
      ]),
      builder: (context, _) => _buildShell(context),
    );
    return switch (location) {
      AppRoutes.home ||
      AppRoutes.findDriver ||
      AppRoutes.payments ||
      AppRoutes.notifications => PaymentTheme(child: shell),
      _ => shell,
    };
  }

  Widget _buildShell(BuildContext context) {
    final hasAssignment = parentDriverSearch
        .assignmentsFor(demoAuth.email)
        .isNotEmpty;
    final index = _paths.indexOf(location);
    final selected = location == AppRoutes.trips ? 1 : (index < 0 ? 0 : index);
    return Scaffold(
      appBar: location == AppRoutes.payments
          ? paymentAppBar(context, 'Payments', () => context.go(AppRoutes.home))
          : location == AppRoutes.notifications
          ? AppBar(
              backgroundColor: Theme.of(context).colorScheme.surface,
              toolbarHeight: 66,
              titleSpacing: 20,
              title: const FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  'Notifications',
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
                ),
              ),
              actions: [
                Padding(
                  padding: const EdgeInsets.only(right: 20),
                  child: TextButton(
                    onPressed: parentNotifications.unreadCount == 0
                        ? null
                        : parentNotifications.markAllRead,
                    style: TextButton.styleFrom(
                      backgroundColor: Theme.of(context)
                          .colorScheme
                          .primaryContainer,
                      minimumSize: const Size(0, 36),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Mark all read',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            )
          : location == AppRoutes.home || location == AppRoutes.findDriver
          ? null
          : AppBar(
              title: Text(
                location == AppRoutes.trips ? 'Trips' : _titles[selected],
              ),
            ),
      body: SafeArea(child: child),
      bottomNavigationBar: PaymentTheme(
        child: PaymentNavigationBar(
          selectedIndex: selected,
          showFind: !hasAssignment,
          unreadCount: parentNotifications.unreadCount,
          onSelected: (value) => context.go(
            value == 1 && hasAssignment ? AppRoutes.trips : _paths[value],
          ),
        ),
      ),
    );
  }
}
