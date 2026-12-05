import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../controllers/payment_controller.dart';
import '../widgets/payment_widgets.dart';

class PaymentResultPage extends StatelessWidget {
  const PaymentResultPage({super.key});
  @override
  Widget build(BuildContext context) {
    final c = parentPayments;
    final success = c.stage == PaymentStage.confirmed && c.lastPayment != null;
    final color = success ? const Color(0xFF16834B) : const Color(0xFFCA2837);
    return Scaffold(
      appBar: paymentAppBar(
        context,
        'Payments',
        () => c.backToPayments(GoRouter.of(context)),
      ),
      body: SafeArea(
        child: PaymentFlowBody(
          content: [
            const SizedBox(height: 56),
            Center(
              child: Container(
                width: 92,
                height: 92,
                decoration: BoxDecoration(
                  color: success
                      ? const Color(0xFFE5F6ED)
                      : const Color(0xFFFDECEE),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  success ? Icons.check : Icons.close,
                  size: 48,
                  color: color,
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              success ? 'Payment Confirmed' : 'Payment Failed',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 14),
            Text(
              success
                  ? 'Your demo payment is complete. Payment reminders have stopped.'
                  : 'Your simulated payment was declined. No money was taken. Try again or use another method.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 14),
            if (success) ...[
              PaymentCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    PaymentDetail(
                      'Receipt no.',
                      c.lastPayment!.receiptNumber,
                      singleLine: true,
                    ),
                    PaymentDetail(
                      'Paid',
                      '${paymentDate(c.lastPayment!.paidAt)} · ${c.lastPayment!.paidAt.hour.toString().padLeft(2, '0')}:${c.lastPayment!.paidAt.minute.toString().padLeft(2, '0')}',
                    ),
                    PaymentDetail(
                      'Amount',
                      paymentMoney(c.lastPayment!.amount),
                    ),
                  ],
                ),
              ),
              TextButton.icon(
                onPressed: () =>
                    c.openReceipt(GoRouter.of(context), c.lastPayment!),
                icon: const Icon(Icons.receipt_long_outlined),
                label: const Text('View Receipt'),
              ),
            ],
          ],
          actions: [
            if (success) ...[
              FilledButton(
                onPressed: () => c.backToPayments(GoRouter.of(context)),
                child: const Text('Done'),
              ),
            ] else ...[
              TextButton(
                onPressed: () => c.backToPayments(GoRouter.of(context)),
                child: const Text('Back to Payments'),
              ),
              FilledButton(onPressed: c.retry, child: const Text('Try Again')),
            ],
          ],
        ),
      ),
    );
  }
}
