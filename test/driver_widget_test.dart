import 'package:novasys_school_frontend/features/auth/controllers/demo_auth_controller.dart';
import 'package:novasys_school_frontend/features/auth/models/email_verification.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:novasys_school_frontend/app/app.dart';
import 'package:novasys_school_frontend/app/router.dart';
import 'package:novasys_school_frontend/features/driver/controllers/driver_payment_controller.dart';
import 'package:novasys_school_frontend/features/driver/controllers/driver_support_controller.dart';
import 'package:novasys_school_frontend/features/driver/models/driver_payment.dart';
import 'package:novasys_school_frontend/features/driver/models/driver_support.dart';
import 'package:novasys_school_frontend/features/driver/views/driver_payments_page.dart';
import 'package:novasys_school_frontend/features/driver/views/driver_support_page.dart';

import 'support/fake_driver_payment_api.dart';
import 'support/fake_driver_support_api.dart';
import 'support/sign_in.dart';

void main() {
  late FakeDriverSupportApi support;
  setUp(() async {
    demoAuth.reset();
    await signInAs(ProfileRole.driver);
    await useFakeDriverPayments();
    support = await useFakeDriverSupport(seed: false);
  });
  tearDown(demoAuth.reset);

  testWidgets(
    '320px payment search, reminder, month picker and payout statement',
    (tester) async {
      tester.view.physicalSize = const Size(320, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      appRouter.go(AppRoutes.driverPayments);
      await tester.pumpWidget(const StarterApp());
      await tester.pumpAndSettle();
      expect(find.text('Students (14)'), findsOneWidget);
      // No row starts expanded any more, so open the first child's row.
      await tester.ensureVisible(find.text('Thisal G.'));
      await tester.tap(find.text('Thisal G.'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Send reminder'));
      await tester.tap(find.text('Send reminder'));
      await tester.pumpAndSettle();
      expect(driverPayments.reminded('1001'), isTrue);
      expect(
        driverPayments.students.first.status,
        StudentPaymentStatus.overdue,
      );
      await tester.tap(find.text('Report issue'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextFormField>(find.byType(TextFormField).at(1))
            .controller!
            .text,
        '1001',
      );
      appRouter.pop();
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byTooltip('Search & filter'));
      await tester.tap(find.byTooltip('Search & filter'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'no matching student');
      await tester.pumpAndSettle();
      expect(find.text('No student payments found.'), findsOneWidget);
      await tester.ensureVisible(find.text('My payouts'));
      await tester.tap(find.text('My payouts'));
      await tester.pumpAndSettle();
      expect(find.text('LKR 96,900'), findsOneWidget);
      await tester.tap(find.text('LKR 96,900'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Preview statement'));
      await tester.tap(find.text('Preview statement'));
      await tester.pumpAndSettle();
      expect(find.text('Statement preview'), findsOneWidget);
      expect(find.textContaining('not a bank receipt'), findsOneWidget);
      appRouter.go(AppRoutes.driverPayments);
      await tester.pumpAndSettle();
      await tester.tap(find.text('October 2026'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(DropdownButtonFormField<int>).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('2025').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();
      expect(find.text('Students (0)'), findsOneWidget);
      expect(tester.takeException(), isNull);
      driverPayments.selectMonth(DateTime(2026, 10));
      await tester.pumpAndSettle();
    },
  );
  testWidgets('bank validates matching numbers and preserves payout history', (
    tester,
  ) async {
    appRouter.go(AppRoutes.driverBank);
    await tester.pumpWidget(const StarterApp());
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Save bank account'));
    await tester.tap(find.text('Save bank account'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('digits for your account number'),
      findsOneWidget,
    );
    final before = driverPayments.payout('PO-202609')!;
    await tester.enterText(find.byType(TextFormField).at(3), '1234567890');
    await tester.enterText(find.byType(TextFormField).at(4), '1234567890');
    await tester.ensureVisible(find.text('Save bank account'));
    await tester.tap(find.text('Save bank account'));
    await tester.pumpAndSettle();
    expect(driverPayments.bank.lastFour, '7890');
    // Changing the account does not rewrite a past payout's figures.
    final after = driverPayments.payout('PO-202609')!;
    expect(after.earnings, before.earnings);
    expect(after.net, before.net);
    // ...and it still names the account that payout actually went into,
    // not the one the driver has just moved to.
    expect(after.maskedAccount, 'Sample Bank ••4417');
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'payout issue carries reference, submits and tracks admin reply',
    (tester) async {
      appRouter.go('${AppRoutes.driverPayments}/payouts/PO-202610');
      await tester.pumpWidget(const StarterApp());
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Report payout issue'));
      await tester.tap(find.text('Report payout issue'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextFormField>(find.byType(TextFormField).at(1))
            .controller!
            .text,
        'PO-202610',
      );
      await tester.ensureVisible(find.text('Submit request'));
      await tester.tap(find.text('Submit request'));
      await tester.pumpAndSettle();
      expect(find.text('Enter at least 10 characters.'), findsOneWidget);
      await tester.enterText(
        find.byType(TextFormField).at(2),
        'Please review this missing payout.',
      );
      await tester.ensureVisible(find.text('Submit request'));
      await tester.tap(find.text('Submit request'));
      await tester.pumpAndSettle();
      expect(find.text('Request submitted'), findsOneWidget);
      expect(driverSupport.tickets.first.reference, 'PO-202610');
      expect(support.openCalls.single.reference, 'PO-202610');
      // A real admin answer, from the admin console side of the fake backend.
      support.adminReply(
        driverSupport.tickets.first.id,
        'We are checking the bank file.',
        status: 'IN_PROGRESS',
      );
      driverSupport.reset();
      await tester.pumpAndSettle();
      expect(driverSupport.tickets.first.status, TicketStatus.inProgress);
      expect(
        find.text('Admin Kavindu: We are checking the bank file.'),
        findsOneWidget,
      );

      // The reply box answers the admin on the driver's own ticket.
      await tester.ensureVisible(find.text('Reply to support'));
      await tester.enterText(
        find.byType(TextField),
        'The payout still has not arrived.',
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Send reply'));
      await tester.tap(find.text('Send reply'));
      await tester.pumpAndSettle();
      expect(support.messageCalls.single.text, 'The payout still has not arrived.');
      expect(find.text('The payout still has not arrived.'), findsOneWidget);
      // A driver's own message does not change the status.
      expect(driverSupport.tickets.first.status, TicketStatus.inProgress);

      // Once the admin closes it there is nothing left to answer.
      support.changeStatus(driverSupport.tickets.first.id, 'RESOLVED');
      driverSupport.reset();
      await tester.pumpAndSettle();
      expect(find.text('Reply to support'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('the ticket list shows a loading state before the first answer', (
    tester,
  ) async {
    support.delay = const Duration(seconds: 1);
    driverSupport.reset();
    appRouter.go(AppRoutes.driverTickets);
    await tester.pumpWidget(const StarterApp());
    await tester.pump();
    expect(find.text('Loading your tickets…'), findsOneWidget);
    expect(find.text('No tickets found.'), findsNothing);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.text('Loading your tickets…'), findsNothing);
    expect(find.text('No tickets found.'), findsOneWidget, reason: 'seed: false');
    expect(tester.takeException(), isNull);
  });
  testWidgets('Account support route, microphone, queue and chat history', (
    tester,
  ) async {
    appRouter.go(AppRoutes.driverPayments);
    await tester.pumpWidget(const StarterApp());
    await tester.pumpAndSettle();
    appRouter.push(AppRoutes.driverSupport);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Microphone (demo)'));
    await tester.pumpAndSettle();
    expect(find.textContaining('No audio is recorded'), findsOneWidget);
    await tester.tap(find.text('Got it'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('When is my payout?'));
    await tester.pumpAndSettle();
    expect(find.textContaining('LKR 96,900'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Talk to admin'),
      -250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Talk to admin'));
    await tester.pump();
    expect(find.text('Waiting for admin'), findsOneWidget);
    appRouter.go(AppRoutes.driverPayments);
    await tester.pumpAndSettle();
    appRouter.go(AppRoutes.driverSupport);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.textContaining('LKR 96,900'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('LKR 96,900'), findsOneWidget);
    await tester.pump(const Duration(seconds: 13));
    await tester.pumpAndSettle();
    expect(driverSupport.adminJoined, isTrue);
    expect(tester.takeException(), isNull);
  });
  testWidgets('dark 320px layouts and keyboard handle large text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(1.3)),
          child: child!,
        ),
        home: const DriverPaymentsPage(),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('My payouts'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: const TextScaler.linear(1.3),
            viewInsets: const EdgeInsets.only(bottom: 280),
          ),
          child: child!,
        ),
        home: const DriverSupportPage(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'A draft message');
    await tester.pumpAndSettle();
    expect(driverSupport.draft, 'A draft message');
    expect(tester.takeException(), isNull);
  });
}
