import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../auth/widgets/novasys_brand.dart';
import '../controllers/payment_controller.dart';
import '../models/payment.dart';
import '../widgets/payment_widgets.dart';

class PaymentReceiptPage extends StatelessWidget {
  const PaymentReceiptPage({super.key, required this.payment});
  final PaymentTransaction payment;
  @override
  Widget build(BuildContext context) => PaymentTheme(
    child: Builder(
      builder: (context) => Scaffold(
        appBar: AppBar(
          title: const Text('Payment Receipt'),
          actions: const [DemoBadge()],
        ),
        body: SafeArea(
          child: PaymentBody(
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: const Color(0xFF0A7C70),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const NovaSysBrand(compact: true),
              ),
              PaymentCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'PAID · DEMO PAYMENT',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 12),
                    TransactionDetails(payment: payment),
                    PaymentDetail('Parent', payment.parentName),
                    const Divider(),
                    InvoiceBreakdown(
                      invoices: payment.invoices,
                      now: payment.paidAt,
                    ),
                    const Divider(),
                    PaymentDetail('Total paid', paymentMoney(payment.amount)),
                  ],
                ),
              ),
              const Text(
                'Receipt preview only. Download / PDF export is a pending feature. This demo receipt is not proof of a real payment.',
              ),
              FilledButton(
                onPressed: () =>
                    parentPayments.backToPayments(GoRouter.of(context)),
                child: const Text('Back to Payments'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class TransactionDetails extends StatelessWidget {
  const TransactionDetails({super.key, required this.payment});
  final PaymentTransaction payment;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      PaymentDetail('Receipt no.', payment.receiptNumber),
      PaymentDetail('Transaction reference', payment.reference),
      PaymentDetail(
        'Paid',
        '${paymentDate(payment.paidAt)} · ${payment.paidAt.hour.toString().padLeft(2, '0')}:${payment.paidAt.minute.toString().padLeft(2, '0')}',
      ),
      PaymentDetail(
        'Billing month',
        payment.invoices
            .map((i) => paymentMonth(i.billingMonth))
            .toSet()
            .join(', '),
      ),
      PaymentDetail('Payment method', payment.method.label),
      PaymentDetail('Amount', paymentMoney(payment.amount)),
    ],
  );
}
