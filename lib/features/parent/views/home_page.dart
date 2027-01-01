import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../../auth/controllers/demo_auth_controller.dart';
import '../../auth/widgets/auth_scaffold.dart';
import '../controllers/driver_search_controller.dart';
import '../widgets/driver_search_widgets.dart';
import '../widgets/payment_widgets.dart';
import '../widgets/running_trips.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  static const _steps = [
    'Choose a driver near your home',
    'Send your child’s details and pickup point',
    'Driver accepts, and you can track every trip',
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DriverSearchBody(
      children: [
        Text(
          'Welcome to NovaSys',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 4),
        ListenableBuilder(
          listenable: demoAuth,
          builder: (context, _) => Text(
            'Hi ${demoAuth.name.trim().isEmpty ? 'parent' : demoAuth.name}',
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(height: 16),
        const RunningTrips(),
        ListenableBuilder(
          listenable: parentDriverSearch,
          builder: (context, _) {
            final assignments = parentDriverSearch.assignmentsFor(
              demoAuth.email,
            );
            if (assignments.isEmpty) return const SizedBox.shrink();
            final assignment = assignments.first;
            return Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Column(
                children: [
                  Material(
                    color: theme.colorScheme.surface,
                    borderRadius: BorderRadius.circular(18),
                    clipBehavior: Clip.antiAlias,
                    child: ListTile(
                      leading: const Icon(Icons.directions_bus_outlined),
                      title: const Text('Track trips'),
                      subtitle: Text(
                        '${assignment.details.childName} · ${assignment.driver.name}',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => context.push(AppRoutes.trips),
                    ),
                  ),
                  ListTile(
                    leading: const Icon(Icons.event_busy_outlined),
                    title: const Text('Mark absent'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push(AppRoutes.markAbsent),
                  ),
                  ListTile(
                    leading: const Icon(Icons.calendar_month_outlined),
                    title: const Text('Trip & attendance'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push(AppRoutes.attendance),
                  ),
                ],
              ),
            );
          },
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            color: const Color(0xFF0D3939),
            borderRadius: BorderRadius.circular(24),
          ),
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Find a school van for your child',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 23,
                          height: 1.2,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    SizedBox(
                      width: 94,
                      height: 62,
                      child: CustomPaint(painter: _VanPainter()),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                const Text(
                  'See verified drivers near you, their ratings, seats and price.',
                  style: TextStyle(color: Color(0xFFD2E7E4), height: 1.4),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  style: driverActionStyle(),
                  onPressed: () => context.go(AppRoutes.findDriver),
                  icon: const Icon(Icons.search),
                  label: const Text('Find driver'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        PaymentCard(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('How it works', style: theme.textTheme.titleMedium),
              for (var i = 0; i < _steps.length; i++)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 16,
                        backgroundColor: theme.colorScheme.primaryContainer,
                        foregroundColor: theme.colorScheme.primary,
                        child: Text(
                          '${i + 1}',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _steps[i],
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            height: 1.25,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        // The assistant row stays exactly where it was: parent_find_driver_test
        // taps it without scrolling first, so anything added above it would
        // push it off screen and break that test.
        _HomeTile(
          icon: Icons.smart_toy_outlined,
          title: 'Questions? Ask the assistant',
          subtitle: 'Prices, safety, how requests work',
          onTap: () => context.push(AppRoutes.supportChat),
        ),
        const SizedBox(height: 12),
        _HomeTile(
          icon: Icons.child_care_outlined,
          title: 'My children',
          subtitle: 'Names, schools, pickup points, health notes',
          onTap: () => context.push(AppRoutes.children),
        ),
      ],
    );
  }
}

/// A row on the home screen. Exactly the card the assistant row already used,
/// lifted out so the children row looks identical rather than nearly so.
class _HomeTile extends StatelessWidget {
  const _HomeTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surface,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 6,
        ),
        leading: DecoratedBox(
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Padding(
            padding: const EdgeInsets.all(11),
            child: Icon(icon, size: 21),
          ),
        ),
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}

class _VanPainter extends CustomPainter {
  const _VanPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 110, size.height / 64);
    final paint = Paint()..color = paymentCoral;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(0, 0, 110, 52),
        const Radius.circular(14),
      ),
      paint,
    );
    paint.color = const Color(0xFFFFF5EA);
    for (final x in [10.0, 38.0, 66.0]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, 10, 24, 16),
          const Radius.circular(4),
        ),
        paint,
      );
    }
    paint.color = authInk;
    canvas.drawCircle(const Offset(24, 54), 9, paint);
    canvas.drawCircle(const Offset(86, 54), 9, paint);
  }

  @override
  bool shouldRepaint(_VanPainter oldDelegate) => false;
}
