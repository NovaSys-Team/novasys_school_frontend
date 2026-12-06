import 'package:novasys_school_frontend/features/auth/controllers/demo_auth_controller.dart';
import 'package:novasys_school_frontend/features/auth/models/email_verification.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:novasys_school_frontend/app/app.dart';
import 'package:novasys_school_frontend/app/router.dart';
import 'package:novasys_school_frontend/features/parent/controllers/support_controller.dart';
import 'package:novasys_school_frontend/features/parent/views/support_chat_page.dart';
import 'package:novasys_school_frontend/features/parent/views/support_ticket_page.dart';

void main() {
  setUp(() {
    demoAuth.reset();
    demoAuth.demoLogin(appRouter, ProfileRole.parent);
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
    'complaint validates then confirms and shows simulated admin reply',
    (tester) async {
      appRouter.go(AppRoutes.supportComplaint);
      await tester.pumpWidget(const StarterApp());
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Submit complaint'));
      await tester.tap(find.text('Submit complaint'));
      await tester.pumpAndSettle();
      expect(find.text('Select a child.'), findsOneWidget);
      await tester.ensureVisible(find.byType(DropdownButtonFormField<String>));
      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Amaya Perera').last);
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
      await tester.ensureVisible(find.text('Simulate admin reply'));
      await tester.tap(find.text('Simulate admin reply'));
      await tester.pumpAndSettle();
      expect(parentSupport.tickets.first.updates.length, 2);
      expect(tester.takeException(), isNull);
    },
  );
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
