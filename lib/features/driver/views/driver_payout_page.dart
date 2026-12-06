import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../../parent/widgets/payment_widgets.dart';
import '../controllers/driver_payment_controller.dart';
import '../models/driver_payment.dart';
import '../widgets/driver_widgets.dart';

class DriverPayoutPage extends StatelessWidget {
  const DriverPayoutPage({super.key, required this.id, this.statement = false});
  final String id;
  final bool statement;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: driverPayments,
    builder: (context, _) {
      final p = driverPayments.payout(id);
      return DriverScaffold(
        title: statement ? 'Statement preview' : 'Payout details',
        body: p == null
            ? PaymentBody(
                children: [
                  const Text('Payout not found in this demo.'),
                  TextButton(
                    onPressed: () => context.go(AppRoutes.driverPayments),
                    child: const Text('Back to Payments'),
                  ),
                ],
              )
            : PaymentBody(
                children: [
                  if (statement)
                    const PaymentCard(
                      tinted: true,
                      child: Text(
                        'DEMO STATEMENT • Preview only\nThis is not a bank receipt or proof of transfer.',
                      ),
                    ),
                  PaymentCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'NovaSys',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          paymentMonth(p.month),
                          style: const TextStyle(fontSize: 18),
                        ),
                        const SizedBox(height: 12),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: DriverStatus.payout(p.status),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          driverMoney(p.net),
                          style: const TextStyle(
                            fontSize: 30,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const Divider(),
                        PaymentDetail('Payout ID', p.id),
                        const PaymentDetail('Driver', 'Ruwan Jayasinghe'),
                        PaymentDetail(
                          p.status == DriverPayoutStatus.paid
                              ? 'Received'
                              : 'Payout date',
                          paymentDate(p.date),
                        ),
                        PaymentDetail(
                          'Collected (${p.paidCount} students)',
                          driverMoney(p.earnings),
                        ),
                        PaymentDetail(
                          'NovaSys fee (5%)',
                          '− ${driverMoney(p.fee)}',
                        ),
                        PaymentDetail('Net payout', driverMoney(p.net)),
                        PaymentDetail(
                          'Unpaid (${p.unpaidCount} students)',
                          driverMoney(p.unpaid),
                        ),
                        const Text(
                          'Unpaid amounts are excluded from this payout and are paid later after collection.',
                          style: TextStyle(fontSize: 12),
                        ),
                        const Divider(),
                        PaymentDetail('Bank account', p.bank.masked),
                        PaymentDetail('Account holder', p.bank.holder),
                        PaymentDetail('Branch', p.bank.branch),
                        if (p.note.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Text(p.note),
                        ],
                      ],
                    ),
                  ),
                  if (!statement)
                    FilledButton.icon(
                      onPressed: () => context.push(
                        '${AppRoutes.driverPayments}/payouts/$id/statement',
                      ),
                      icon: const Icon(Icons.description_outlined),
                      label: const Text('Preview statement'),
                    ),
                  OutlinedButton.icon(
                    onPressed: () => context.push(
                      Uri(
                        path: AppRoutes.driverSupportNew,
                        queryParameters: {
                          'kind': 'payoutIssue',
                          'reference': p.id,
                        },
                      ).toString(),
                    ),
                    icon: const Icon(Icons.flag_outlined),
                    label: const Text('Report payout issue'),
                  ),
                ],
              ),
      );
    },
  );
}

class DriverBankPage extends StatefulWidget {
  const DriverBankPage({super.key});
  @override
  State<DriverBankPage> createState() => _DriverBankPageState();
}

class _DriverBankPageState extends State<DriverBankPage> {
  final form = GlobalKey<FormState>();
  final bank = TextEditingController(text: driverPayments.bank.name);
  final holder = TextEditingController(text: driverPayments.bank.holder);
  final number = TextEditingController();
  final confirm = TextEditingController();
  final branch = TextEditingController(text: driverPayments.bank.branch);
  @override
  void dispose() {
    bank.dispose();
    holder.dispose();
    number.dispose();
    confirm.dispose();
    branch.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (!form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final saved = await driverPayments.changeBank(
      name: bank.text,
      holder: holder.text,
      number: number.text,
      branch: branch.text,
    );
    if (!mounted || !saved) return;
    driverNotice(
      context,
      'Demo bank account updated. Scheduled payouts use the new account.',
    );
    context.pop();
  }

  @override
  Widget build(BuildContext context) => DriverScaffold(
    title: 'Change bank account',
    body: ListenableBuilder(
      listenable: driverPayments,
      builder: (context, _) => AbsorbPointer(
        absorbing: driverPayments.savingBank,
        child: Form(
          key: form,
          child: PaymentBody(
            children: [
              const PaymentCard(
                tinted: true,
                child: Text(
                  'Demo form • Use sample details only. No bank verification or transfer occurs. Only the final four account digits are kept.',
                ),
              ),
              TextFormField(
                controller: bank,
                decoration: const InputDecoration(labelText: 'Bank name *'),
                validator: DriverPaymentController.requiredText,
                textInputAction: TextInputAction.next,
              ),
              TextFormField(
                controller: holder,
                decoration: const InputDecoration(
                  labelText: 'Account holder *',
                ),
                validator: DriverPaymentController.requiredText,
                textInputAction: TextInputAction.next,
              ),
              TextFormField(
                controller: branch,
                decoration: const InputDecoration(labelText: 'Branch *'),
                validator: DriverPaymentController.requiredText,
                textInputAction: TextInputAction.next,
              ),
              TextFormField(
                controller: number,
                decoration: const InputDecoration(
                  labelText: 'Demo account number *',
                ),
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(16),
                ],
                validator: DriverPaymentController.accountError,
                textInputAction: TextInputAction.next,
              ),
              TextFormField(
                controller: confirm,
                decoration: const InputDecoration(
                  labelText: 'Confirm account number *',
                ),
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(16),
                ],
                validator: (v) => v != number.text || v!.isEmpty
                    ? 'Account numbers must match.'
                    : null,
              ),
              if (driverPayments.savingBank)
                const Center(
                  child: CircularProgressIndicator(
                    semanticsLabel: 'Saving demo bank account',
                  ),
                ),
              FilledButton(
                onPressed: driverPayments.savingBank ? null : save,
                child: Text(
                  driverPayments.savingBank
                      ? 'Saving…'
                      : 'Save demo bank account',
                ),
              ),
              TextButton(
                onPressed: () => context.pop(),
                child: const Text('Cancel'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
