import 'dart:async';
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
import 'package:novasys_school_frontend/features/parent/controllers/driver_search_controller.dart';
import 'package:novasys_school_frontend/features/parent/controllers/student_controller.dart';
import 'package:novasys_school_frontend/features/parent/services/road_route_api.dart';

import 'support/fake_road_route_api.dart';
import 'support/fake_student_api.dart';
import 'support/sign_in.dart';

const _route = RoadRoute(
  kilometres: 7.0,
  minutes: 12,
  points: [LatLng(6.906, 79.904), LatLng(6.900, 79.880), LatLng(6.895, 79.856)],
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
  group('RoadRouteApi', () {
    (RoadRouteApi, _Replies) apiAnswering(int status, Object body) {
      final replies = _Replies(status, body);
      final dio = Dio(BaseOptions(baseUrl: 'http://test'))
        ..httpClientAdapter = replies;
      return (RoadRouteApi(dio: dio), replies);
    }

    const home = LatLng(6.9, 79.9);
    const school = LatLng(6.895, 79.856);

    test('reads the route and never puts the home in the address', () async {
      final (api, replies) = apiAnswering(200, {
        'success': true,
        'data': {
          'distanceKm': 7,
          'durationMinutes': 12,
          'points': [
            {'latitude': 6.9, 'longitude': 79.9},
            {'latitude': 6.895, 'longitude': 79.856},
          ],
        },
      });
      final route = await api.find(home, school);

      expect(route.kilometres, 7.0);
      expect(route.minutes, 12);
      expect(route.points, [home, school]);
      expect(replies.sent!.uri.toString(), isNot(contains('6.9')));
      expect(replies.sent!.data, {
        'from': {'latitude': 6.9, 'longitude': 79.9},
        'to': {'latitude': 6.895, 'longitude': 79.856},
      });
    });

    Future<String> failure(int status, Object body) async {
      final (api, _) = apiAnswering(status, body);
      try {
        await api.find(home, school);
      } on RoadRouteException catch (error) {
        return error.message;
      }
      return 'no failure';
    }

    test('passes on the backend’s reason, but not field names', () async {
      expect(
        await failure(404, {'success': false, 'message': 'No road was found.'}),
        'No road was found.',
      );
      expect(
        await failure(400, {
          'success': false,
          'message': 'from.latitude: Latitude must be inside Sri Lanka',
        }),
        'The road route is not available for this place.',
      );
    });

    test('a reply without a line is a failure, not a crash', () async {
      expect(
        await failure(200, {
          'success': true,
          'data': {'distanceKm': 1, 'durationMinutes': 1, 'points': <Object>[]},
        }),
        'The road route is not available for this place.',
      );
    });
  });

  group('the request form', () {
    late FakeRoadRouteApi routes;

    setUp(() async {
      demoAuth.reset();
      await signInAs(ProfileRole.parent);
      await useFakeStudents(); // Sanuli at 42 Lake Drive, Kavin at Royal
      routes = useFakeRoadRoutes(route: _route);
    });
    tearDown(() {
      for (final request in parentDriverSearch.requestsFor(demoAuth.email)) {
        parentDriverSearch.cancel(request);
      }
      demoAuth.reset();
      parentStudents.reset();
      roadRoutes = RoadRouteApi();
    });

    Future<void> openForm(WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 1100));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      appRouter.go('${AppRoutes.findDriver}/driver/ruwan/request');
      await tester.pumpWidget(const StarterApp());
      await tester.pumpAndSettle();
    }

    Future<void> tap(WidgetTester tester, Finder target) async {
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    final sanuli = find.widgetWithText(ChoiceChip, 'Sanuli Perera');

    testWidgets('draws the road and charges by its real length', (
      tester,
    ) async {
      await openForm(tester);
      expect(find.byType(RouteMap), findsNothing);
      expect(routes.calls, isEmpty);

      await tap(tester, sanuli);

      expect(routes.calls.single.from, const LatLng(6.90616, 79.90425));
      expect(routes.calls.single.to, const LatLng(6.89535, 79.85631));
      expect(find.text('7.0 km by road'), findsOneWidget);
      expect(find.text('About 12 min without traffic'), findsOneWidget);
      final line = tester
          .widget<PolylineLayer>(find.byType(PolylineLayer))
          .polylines
          .single;
      expect(line.points, _route.points);
      // 7.0 km there and back at LKR 1,200.
      expect(find.text('7.0 km each way'), findsOneWidget);
      expect(find.text('LKR 16,800'), findsOneWidget);

      await tap(tester, find.widgetWithText(FilledButton, 'Send request'));
      final request = parentDriverSearch.requestsFor(demoAuth.email).single;
      expect(request.quote.monthlyFee, 16800);
    });

    testWidgets('opens the route full screen', (tester) async {
      await openForm(tester);
      await tap(tester, sanuli);
      await tap(tester, find.text('View map'));

      expect(find.text('Home to school'), findsOneWidget);
      expect(
        tester.widget<RouteMap>(find.byType(RouteMap).last).interactive,
        isTrue,
      );
    });

    testWidgets('a new school finds a new route', (tester) async {
      await openForm(tester);
      await tap(tester, sanuli);
      await tap(tester, find.text('Visakha'));
      await tap(tester, find.text('Royal').last);

      expect(routes.calls, hasLength(2));
      expect(routes.calls.last.to, const LatLng(6.90573, 79.86198));
    });

    testWidgets('without a route the request still works', (tester) async {
      routes.route = null;
      await openForm(tester);
      await tap(tester, sanuli);

      expect(
        find.text('The road route is not available right now.'),
        findsOneWidget,
      );
      expect(find.byType(RouteMap), findsNothing);
      expect(find.text('LKR 7,680'), findsOneWidget); // the old estimate

      routes.route = _route;
      await tap(tester, find.text('Try again'));
      expect(find.text('7.0 km by road'), findsOneWidget);
    });

    testWidgets('a late answer for another child is ignored', (tester) async {
      await openForm(tester);
      routes.hold = Completer<void>();
      final slow = routes.hold!;
      await tester.tap(sanuli);
      await tester.pump();

      routes
        ..hold = null
        ..route = const RoadRoute(
          kilometres: 3.5,
          minutes: 6,
          points: [LatLng(6.906, 79.904), LatLng(6.905, 79.862)],
        );
      // The spinner is still turning, so this cannot wait for it to settle.
      await tester.tap(find.widgetWithText(ChoiceChip, 'Kavin Perera'));
      await tester.pumpAndSettle();
      expect(find.text('3.5 km by road'), findsOneWidget);

      slow.complete();
      await tester.pumpAndSettle();
      expect(find.text('3.5 km by road'), findsOneWidget);
      expect(find.text('7.0 km by road'), findsNothing);
    });
  });
}
