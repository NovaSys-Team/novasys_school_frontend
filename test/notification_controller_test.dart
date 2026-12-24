import 'package:flutter_test/flutter_test.dart';
import 'package:novasys_school_frontend/features/parent/controllers/notification_controller.dart';
import 'package:novasys_school_frontend/features/parent/controllers/payment_controller.dart';
import 'package:novasys_school_frontend/features/parent/models/parent_notification.dart';

import 'support/fake_payment_api.dart';

void main() {
  late PaymentController payments;
  late NotificationController inbox;
  late FakePaymentApi api;
  setUp(() async {
    api = FakePaymentApi(today: DateTime(2026, 12, 5));
    payments = PaymentController(
      api: api,
      clock: () => DateTime(2026, 12, 5, 15),
      processingDelay: Duration.zero,
    );
    await payments.reload();
    inbox = NotificationController(
      payments: payments,
      clock: () => DateTime(2026, 12, 5, 15),
      refreshDelay: Duration.zero,
    );
  });
  tearDown(() {
    inbox.dispose();
    payments.dispose();
  });
  test('groups by calendar date and filters without altering unread count', () {
    expect(
      inbox.items.map(inbox.periodOf).toSet(),
      containsAll(NotificationPeriod.values),
    );
    final count = inbox.unreadCount;
    inbox.setFilter(NotificationCategory.support);
    expect(inbox.visibleItems.single.category, NotificationCategory.support);
    expect(inbox.unreadCount, count);
    inbox.setFilter(null);
    expect(inbox.visibleItems.length, inbox.items.length);
  });
  test('mark all read spans filters, acknowledgement is idempotent', () {
    inbox.setFilter(NotificationCategory.support);
    inbox.markAllRead();
    expect(inbox.unreadCount, 0);
    inbox.markSeen('trip-1');
    inbox.markSeen('trip-1');
    expect(inbox.items.singleWhere((n) => n.id == 'trip-1').seen, isTrue);
    expect(inbox.unreadCount, 0);
  });
  test(
    'due and overdue notifications follow invoices and disappear after payment',
    () async {
      // One invoice per parent per month carries ONE due date, so a single
      // bill is either due soon or overdue - never both at once. The seeded
      // bill fell due on 1 December, so on the 5th it is overdue.
      expect(
        inbox.items.any((n) => n.kind == NotificationKind.paymentOverdue),
        isTrue,
      );
      expect(
        inbox.items.any((n) => n.kind == NotificationKind.paymentDue),
        isFalse,
      );

      // A parent whose bill is still a few days away gets the gentler notice.
      final soonApi = FakePaymentApi(today: DateTime(2026, 12, 5))
        ..dueInDays = 5
        ..reset();
      final soonPayments = PaymentController(
        api: soonApi,
        clock: () => DateTime(2026, 12, 5, 15),
      );
      addTearDown(soonPayments.dispose);
      await soonPayments.reload();
      final soonInbox = NotificationController(
        payments: soonPayments,
        clock: () => DateTime(2026, 12, 5, 15),
        refreshDelay: Duration.zero,
      );
      addTearDown(soonInbox.dispose);
      expect(
        soonInbox.items.any((n) => n.kind == NotificationKind.paymentDue),
        isTrue,
      );
      expect(
        soonInbox.items.any((n) => n.kind == NotificationKind.paymentOverdue),
        isFalse,
      );

      payments.beginCheckout();
      await payments.pay(parentName: 'Parent');
      expect(inbox.items.where((n) => n.invoiceId != null), isEmpty);
      final receipt = payments.lastPayment!;
      expect(inbox.items.where((n) => n.receipt == receipt).length, 1);
      await inbox.refresh();
      await inbox.refresh();
      expect(inbox.items.where((n) => n.receipt == receipt).length, 1);
    },
  );
  test(
    'failed attempts emit once, leave balance intact, and retry emits success',
    () async {
      payments.beginCheckout();
      payments.selectOutcome(true);
      await payments.pay(parentName: 'Parent');
      expect(
        inbox.items
            .where((n) => n.kind == NotificationKind.paymentFailure)
            .length,
        1,
      );
      payments.selectMethod(payments.method);
      await inbox.refresh();
      expect(
        inbox.items
            .where((n) => n.kind == NotificationKind.paymentFailure)
            .length,
        1,
      );
      expect(payments.outstanding, 16000);
      payments.retry();
      payments.selectOutcome(false);
      await payments.pay(parentName: 'Parent');
      expect(inbox.items.any((n) => n.receipt == payments.lastPayment), isTrue);
      expect(payments.outstanding, 0);
    },
  );
  test(
    'empty inbox refresh remains empty and disposal detaches payment listener',
    () async {
      final emptyApi = FakePaymentApi(today: DateTime(2026, 12, 5))
        ..storedInvoices.clear()
        ..storedPayments.clear();
      final emptyPayments = PaymentController(
        api: emptyApi,
        clock: () => DateTime(2026, 12, 5),
      );
      await emptyPayments.reload();
      final empty = NotificationController(
        payments: emptyPayments,
        seedDemo: false,
        refreshDelay: Duration.zero,
      );
      expect(empty.items, isEmpty);
      await empty.refresh();
      expect(empty.items, isEmpty);
      empty.dispose();
      emptyPayments.dispose();
    },
  );
}
