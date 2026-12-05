import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../auth/controllers/demo_auth_controller.dart';
import '../controllers/payment_controller.dart';
import '../models/payment.dart';
import '../widgets/payment_widgets.dart';
import 'payment_result_page.dart';

class CheckoutPage extends StatelessWidget {
  const CheckoutPage({super.key});
  @override
  Widget build(BuildContext context) => PaymentTheme(
    child: ListenableBuilder(
      listenable: parentPayments,
      builder: (context, _) {
        final c = parentPayments;
        if (c.stage == PaymentStage.confirmed ||
            c.stage == PaymentStage.failed) {
          return const PaymentResultPage();
        }
        return PopScope(
          canPop: !c.processing,
          child: Scaffold(
            appBar: paymentAppBar(
              context,
              'Checkout',
              c.processing
                  ? null
                  : () => c.backToPayments(GoRouter.of(context)),
            ),
            body: SafeArea(
              child: PaymentFlowBody(
                content: [
                  if (c.selected.isEmpty) ...[
                    const Text(
                      'No invoices selected. Return to Payments to get started.',
                    ),
                    FilledButton(
                      onPressed: () => c.backToPayments(GoRouter.of(context)),
                      child: const Text('Back to Payments'),
                    ),
                  ] else ...[
                    PaymentCard(
                      child: Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Paying to NovaSys',
                              style: TextStyle(fontSize: 14),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                paymentMoney(c.selectedAmount),
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Payment method',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 10),
                    for (final method in PaymentMethod.values)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: Semantics(
                          selected: c.method == method,
                          child: Material(
                            color: c.method == method
                                ? Theme.of(context).colorScheme.primaryContainer
                                : Theme.of(context).colorScheme.surface,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                              side: BorderSide(
                                color: c.method == method
                                    ? Theme.of(context).colorScheme.primary
                                    : Theme.of(context)
                                          .colorScheme
                                          .outlineVariant,
                              ),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: ListTile(
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 0,
                              ),
                              minTileHeight: 64,
                              visualDensity: VisualDensity.standard,
                              horizontalTitleGap: 12,
                              leading: Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: Theme.of(context)
                                      .scaffoldBackgroundColor,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(switch (method) {
                                  PaymentMethod.card => Icons.credit_card,
                                  PaymentMethod.bank =>
                                    Icons.account_balance_outlined,
                                  PaymentMethod.wallet =>
                                    Icons.account_balance_wallet_outlined,
                                }, size: 20),
                              ),
                              title: Text(
                                method.label,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              subtitle: Text(switch (method) {
                                PaymentMethod.card => 'Visa, Mastercard, Amex',
                                PaymentMethod.bank =>
                                  'All major Sri Lankan banks',
                                PaymentMethod.wallet =>
                                  'Pay from your phone balance',
                              }, style: const TextStyle(fontSize: 12)),
                              trailing: Icon(
                                c.method == method
                                    ? Icons.radio_button_checked
                                    : Icons.radio_button_off,
                              ),
                              onTap: c.processing
                                  ? null
                                  : () => c.selectMethod(method),
                            ),
                          ),
                        ),
                      ),
                    PaymentCard(
                      tinted: true,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.lock_outline,
                            size: 18,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Text(
                              'Demo payment only. No money is charged and no card or bank details are needed.',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    ExpansionTile(
                      tilePadding: EdgeInsets.zero,
                      title: const Text(
                        'Monthly fee details',
                        style: TextStyle(fontSize: 13),
                      ),
                      children: [
                        InvoiceBreakdown(invoices: c.selected, now: c.now),
                      ],
                    ),
                  ],
                ],
                actions: [
                  if (c.selected.isNotEmpty) ...[
                    FilledButton(
                      onPressed: c.processing
                          ? null
                          : () => c.pay(parentName: demoAuth.name),
                      child: c.processing
                          ? const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                SizedBox.square(
                                  dimension: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                ),
                                SizedBox(width: 12),
                                Flexible(child: Text('Processing payment…')),
                              ],
                            )
                          : const Text('Continue to Payment'),
                    ),
                    const SizedBox(height: 12),
                    TextButton.icon(
                      icon: Icon(
                        c.simulateFailure
                            ? Icons.check_circle
                            : Icons.circle_outlined,
                        size: 16,
                      ),
                      onPressed: c.processing
                          ? null
                          : () => c.selectOutcome(!c.simulateFailure),
                      label: Text(
                        'Simulate failed payment',
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                    if (c.processing)
                      Semantics(
                        liveRegion: true,
                        child: const Text(
                          'Please wait while your demo payment is processed.',
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}
