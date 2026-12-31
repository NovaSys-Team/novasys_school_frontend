import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:novasys_school_frontend/app/app.dart';
import 'package:novasys_school_frontend/app/router.dart';
import 'package:novasys_school_frontend/features/auth/controllers/demo_auth_controller.dart';
import 'package:novasys_school_frontend/features/auth/models/email_verification.dart';
import 'package:novasys_school_frontend/features/parent/controllers/driver_search_controller.dart';
import 'package:novasys_school_frontend/features/parent/controllers/student_controller.dart';
import 'package:novasys_school_frontend/features/parent/models/driver_search.dart';
import 'package:novasys_school_frontend/features/parent/services/student_api.dart';
import 'package:novasys_school_frontend/features/parent/views/seat_location_page.dart';

import 'support/fake_road_route_api.dart';
import 'support/fake_student_api.dart';
import 'support/sign_in.dart';

/// Saving a child's pickup point from the seat request form, and the map
/// where the parent places it.
void main() {
  late FakeStudentApi api;

  // The fake holds Sanuli (Visakha, with a health note) and Kavin (Royal).
  setUp(() async {
    demoAuth.reset();
    await signInAs(ProfileRole.parent);
    api = await useFakeStudents();
    useFakeRoadRoutes();
  });
  tearDown(() {
    for (final request in parentDriverSearch.requestsFor(demoAuth.email)) {
      parentDriverSearch.cancel(request);
    }
    demoAuth.reset();
    parentStudents.reset();
  });

  /// Opens the request form for a driver and waits for the saved children.
  Future<void> openForm(WidgetTester tester, String driver) async {
    await tester.binding.setSurfaceSize(const Size(390, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    appRouter.go('${AppRoutes.findDriver}/driver/$driver/request');
    await tester.pumpWidget(const StarterApp());
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder target) async {
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  final send = find.widgetWithText(FilledButton, 'Send request');
  final map = find.byKey(const Key('pin-map'));

  /// Drags the map under its fixed pin.
  Future<void> dragMap(
    WidgetTester tester, [
    Offset by = const Offset(-60, 40),
  ]) async {
    await tester.dragFrom(tester.getCenter(map), by);
    await tester.pumpAndSettle();
  }

  LatLng pinPoint(WidgetTester tester) =>
      tester.widget<FlutterMap>(map).mapController!.camera.center;

  testWidgets('a saved child fills the form and moving the pin updates them', (
    tester,
  ) async {
    await openForm(tester, 'ruwan');
    await tap(tester, find.widgetWithText(ChoiceChip, 'Sanuli Perera'));

    expect(find.widgetWithText(TextFormField, 'Sanuli Perera'), findsOneWidget);
    expect(find.text('Grade 5'), findsOneWidget);
    expect(find.text('42 Lake Drive, Rajagiriya'), findsOneWidget);

    await tap(tester, find.text('Edit pin'));
    final before = pinPoint(tester);
    await dragMap(tester);
    final moved = pinPoint(tester);
    expect(moved, isNot(before));
    await tap(tester, find.text('Confirm location'));
    await tap(tester, send);

    expect(find.text('Request sent'), findsOneWidget);
    expect(api.addCalls, isEmpty);
    final edit = api.editCalls.single;
    expect(edit.id, 1);
    expect(
      LatLng(edit.details.pickupLatitude, edit.details.pickupLongitude),
      moved,
    );
    // The old address no longer matches the new spot.
    expect(edit.details.pickupAddress, isNot('42 Lake Drive, Rajagiriya'));
    // The form never asks about health, so the note must survive.
    expect(edit.details.healthNote, 'Peanut allergy');
  });

  testWidgets('a child’s full school name is kept', (tester) async {
    api.rows[0] = Child(
      id: 1,
      fullName: 'Sanuli Perera',
      school: 'Visakha Vidyalaya',
      grade: 5,
      pickupAddress: '42 Lake Drive, Rajagiriya',
      pickupLatitude: 6.90616,
      pickupLongitude: 79.90425,
      dropoffAddress: 'Visakha Vidyalaya, gate 2',
      dropoffLatitude: 6.8950,
      dropoffLongitude: 79.8560,
      healthNote: null,
      active: true,
      createdAt: null,
    );
    await openForm(tester, 'ruwan');
    await tap(tester, find.widgetWithText(ChoiceChip, 'Sanuli Perera'));
    await tap(tester, send);

    final details = api.editCalls.single.details;
    expect(details.school, 'Visakha Vidyalaya');
    expect(details.dropoffAddress, 'Visakha Vidyalaya, gate 2');
  });

  testWidgets('a driver who does not serve the child’s school is refused', (
    tester,
  ) async {
    await openForm(tester, 'dilshan'); // Royal and Ananda only
    await tap(tester, find.widgetWithText(ChoiceChip, 'Sanuli Perera'));

    expect(find.textContaining('does not go to Visakha'), findsOneWidget);
    expect(tester.widget<FilledButton>(send).onPressed, isNull);
    expect(api.editCalls, isEmpty);

    await tap(tester, find.widgetWithText(ChoiceChip, 'Kavin Perera'));
    expect(find.textContaining('does not go to'), findsNothing);
    expect(tester.widget<FilledButton>(send).onPressed, isNotNull);
  });

  testWidgets('typing a saved child’s name never adds them twice', (
    tester,
  ) async {
    await openForm(tester, 'ruwan');
    await tester.enterText(find.byType(TextFormField), ' sanuli perera ');
    await tap(tester, find.text('Grade'));
    await tap(tester, find.text('Grade 6').last);
    await tap(tester, find.text('Set pin'));
    await dragMap(tester);
    await tap(tester, find.text('Confirm location'));
    await tap(tester, send);

    expect(api.addCalls, isEmpty);
    expect(api.editCalls.single.id, 1);
    expect(api.rows, hasLength(2));
  });

  testWidgets('nothing is sent without a pickup point', (tester) async {
    await openForm(tester, 'ruwan');
    await tester.enterText(find.byType(TextFormField), 'Amani');
    await tap(tester, find.text('Grade'));
    await tap(tester, find.text('Grade 4').last);
    await tap(tester, send);

    expect(find.text('Set your home pickup point first.'), findsOneWidget);
    expect(api.addCalls, isEmpty);
  });

  testWidgets('when the child cannot be saved, no request is made', (
    tester,
  ) async {
    await openForm(tester, 'ruwan');
    await tap(tester, find.widgetWithText(ChoiceChip, 'Sanuli Perera'));
    api.failure = StudentApiException('Could not reach the NovaSys server.');
    await tap(tester, send);

    expect(find.text('Could not reach the NovaSys server.'), findsOneWidget);
    expect(parentDriverSearch.requestsFor(demoAuth.email), isEmpty);
    // The parent can try again.
    expect(tester.widget<FilledButton>(send).onPressed, isNotNull);
  });

  group('the pickup map', () {
    const home = SeatLocation('12 Temple Road', LatLng(6.90, 79.88));
    const school = SeatLocation('School gate', LatLng(6.91, 79.87));

    /// Opens the map and returns what it answers with.
    Future<List<SeatLocations?>> openMap(
      WidgetTester tester, {
      required String schoolName,
      bool suggestion = false,
    }) async {
      final answers = <SeatLocations?>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async => answers.add(
                await Navigator.of(context).push<SeatLocations>(
                  MaterialPageRoute(
                    builder: (_) => SeatLocationPage(
                      school: schoolName,
                      initial: (pickup: home, dropOff: school),
                      pickupIsSuggestion: suggestion,
                    ),
                  ),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      return answers;
    }

    testWidgets('a suggestion is never confirmed as the home', (tester) async {
      final answers = await openMap(
        tester,
        schoolName: 'Visakha',
        suggestion: true,
      );
      final confirm = find.widgetWithText(FilledButton, 'Confirm location');
      expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
      expect(find.text('12 Temple Road'), findsNothing);

      await dragMap(tester);
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(answers.single!.pickup.point, isNot(home.point));
    });

    testWidgets('a known school cannot be moved', (tester) async {
      final answers = await openMap(tester, schoolName: 'Visakha');
      expect(find.text('Move school'), findsNothing);

      await dragMap(tester);
      await tester.tap(find.text('Confirm location'));
      await tester.pumpAndSettle();
      expect(answers.single!.dropOff.point, school.point);
    });

    testWidgets('an unknown school can be placed without moving the home', (
      tester,
    ) async {
      final answers = await openMap(tester, schoolName: 'Piliyandala Central');
      await tester.tap(find.text('Move school'));
      await tester.pumpAndSettle();
      await dragMap(tester);
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirm location'));
      await tester.pumpAndSettle();

      expect(answers.single!.pickup.point, home.point);
      expect(answers.single!.pickup.address, '12 Temple Road');
      expect(answers.single!.dropOff.point, isNot(school.point));
    });

    testWidgets('cancelling changes nothing', (tester) async {
      final answers = await openMap(tester, schoolName: 'Visakha');
      await dragMap(tester);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(answers, [null]);
    });
  });
}
