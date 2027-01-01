import 'dart:async';

import 'package:novasys_school_frontend/features/parent/services/bus_location_api.dart';

/// A stand-in for GET /api/tracking/trips/{id}/location/latest, put in place of
/// the real one. With no [position] the bus has not sent one yet.
FakeBusLocationApi useFakeBusLocations({BusPosition? position}) {
  final api = FakeBusLocationApi()..position = position;
  busLocations = api;
  return api;
}

class FakeBusLocationApi extends BusLocationApi {
  BusPosition? position;

  /// When set, every call fails with this.
  BusLocationException? failure;

  /// When set, an answer waits for it, as on a slow network.
  Completer<void>? hold;

  /// The trips that were asked for, in order.
  final calls = <int>[];

  @override
  Future<BusPosition?> latest(int tripId) async {
    calls.add(tripId);
    await hold?.future;
    if (failure case final error?) throw error;
    return position;
  }
}
