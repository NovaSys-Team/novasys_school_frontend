import 'dart:async';

import 'package:latlong2/latlong.dart';
import 'package:novasys_school_frontend/features/parent/services/road_route_api.dart';

/// A stand-in for POST /api/tracking/road-route, put in place of the real one.
/// With no [route] set it answers as the backend does without a map key.
FakeRoadRouteApi useFakeRoadRoutes({RoadRoute? route}) {
  final api = FakeRoadRouteApi()..route = route;
  roadRoutes = api;
  return api;
}

class FakeRoadRouteApi extends RoadRouteApi {
  RoadRoute? route;

  /// Every lookup, in order.
  final calls = <({LatLng from, LatLng to})>[];

  /// When set, a lookup waits for it, so a test can answer late.
  Completer<void>? hold;

  @override
  Future<RoadRoute> find(LatLng from, LatLng to) async {
    calls.add((from: from, to: to));
    final answer = route;
    await hold?.future;
    if (answer == null) {
      throw RoadRouteException('The road route is not available right now.');
    }
    return answer;
  }
}
