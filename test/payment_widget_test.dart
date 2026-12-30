import 'package:novasys_school_frontend/features/auth/controllers/demo_auth_controller.dart';
import 'package:novasys_school_frontend/features/auth/models/email_verification.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:novasys_school_frontend/app/app.dart';
import 'package:novasys_school_frontend/app/router.dart';
import 'package:novasys_school_frontend/features/parent/controllers/payment_controller.dart';
import 'package:novasys_school_frontend/features/parent/views/payments_page.dart';
import 'package:novasys_school_frontend/features/parent/widgets/payment_widgets.dart';

import 'support/fake_payment_api.dart';
import 'support/sign_in.dart';

void main() {
  setUp(() async {
    demoAuth.reset();
    await signInAs(ProfileRole.parent);
  });
  tearDown(demoAuth.reset);

  late FakePaymentApi api;
  setUp(() async {
    api = await useFakePayments(payDelay: const Duration(seconds: 1));
    appRouter.go(AppRoutes.payments);
  });

  Future<void> tap(WidgetTester tester, String label) async {
    final target = find.text(label);
    await tester.ensureVisible(target);
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  testWidgets(
    'small-screen failure, retry, success, receipt and settled dashboard',
    (tester) async {
      tester.view.physicalSize = const Size(320, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(const StarterApp());
      await tester.pumpAndSettle();
      await tap(tester, 'Pay Now · LKR 16,000.00');
      await tap(tester, 'Online banking');
      await tap(tester, 'Simulate failed payment');
      final button = find.text('Continue to Payment');
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pump();
      expect(find.text('Processing payment…'), findsOneWidget);
      expect(parentPayments.processing, isTrue);
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(find.text('Payment Failed'), findsOneWidget);
      await tap(tester, 'Try Again');
      await tap(tester, 'Simulate failed payment');
      await tap(tester, 'Continue to Payment');
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(find.text('Payment Confirmed'), findsOneWidget);
      await tap(tester, 'View Receipt');
      expect(find.text('PAID · DEMO PAYMENT'), findsOneWidget);
      await tap(tester, 'Back to Payments');
      expect(
        find.text('All payments completed. You’re up to date!'),
        findsOneWidget,
      );
      expect(parentPayments.outstanding, 0);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('payment tab connects from the existing shell', (tester) async {
    appRouter.go(AppRoutes.home);
    await tester.pumpWidget(const StarterApp());
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.payments_outlined));
    await tester.pumpAndSettle();
    expect(find.text('DEMO MODE'), findsOneWidget);
    expect(find.byType(PaymentsPage), findsOneWidget);
  });

  testWidgets('dark inherited theme and large text fit narrow layouts', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    // A parent who has never paid: the backend has no history for them. The
    // page starts the load itself, so nothing is awaited by hand here - inside
    // testWidgets the clock is faked and an awaited load would never finish.
    api.storedPayments.clear();
    parentPayments.resetDemo();
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.6)),
          child: const PaymentTheme(child: Scaffold(body: PaymentsPage())),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.text(
        'No payment history yet. Your successful demo payments will appear here.',
      ),
    );
    expect(tester.takeException(), isNull);
  });
}
