import 'package:flutter/material.dart';

import '../../auth/widgets/auth_scaffold.dart';
import '../models/payment.dart';

const paymentCoral = Color(0xFFFF7959);
const paymentMonths = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];
String paymentMonth(DateTime date) =>
    '${paymentMonths[date.month - 1]} ${date.year}';
String paymentDate(DateTime date) =>
    '${date.day} ${paymentMonths[date.month - 1].substring(0, 3)} ${date.year}';
String paymentMoney(int amount) =>
    'LKR ${amount.toString().replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+(?!\d))'), (m) => '${m[1]},')}.00';

class PaymentTheme extends StatelessWidget {
  const PaymentTheme({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context);
    final dark = base.brightness == Brightness.dark;
    final scheme =
        ColorScheme.fromSeed(
          seedColor: authTeal,
          brightness: base.brightness,
        ).copyWith(
          primary: dark ? const Color(0xFF74D8CB) : authTeal,
          primaryContainer: dark ? const Color(0xFF21443F) : authTint,
          outlineVariant: dark ? const Color(0xFF37504D) : authBorder,
          surface: dark ? const Color(0xFF182B2A) : Colors.white,
          onSurface: dark ? const Color(0xFFE5F3F0) : authInk,
        );
    return Theme(
      data: base.copyWith(
        colorScheme: scheme,
        scaffoldBackgroundColor: dark
            ? const Color(0xFF10201F)
            : const Color(0xFFF4F8F7),
        textTheme: base.textTheme
            .copyWith(
              bodyMedium: const TextStyle(fontSize: 14, height: 1.4),
              bodySmall: const TextStyle(fontSize: 12, height: 1.3),
              titleMedium: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            )
            .apply(
              fontFamily: base.textTheme.bodyMedium?.fontFamily,
              bodyColor: scheme.onSurface,
              displayColor: scheme.onSurface,
            ),
        appBarTheme: AppBarTheme(
          backgroundColor: dark
              ? const Color(0xFF10201F)
              : const Color(0xFFF4F8F7),
          foregroundColor: scheme.onSurface,
          centerTitle: false,
          toolbarHeight: 78,
          titleSpacing: 12,
          elevation: 0,
          scrolledUnderElevation: 0,
          titleTextStyle: TextStyle(
            fontFamily: base.textTheme.bodyMedium?.fontFamily,
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: scheme.onSurface,
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(54),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            textStyle: TextStyle(
              fontFamily: base.textTheme.bodyMedium?.fontFamily,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
        ),
      ),
      child: child,
    );
  }
}

class PaymentBody extends StatelessWidget {
  const PaymentBody({super.key, required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final child in children)
              Padding(padding: const EdgeInsets.only(bottom: 14), child: child),
          ],
        ),
      ),
    ),
  );
}

class DemoBadge extends StatelessWidget {
  const DemoBadge({super.key});
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(right: 20),
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: const Color(0xFFFFF4DD),
      borderRadius: BorderRadius.circular(24),
    ),
    child: const Text(
      'DEMO MODE',
      style: TextStyle(
        color: Color(0xFF805000),
        fontSize: 11,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

class PaymentCard extends StatelessWidget {
  const PaymentCard({
    super.key,
    required this.child,
    this.highlight = false,
    this.padding = const EdgeInsets.all(16),
    this.tinted = false,
  });
  final Widget child;
  final bool highlight;
  final EdgeInsetsGeometry padding;
  final bool tinted;
  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: tinted
          ? Theme.of(context).colorScheme.primaryContainer
          : Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(highlight ? 24 : 18),
      border: highlight
          ? Border.all(color: paymentCoral.withValues(alpha: .45))
          : null,
    ),
    child: child,
  );
}

class PaymentDetail extends StatelessWidget {
  const PaymentDetail(
    this.label,
    this.value, {
    super.key,
    this.singleLine = false,
  });
  final String label;
  final String value;
  final bool singleLine;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 2,
          child: Text(
            label,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          flex: 3,
          child: singleLine
              ? FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    value,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                )
              : Text(
                  value,
                  textAlign: TextAlign.right,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
        ),
      ],
    ),
  );
}

class InvoiceBreakdown extends StatelessWidget {
  const InvoiceBreakdown({
    super.key,
    required this.invoices,
    required this.now,
  });
  final List<PaymentInvoice> invoices;
  final DateTime now;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final i in invoices)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(
            children: [
              Expanded(
                child: Tooltip(
                  message:
                      '${paymentMonth(i.billingMonth)} · Due ${paymentDate(i.dueDate)} · ${i.statusAt(now).name}',
                  child: Text(
                    '${i.childName} · both trips',
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                paymentMoney(i.amount).replaceFirst('LKR ', ''),
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
    ],
  );
}

PreferredSizeWidget paymentAppBar(
  BuildContext context,
  String title,
  VoidCallback? onBack,
) => AppBar(
  title: Text(title),
  leadingWidth: 66,
  leading: Padding(
    padding: const EdgeInsets.fromLTRB(20, 16, 0, 16),
    child: IconButton.outlined(
      tooltip: 'Back to Payments',
      onPressed: onBack,
      style: IconButton.styleFrom(
        backgroundColor: Theme.of(context).colorScheme.surface,
        side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        padding: EdgeInsets.zero,
      ),
      icon: const Icon(Icons.chevron_left, size: 22),
    ),
  ),
  actions: const [DemoBadge()],
);

/// Fills a phone viewport, but scrolls naturally on short screens or large text.
class PaymentFlowBody extends StatelessWidget {
  const PaymentFlowBody({
    super.key,
    required this.content,
    required this.actions,
  });
  final List<Widget> content;
  final List<Widget> actions;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 520,
            minHeight: (constraints.maxHeight - 24).clamp(0, double.infinity),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: content,
              ),
              Padding(
                padding: const EdgeInsets.only(top: 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: actions,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class PaymentNavigationBar extends StatelessWidget {
  const PaymentNavigationBar({
    super.key,
    required this.onSelected,
    this.selectedIndex = 2,
    this.unreadCount = 0,
    this.showFind = false,
  });
  final int selectedIndex;
  final int unreadCount;
  final bool showFind;
  final ValueChanged<int> onSelected;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surface,
      border: Border(
        top: BorderSide(
          color: Theme.of(context).colorScheme.outlineVariant,
          width: .8,
        ),
      ),
    ),
    child: SafeArea(
      top: false,
      child: SizedBox(
        height: 82,
        child: Row(
          children: [
            for (var i = 0; i < 5; i++)
              Expanded(
                child: Semantics(
                  selected: i == selectedIndex,
                  button: true,
                  child: InkWell(
                    onTap: () => onSelected(i),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 52,
                          height: 30,
                          decoration: BoxDecoration(
                            color: i == selectedIndex
                                ? Theme.of(context).colorScheme.primaryContainer
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Center(
                            child: Badge.count(
                              count: unreadCount,
                              isLabelVisible: i == 3 && unreadCount > 0,
                              backgroundColor: const Color(0xFFF26444),
                              textStyle: TextStyle(
                                fontSize: 10,
                                fontFamily: Theme.of(context)
                                    .textTheme
                                    .bodyMedium
                                    ?.fontFamily,
                              ),
                              child: Icon(
                                [
                                  Icons.home_outlined,
                                  showFind
                                      ? Icons.search
                                      : Icons.location_on_outlined,
                                  Icons.payments_outlined,
                                  Icons.notifications_none,
                                  Icons.person_outline,
                                ][i],
                                size: 22,
                                color: i == selectedIndex
                                    ? Theme.of(context).colorScheme.primary
                                    : Theme.of(context).brightness ==
                                          Brightness.dark
                                    ? Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant
                                    : authMuted,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              [
                                'Home',
                                showFind ? 'Find' : 'Track',
                                'Payments',
                                'Alerts',
                                'Account',
                              ][i],
                              maxLines: 1,
                              softWrap: false,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: i == selectedIndex
                                    ? Theme.of(context).colorScheme.primary
                                    : Theme.of(context).brightness ==
                                          Brightness.dark
                                    ? Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant
                                    : authMuted,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}
