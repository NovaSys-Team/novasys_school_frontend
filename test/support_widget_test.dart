import 'package:novasys_school_frontend/features/auth/controllers/demo_auth_controller.dart';
import 'package:novasys_school_frontend/features/auth/models/email_verification.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:novasys_school_frontend/app/app.dart';
import 'package:novasys_school_frontend/app/router.dart';
import 'package:novasys_school_frontend/features/parent/controllers/support_controller.dart';
import 'package:novasys_school_frontend/features/parent/models/support.dart';
import 'package:novasys_school_frontend/features/parent/views/support_chat_page.dart';
import 'package:novasys_school_frontend/features/parent/views/support_ticket_page.dart';

import 'support/fake_support_api.dart';
import 'support/sign_in.dart';

void main() {
  late FakeSupportApi api;
  setUp(() async {
    demoAuth.reset();
    await signInAs(ProfileRole.parent);
    api = await useFakeSupport();
  });
  tearDown(demoAuth.reset);

  testWidgets(
    'Account link, filters and chat navigation retain messages on narrow screens',
    (tester) async {
      tester.view.physicalSize = const Size(320, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      appRouter.go(AppRoutes.more);
      await tester.pumpWidget(const StarterApp());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Help & support'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'Support page');
      expect(find.text('My tickets'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'no matching ticket');
      await tester.pumpAndSettle();
      expect(find.text('No tickets found'), findsOneWidget);
      await tester.tap(find.text('Ask the assistant'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'Chat initial');
      await tester.tap(find.text('Change driver'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Driver changes after approval'),
        findsOneWidget,
      );
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ask the assistant'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Driver changes after approval'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'complaint validates, submits to the backend and shows the admin reply',
    (tester) async {
      appRouter.go(AppRoutes.supportComplaint);
      await tester.pumpWidget(const StarterApp());
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Submit complaint'));
      await tester.tap(find.text('Submit complaint'));
      await tester.pumpAndSettle();
      expect(find.text('Select a child.'), findsOneWidget);
      await tester.ensureVisible(find.byType(DropdownButtonFormField<int>));
      await tester.tap(find.byType(DropdownButtonFormField<int>));
      await tester.pumpAndSettle();
      // The parent's real children, loaded from the students endpoint.
      await tester.tap(find.text('Sanuli Perera').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Category *'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Complaint').last);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).at(0), 'Late pickup');
      await tester.enterText(
        find.byType(TextFormField).at(1),
        'The bus was twenty minutes late this morning.',
      );
      await tester.ensureVisible(find.text('Submit complaint'));
      await tester.tap(find.text('Submit complaint'));
      await tester.pumpAndSettle();
      expect(find.text('Submitted successfully'), findsOneWidget);
      // The child's ID went to the backend, not the name.
      expect(api.openCalls.single.studentId, 1);
      expect(api.openCalls.single.category, 'COMPLAINT');

      final opened = parentSupport.tickets.first;
      expect(opened.child, 'Sanuli Perera');
      expect(opened.updates.length, 1);

      // A real admin answer, from the admin console side of the fake backend.
      api.adminReply(
        opened.id,
        'We are reviewing the route with the driver.',
        status: 'IN_PROGRESS',
      );
      parentSupport.reset();
      await tester.pumpAndSettle();
      expect(parentSupport.tickets.first.updates.length, 2);
      expect(
        find.text('Admin Shehani: We are reviewing the route with the driver.'),
        findsOneWidget,
      );
      expect(find.text('In progress'), findsWidgets);

      // The reply box answers the admin on the parent's own ticket.
      await tester.ensureVisible(find.text('Reply to support'));
      await tester.enterText(
        find.byType(TextField),
        'The van was late again this morning.',
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Send reply'));
      await tester.tap(find.text('Send reply'));
      await tester.pumpAndSettle();
      expect(api.messageCalls.single.text, 'The van was late again this morning.');
      expect(
        find.text('The van was late again this morning.'),
        findsOneWidget,
        reason: 'the new message is on the timeline',
      );
      // A parent's own message does not change the status.
      expect(parentSupport.tickets.first.status, TicketStatus.inProgress);

      // Once the admin closes it there is nothing left to answer.
      api.changeStatus(parentSupport.tickets.first.id, 'RESOLVED');
      parentSupport.reset();
      await tester.pumpAndSettle();
      expect(find.text('Reply to support'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('the ticket list shows a loading state before the first answer', (
    tester,
  ) async {
    api.delay = const Duration(seconds: 1);
    parentSupport.reset();
    appRouter.go(AppRoutes.support);
    await tester.pumpWidget(const StarterApp());
    await tester.pump();
    expect(find.text('Loading your tickets…'), findsOneWidget);
    expect(find.text('No tickets found'), findsNothing);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.text('Loading your tickets…'), findsNothing);
    expect(find.text('Pickup time change'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('dark chat handles keyboard and large text; service form fits', (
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
          data: MediaQuery.of(context).copyWith(
            textScaler: const TextScaler.linear(1.4),
            viewInsets: const EdgeInsets.only(bottom: 260),
          ),
          child: child!,
        ),
        home: const SupportChatPage(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'A draft');
    expect(parentSupport.draft, 'A draft');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: const SupportFormPage(service: true),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Request type *'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
