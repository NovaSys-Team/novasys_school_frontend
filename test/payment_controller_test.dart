import 'package:flutter_test/flutter_test.dart';
import 'package:novasys_school_frontend/features/parent/controllers/payment_controller.dart';
import 'package:novasys_school_frontend/features/parent/models/payment.dart';

void main() {
  late PaymentController controller;
  setUp(
    () => controller = PaymentController(
      clock: () => DateTime(2026, 12, 5),
      processingDelay: Duration.zero,
    ),
  );
  tearDown(() => controller.dispose());

  test(
    'success settles both children once and produces an immutable receipt',
    () async {
      expect(controller.outstanding, 16000);
      expect(
        controller.invoices.first.statusAt(controller.now),
        PaymentStatus.overdue,
      );
      expect(
        controller.invoices.last.statusAt(controller.now),
        PaymentStatus.unpaid,
      );
      final count = controller.history.length;
      expect(controller.beginCheckout(), isTrue);
      final first = controller.pay(parentName: 'Test Parent');
      await controller.pay(parentName: 'Test Parent');
      await first;
      expect(controller.outstanding, 0);
      expect(controller.history.length, count + 1);
      expect(controller.lastPayment!.invoices.length, 2);
      expect(controller.lastPayment!.parentName, 'Test Parent');
      expect(controller.invoices.every((i) => i.paid), isTrue);
      expect(controller.beginCheckout(), isFalse);
      await controller.pay(parentName: 'Test Parent');
      expect(controller.history.length, count + 1);
    },
  );

  test('failure preserves balance and method; retry can succeed', () async {
    controller.beginCheckout();
    controller.selectMethod(PaymentMethod.bank);
    controller.selectOutcome(true);
    await controller.pay(parentName: 'Parent');
    expect(controller.stage, PaymentStage.failed);
    expect(controller.outstanding, 16000);
    expect(controller.history.length, 3);
    expect(controller.lastPayment, isNull);
    controller.retry();
    expect(controller.method, PaymentMethod.bank);
    expect(controller.selected.length, 2);
    controller.selectOutcome(false);
    await controller.pay(parentName: 'Parent');
    expect(controller.stage, PaymentStage.confirmed);
    expect(controller.lastPayment!.method, PaymentMethod.bank);
  });

  test(
    'month/year filters include successful payments and year boundaries',
    () async {
      controller.filterHistory(month: 11, year: 2026);
      expect(controller.filteredHistory.length, 1);
      controller.filterHistory(month: 11, year: 2025);
      expect(controller.filteredHistory, isEmpty);
      controller.beginCheckout();
      await controller.pay(parentName: 'Parent');
      controller.filterHistory(month: 12, year: 2026);
      expect(controller.filteredHistory.single, controller.lastPayment);
      final january = PaymentController(clock: () => DateTime(2027, 1, 5));
      expect(january.historyYears, containsAll([2027, 2026]));
      january.dispose();
    },
  );

  test('empty demo scenarios and loading recovery', () async {
    controller.resetDemo(PaymentDemoScenario.noHistory);
    expect(controller.history, isEmpty);
    controller.resetDemo(PaymentDemoScenario.noSubscription);
    expect(controller.invoices, isEmpty);
    expect(controller.beginCheckout(), isFalse);
    controller.resetDemo(PaymentDemoScenario.loadError);
    expect(controller.error, isNotNull);
    expect(controller.beginCheckout(), isFalse);
    final load = controller.reload();
    expect(controller.loading, isTrue);
    await load;
    expect(controller.error, isNull);
    expect(controller.loading, isFalse);
  });
}
