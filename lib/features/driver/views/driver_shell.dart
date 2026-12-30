import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../controllers/driver_home_controller.dart';

/// Wrapper that provides the four-tab bottom navigation for the D02 driver
/// home screen and the transport requests placeholder. The screens themselves
/// draw their own header, so this shell has no AppBar.
class DriverShell extends StatelessWidget {
  const DriverShell({super.key, required this.location, required this.child});

  final String location;
  final Widget child;

  static const _teal = Color(0xFF0A7C70);
  static const _muted = Color(0xFF5E6F6D);
  static const _border = Color(0xFFDCE5E3);
  static const _badge = Color(0xFFE8603F);

  static const _paths = [
    AppRoutes.driverHome,
    AppRoutes.driverRequests,
    AppRoutes.driverPayments,
    AppRoutes.driverAccount,
  ];

  int get _selectedIndex {
    final i = _paths.indexOf(location);
    return i < 0 ? 0 : i;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF4F8F7),
    body: SafeArea(child: child),
    bottomNavigationBar: Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: _border)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 68,
          child: Row(
            children: [
              _tab(context, 0, Icons.route_outlined, 'Today'),
              _tab(
                context,
                1,
                Icons.person_add_alt_1_outlined,
                'Requests',
                badge: driverHomeController.stats.newRequests,
              ),
              _tab(context, 2, Icons.credit_card, 'Payments'),
              _tab(context, 3, Icons.person_outline, 'Account'),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _tab(
    BuildContext context,
    int index,
    IconData icon,
    String label, {
    int badge = 0,
  }) {
    final active = _selectedIndex == index;
    final color = active ? _teal : _muted;
    return Expanded(
      child: InkWell(
        onTap: () {
          if (active) return;
          context.go(_paths[index]);
        },
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              height: 28,
              child: badge > 0
                  ? Stack(
                      clipBehavior: Clip.none,
                      alignment: Alignment.center,
                      children: [
                        Icon(icon, size: 24, color: color),
                        Positioned(
                          top: -4,
                          right: -10,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 5,
                              vertical: 1,
                            ),
                            constraints: const BoxConstraints(minWidth: 16),
                            decoration: BoxDecoration(
                              color: _badge,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              '$badge',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                    )
                  : Icon(icon, size: 24, color: color),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
