import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../../auth/controllers/demo_auth_controller.dart';

import '../../parent/widgets/payment_widgets.dart';
import '../models/driver_payment.dart';
import '../models/driver_support.dart';

String driverMoney(int amount) => paymentMoney(amount).replaceFirst('.00', '');
String driverNumber(int amount) => driverMoney(amount).replaceFirst('LKR ', '');
String kindLabel(DriverTicketKind kind) => switch (kind) {
  DriverTicketKind.complaint => 'Complaint',
  DriverTicketKind.serviceRequest => 'Service request',
  DriverTicketKind.paymentIssue => 'Payment issue',
  DriverTicketKind.payoutIssue => 'Payout issue',
};
String topicLabel(DriverHelpTopic topic) => switch (topic) {
  DriverHelpTopic.payments => 'Student payments',
  DriverHelpTopic.payouts => 'Payouts',
  DriverHelpTopic.fitnessCertificate => 'Fitness certificate',
  DriverHelpTopic.route => 'Route',
  DriverHelpTopic.absence => 'Absence',
  DriverHelpTopic.other => 'Other',
};
void driverNotice(BuildContext context, String text) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

/// Presentation-only reuse; no Parent controller or session is accessed.
class DriverScaffold extends StatelessWidget {
  const DriverScaffold({
    super.key,
    required this.title,
    required this.body,
    this.subtitle,
    this.actions = const [],
    this.navigation = false,
    this.support = false,
  });
  final String title;
  final String? subtitle;
  final Widget body;
  final List<Widget> actions;
  final bool navigation, support;
  @override
  Widget build(BuildContext context) => PaymentTheme(
    child: Builder(
      builder: (context) => Scaffold(
        appBar: AppBar(
          toolbarHeight: 74,
          leadingWidth: 62,
          backgroundColor: support
              ? Theme.of(context).colorScheme.surface
              : null,
          leading: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 0, 14),
            child: IconButton.outlined(
              tooltip: 'Back',
              onPressed: () {
                if (context.canPop()) {
                  context.pop();
                } else if (support) {
                  context.go(AppRoutes.driverPayments);
                } else {
                  driverNotice(
                    context,
                    'Driver dashboard integration is not available in this checkout.',
                  );
                }
              },
              icon: const Icon(Icons.chevron_left),
              style: IconButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.surface,
                side: BorderSide(
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  title,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: subtitle == null ? 24 : 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (subtitle != null)
                Text(
                  subtitle!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
            ],
          ),
          actions: [
            ...actions,
            if (kDebugMode && support)
              IconButton(
                tooltip: 'End demo session',
                icon: const Icon(Icons.logout),
                onPressed: () {
                  demoAuth.signOut();
                  context.go(AppRoutes.welcome);
                },
              ),
          ],
        ),
        body: SafeArea(top: false, child: body),
        bottomNavigationBar: navigation
            ? DriverNavigation(selected: support ? 3 : 2)
            : null,
      ),
    ),
  );
}

/// Account uses a debug placeholder until its owner's module is available.
/// Support belongs inside Account (D13), never on Payments.
class DriverNavigation extends StatelessWidget {
  const DriverNavigation({super.key, required this.selected});
  final int selected;
  @override
  Widget build(BuildContext context) => NavigationBarTheme(
    data: NavigationBarThemeData(
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          size: 21,
          color: states.contains(WidgetState.selected)
              ? Theme.of(context).colorScheme.primary
              : Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    ),
    child: NavigationBar(
      height: 72,
      backgroundColor: Theme.of(context).colorScheme.surface,
      indicatorColor: Theme.of(context).colorScheme.primaryContainer,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: states.contains(WidgetState.selected)
              ? Theme.of(context).colorScheme.primary
              : Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
      selectedIndex: selected,
      onDestinationSelected: (index) {
        if (index == 2) context.go(AppRoutes.driverPayments);
        if (index == 3 && kDebugMode) context.go(AppRoutes.driverAccount);
      },
      destinations: const [
        NavigationDestination(
          enabled: false,
          icon: Icon(Icons.route_outlined),
          label: 'Today',
        ),
        NavigationDestination(
          enabled: false,
          icon: Icon(Icons.person_add_alt_1_outlined),
          label: 'Requests',
        ),
        NavigationDestination(icon: Icon(Icons.credit_card), label: 'Payments'),
        NavigationDestination(
          enabled: kDebugMode,
          icon: Icon(Icons.person_outline),
          label: 'Account',
        ),
      ],
    ),
  );
}

class DriverStatus extends StatelessWidget {
  const DriverStatus(
    this.label, {
    super.key,
    this.good = false,
    this.bad = false,
  });
  factory DriverStatus.payout(DriverPayoutStatus status) => DriverStatus(
    status.name.toUpperCase(),
    good: status == DriverPayoutStatus.paid,
    bad: status == DriverPayoutStatus.failed,
  );
  final String label;
  final bool good, bad;
  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final color = bad
        ? (dark ? Colors.red.shade200 : Colors.red.shade700)
        : good
        ? (dark ? Colors.green.shade200 : Colors.green.shade800)
        : (dark ? Colors.amber.shade200 : const Color(0xFF8A5800));
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .10),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}
