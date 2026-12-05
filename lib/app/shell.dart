import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'routes.dart';
import '../features/parent/controllers/notification_controller.dart';
import '../features/parent/widgets/payment_widgets.dart';

class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.child, required this.location});

  final Widget child;
  final String location;

  static const _paths = [
    AppRoutes.home,
    AppRoutes.trips,
    AppRoutes.payments,
    AppRoutes.notifications,
    AppRoutes.more,
  ];
  static const _titles = ['Home', 'Trips', 'Payments', 'Notifications', 'More'];

  @override
  Widget build(BuildContext context) {
    if (location == AppRoutes.payments || location == AppRoutes.notifications) {
      return PaymentTheme(
        child: Builder(
          builder: (context) => ListenableBuilder(
            listenable: parentNotifications,
            builder: (context, _) => _buildShell(context),
          ),
        ),
      );
    }
    return ListenableBuilder(
      listenable: parentNotifications,
      builder: (context, _) => _buildShell(context),
    );
  }

  Widget _buildShell(BuildContext context) {
    final index = _paths.indexOf(location);
    final selected = index < 0 ? 0 : index;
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
          : AppBar(
              title: Text(_titles[selected]),
              actions: location == AppRoutes.payments
                  ? const [DemoBadge()]
                  : null,
            ),
      body: SafeArea(child: child),
      bottomNavigationBar: PaymentTheme(
        child: PaymentNavigationBar(
          selectedIndex: selected,
          unreadCount: parentNotifications.unreadCount,
          onSelected: (value) => context.go(_paths[value]),
        ),
      ),
    );
  }
}
