import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../controllers/payment_controller.dart';
import '../models/payment.dart';
import '../widgets/payment_widgets.dart';

class PaymentsPage extends StatelessWidget {
  const PaymentsPage({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: parentPayments,
    builder: (context, _) {
      final c = parentPayments;
      if (c.loading) {
        return const Center(
          child: CircularProgressIndicator(semanticsLabel: 'Loading payments'),
        );
      }
      if (c.error != null) {
        return PaymentBody(
          children: [
            Text(c.error!),
            FilledButton(
              onPressed: c.reload,
              child: const Text('Retry loading'),
            ),
          ],
        );
      }
      final pending = c.invoices.where((i) => !i.paid).toList();
      final overdue = pending.any(
        (i) => i.statusAt(c.now) == PaymentStatus.overdue,
      );
      return PaymentBody(
        children: [
          PaymentCard(
            highlight: true,
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    Text(
                      'Monthly transport invoice',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    if (pending.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFEEE8),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          overdue
                              ? 'Overdue'
                              : 'Due ${paymentDate(pending.first.dueDate)}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFFB73919),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  '${paymentMonth(c.now)} total',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    paymentMoney(c.outstanding),
                    style: const TextStyle(
                      fontSize: 36,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const Divider(height: 22, thickness: .7),
                if (c.invoices.isEmpty)
                  const Text(
                    'No active transport subscription. Your fees will appear here once transport is assigned.',
                  )
                else ...[
                  if (c.outstanding == 0)
                    const Text('All payments completed. You’re up to date!'),
                  InkWell(
                    onTap: () => _details(context),
                    child: InvoiceBreakdown(invoices: c.invoices, now: c.now),
                  ),
                ],
                const SizedBox(height: 10),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: paymentCoral,
                    foregroundColor: const Color(0xFF0F2A29),
                  ),
                  onPressed: c.outstanding == 0 || c.processing
                      ? null
                      : () => c.openCheckout(GoRouter.of(context)),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      c.outstanding == 0
                          ? 'No payment due'
                          : 'Pay Now · ${paymentMoney(c.outstanding)}',
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (c.outstanding > 0)
            PaymentCard(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.notifications_none,
                    size: 18,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      overdue
                          ? 'You have overdue fees. Tap the child breakdown for due dates and payment status.'
                          : 'Your transport fees are due soon. Reminders stop once you pay.',
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Payment history',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  minimumSize: const Size(48, 32),
                  padding: EdgeInsets.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: () => _filters(context),
                child: Text(
                  c.historyMonth == null && c.historyYear == null
                      ? 'Filter'
                      : 'Filtered',
                ),
              ),
            ],
          ),
          PaymentCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Column(
              children: [
                if (c.filteredHistory.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Text(
                      c.history.isEmpty
                          ? 'No payment history yet. Your successful demo payments will appear here.'
                          : 'No payments match this month and year.',
                    ),
                  ),
                for (
                  var index = 0;
                  index < c.filteredHistory.length;
                  index++
                ) ...[
                  if (index > 0) const Divider(height: 1, thickness: .6),
                  Builder(
                    builder: (context) {
                      final p = c.filteredHistory[index];
                      return InkWell(
                        onTap: () => c.openReceipt(GoRouter.of(context), p),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Row(
                            children: [
                              Container(
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .primaryContainer,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(
                                  Icons.check,
                                  size: 18,
                                  color: Theme.of(context).colorScheme.primary,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      paymentMonth(
                                        p.invoices.first.billingMonth,
                                      ),
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    Text(
                                      'Paid ${p.paidAt.day} ${paymentMonths[p.paidAt.month - 1].substring(0, 3)} · ${p.method.name}',
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    paymentMoney(p.amount)
                                        .replaceFirst('LKR ', ''),
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    'Receipt',
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .primary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ],
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: PopupMenuButton<PaymentDemoScenario>(
              tooltip: 'Demo scenarios',
              onSelected: c.resetDemo,
              itemBuilder: (_) => [
                for (final scenario in PaymentDemoScenario.values)
                  PopupMenuItem(
                    value: scenario,
                    child: Text(switch (scenario) {
                      PaymentDemoScenario.standard => 'Reset sample payments',
                      PaymentDemoScenario.noHistory => 'Empty payment history',
                      PaymentDemoScenario.noSubscription =>
                        'No active subscription',
                      PaymentDemoScenario.loadError => 'Loading error',
                    }),
                  ),
                PopupMenuItem(
                  onTap: c.reload,
                  child: const Text('Preview loading'),
                ),
              ],
              child: const Padding(
                padding: EdgeInsets.all(8),
                child: Text('Demo settings', style: TextStyle(fontSize: 12)),
              ),
            ),
          ),
        ],
      );
    },
  );

  void _details(BuildContext context) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (context) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Monthly fee details',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
            ),
            for (final i in parentPayments.invoices) ...[
              const SizedBox(height: 16),
              PaymentDetail(i.childName, paymentMoney(i.amount)),
              Text(
                '${paymentMonth(i.billingMonth)} · ${i.statusAt(parentPayments.now).name}',
              ),
              Text('Due ${paymentDate(i.dueDate)}'),
            ],
            const SizedBox(height: 16),
            const Text('Demo payments only. No money is charged.'),
          ],
        ),
      ),
    ),
  );

  void _filters(BuildContext context) => showModalBottomSheet<void>(
    context: context,
    builder: (context) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: ListenableBuilder(
          listenable: parentPayments,
          builder: (context, _) {
            final c = parentPayments;
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Filter payment history',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                ),
                DropdownButtonFormField<int>(
                  initialValue: c.historyMonth ?? 0,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Billing month'),
                  items: [
                    const DropdownMenuItem(value: 0, child: Text('All months')),
                    for (var m = 1; m <= 12; m++)
                      DropdownMenuItem(
                        value: m,
                        child: Text(paymentMonths[m - 1]),
                      ),
                  ],
                  onChanged: (v) => c.filterHistory(
                    month: v == 0 ? null : v,
                    year: c.historyYear,
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  initialValue: c.historyYear ?? 0,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Billing year'),
                  items: [
                    const DropdownMenuItem(value: 0, child: Text('All years')),
                    for (final y in c.historyYears)
                      DropdownMenuItem(value: y, child: Text('$y')),
                  ],
                  onChanged: (v) => c.filterHistory(
                    month: c.historyMonth,
                    year: v == 0 ? null : v,
                  ),
                ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Done'),
                ),
              ],
            );
          },
        ),
      ),
    ),
  );
}
