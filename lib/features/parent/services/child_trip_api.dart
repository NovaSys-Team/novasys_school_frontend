import 'package:dio/dio.dart';
import 'package:latlong2/latlong.dart' show LatLng;

import '../../../core/api/api_config.dart';
import '../../../core/api/authenticated_client.dart';

/// Asks the backend which running trips the signed-in parent's children are
/// on. The parent is known from the login token and is never sent.
class ChildTripApi {
  ChildTripApi({Dio? dio}) : _dio = dio ?? authenticatedClient.dio;

  final Dio _dio;

  /// GET /api/tracking/my-trips. Empty when no child is on a running trip.
  Future<List<ChildTrip>> running() async {
    final Object? body;
    try {
      body = (await _dio.get<Object?>('/api/tracking/my-trips')).data;
    } on DioException catch (error) {
      final reply = error.response;
      throw ChildTripException(
        reply == null
            ? 'Could not reach the NovaSys server at ${ApiConfig.baseUrl}.'
            : _messageOf(reply.data) ?? _failed,
      );
    }
    final rows = body is Map && body['success'] == true ? body['data'] : null;
    if (rows is! List) throw ChildTripException(_failed);
    return [
      for (final row in rows)
        if (row is Map<String, dynamic>) ?ChildTrip.tryParse(row),
    ];
  }

  static const _failed = 'Your child’s trip could not be loaded.';

  static String? _messageOf(Object? body) {
    final message = body is Map ? body['message'] : null;
    return message is String && message.trim().isNotEmpty
        ? message.trim()
        : null;
  }
}

/// A failed call. [message] is safe to show to the parent.
class ChildTripException implements Exception {
  ChildTripException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Where the child is in the trip, as the driver has confirmed it.
enum ChildTripStatus {
  expected('Not on the bus yet'),
  boarded('On the bus'),
  droppedOff('Dropped off'),
  absent('Absent');

  const ChildTripStatus(this.label);

  final String label;

  static ChildTripStatus parse(Object? value) => switch (value) {
    'BOARDED' => boarded,
    'DROPPED_OFF' => droppedOff,
    'ABSENT' => absent,
    _ => expected,
  };
}

/// One running trip with one of the parent's children on it.
class ChildTrip {
  const ChildTrip({
    required this.tripId,
    required this.childId,
    required this.childName,
    required this.toSchool,
    required this.status,
    required this.home,
    required this.school,
    required this.schoolPoint,
    required this.driverName,
    required this.vehicle,
    this.driverPhone,
  });

  /// Null when the reply has no trip or no places to draw.
  static ChildTrip? tryParse(Map<String, dynamic> json) {
    final tripId = json['tripId'];
    final childId = json['childId'];
    final home = _point(json['homeLatitude'], json['homeLongitude']);
    final school = _point(json['schoolLatitude'], json['schoolLongitude']);
    if (tripId is! num || childId is! num || home == null || school == null) {
      return null;
    }
    final phone = _text(json['driverPhone']);
    final model = [
      _text(json['vehicleMake']),
      _text(json['vehicleModel']),
    ].where((part) => part.isNotEmpty).join(' ');
    return ChildTrip(
      tripId: tripId.toInt(),
      childId: childId.toInt(),
      childName: _text(json['childName']),
      toSchool: json['tripType'] != 'AFTERNOON',
      status: ChildTripStatus.parse(json['attendanceStatus']),
      home: home,
      school: _text(json['school']),
      schoolPoint: school,
      driverName: _text(json['driverName']),
      driverPhone: phone.isEmpty ? null : phone,
      vehicle: [
        _text(json['vehiclePlate']),
        model,
      ].where((part) => part.isNotEmpty).join(' · '),
    );
  }

  final int tripId;
  final int childId;
  final String childName;

  /// True in the morning, false on the way home.
  final bool toSchool;
  final ChildTripStatus status;
  final LatLng home;
  final String school;
  final LatLng schoolPoint;
  final String driverName;
  final String? driverPhone;

  /// "ABJ-2025 · honda civic".
  final String vehicle;

  String get tripLabel => toSchool ? 'Morning trip' : 'Afternoon trip';

  static String _text(Object? value) => value is String ? value.trim() : '';

  static LatLng? _point(Object? latitude, Object? longitude) =>
      latitude is num && longitude is num
      ? LatLng(latitude.toDouble(), longitude.toDouble())
      : null;
}

/// What the screens ask. A plain variable, not a final one, so a test can put
/// a fake in its place.
ChildTripApi childTrips = ChildTripApi();
