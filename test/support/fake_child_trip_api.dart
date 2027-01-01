import 'package:novasys_school_frontend/features/parent/services/child_trip_api.dart';

/// A stand-in for GET /api/tracking/my-trips, put in place of the real one.
FakeChildTripApi useFakeChildTrips(List<ChildTrip> trips) {
  final api = FakeChildTripApi()..trips = trips;
  childTrips = api;
  return api;
}

class FakeChildTripApi extends ChildTripApi {
  List<ChildTrip> trips = const [];

  /// When set, every call fails with this.
  ChildTripException? failure;

  @override
  Future<List<ChildTrip>> running() async {
    if (failure case final error?) throw error;
    return trips;
  }
}
