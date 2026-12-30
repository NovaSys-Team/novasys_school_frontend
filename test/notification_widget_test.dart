import 'package:novasys_school_frontend/features/auth/controllers/demo_auth_controller.dart';
import 'package:novasys_school_frontend/features/auth/models/email_verification.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:novasys_school_frontend/app/app.dart';
import 'package:novasys_school_frontend/app/router.dart';
import 'package:novasys_school_frontend/features/parent/controllers/notification_controller.dart';
import 'package:novasys_school_frontend/features/parent/controllers/payment_controller.dart';
import 'package:novasys_school_frontend/features/parent/views/notifications_page.dart';
import 'package:novasys_school_frontend/features/parent/widgets/payment_widgets.dart';

import 'support/fake_payment_api.dart';
import 'support/sign_in.dart';

void main() {
  setUp(() async {
    demoAuth.reset();
    await signInAs(ProfileRole.parent);
  });
  tearDown(demoAuth.reset);

  testWidgets(
    'filters, seen state, all-read badge and payment links work on 320px',
    (tester) async {
      tester.view.physicalSize = const Size(320, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      parentPayments.api = FakePaymentApi(today: DateTime(2026, 12, 5));
      parentPayments.clock = () => DateTime(2026, 12, 5);
      parentPayments.resetDemo();
      parentNotifications.setFilter(null);
      appRouter.go(AppRoutes.notifications);
      await tester.pumpWidget(const StarterApp());
      await tester.pumpAndSettle();
      expect(find.text('TODAY'), findsOneWidget);
      await tester.tap(find.text('Mark as seen').first);
      await tester.pumpAndSettle();
      expect(
        parentNotifications.items.singleWhere((n) => n.id == 'trip-1').seen,
        isTrue,
      );
      await tester.tap(find.widgetWithText(ChoiceChip, 'Support'));
      await tester.pumpAndSettle();
      expect(find.text('Request accepted'), findsOneWidget);
      await tester.tap(find.text('Mark all read'));
      await tester.pumpAndSettle();
      expect(parentNotifications.unreadCount, 0);
      expect(
        tester.widget<Badge>(find.byType(Badge).at(3)).isLabelVisible,
        isFalse,
      );
      await tester.tap(find.widgetWithText(ChoiceChip, 'Payments'));
      await tester.pumpAndSettle();
      final receipt = find.text('Payment confirmed').first;
      await tester.ensureVisible(receipt);
      await tester.tap(receipt);
      await tester.pumpAndSettle();
      expect(find.text('Payment Receipt'), findsOneWidget);
      appRouter.go(AppRoutes.notifications);
      await tester.pumpAndSettle();
      parentPayments.beginCheckout();
      parentPayments.selectOutcome(true);
      parentPayments.pay(parentName: 'Parent');
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      final failed = find.text('Payment failed');
      await tester.ensureVisible(failed);
      await tester.pumpAndSettle();
      await tester.tap(failed);
      await tester.pumpAndSettle();
      expect(find.text('Checkout'), findsOneWidget);
      expect(parentPayments.selectedAmount, 16000);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'empty state supports pull-to-refresh and large text in dark mode',
    (tester) async {
      // A parent with no transport assigned yet: nothing is billed at all.
      final api = FakePaymentApi(today: DateTime(2026, 12, 5))
        ..storedInvoices.clear()
        ..storedPayments.clear();
      final payments = PaymentController(
        api: api,
        clock: () => DateTime(2026, 12, 5),
      );
      final inbox = NotificationController(payments: payments, seedDemo: false);
      addTearDown(inbox.dispose);
      addTearDown(payments.dispose);
      tester.view.physicalSize = const Size(320, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(1.5)),
            child: PaymentTheme(
              child: Scaffold(body: NotificationsPage(controller: inbox)),
            ),
          ),
        ),
      );
      expect(find.text('No notifications'), findsOneWidget);
      await tester.drag(find.byType(ListView), const Offset(0, 300));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(inbox.refreshing, isFalse);
      expect(find.text('No notifications'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
