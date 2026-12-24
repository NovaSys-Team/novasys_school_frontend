import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:novasys_school_frontend/main.dart' as application;
import 'package:novasys_school_frontend/app/app.dart';
import 'package:novasys_school_frontend/app/router.dart';
import 'package:novasys_school_frontend/features/auth/controllers/demo_auth_controller.dart';
import 'package:novasys_school_frontend/features/auth/models/email_verification.dart';

import 'support/fake_auth_api.dart';
import 'support/fake_driver_payment_api.dart';

void main() {
  setUp(() async {
    demoAuth.api = FakeAuthApi();
    demoAuth.reset();
    appRouter.go(AppRoutes.welcome);
    await useFakeDriverPayments();
  });
  tearDown(demoAuth.reset);

  String location() =>
      appRouter.routerDelegate.currentConfiguration.last.matchedLocation;

  testWidgets('main entry offers both demo roles and Driver modules', (
    tester,
  ) async {
    application.main();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Demo Driver Login'));
    await tester.tap(find.text('Demo Driver Login'));
    await tester.pumpAndSettle();
    expect(location(), AppRoutes.driverVerifyDocuments);
    expect(demoAuth.canAccessDriver, isTrue);
    appRouter.go(AppRoutes.driverPayments);
    await tester.pumpAndSettle();
    await tester.tap(find.text('My payouts'));
    await tester.pumpAndSettle();
    expect(find.text('LKR 96,900'), findsOneWidget);
    expect(find.text('Help & support (debug)'), findsNothing);
    expect(find.byTooltip('End demo session'), findsNothing);
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Account'),
      ),
    );
    await tester.pumpAndSettle();
    expect(location(), AppRoutes.driverAccount);
    await tester.tap(find.text('Help & support'));
    await tester.pumpAndSettle();
    expect(location(), AppRoutes.driverSupport);
    expect(appRouter.canPop(), isTrue);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(location(), AppRoutes.driverAccount);
    expect(find.text('Help & support'), findsOneWidget);
    expect(find.text('Help & support (debug)'), findsNothing);
    expect(find.byTooltip('End demo session'), findsNothing);
    await tester.tap(find.text('Help & support'));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(location(), AppRoutes.driverAccount);
    expect(find.text('Help & support'), findsOneWidget);
    await tester.tap(find.text('Help & support'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Payments'),
      ),
    );
    await tester.pumpAndSettle();
    expect(location(), AppRoutes.driverPayments);
    final destinations = tester
        .widgetList<NavigationDestination>(find.byType(NavigationDestination))
        .toList();
    expect(destinations.map((item) => item.label), [
      'Today',
      'Requests',
      'Payments',
      'Account',
    ]);
    expect(destinations.map((item) => item.enabled), [
      false,
      false,
      true,
      true,
    ]);
    demoAuth.reset();
    await tester.pumpAndSettle();
    expect(demoAuth.canAccessDriver, isFalse);
    expect(location(), AppRoutes.welcome);
    await tester.ensureVisible(find.text('Demo Parent Login'));
    await tester.tap(find.text('Demo Parent Login'));
    await tester.pumpAndSettle();
    expect(location(), AppRoutes.home);
    expect(find.text('Hi Demo Parent'), findsOneWidget);
  });

  testWidgets('anonymous and Parent cannot open any Driver deep link', (
    tester,
  ) async {
    await tester.pumpWidget(const StarterApp());
    for (final role in [null, ProfileRole.parent]) {
      if (role != null) demoAuth.demoLogin(appRouter, role);
      for (final path in [
        AppRoutes.driverPayments,
        AppRoutes.driverAccount,
        AppRoutes.driverBank,
        '${AppRoutes.driverPayments}/payouts/PO-202610',
        '${AppRoutes.driverPayments}/payouts/PO-202610/statement',
        AppRoutes.driverSupport,
        AppRoutes.driverSupportNew,
        AppRoutes.driverTickets,
        '${AppRoutes.driverTickets}/missing',
      ]) {
        appRouter.go(path);
        await tester.pumpAndSettle();
        expect(location(), role == null ? AppRoutes.welcome : AppRoutes.home);
      }
    }
  });

  testWidgets('profile completion never simulates Driver approval', (
    tester,
  ) async {
    await tester.pumpWidget(const StarterApp());
    demoAuth.demoLogin(appRouter, ProfileRole.driver);
    await demoAuth.startRegistration(
      appRouter,
      'Driver',
      'driver@example.test',
      'made-up-pass-1',
    );
    await demoAuth.completeProfile(
      appRouter,
      const EmailVerification(
        email: 'driver@example.test',
        purpose: EmailVerificationPurpose.registration,
      ),
      name: 'Driver',
      mobile: '',
      role: ProfileRole.driver,
      photo: null,
    );
    await tester.pumpAndSettle();
    // Completing a profile signs the driver in but does not approve them:
    // they land on verification, and the backend decides the real status.
    expect(demoAuth.canAccessDriver, isTrue);
    expect(location(), AppRoutes.driverVerifyDocuments);
  });

  testWidgets(
    'Driver cannot enter Parent routes and reset revokes deep links',
    (tester) async {
      demoAuth.demoLogin(appRouter, ProfileRole.driver);
      await tester.pumpWidget(const StarterApp());
      for (final path in [
        AppRoutes.home,
        AppRoutes.checkout,
        AppRoutes.supportComplaint,
        AppRoutes.notifications,
      ]) {
        appRouter.go(path);
        await tester.pumpAndSettle();
        expect(location(), AppRoutes.driverVerifyDocuments);
      }
      appRouter.go('${AppRoutes.driverPayments}/payouts/PO-202610/statement');
      await tester.pumpAndSettle();
      demoAuth.reset();
      await tester.pumpAndSettle();
      expect(location(), AppRoutes.welcome);
      appRouter.go(AppRoutes.home);
      await tester.pumpAndSettle();
      expect(location(), AppRoutes.welcome);
    },
  );
}
