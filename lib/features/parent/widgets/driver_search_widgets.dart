import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../../auth/widgets/auth_scaffold.dart';
import '../models/driver_search.dart';
import 'payment_widgets.dart';

String requestMoney(int amount) => paymentMoney(amount).replaceFirst('.00', '');

void closeRequestPage(BuildContext context) {
  if (context.canPop()) {
    context.pop();
  } else {
    context.go(AppRoutes.findDriver);
  }
}

class RequestBackButton extends StatelessWidget {
  const RequestBackButton({super.key, this.close = false});

  final bool close;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 16),
    child: IconButton.outlined(
      tooltip: close ? 'Close' : 'Back',
      onPressed: () => closeRequestPage(context),
      icon: Icon(close ? Icons.close : Icons.chevron_left),
      style: IconButton.styleFrom(
        backgroundColor: Theme.of(context).colorScheme.surface,
        side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
  );
}

class RequestFooter extends StatelessWidget {
  const RequestFooter({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
      child: Align(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
      ),
    ),
  );
}

class DriverSearchBody extends StatelessWidget {
  const DriverSearchBody({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
    children: [
      Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
      ),
    ],
  );
}

ButtonStyle driverActionStyle() => FilledButton.styleFrom(
  backgroundColor: paymentCoral,
  foregroundColor: authInk,
);

String driverPrice(SchoolDriver driver) =>
    paymentMoney(driver.pricePerKm).split(' ').last.split('.').first;

Color vehicleBackdrop(SchoolDriver driver) => switch (driver.thumbnail) {
  'caravan' => const Color(0xFFE8ECF3),
  'coaster' => const Color(0xFFFDF7E9),
  _ => const Color(0xFFDDEFEA),
};

class DriverInitials extends StatelessWidget {
  const DriverInitials({super.key, required this.driver, this.radius = 18});

  final SchoolDriver driver;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return CircleAvatar(
      radius: radius,
      backgroundColor: colors.primaryContainer,
      foregroundColor: colors.onPrimaryContainer,
      child: Text(
        driver.name.split(' ').map((part) => part[0]).take(2).join(),
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
    );
  }
}

class DriverMetric extends StatelessWidget {
  const DriverMetric(this.label, {super.key, this.background, this.foreground});

  final String label;
  final Color? background;
  final Color? foreground;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: background ?? colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        child: Text(
          label,
          style: TextStyle(
            color: foreground ?? colors.onSurface,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class VerifiedDriverBadge extends StatelessWidget {
  const VerifiedDriverBadge({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.primaryContainer,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.verified_user_outlined, size: 13, color: colors.primary),
            const SizedBox(width: 4),
            Text(
              'Verified',
              style: TextStyle(
                color: colors.primary,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
