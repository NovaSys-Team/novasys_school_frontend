import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:novasys_school_frontend/features/parent/controllers/payment_controller.dart';
import 'package:novasys_school_frontend/features/parent/models/payment.dart';
import 'package:novasys_school_frontend/features/parent/services/payment_api.dart';

import 'support/fake_payment_api.dart';

void main() {
  late FakePaymentApi api;
  late PaymentController controller;

  setUp(() async {
    api = FakePaymentApi(today: DateTime(2026, 12, 5));
    controller = PaymentController(
      api: api,
      clock: () => DateTime(2026, 12, 5),
      processingDelay: Duration.zero,
    );
    await controller.reload();
  });
  tearDown(() => controller.dispose());

  test(
    'success settles both children once and produces an immutable receipt',
    () async {
      expect(controller.outstanding, 16000);
      expect(controller.invoices.map((i) => i.childName), [
        'Amaya Perera',
        'Nethum Perera',
      ]);
      // One invoice per parent per month means ONE due date for the whole
      // bill, so both children carry the same status.
      expect(
        controller.invoices.map((i) => i.statusAt(controller.now)).toSet(),
        {PaymentStatus.overdue},
      );

      final count = controller.history.length;
      expect(controller.beginCheckout(), isTrue);

      // Two pay() calls at once must still charge the invoice only once.
      final first = controller.pay(parentName: 'Test Parent');
      await controller.pay(parentName: 'Test Parent');
      await first;

      expect(api.payCalls.length, 1);
      expect(api.payCalls.single.invoiceId, 101);
      expect(api.payCalls.single.method, 'CARD');

      expect(controller.outstanding, 0);
      expect(controller.history.length, count + 1);
      expect(controller.lastPayment!.invoices.length, 2);
      expect(controller.lastPayment!.parentName, 'Test Parent');
      // The paid month stays on screen, marked paid, rather than vanishing.
      expect(controller.invoices.every((i) => i.paid), isTrue);
      expect(controller.beginCheckout(), isFalse);

      await controller.pay(parentName: 'Test Parent');
      expect(controller.history.length, count + 1);
      expect(api.payCalls.length, 1);
    },
  );

  test('failure preserves balance and method; retry can succeed', () async {
    controller.beginCheckout();
    controller.selectMethod(PaymentMethod.bank);
    controller.selectOutcome(true);
    await controller.pay(parentName: 'Parent');

    expect(controller.stage, PaymentStage.failed);
    expect(api.payCalls.single.simulateFailure, isTrue);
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
    expect(api.payCalls.last.method, 'BANK');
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
      // The payment on screen and the one in the list are the same object.
      expect(controller.filteredHistory.single, same(controller.lastPayment));

      final january = PaymentController(
        api: FakePaymentApi(today: DateTime(2027, 1, 5)),
        clock: () => DateTime(2027, 1, 5),
      );
      await january.reload();
      expect(january.historyYears, containsAll([2027, 2026]));
      january.dispose();
    },
  );

  test('empty states and a load error come from the backend', () async {
    api.storedPayments.clear();
    await controller.reload();
    expect(controller.history, isEmpty);

    api.storedInvoices.clear();
    await controller.reload();
    expect(controller.invoices, isEmpty);
    expect(controller.beginCheckout(), isFalse);

    // The screen shows the backend's own words, not a message of our own.
    api.failure = PaymentApiException(
      'Payment information could not be loaded.',
    );
    await controller.reload();
    expect(controller.error, 'Payment information could not be loaded.');
    expect(controller.beginCheckout(), isFalse);

    api.failure = null;
    final load = controller.reload();
    expect(controller.loading, isTrue);
    await load;
    expect(controller.error, isNull);
    expect(controller.loading, isFalse);
  });

  test('resetDemo clears the screen and loads it again', () async {
    expect(controller.invoices, isNotEmpty);
    controller.resetDemo(PaymentDemoScenario.standard);
    // Cleared at once...
    expect(controller.outstanding, 0);
    expect(controller.selected, isEmpty);
    expect(controller.lastPayment, isNull);
    // ...then fetched again.
    await controller.reload();
    expect(controller.outstanding, 16000);
    expect(controller.history.length, 3);
  });

  test('the first read of the screen is what starts the load', () async {
    final fresh = PaymentController(
      api: FakePaymentApi(today: DateTime(2026, 12, 5)),
      clock: () => DateTime(2026, 12, 5),
    );
    addTearDown(fresh.dispose);

    // The screens have no "start loading" hook of their own, so reading the
    // list has to start the fetch. It answers empty this once.
    expect(fresh.invoices, isEmpty);
    expect(fresh.loading, isTrue);

    final loaded = Completer<void>();
    fresh.addListener(() {
      if (!fresh.loading && !loaded.isCompleted) loaded.complete();
    });
    await loaded.future;

    expect(fresh.outstanding, 16000);
    expect(fresh.history.length, 3);
  });
}
