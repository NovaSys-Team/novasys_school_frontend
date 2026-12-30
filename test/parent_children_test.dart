import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:novasys_school_frontend/app/app.dart';
import 'package:novasys_school_frontend/app/router.dart';
import 'package:novasys_school_frontend/features/auth/controllers/demo_auth_controller.dart';
import 'package:novasys_school_frontend/features/auth/models/email_verification.dart';
import 'package:novasys_school_frontend/features/parent/controllers/student_controller.dart';
import 'package:novasys_school_frontend/features/parent/services/student_api.dart';
import 'package:novasys_school_frontend/features/parent/views/seat_location_page.dart';

import 'support/fake_student_api.dart';
import 'support/sign_in.dart';

/// Details used where the body of a request is all that matters.
const _details = ChildDetails(
  fullName: 'Amaya Silva',
  school: 'Visakha',
  grade: 3,
  pickupAddress: '7 Temple Road',
  pickupLatitude: 6.9,
  pickupLongitude: 79.9,
  dropoffAddress: 'Visakha main gate',
  dropoffLatitude: 6.89,
  dropoffLongitude: 79.85,
);

void main() {
  late FakeStudentApi api;

  // Everything async happens here on purpose. Awaiting the controller's first
  // load inside a testWidgets body hangs: see useFakeStudents.
  setUp(() async {
    demoAuth.reset();
    await signInAs(ProfileRole.parent);
    api = await useFakeStudents();
  });
  tearDown(() {
    demoAuth.reset();
    parentStudents.reset();
  });

  Future<void> tap(WidgetTester tester, String label) async {
    final target = find.text(label);
    await tester.ensureVisible(target);
    // Let the scroll finish. Tapping straight after ensureVisible taps where
    // the widget was mid-scroll, so the hit test lands on whatever is there
    // instead - and the 'Remove this child' button at the foot of the form
    // missed every time.
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  Future<void> open(WidgetTester tester, String route) async {
    appRouter.go(route);
    await tester.pumpWidget(const StarterApp());
    await tester.pumpAndSettle();
  }

  /// Pumps a few frames WITHOUT settling.
  ///
  /// The pin picker is the seat flow's real map, drawing live tiles. A test
  /// must never wait for a network map to fall quiet, so every step that has
  /// the map on screen counts its frames instead.
  Future<void> pumpFrames(WidgetTester tester, [int frames = 6]) async {
    for (var frame = 0; frame < frames; frame++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// Sets the pickup and drop-off pins through the real SeatLocationPage.
  /// [confirm] false backs out instead, leaving them unset.
  Future<void> setPins(WidgetTester tester, {bool confirm = true}) async {
    await tester.tap(find.text('Set pins'));
    await pumpFrames(tester);
    await tester.tap(find.text(confirm ? 'Confirm location' : 'Cancel'));
    await pumpFrames(tester);
  }

  // --- the list ---

  group('My children list', () {
    testWidgets('shows each child with school, grade and a health marker', (
      tester,
    ) async {
      await open(tester, AppRoutes.children);

      expect(find.text('My children'), findsOneWidget);
      expect(find.text('2 children'), findsOneWidget);
      expect(find.text('Sanuli Perera'), findsOneWidget);
      expect(find.text('Grade 5 · Visakha'), findsOneWidget);
      expect(find.text('Kavin Perera'), findsOneWidget);
      expect(find.text('Grade 2 · Royal'), findsOneWidget);

      // Only Sanuli has a health note, so only one marker.
      expect(find.text('Health note'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('pulling down loads the list again', (tester) async {
      await open(tester, AppRoutes.children);
      expect(find.text('2 children'), findsOneWidget);

      // The "server" gains a third child behind the app's back.
      await api.add(_details);
      expect(find.text('Amaya Silva'), findsNothing);

      await tester.fling(
        find.text('Sanuli Perera'),
        const Offset(0, 320),
        1000,
      );
      await tester.pumpAndSettle();

      expect(find.text('3 children'), findsOneWidget);
      expect(find.text('Amaya Silva'), findsOneWidget);
    });

    group('with no children', () {
      setUp(() async {
        api = await useFakeStudents(seed: false);
      });

      testWidgets('shows the empty state', (tester) async {
        await open(tester, AppRoutes.children);

        expect(find.text('No children yet'), findsOneWidget);
        expect(find.text('Add a child'), findsOneWidget);
        expect(find.text('Sanuli Perera'), findsNothing);
      });
    });

    group('when the load fails', () {
      setUp(() async {
        api = await useFakeStudents(
          failure: StudentApiException(
            'Please sign in again.',
            statusCode: 401,
          ),
        );
      });

      testWidgets('shows the backend message and can retry', (tester) async {
        await open(tester, AppRoutes.children);

        expect(find.text('Could not load your children'), findsOneWidget);
        expect(find.text('Please sign in again.'), findsOneWidget);

        // Clearing the fault and retrying loads the list.
        api.failure = null;
        await tap(tester, 'Try again');
        expect(find.text('2 children'), findsOneWidget);
        expect(find.text('Sanuli Perera'), findsOneWidget);
      });
    });
  });

  // --- adding ---

  group('Add child', () {
    setUp(() async {
      api = await useFakeStudents(seed: false);
    });

    Future<void> fillIn(WidgetTester tester) async {
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Child’s name'),
        'Hiruni Bandara',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'School'),
        'Devi Balika',
      );
      await tap(tester, 'Grade');
      await tap(tester, 'Grade 4');
    }

    testWidgets('sends the details and returns to the list', (tester) async {
      await open(tester, AppRoutes.addChild);
      expect(find.text('Add a child'), findsWidgets);

      await fillIn(tester);
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Health note (optional)'),
        'Asthma, carries inhaler',
      );

      // The pins are not set yet, so saving is refused with a clear reason.
      await tap(tester, 'Add child');
      expect(find.text('Set the pickup and drop-off points.'), findsOneWidget);
      expect(api.addCalls, isEmpty);

      await tester.tap(find.text('Set pins'));
      await pumpFrames(tester);
      // It is the seat flow's own screen, told which school so it can suggest
      // that school's gates.
      expect(
        tester.widget<SeatLocationPage>(find.byType(SeatLocationPage)).school,
        'Devi Balika',
      );
      await tester.tap(find.text('Confirm location'));
      await pumpFrames(tester);

      await tap(tester, 'Add child');

      expect(api.addCalls, hasLength(1));
      final sent = api.addCalls.single;
      expect(sent.fullName, 'Hiruni Bandara');
      expect(sent.school, 'Devi Balika');
      // A NUMBER, never "Grade 4".
      expect(sent.grade, 4);
      expect(sent.healthNote, 'Asthma, carries inhaler');
      expect(sent.pickupLatitude, isNot(0));
      expect(sent.dropoffLatitude, isNot(0));

      expect(find.text('Hiruni Bandara'), findsOneWidget);
      expect(find.text('Child added.'), findsOneWidget);
    });

    testWidgets('empty fields are refused before anything is sent', (
      tester,
    ) async {
      await open(tester, AppRoutes.addChild);

      await tap(tester, 'Add child');

      expect(find.text('Required'), findsNWidgets(3));
      expect(api.addCalls, isEmpty);
    });

    testWidgets('backing out of the picker leaves the pins unset', (
      tester,
    ) async {
      await open(tester, AppRoutes.addChild);
      await fillIn(tester);

      await setPins(tester, confirm: false);
      await tap(tester, 'Add child');

      expect(find.text('Set the pickup and drop-off points.'), findsOneWidget);
      expect(api.addCalls, isEmpty);
    });

    testWidgets('a backend refusal is shown in the backend’s own words', (
      tester,
    ) async {
      await open(tester, AppRoutes.addChild);
      await fillIn(tester);
      await setPins(tester);

      api.failure = StudentApiException(
        'fullName: Full name must be at most 160 characters',
        statusCode: 400,
      );
      await tap(tester, 'Add child');

      expect(
        find.text('fullName: Full name must be at most 160 characters'),
        findsOneWidget,
      );
      // Still on the form, so nothing the parent typed is lost.
      expect(find.text('Add child'), findsOneWidget);
      expect(find.text('Hiruni Bandara'), findsOneWidget);
    });

    testWidgets('shows a spinner while the backend is answering', (
      tester,
    ) async {
      await open(tester, AppRoutes.addChild);
      await fillIn(tester);
      await setPins(tester);

      api.delay = const Duration(seconds: 1);
      await tester.tap(find.text('Add child'));
      await tester.pump();

      expect(find.text('Adding…'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsWidgets);

      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(find.text('Hiruni Bandara'), findsOneWidget);
    });
  });

  // --- editing ---

  group('Edit child', () {
    testWidgets('opens filled in and saves the change', (tester) async {
      await open(tester, AppRoutes.children);
      await tap(tester, 'Sanuli Perera');

      expect(find.text('Edit child'), findsOneWidget);
      expect(find.text('Sanuli Perera'), findsOneWidget);
      expect(find.text('Peanut allergy'), findsOneWidget);
      expect(find.text('Grade 5'), findsOneWidget);
      // The stored pins are already there, so the button offers to change them.
      expect(find.text('Edit pin'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Child’s name'),
        'Sanuli Perera Jr',
      );
      await tap(tester, 'Save changes');

      expect(api.editCalls, hasLength(1));
      expect(api.editCalls.single.id, 1);
      expect(api.editCalls.single.details.fullName, 'Sanuli Perera Jr');
      expect(find.text('Sanuli Perera Jr'), findsOneWidget);
      expect(find.text('Changes saved.'), findsOneWidget);
    });

    testWidgets('a child this parent does not have falls back to the list', (
      tester,
    ) async {
      await open(tester, AppRoutes.editChild(9999));

      expect(find.text('My children'), findsOneWidget);
      expect(find.text('Edit child'), findsNothing);
    });
  });

  // --- removing ---

  group('Remove child', () {
    testWidgets('asks first, explains, and keeps the child when kept', (
      tester,
    ) async {
      await open(tester, AppRoutes.children);
      await tap(tester, 'Sanuli Perera');
      await tap(tester, 'Remove this child');

      expect(find.text('Remove this child?'), findsOneWidget);
      expect(
        find.textContaining('removed from your list of children'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Past trips and invoices are kept.'),
        findsOneWidget,
      );

      await tap(tester, 'Keep');
      expect(api.removeCalls, isEmpty);
      expect(find.text('Edit child'), findsOneWidget);
    });

    testWidgets('removing takes the child off the list but keeps the row', (
      tester,
    ) async {
      await open(tester, AppRoutes.children);
      await tap(tester, 'Sanuli Perera');
      await tap(tester, 'Remove this child');
      await tap(tester, 'Remove');

      expect(api.removeCalls, [1]);
      expect(find.text('My children'), findsOneWidget);
      expect(find.text('1 child'), findsOneWidget);
      expect(find.text('Sanuli Perera'), findsNothing);
      expect(find.text('Kavin Perera'), findsOneWidget);
      expect(find.text('Sanuli Perera was removed.'), findsOneWidget);

      // A SOFT delete: the backend still holds the row, just not on the list.
      expect(api.rows, hasLength(2));
      expect(api.rows.firstWhere((row) => row.id == 1).active, isFalse);
    });

    testWidgets('a failed removal shows the backend message', (tester) async {
      await open(tester, AppRoutes.children);
      await tap(tester, 'Sanuli Perera');

      api.failure = StudentApiException(
        'That child was not found.',
        statusCode: 404,
      );
      await tap(tester, 'Remove this child');
      await tap(tester, 'Remove');

      expect(find.text('That child was not found.'), findsOneWidget);
      expect(find.text('Edit child'), findsOneWidget);
    });
  });

  // --- navigation ---

  group('Navigation', () {
    testWidgets('reachable from the More tab', (tester) async {
      await open(tester, AppRoutes.more);

      await tap(tester, 'My children');
      expect(find.text('2 children'), findsOneWidget);
    });

    testWidgets('reachable from the home screen', (tester) async {
      await open(tester, AppRoutes.home);

      await tap(tester, 'My children');
      expect(find.text('2 children'), findsOneWidget);
    });
  });

  // --- the shared map picker ---

  group('Pin picker', () {
    testWidgets('the real one is the seat flow’s own SeatLocationPage', (
      tester,
    ) async {
      await open(tester, AppRoutes.addChild);
      await tester.enterText(
        find.widgetWithText(TextFormField, 'School'),
        'Visakha',
      );
      await tester.pump();

      await tester.tap(find.text('Set pins'));
      await pumpFrames(tester);

      // The seat request flow's own screen, not a second map.
      expect(find.byType(SeatLocationPage), findsOneWidget);
      expect(find.text('Confirm location'), findsOneWidget);
      expect(
        tester.widget<SeatLocationPage>(find.byType(SeatLocationPage)).school,
        'Visakha',
      );

      // Leave the map before the test ends so it stops asking for tiles.
      tester.state<NavigatorState>(find.byType(Navigator).last).pop();
      await pumpFrames(tester);
    });
  });

  // --- the controller on its own ---

  group('StudentController', () {
    test('loads, adds, edits and removes through the API', () async {
      expect(parentStudents.children.map((c) => c.fullName), [
        'Sanuli Perera',
        'Kavin Perera',
      ]);
      expect(parentStudents.isEmpty, isFalse);
      expect(parentStudents.error, isNull);

      expect(await parentStudents.add(_details), isNull);
      expect(parentStudents.children, hasLength(3));

      expect(
        await parentStudents.edit(1, _details),
        isNull,
      );
      expect(api.editCalls.single.id, 1);

      expect(await parentStudents.remove(2), isNull);
      expect(parentStudents.children.map((c) => c.id), [1, 3]);
      // The row is still on the "server".
      expect(api.rows, hasLength(3));
    });

    test('returns the backend message instead of throwing', () async {
      api.failure = StudentApiException('Please sign in again.');

      expect(await parentStudents.add(_details), 'Please sign in again.');
      expect(parentStudents.saving, isFalse);
    });

    test('an out-of-range grade is refused by the backend', () async {
      api = await useFakeStudents(seed: false);

      final failure = await parentStudents.add(
        const ChildDetails(
          fullName: 'Amaya Silva',
          school: 'Visakha',
          grade: 14,
          pickupAddress: '7 Temple Road',
          pickupLatitude: 6.9,
          pickupLongitude: 79.9,
          dropoffAddress: 'Visakha main gate',
          dropoffLatitude: 6.89,
          dropoffLongitude: 79.85,
        ),
      );

      expect(failure, contains('Grade must be between 1 and 13'));
      expect(parentStudents.children, isEmpty);
    });

    test('an empty list is reported as empty, not as an error', () async {
      api = await useFakeStudents(seed: false);

      expect(parentStudents.children, isEmpty);
      expect(parentStudents.isEmpty, isTrue);
      expect(parentStudents.error, isNull);
    });
  });

  // --- the model ---

  group('Child', () {
    test('reads the backend reply, including a number grade', () {
      final child = Child.fromJson(const {
        'id': 7,
        'fullName': 'Sanuli Perera',
        'school': 'Visakha',
        'grade': 5,
        'pickupAddress': '42 Lake Drive',
        'pickupLatitude': 6.90616,
        'pickupLongitude': 79.90425,
        'dropoffAddress': 'Visakha main gate',
        'dropoffLatitude': 6.89535,
        'dropoffLongitude': 79.85631,
        'healthNote': 'Peanut allergy',
        'active': true,
      });

      expect(child.id, 7);
      expect(child.grade, 5);
      expect(child.gradeLabel, 'Grade 5');
      expect(child.initial, 'S');
      expect(child.hasHealthNote, isTrue);
      expect(child.active, isTrue);
    });

    test('a missing grade and a blank health note are handled', () {
      final child = Child.fromJson(const {
        'id': 8,
        'fullName': 'Kavin Perera',
        'school': 'Royal',
        'grade': null,
        'healthNote': '   ',
      });

      expect(child.grade, isNull);
      expect(child.gradeLabel, '');
      expect(child.healthNote, isNull);
      expect(child.hasHealthNote, isFalse);
      // Absent is treated as still on the service, like the backend's NULL.
      expect(child.active, isTrue);
    });

    test('a blank health note is left out of the request body', () {
      const details = ChildDetails(
        fullName: ' Sanuli Perera ',
        school: ' Visakha ',
        grade: 5,
        pickupAddress: ' 42 Lake Drive ',
        pickupLatitude: 6.9,
        pickupLongitude: 79.9,
        dropoffAddress: 'Visakha main gate',
        dropoffLatitude: 6.89,
        dropoffLongitude: 79.85,
        healthNote: '   ',
      );

      final json = details.toJson();
      expect(json.containsKey('healthNote'), isFalse);
      // Trimmed, so the column limits are not wasted on spaces.
      expect(json['fullName'], 'Sanuli Perera');
      expect(json['school'], 'Visakha');
      expect(json['pickupAddress'], '42 Lake Drive');
      expect(json['grade'], 5);
    });
  });
}
