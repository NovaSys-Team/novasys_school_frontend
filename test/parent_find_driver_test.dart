import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:novasys_school_frontend/app/app.dart';
import 'package:novasys_school_frontend/app/router.dart';
import 'package:novasys_school_frontend/features/auth/controllers/demo_auth_controller.dart';
import 'package:novasys_school_frontend/features/auth/models/email_verification.dart';
import 'package:novasys_school_frontend/features/parent/controllers/driver_search_controller.dart';
import 'package:novasys_school_frontend/features/parent/controllers/notification_controller.dart';
import 'package:novasys_school_frontend/features/parent/models/driver_search.dart';

void main() {
  const details = SeatRequestDetails(
    childName: 'Amani',
    grade: 5,
    school: 'Royal',
    pickup: '42 Lake Drive, Rajagiriya',
    dropOff: 'Royal main gate',
    trip: SeatTrip.bothWays,
  );

  test(
    'results respect location, sorting, school and seat availability',
    () async {
      final controller = DriverSearchController();
      addTearDown(controller.dispose);
      String first() => controller.results.first.id;
      expect(first(), 'ruwan');
      final lookup = controller.selectLocation(
        DriverSearchController.locations[1],
      );
      expect(controller.loading, isTrue);
      await lookup;
      expect(controller.loading, isFalse);
      expect(first(), 'dilshan');
      controller.setSort(DriverSort.topRated);
      expect(first(), 'ruwan');
      controller.setSort(DriverSort.lowestPrice);
      expect(first(), 'kumari');
      controller.setFilters(school: 'Visakha', seatsOnly: true);
      expect(controller.results.map((driver) => driver.id), ['ruwan']);
      controller.setFilters(school: 'Devi Balika', seatsOnly: true);
      expect(controller.results, isEmpty);
    },
  );

  test('pending requests do not reserve seats and only available seats can be accepted', () async {
    final accepted = <SeatRequest>[];
    final controller = DriverSearchController(
      clock: () => DateTime(2026, 12, 6),
      onAccepted: accepted.add,
    );
    addTearDown(controller.dispose);
    final driver = controller.driverById('dilshan')!;
    final first = controller.submit(driver, 'first@example.test', details);
    expect(
      await controller.submit(driver, 'first@example.test', details),
      contains('already being sent'),
    );
    final second = controller.submit(driver, 'second@example.test', details);
    final third = controller.submit(driver, 'third@example.test', details);
    expect(await Future.wait([first, second, third]), [null, null, null]);
    expect(controller.seatsLeft(driver), 2);
    expect(controller.assignmentsFor('first@example.test'), isEmpty);
    expect(
      await controller.submit(driver, 'first@example.test', details),
      contains('already requested'),
    );
    final request = controller.requestsFor('first@example.test').single;
    final secondRequest = controller.requestsFor('second@example.test').single;
    final thirdRequest = controller.requestsFor('third@example.test').single;
    expect(request.status, SeatRequestStatus.pending);
    expect(controller.simulateAcceptance(request), isNull);
    expect(request.status, SeatRequestStatus.accepted);
    expect(request.startsOn, DateTime(2026, 12, 7));
    expect(controller.assignmentsFor('first@example.test'), [request]);
    expect(controller.seatsLeft(driver), 1);
    expect(controller.cancel(request), isFalse);
    expect(
      controller.simulateAcceptance(request),
      contains('no longer pending'),
    );
    expect(controller.simulateAcceptance(secondRequest), isNull);
    expect(
      controller.simulateAcceptance(thirdRequest),
      contains('fully booked'),
    );
    expect(thirdRequest.status, SeatRequestStatus.pending);
    expect(controller.seatsLeft(driver), 0);
    expect(accepted, [request, secondRequest]);
    expect(controller.cancel(thirdRequest), isTrue);
    expect(controller.requestsFor('third@example.test'), isEmpty);
    expect(controller.seatsLeft(driver), 0);
  });

  test(
    'cancellation allows a new request without affecting inventory',
    () async {
      final controller = DriverSearchController();
      addTearDown(controller.dispose);
      final driver = controller.driverById('dilshan')!;
      const parent = 'parent@example.test';
      expect(await controller.submit(driver, parent, details), isNull);
      final request = controller.requestFor(driver, parent)!;
      expect(controller.cancel(request), isTrue);
      expect(controller.seatsLeft(driver), 2);
      expect(
        controller.simulateAcceptance(request),
        contains('no longer pending'),
      );
      expect(await controller.submit(driver, parent, details), isNull);
      expect(controller.requestsFor(parent), hasLength(1));
    },
  );

  testWidgets(
    'parent can open the assistant and submit and track a seat request',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      tester.binding.platformDispatcher.platformBrightnessTestValue =
          Brightness.dark;
      addTearDown(
        tester.binding.platformDispatcher.clearPlatformBrightnessTestValue,
      );

      demoAuth.reset();
      addTearDown(demoAuth.reset);
      appRouter.go(AppRoutes.welcome);
      await tester.pumpWidget(const StarterApp());
      demoAuth.demoLogin(appRouter, ProfileRole.parent);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Questions? Ask the assistant'));
      await tester.pumpAndSettle();
      expect(find.text('NovaSys assistant'), findsOneWidget);
      appRouter.pop();
      await tester.pumpAndSettle();

      await tester.tap(find.text('Find driver'));
      await tester.pumpAndSettle();
      expect(find.text('Drivers near you'), findsOneWidget);

      await tester.ensureVisible(find.text('Kumari Wickramasinghe'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kumari Wickramasinghe'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Vehicle fully booked'),
            )
            .onPressed,
        isNull,
      );

      appRouter.pop();
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Ruwan Jayasinghe'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ruwan Jayasinghe'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('1 / 2 photos'));
      await tester.pumpAndSettle();
      expect(find.text('2 / 2 photos'), findsOneWidget);

      await tester.tap(find.text('Request a seat'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Send request'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Send request'));
      await tester.pumpAndSettle();
      expect(find.text('Required'), findsNWidgets(2));
      expect(find.text('LKR 7,680'), findsOneWidget);
      await tester.tap(find.text('Morning'));
      await tester.pumpAndSettle();
      expect(find.text('LKR 3,840'), findsOneWidget);
      await tester.tap(find.text('Edit pin'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Visakha main gate').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Visakha side gate').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save pins'));
      await tester.pumpAndSettle();
      expect(find.text('LKR 4,320'), findsOneWidget);
      await tester.enterText(find.byType(TextFormField), 'Amani');
      await tester.tap(find.text('Grade'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Grade 5').last);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Send request'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Send request'));
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();

      expect(find.text('Request sent'), findsOneWidget);
      expect(find.text('PENDING'), findsOneWidget);
      expect(find.text('Morning · LKR 4,320/month'), findsOneWidget);
      final driver = parentDriverSearch.driverById('ruwan')!;
      expect(parentDriverSearch.seatsLeft(driver), 4);
      await tester.tap(find.text('Cancel request'));
      await tester.pumpAndSettle();
      expect(parentDriverSearch.requestFor(driver, demoAuth.email), isNull);
      expect(parentDriverSearch.seatsLeft(driver), 4);
      final submission = parentDriverSearch.submit(
        driver,
        demoAuth.email,
        details,
      );
      await tester.pump(const Duration(milliseconds: 500));
      expect(await submission, isNull);
      await tester.pumpAndSettle();
      await tester.tap(find.text('View request status'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Demo: driver accepts'));
      await tester.pumpAndSettle();
      expect(find.text('ACCEPTED'), findsOneWidget);
      expect(parentDriverSearch.seatsLeft(driver), 3);
      expect(
        parentNotifications.items.where(
          (item) => item.requestDriverId == driver.id,
        ),
        hasLength(1),
      );
      await tester.tap(find.text('Go to home'));
      await tester.pumpAndSettle();
      expect(find.text('Hi Demo Parent'), findsOneWidget);
      await tester.tap(find.text('Track trips'));
      await tester.pumpAndSettle();
      expect(find.text('Amani · Ruwan Jayasinghe'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
