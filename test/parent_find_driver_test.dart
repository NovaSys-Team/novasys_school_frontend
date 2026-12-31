import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:novasys_school_frontend/app/app.dart';
import 'package:novasys_school_frontend/app/router.dart';
import 'package:novasys_school_frontend/features/auth/controllers/demo_auth_controller.dart';
import 'package:novasys_school_frontend/features/auth/models/email_verification.dart';
import 'package:novasys_school_frontend/features/parent/controllers/driver_search_controller.dart';
import 'package:novasys_school_frontend/features/parent/controllers/notification_controller.dart';
import 'package:novasys_school_frontend/features/parent/models/driver_search.dart';
import 'package:novasys_school_frontend/features/parent/views/absence_recorded_page.dart';
import 'package:novasys_school_frontend/features/parent/widgets/driver_search_widgets.dart';

import 'support/fake_road_route_api.dart';
import 'support/fake_student_api.dart';
import 'support/sign_in.dart';

void main() {
  // Sending a request saves the child first, so the form needs a child API.
  late FakeStudentApi students;
  setUp(() async {
    useFakeRoadRoutes();
    students = await useFakeStudents(seed: false);
  });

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
      final locationCalls = <String>[];
      final messenger = tester.binding.defaultBinaryMessenger;
      for (final name in ['geolocator', 'geolocator_android']) {
        final channel = MethodChannel('flutter.baseflow.com/$name');
        messenger.setMockMethodCallHandler(channel, (call) async {
          locationCalls.add(call.method);
          return call.method == 'isLocationServiceEnabled' ? true : 0;
        });
        addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      }

      demoAuth.reset();
      addTearDown(demoAuth.reset);
      appRouter.go(AppRoutes.welcome);
      await tester.pumpWidget(const StarterApp());
      await signInAs(ProfileRole.parent);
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
      // No home is guessed, so there is no fee until the parent sets one.
      expect(find.text('Set your home pickup point'), findsOneWidget);
      expect(find.textContaining('to see your monthly fee'), findsOneWidget);
      await tester.tap(find.text('Morning'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Set pin'));
      await tester.pumpAndSettle();
      final map = find.byKey(const Key('pin-map'));
      expect(map, findsOneWidget);
      List<Marker> markers() =>
          tester.widget<MarkerLayer>(find.byType(MarkerLayer)).markers;
      // Only the school is on the map, and an unplaced home cannot be saved.
      final dropOff = markers().single.point;
      final confirmPin = find.widgetWithText(FilledButton, 'Confirm location');
      expect(tester.widget<FilledButton>(confirmPin).onPressed, isNull);
      // The map looks for the parent when it opens; here permission is refused.
      expect(locationCalls, [
        'isLocationServiceEnabled',
        'checkPermission',
        'requestPermission',
      ]);
      await tester.tap(find.byTooltip('Use my current location'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Turn on location'), findsOneWidget);
      expect(tester.widget<FilledButton>(confirmPin).onPressed, isNull);
      LatLng pin() =>
          tester.widget<FlutterMap>(map).mapController!.camera.center;
      await tester.dragFrom(tester.getCenter(map), const Offset(-65, 25));
      await tester.pumpAndSettle();
      final pickup = pin();
      expect(pickup, isNot(dropOff));
      expect(markers().single.point, dropOff);
      await tester.enterText(find.byType(TextField), '12 Temple Road, Borella');
      await tester.tap(confirmPin);
      await tester.pumpAndSettle();
      expect(find.text('12 Temple Road, Borella'), findsOneWidget);
      final pickupLocation = SeatLocation('12 Temple Road, Borella', pickup);
      final dropOffLocation = parentDriverSearch.defaultDropOff('Visakha');
      expect(dropOffLocation.point, dropOff);
      final expectedQuote = parentDriverSearch.quoteFor(
        parentDriverSearch.driverById('ruwan')!,
        school: 'Visakha',
        pickup: pickupLocation.address,
        dropOff: dropOffLocation.address,
        pickupLocation: pickupLocation,
        dropOffLocation: dropOffLocation,
        trip: SeatTrip.morning,
      );
      final fee = requestMoney(expectedQuote.monthlyFee);
      expect(find.text(fee), findsOneWidget);
      expect(find.text('Drop-off: ${dropOffLocation.address}'), findsOneWidget);
      await tester.tap(find.text('Edit pin'));
      await tester.pumpAndSettle();
      expect(pin().latitude, closeTo(pickup.latitude, 1e-9));
      expect(pin().longitude, closeTo(pickup.longitude, 1e-9));
      await tester.dragFrom(tester.getCenter(map), const Offset(-65, 25));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text(fee), findsOneWidget);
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

      final saved = students.addCalls.single;
      expect(saved.fullName, 'Amani');
      expect(saved.pickupAddress, '12 Temple Road, Borella');
      expect(LatLng(saved.pickupLatitude, saved.pickupLongitude), pickup);
      expect(saved.dropoffAddress, 'Visakha main gate');
      expect(find.text('Request sent'), findsOneWidget);
      expect(find.text('PENDING'), findsOneWidget);
      expect(find.text('Morning · $fee/month'), findsOneWidget);
      final driver = parentDriverSearch.driverById('ruwan')!;
      final request = parentDriverSearch.requestFor(driver, demoAuth.email)!;
      expect(request.details.pickupLocation?.point, pickup);
      expect(request.details.dropOffLocation?.point, dropOff);
      expect(request.quote.monthlyFee, expectedQuote.monthlyFee);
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
      expect(find.text('Find'), findsNothing);
      expect(find.text('Track'), findsOneWidget);
      expect(find.text('Mark absent'), findsOneWidget);
      expect(find.text('Trip & attendance'), findsOneWidget);
      await tester.tap(find.text('Track'));
      await tester.pumpAndSettle();
      expect(find.text('Amani · Ruwan Jayasinghe'), findsOneWidget);

      await tester.tap(find.text('Home'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mark absent'));
      await tester.pumpAndSettle();
      final confirm = find.widgetWithText(FilledButton, 'Confirm absence');
      expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
      await tester.tap(find.text('Afternoon return'));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.radio_button_checked), findsOneWidget);
      await tester.ensureVisible(find.text('Sick'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sick'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Sick'))
            .selected,
        isTrue,
      );
      expect(tester.widget<FilledButton>(confirm).onPressed, isNotNull);
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      final receipt = find.byType(AbsenceRecordedPage);
      final record = tester.widget<AbsenceRecordedPage>(receipt).record;
      expect(
        appRouter.routeInformationProvider.value.uri.path,
        AppRoutes.absenceReceipt(record.id),
      );
      final date = MaterialLocalizations.of(tester.element(receipt))
          .formatFullDate(record.date);
      expect(find.text('Absence recorded!').hitTestable(), findsOneWidget);
      expect(find.text('Amani · $date · Afternoon return'), findsOneWidget);
      expect(find.text('Status: Absent'), findsOneWidget);
      expect(
        find.textContaining('Ruwan Jayasinghe has been notified'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Restore before 13:00 on $date'),
        findsOneWidget,
      );
      await tester.tap(find.text('Restore trip'));
      await tester.pumpAndSettle();
      expect(receipt, findsOneWidget);
      expect(find.text('Trip restored'), findsOneWidget);
      expect(find.text('Status: Scheduled'), findsOneWidget);
      expect(find.text('View trip & attendance'), findsOneWidget);
      expect(confirm, findsNothing);

      await tester.tap(find.text('Back to home'));
      await tester.pumpAndSettle();
      expect(find.text('Hi Demo Parent'), findsOneWidget);
      final accepted = parentDriverSearch.requestFor(driver, demoAuth.email)!;
      final now = DateTime.now();
      accepted.startsOn = DateTime(now.year, now.month - 1, 1);
      await tester.tap(find.text('Trip & attendance'));
      await tester.pumpAndSettle();
      final submitReview = find.widgetWithText(FilledButton, 'Submit review');
      expect(tester.widget<FilledButton>(submitReview).onPressed, isNull);
      final star = find.byTooltip('5 stars');
      await tester.ensureVisible(star);
      await tester.pumpAndSettle();
      await tester.tap(star);
      await tester.ensureVisible(submitReview);
      await tester.pumpAndSettle();
      await tester.tap(submitReview);
      await tester.pumpAndSettle();
      final reviewConfirmation = find.text('Thanks for your review');
      await tester.ensureVisible(reviewConfirmation);
      await tester.pumpAndSettle();
      expect(reviewConfirmation.hitTestable(), findsOneWidget);
      expect(find.textContaining('after a quick check'), findsOneWidget);
      expect(submitReview, findsNothing);
      expect(find.byTooltip('Previous month'), findsOneWidget);
      expect(find.text('Morning'), findsOneWidget);
      expect(find.text('Afternoon'), findsOneWidget);
      await tester.pump(const Duration(seconds: 31));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );
}
