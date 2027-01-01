import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:novasys_school_frontend/app/app.dart';
import 'package:novasys_school_frontend/app/router.dart';
import 'package:novasys_school_frontend/core/widgets/route_map.dart';
import 'package:novasys_school_frontend/features/auth/controllers/demo_auth_controller.dart';
import 'package:novasys_school_frontend/features/auth/models/email_verification.dart';
import 'package:novasys_school_frontend/features/parent/services/child_trip_api.dart';
import 'package:novasys_school_frontend/features/parent/services/road_route_api.dart';
import 'package:novasys_school_frontend/features/parent/views/live_map_page.dart';

import 'support/fake_child_trip_api.dart';
import 'support/fake_road_route_api.dart';
import 'support/sign_in.dart';

const _home = LatLng(6.9034, 79.8994);
const _school = LatLng(6.8953, 79.8563);

const _road = RoadRoute(
  kilometres: 7.0,
  minutes: 12,
  points: [_home, LatLng(6.900, 79.880), _school],
);

ChildTrip _trip({
  String name = 'Sanuli Perera',
  bool toSchool = true,
  ChildTripStatus status = ChildTripStatus.expected,
  String? phone = '0771234567',
}) => ChildTrip(
  tripId: 23,
  childId: 1,
  childName: name,
  toSchool: toSchool,
  status: status,
  home: _home,
  school: 'Visakha',
  schoolPoint: _school,
  driverName: 'Ruwan Jayasinghe',
  driverPhone: phone,
  vehicle: 'PH-4521 · Toyota HiAce',
);

/// Answers every request with one reply and keeps what was sent.
class _Replies implements HttpClientAdapter {
  _Replies(this.status, this.body);

  final int status;
  final Object body;
  RequestOptions? sent;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    sent = options;
    return ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  group('ChildTripApi', () {
    (ChildTripApi, _Replies) apiAnswering(int status, Object body) {
      final replies = _Replies(status, body);
      final dio = Dio(BaseOptions(baseUrl: 'http://test'))
        ..httpClientAdapter = replies;
      return (ChildTripApi(dio: dio), replies);
    }

    // The reply of the real backend for the local test trip.
    const row = {
      'tripId': 23,
      'tripType': 'MORNING',
      'attendanceStatus': 'BOARDED',
      'childId': 1,
      'childName': 'Test Child',
      'homeLatitude': 6.9034,
      'homeLongitude': 79.8994,
      'homeAddress': '12 Test Road',
      'school': 'Visakha',
      'schoolLatitude': 6.8953,
      'schoolLongitude': 79.8563,
      'driverName': 'Poorna Chamika',
      'driverPhone': null,
      'vehiclePlate': 'ABJ-2025',
      'vehicleMake': 'honda',
      'vehicleModel': 'civic',
    };

    test('reads a trip', () async {
      final (api, replies) = apiAnswering(200, {
        'success': true,
        'data': [row],
      });

      final trip = (await api.running()).single;

      expect(replies.sent!.path, '/api/tracking/my-trips');
      expect(trip.tripId, 23);
      expect(trip.childName, 'Test Child');
      expect(trip.toSchool, isTrue);
      expect(trip.status, ChildTripStatus.boarded);
      expect(trip.home, _home);
      expect(trip.schoolPoint, _school);
      expect(trip.driverPhone, isNull);
      expect(trip.vehicle, 'ABJ-2025 · honda civic');
    });

    test('no attendance yet means not on the bus', () async {
      final (api, _) = apiAnswering(200, {
        'success': true,
        'data': [
          {...row, 'attendanceStatus': null, 'tripType': 'AFTERNOON'},
        ],
      });
      final trip = (await api.running()).single;
      expect(trip.status, ChildTripStatus.expected);
      expect(trip.toSchool, isFalse);
    });

    test('a trip without places is left out', () async {
      final (api, _) = apiAnswering(200, {
        'success': true,
        'data': [
          {...row, 'homeLatitude': null},
        ],
      });
      expect(await api.running(), isEmpty);
    });

    test('passes on the backend message', () async {
      final (api, _) = apiAnswering(403, {
        'success': false,
        'message': 'Your account type cannot use this tracking feature.',
      });
      await expectLater(
        api.running(),
        throwsA(
          isA<ChildTripException>().having(
            (error) => error.message,
            'message',
            'Your account type cannot use this tracking feature.',
          ),
        ),
      );
    });
  });

  group('the live map', () {
    late FakeChildTripApi trips;
    late FakeRoadRouteApi roads;

    setUp(() async {
      demoAuth.reset();
      await signInAs(ProfileRole.parent);
      trips = useFakeChildTrips([_trip()]);
      roads = useFakeRoadRoutes(route: _road);
    });
    tearDown(() {
      demoAuth.reset();
      childTrips = ChildTripApi();
      roadRoutes = RoadRouteApi();
    });

    Future<void> openHome(WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      appRouter.go(AppRoutes.home);
      await tester.pumpWidget(const StarterApp());
      await tester.pumpAndSettle();
    }

    Future<void> openMap(WidgetTester tester) async {
      await openHome(tester);
      await tester.tap(find.text('Live map'));
      await tester.pumpAndSettle();
      expect(find.byType(LiveMapPage), findsOneWidget);
    }

    Color pinColour(WidgetTester tester, String label) => tester
        .widget<CircleAvatar>(
          find
              .descendant(
                of: find.byWidgetPredicate(
                  (widget) =>
                      widget is Semantics && widget.properties.label == label,
                ),
                matching: find.byType(CircleAvatar),
              )
              .last,
        )
        .backgroundColor!;

    testWidgets('home has no row when no child is on a running trip', (
      tester,
    ) async {
      trips.trips = [];
      await openHome(tester);
      expect(find.text('Live map'), findsNothing);
    });

    testWidgets('home stays usable when trips cannot be loaded', (
      tester,
    ) async {
      trips.failure = ChildTripException('down');
      await openHome(tester);
      expect(find.text('Live map'), findsNothing);
      expect(find.text('Find driver'), findsOneWidget);
    });

    testWidgets('home has one row for each child', (tester) async {
      trips.trips = [_trip(), _trip(name: 'Kavin Perera', toSchool: false)];
      await openHome(tester);
      expect(find.text('Sanuli Perera · Morning trip'), findsOneWidget);
      expect(find.text('Kavin Perera · Afternoon trip'), findsOneWidget);
    });

    testWidgets('shows the stop, the school, the road and the driver', (
      tester,
    ) async {
      await openMap(tester);

      final map = tester.widget<RouteMap>(find.byType(RouteMap));
      expect(map.home, _home);
      expect(map.school, _school);
      expect(
        tester
            .widget<PolylineLayer>(find.byType(PolylineLayer))
            .polylines
            .single
            .points,
        _road.points,
      );
      expect(pinColour(tester, 'Home'), isNot(pinColour(tester, 'School')));
      expect(find.text('To Visakha'), findsOneWidget);
      expect(find.text('7.0 km by road'), findsOneWidget);
      expect(find.text('Not on the bus yet'), findsOneWidget);
      expect(find.text('Ruwan Jayasinghe'), findsOneWidget);
      expect(find.text('PH-4521 · Toyota HiAce'), findsOneWidget);
      expect(find.text('RJ'), findsOneWidget);
      expect(find.byTooltip('Call the driver'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the afternoon road goes from the school to the home', (
      tester,
    ) async {
      trips.trips = [_trip(toSchool: false, status: ChildTripStatus.boarded)];
      await openMap(tester);
      expect(roads.calls.single, (from: _school, to: _home));
      expect(find.text('Home from Visakha'), findsOneWidget);
      expect(find.text('On the bus'), findsOneWidget);
    });

    testWidgets('without the road both places are still on the map', (
      tester,
    ) async {
      roads.route = null;
      await openMap(tester);
      expect(find.byType(PolylineLayer), findsNothing);
      expect(find.bySemanticsLabel('Home'), findsOneWidget);
      expect(find.bySemanticsLabel('School'), findsOneWidget);
      expect(find.textContaining('km by road'), findsNothing);
    });

    testWidgets('no call button without a phone number', (tester) async {
      trips.trips = [_trip(phone: null)];
      await openMap(tester);
      expect(find.byTooltip('Call the driver'), findsNothing);
    });

    testWidgets('the round button brings the whole way back into view', (
      tester,
    ) async {
      await openMap(tester);
      final camera = tester
          .widget<RouteMap>(find.byType(RouteMap))
          .controller!
          .camera;
      await tester.drag(find.byType(FlutterMap), const Offset(150, 200));
      await tester.pumpAndSettle();
      final controller = tester
          .widget<RouteMap>(find.byType(RouteMap))
          .controller!;
      expect(controller.camera.center, isNot(camera.center));

      await tester.tap(find.byTooltip('Show the whole way'));
      await tester.pumpAndSettle();
      expect(
        controller.camera.center.latitude,
        closeTo(camera.center.latitude, 1e-6),
      );
      expect(controller.camera.zoom, closeTo(camera.zoom, 1e-6));
    });

    testWidgets('back returns home and looks for trips again', (tester) async {
      await openMap(tester);
      trips.trips = []; // the trip ended meanwhile
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.byType(LiveMapPage), findsNothing);
      expect(find.text('Live map'), findsNothing);
    });

    testWidgets('fits a small phone with large text', (tester) async {
      await openMap(tester);
      await tester.binding.setSurfaceSize(const Size(320, 568));
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}
