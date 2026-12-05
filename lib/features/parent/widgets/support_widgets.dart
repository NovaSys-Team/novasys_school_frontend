import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../models/support.dart';
import 'payment_widgets.dart';

class SupportScaffold extends StatelessWidget {
  const SupportScaffold({
    super.key,
    required this.title,
    required this.body,
    this.subtitle,
    this.bottom,
    this.header = false,
  });
  final String title;
  final String? subtitle;
  final Widget body;
  final Widget? bottom;
  final bool header;
  @override
  Widget build(BuildContext context) => PaymentTheme(
    child: Builder(
      builder: (context) => Scaffold(
        appBar: AppBar(
          backgroundColor: header
              ? const Color(0xFF0B3B3A)
              : Theme.of(context).colorScheme.surface,
          foregroundColor: header ? Colors.white : null,
          toolbarHeight: 72,
          leadingWidth: 68,
          leading: Padding(
            padding: const EdgeInsets.all(12),
            child: IconButton.outlined(
              tooltip: 'Back',
              onPressed: () =>
                  context.canPop() ? context.pop() : context.go(AppRoutes.more),
              icon: const Icon(Icons.chevron_left),
              style: IconButton.styleFrom(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
          title: header
              ? null
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: subtitle == null ? 20 : 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        style: TextStyle(
                          fontSize: 12,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                  ],
                ),
        ),
        body: SafeArea(top: false, child: body),
        bottomNavigationBar: bottom == null
            ? null
            : SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                  child: bottom,
                ),
              ),
      ),
    ),
  );
}

class SupportStatus extends StatelessWidget {
  const SupportStatus(this.status, {super.key});
  final TicketStatus status;
  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final good =
        status == TicketStatus.resolved || status == TicketStatus.approved;
    final rejected = status == TicketStatus.rejected;
    final color = rejected
        ? (dark ? Colors.red.shade200 : Colors.red.shade800)
        : good
        ? (dark ? Colors.green.shade200 : Colors.green.shade800)
        : (dark ? Colors.amber.shade200 : Colors.brown.shade700);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        status.label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

class SupportAction extends StatelessWidget {
  const SupportAction({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon = Icons.add,
  });
  final String label;
  final VoidCallback? onPressed;
  final IconData icon;
  @override
  Widget build(BuildContext context) => FilledButton.icon(
    onPressed: onPressed,
    icon: Icon(icon, size: 20),
    label: FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1)),
  );
}
