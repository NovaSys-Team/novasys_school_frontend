import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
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
import 'package:novasys_school_frontend/features/parent/services/bus_location_api.dart';
import 'package:novasys_school_frontend/features/parent/services/child_trip_api.dart';
import 'package:novasys_school_frontend/features/parent/services/road_route_api.dart';
import 'package:novasys_school_frontend/features/parent/views/live_map_page.dart';
import 'package:novasys_school_frontend/features/parent/widgets/bus_layer.dart';

import 'support/fake_bus_location_api.dart';
import 'support/fake_child_trip_api.dart';
import 'support/fake_road_route_api.dart';
import 'support/sign_in.dart';

const _home = LatLng(6.9034, 79.8994);
const _school = LatLng(6.8953, 79.8563);

/// A bus between the two places, seen [age] ago.
BusPosition _bus({
  Duration age = const Duration(seconds: 8),
  LatLng point = const LatLng(6.900, 79.880),
}) => BusPosition(
  point: point,
  seenAt: DateTime(2027, 1, 1, 7, 2),
  ageOnArrival: age,
);

const _road = RoadRoute(
  kilometres: 7.0,
  minutes: 12,
  points: [_home, LatLng(6.900, 79.880), _school],
);

ChildTrip _trip({
  int childId = 1,
  String name = 'Sanuli Perera',
  bool toSchool = true,
  ChildTripStatus status = ChildTripStatus.expected,
  String? phone = '0771234567',
}) => ChildTrip(
  tripId: 23,
  childId: childId,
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

  group('BusLocationApi', () {
    (BusLocationApi, _Replies) apiAnswering(int status, Object body) {
      final replies = _Replies(status, body);
      final dio = Dio(BaseOptions(baseUrl: 'http://test'))
        ..httpClientAdapter = replies;
      return (BusLocationApi(dio: dio), replies);
    }

    Map<String, Object> reply({required String seen, required String now}) => {
      'success': true,
      'timestamp': now,
      'data': {
        'tripId': 23,
        'latitude': 6.9,
        'longitude': 79.88,
        'timestamp': seen,
        'live': true,
      },
    };

    test('reads the position and its age by the server clock', () async {
      // Years from the clock of this computer, which must not matter.
      final (api, replies) = apiAnswering(
        200,
        reply(seen: '2020-01-01T07:00:00', now: '2020-01-01T07:00:08.5'),
      );

      final bus = (await api.latest(23))!;

      expect(replies.sent!.path, '/api/tracking/trips/23/location/latest');
      expect(bus.point, const LatLng(6.9, 79.88));
      expect(bus.isLive, isTrue);
      expect(bus.label, startsWith('Live · '));
      expect(bus.seenAt, DateTime(2020, 1, 1, 7));
      expect(bus.age.inSeconds, inInclusiveRange(8, 15));
    });

    test('a position from the near future counts as new', () async {
      final (api, _) = apiAnswering(
        200,
        reply(seen: '2020-01-01T07:00:20', now: '2020-01-01T07:00:00'),
      );
      expect((await api.latest(23))!.age.inSeconds, lessThan(8));
    });

    test('no position yet is not a failure', () async {
      final (api, _) = apiAnswering(404, {
        'success': false,
        'message': 'No location data for trip 23',
      });
      expect(await api.latest(23), isNull);
    });

    test('passes on the backend message', () async {
      final (api, _) = apiAnswering(409, {
        'success': false,
        'message': 'This trip is not running.',
      });
      await expectLater(
        api.latest(23),
        throwsA(
          isA<BusLocationException>()
              .having(
                (error) => error.message,
                'message',
                'This trip is not running.',
              )
              .having((error) => error.tripEnded, 'tripEnded', isTrue),
        ),
      );
    });

    test('a reply without a time is refused', () async {
      final (api, _) = apiAnswering(200, {
        'success': true,
        'timestamp': '2020-01-01T07:00:00',
        'data': {'latitude': 6.9, 'longitude': 79.88},
      });
      await expectLater(api.latest(23), throwsA(isA<BusLocationException>()));
    });
  });

  group('BusPosition', () {
    test('is live for 30 seconds', () {
      expect(_bus(age: const Duration(seconds: 25)).isLive, isTrue);
      expect(_bus(age: const Duration(seconds: 31)).isLive, isFalse);
    });

    test('grows old while it is on the screen', () {
      final bus = BusPosition(
        point: _home,
        seenAt: DateTime(2027, 1, 1, 7, 2),
        ageOnArrival: const Duration(seconds: 8),
        receivedAt: DateTime.now().subtract(const Duration(minutes: 5)),
      );
      expect(bus.isLive, isFalse);
      expect(bus.signal, GpsSignal.lost);
    });

    test('is weak after 30 seconds and lost after 2 minutes', () {
      final weak = _bus(age: const Duration(seconds: 45));
      expect(weak.signal, GpsSignal.weak);
      expect(weak.label, 'Updated 45s ago');
      expect(weak.notice, 'Weak GPS signal. The bus may be further along.');
      expect(_bus(age: const Duration(seconds: 90)).label, 'Updated 1 min ago');

      final lost = _bus(age: const Duration(minutes: 2));
      expect(lost.signal, GpsSignal.lost);
      expect(lost.label, 'Location unavailable');
      expect(
        lost.notice,
        'No location since 07:02. Showing last known position.',
      );
      expect(_bus().notice, isNull);
    });

    test('names the day when it was not today', () {
      expect(
        _bus(age: const Duration(hours: 20)).notice,
        'No location since 1 Jan, 07:02. Showing last known position.',
      );
      expect(
        _bus(age: const Duration(days: 31)).notice,
        startsWith('No location since 1 Jan, 07:02.'),
      );
    });
  });

  group('the live map', () {
    late FakeChildTripApi trips;
    late FakeRoadRouteApi roads;
    late FakeBusLocationApi buses;

    setUp(() async {
      demoAuth.reset();
      await signInAs(ProfileRole.parent);
      trips = useFakeChildTrips([_trip()]);
      roads = useFakeRoadRoutes(route: _road);
      buses = useFakeBusLocations();
    });
    tearDown(() {
      demoAuth.reset();
      childTrips = ChildTripApi();
      roadRoutes = RoadRouteApi();
      busLocations = BusLocationApi();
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

    testWidgets('shows the bus where it was last seen', (tester) async {
      buses.position = _bus();
      await openMap(tester);

      expect(buses.calls, [23]);
      final marker = tester
          .widgetList<MarkerLayer>(find.byType(MarkerLayer))
          .expand((layer) => layer.markers)
          .last;
      expect(marker.point, const LatLng(6.900, 79.880));
      expect(find.bySemanticsLabel('Bus'), findsOneWidget);
      expect(find.textContaining('Live · '), findsOneWidget);
      expect(find.text('Bus'), findsOneWidget);
      expect(find.textContaining('driver’s phone GPS'), findsOneWidget);
    });

    testWidgets('an old position is never called live', (tester) async {
      buses.position = _bus(age: const Duration(minutes: 12));
      await openMap(tester);
      expect(find.bySemanticsLabel('Bus'), findsOneWidget);
      expect(
        tester.widget<BusFromAbove>(find.byType(BusFromAbove).first).live,
        isFalse,
      );
      expect(find.text('Location unavailable'), findsOneWidget);
      expect(find.textContaining('Live · '), findsNothing);
    });

    testWidgets('a bus outside the way is brought into view', (tester) async {
      const faraway = LatLng(6.990, 79.960);
      buses.position = _bus(point: faraway);
      await openMap(tester);
      final camera = tester
          .widget<RouteMap>(find.byType(RouteMap))
          .controller!
          .camera;
      for (final place in [faraway, _home, _school]) {
        expect(camera.visibleBounds.contains(place), isTrue);
      }
    });

    testWidgets('without a position the map has no bus', (tester) async {
      await openMap(tester);
      expect(buses.calls, [23]);
      expect(find.bySemanticsLabel('Bus'), findsNothing);
      expect(find.textContaining('ago'), findsNothing);
      expect(find.text('Bus'), findsNothing);
      expect(find.bySemanticsLabel('Home'), findsOneWidget);
    });

    testWidgets('a failed position leaves the rest of the map', (tester) async {
      buses.failure = BusLocationException('down');
      await openMap(tester);
      expect(find.bySemanticsLabel('Bus'), findsNothing);
      expect(find.text('7.0 km by road'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    group('follows the bus', () {
      const start = LatLng(6.900, 79.880);
      // About 350 m on, as after a few seconds of driving.
      const next = LatLng(6.899, 79.877);
      const every = Duration(seconds: 5);

      LatLng busPoint(WidgetTester tester) => tester
          .widgetList<MarkerLayer>(find.byType(MarkerLayer))
          .expand((layer) => layer.markers)
          .last
          .point;

      testWidgets('to its new place every 5 seconds', (tester) async {
        buses.position = _bus();
        await openMap(tester);
        buses.position = _bus(point: next);

        await tester.pump(every);
        await tester.pump();
        await tester.pump(every);

        expect(busPoint(tester), next);
        expect(find.bySemanticsLabel('Bus'), findsOneWidget);
        expect(buses.calls, [23, 23, 23]);
      });

      testWidgets('by sliding, and turning from where it is', (tester) async {
        buses.position = _bus();
        await openMap(tester);
        buses.position = _bus(point: next);
        await tester.pump(every);
        await tester.pump();
        expect(busPoint(tester), start);

        await tester.pump(every ~/ 2);
        final halfway = busPoint(tester);
        expect(halfway.latitude, closeTo(6.8995, 1e-4));
        expect(halfway.longitude, closeTo(79.8785, 1e-4));

        // Back in the app before the slide is over, it is asked for at once.
        buses.position = _bus();
        for (final state in [
          AppLifecycleState.inactive,
          AppLifecycleState.hidden,
          AppLifecycleState.paused,
          AppLifecycleState.hidden,
          AppLifecycleState.inactive,
          AppLifecycleState.resumed,
        ]) {
          tester.binding.handleAppLifecycleStateChanged(state);
        }
        await tester.pump();
        await tester.pump();
        expect(busPoint(tester).longitude, closeTo(halfway.longitude, 1e-4));
        await tester.pump(every);
        expect(busPoint(tester), start);
      });

      testWidgets('around the corner of the road, turning with it', (
        tester,
      ) async {
        // 200 m north, then 200 m east.
        const corner = LatLng(6.9018, 79.88);
        roads.route = const RoadRoute(
          kilometres: .4,
          minutes: 1,
          points: [start, corner, LatLng(6.9018, 79.8818)],
        );
        double heading() {
          final turned = tester.widget<Transform>(
            find
                .ancestor(
                  of: find.byType(BusFromAbove).first,
                  matching: find.byType(Transform),
                )
                .first,
          );
          return math.atan2(
            turned.transform.entry(1, 0),
            turned.transform.entry(0, 0),
          );
        }

        buses.position = _bus(point: const LatLng(6.9014, 79.88));
        await openMap(tester);
        expect(heading(), closeTo(0, .01)); // north

        buses.position = _bus(point: const LatLng(6.9018, 79.8804));
        await tester.pump(every);
        await tester.pump();
        await tester.pump(every ~/ 2);
        expect(busPoint(tester).latitude, closeTo(corner.latitude, 1e-5));
        expect(busPoint(tester).longitude, closeTo(corner.longitude, 1e-5));
        expect(heading(), closeTo(math.pi / 4, .05));

        await tester.pump(every ~/ 2);
        expect(heading(), closeTo(math.pi / 2, .01)); // east
      });

      testWidgets('at once after a long gap, not through the houses', (
        tester,
      ) async {
        const faraway = LatLng(6.896, 79.860); // more than 2 km
        buses.position = _bus();
        await openMap(tester);
        buses.position = _bus(point: faraway);
        await tester.pump(every);
        await tester.pump();
        // On the road, which is a few metres beside the GPS position.
        expect(busPoint(tester).latitude, closeTo(faraway.latitude, 1e-4));
        expect(busPoint(tester).longitude, closeTo(faraway.longitude, 1e-4));
      });

      testWidgets('without sliding when the phone asks for less motion', (
        tester,
      ) async {
        tester.platformDispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures(disableAnimations: true);
        addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
        );
        buses.position = _bus();
        await openMap(tester);
        buses.position = _bus(point: next);
        await tester.pump(every);
        await tester.pump();
        expect(busPoint(tester), next);
      });

      testWidgets('from its first position, when that comes later', (
        tester,
      ) async {
        await openMap(tester);
        expect(find.bySemanticsLabel('Bus'), findsNothing);
        buses.position = _bus(point: next);
        await tester.pump(every);
        await tester.pump();
        expect(busPoint(tester), next);
      });

      testWidgets('without moving the map the parent is looking at', (
        tester,
      ) async {
        buses.position = _bus();
        await openMap(tester);
        await tester.drag(find.byType(FlutterMap), const Offset(150, 200));
        await tester.pumpAndSettle();
        final controller = tester
            .widget<RouteMap>(find.byType(RouteMap))
            .controller!;
        final center = controller.camera.center;

        buses.position = _bus(point: next);
        await tester.pump(every);
        await tester.pump();
        await tester.pump(every);

        expect(busPoint(tester), next);
        expect(controller.camera.center, center);
      });

      testWidgets('again after a failure, keeping the last place', (
        tester,
      ) async {
        buses.position = _bus();
        await openMap(tester);

        buses.failure = BusLocationException('down');
        await tester.pump(every);
        await tester.pump();
        expect(busPoint(tester), start);

        buses
          ..failure = null
          ..position = _bus(point: next);
        await tester.pump(every);
        await tester.pump();
        await tester.pump(every);
        expect(busPoint(tester), next);
      });

      testWidgets('with one question at a time', (tester) async {
        buses.position = _bus();
        await openMap(tester);
        final slow = buses.hold = Completer<void>();
        await tester.pump(every);
        await tester.pump(every);
        expect(buses.calls, hasLength(2));

        slow.complete();
        await tester.pump();
        await tester.pump(every);
        expect(buses.calls, hasLength(3));
      });

      testWidgets('not in the background, and at once on return', (
        tester,
      ) async {
        await openMap(tester);
        for (final state in [
          AppLifecycleState.inactive,
          AppLifecycleState.hidden,
          AppLifecycleState.paused,
        ]) {
          tester.binding.handleAppLifecycleStateChanged(state);
        }
        await tester.pump(const Duration(minutes: 1));
        expect(buses.calls, hasLength(1));

        for (final state in [
          AppLifecycleState.hidden,
          AppLifecycleState.inactive,
          AppLifecycleState.resumed,
        ]) {
          tester.binding.handleAppLifecycleStateChanged(state);
        }
        await tester.pump();
        expect(buses.calls, hasLength(2));
        await tester.pump(every);
        expect(buses.calls, hasLength(3));
      });

      testWidgets('no longer after the map is closed', (tester) async {
        await openMap(tester);
        await tester.tap(find.byTooltip('Back'));
        await tester.pumpAndSettle();
        final asked = buses.calls.length;
        await tester.pump(const Duration(minutes: 1));
        expect(buses.calls, hasLength(asked));
      });
    });

    group('tells the parent', () {
      const every = Duration(seconds: 5);

      testWidgets('nothing while the bus is live', (tester) async {
        buses.position = _bus();
        await openMap(tester);
        expect(find.textContaining('GPS signal'), findsNothing);
        expect(find.textContaining('No location'), findsNothing);
      });

      testWidgets('that GPS is weak', (tester) async {
        buses.position = _bus(age: const Duration(seconds: 50));
        await openMap(tester);
        expect(
          find.text('Weak GPS signal. The bus may be further along.'),
          findsOneWidget,
        );
        expect(find.textContaining('Updated 5'), findsOneWidget);
      });

      testWidgets('that the bus is live again', (tester) async {
        buses.position = _bus(age: const Duration(minutes: 12));
        await openMap(tester);
        expect(find.text('Location unavailable'), findsOneWidget);

        buses.position = _bus();
        await tester.pump(every);
        await tester.pump();
        expect(find.text('Location unavailable'), findsNothing);
        expect(find.textContaining('No location'), findsNothing);
        expect(find.textContaining('Live · '), findsOneWidget);
      });

      testWidgets('that the bus has not sent a position yet', (tester) async {
        await openMap(tester);
        expect(find.text('Location unavailable'), findsOneWidget);
        expect(
          find.text('The bus has not sent its position yet.'),
          findsOneWidget,
        );
      });

      testWidgets('nothing before the first answer', (tester) async {
        final slow = buses.hold = Completer<void>();
        await openMap(tester);
        expect(find.text('Location unavailable'), findsNothing);
        expect(find.textContaining('has not sent'), findsNothing);
        slow.complete();
        await tester.pump();
      });

      testWidgets('that loading failed, and does not blame GPS', (
        tester,
      ) async {
        buses.position = _bus(age: const Duration(seconds: 50));
        await openMap(tester);
        buses.failure = BusLocationException('down');
        await tester.pump(every);
        await tester.pump();
        expect(
          find.text(
            'The bus position can’t be loaded right now. Trying again.',
          ),
          findsOneWidget,
        );
        expect(find.textContaining('GPS signal'), findsNothing);
        expect(find.bySemanticsLabel('Bus'), findsOneWidget);
      });

      testWidgets('that the trip has ended, and stops asking', (tester) async {
        trips.trips = [_trip(status: ChildTripStatus.boarded)];
        buses.position = _bus();
        await openMap(tester);
        expect(find.text('On the bus'), findsOneWidget);

        buses.failure = BusLocationException('over', tripEnded: true);
        await tester.pump(every);
        await tester.pump();

        expect(find.text('Trip ended'), findsOneWidget);
        expect(find.text('This trip has ended.'), findsOneWidget);
        expect(find.bySemanticsLabel('Bus'), findsNothing);
        expect(find.text('On the bus'), findsNothing);
        final asked = (buses.calls.length, trips.calls);
        await tester.pump(const Duration(minutes: 1));
        expect((buses.calls.length, trips.calls), asked);
      });

      testWidgets('when the driver confirms their own child', (tester) async {
        await openMap(tester);
        expect(find.text('Not on the bus yet'), findsOneWidget);

        trips.trips = [
          _trip(status: ChildTripStatus.boarded),
          _trip(childId: 2, status: ChildTripStatus.absent), // a brother
        ];
        await tester.pump(const Duration(seconds: 15));
        await tester.pump();
        expect(find.text('On the bus'), findsOneWidget);

        // A failed question keeps the last known status.
        trips.failure = ChildTripException('down');
        await tester.pump(const Duration(seconds: 15));
        await tester.pump();
        expect(find.text('On the bus'), findsOneWidget);
      });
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
      buses.position = _bus(age: const Duration(minutes: 12));
      await openMap(tester);
      await tester.binding.setSurfaceSize(const Size(320, 568));
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}
