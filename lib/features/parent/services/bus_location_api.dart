import 'package:dio/dio.dart';
import 'package:latlong2/latlong.dart' show LatLng;

import '../../../core/api/api_config.dart';
import '../../../core/api/authenticated_client.dart';

/// Asks the backend where the bus of a running trip was last seen. The backend
/// only answers a parent who has a child on that trip.
class BusLocationApi {
  BusLocationApi({Dio? dio}) : _dio = dio ?? authenticatedClient.dio;

  final Dio _dio;

  /// GET /api/tracking/trips/{tripId}/location/latest. Null when the bus has
  /// not sent a position yet.
  Future<BusPosition?> latest(int tripId) async {
    final Object? body;
    try {
      body = (await _dio.get<Object?>(
        '/api/tracking/trips/$tripId/location/latest',
      )).data;
    } on DioException catch (error) {
      final reply = error.response;
      if (reply?.statusCode == 404) return null;
      throw BusLocationException(
        reply == null
            ? 'Could not reach the NovaSys server at ${ApiConfig.baseUrl}.'
            : _messageOf(reply.data) ?? _failed,
        tripEnded: reply?.statusCode == 409,
      );
    }
    final position = body is Map<String, dynamic> && body['success'] == true
        ? BusPosition.tryParse(body)
        : null;
    if (position == null) throw BusLocationException(_failed);
    return position;
  }

  static const _failed = 'The bus position could not be loaded.';

  static String? _messageOf(Object? body) {
    final message = body is Map ? body['message'] : null;
    return message is String && message.trim().isNotEmpty
        ? message.trim()
        : null;
  }
}

/// A failed call. [message] is safe to show to the parent.
class BusLocationException implements Exception {
  BusLocationException(this.message, {this.tripEnded = false});

  final String message;

  /// The trip is no longer running, so there is no bus to follow.
  final bool tripEnded;

  @override
  String toString() => message;
}

/// How far a position can be trusted.
enum GpsSignal { live, weak, lost }

/// Where the bus was, and how long ago that is.
class BusPosition {
  BusPosition({
    required this.point,
    required this.seenAt,
    required Duration ageOnArrival,
    DateTime? receivedAt,
  }) : _ageOnArrival = ageOnArrival.isNegative ? Duration.zero : ageOnArrival,
       _receivedAt = receivedAt ?? DateTime.now();

  /// Reads the whole reply and not only its data: the age is the time of the
  /// reply minus the time of the position. Both are the server's times, so a
  /// wrong clock on the parent's phone cannot make an old position look new.
  static BusPosition? tryParse(Map<String, dynamic> reply) {
    final data = reply['data'];
    if (data is! Map) return null;
    final latitude = data['latitude'];
    final longitude = data['longitude'];
    final seenAt = _time(data['timestamp']);
    final repliedAt = _time(reply['timestamp']);
    if (latitude is! num ||
        longitude is! num ||
        seenAt == null ||
        repliedAt == null) {
      return null;
    }
    return BusPosition(
      point: LatLng(latitude.toDouble(), longitude.toDouble()),
      seenAt: seenAt,
      ageOnArrival: repliedAt.difference(seenAt),
    );
  }

  /// The backend's TrackingService uses the same two limits: after 30 seconds
  /// a position is not live, and after 2 minutes it takes none that old.
  static const _liveFor = Duration(seconds: 30);
  static const _weakFor = Duration(minutes: 2);

  final LatLng point;

  /// The server's time of this position.
  final DateTime seenAt;
  final Duration _ageOnArrival;
  final DateTime _receivedAt;

  /// Keeps growing while the position is on the screen.
  Duration get age => _ageOnArrival + DateTime.now().difference(_receivedAt);

  GpsSignal get signal {
    final age = this.age;
    if (age <= _liveFor) return GpsSignal.live;
    return age < _weakFor ? GpsSignal.weak : GpsSignal.lost;
  }

  bool get isLive => signal == GpsSignal.live;

  /// "Live · 8s ago", "Updated 1 min ago" or "Location unavailable".
  String get label {
    final age = this.age;
    final ago = age.inMinutes < 1
        ? '${age.inSeconds}s ago'
        : '${age.inMinutes} min ago';
    return switch (signal) {
      GpsSignal.live => 'Live · $ago',
      GpsSignal.weak => 'Updated $ago',
      GpsSignal.lost => 'Location unavailable',
    };
  }

  /// What the parent should know about the position. Null while it is live.
  String? get notice => switch (signal) {
    GpsSignal.live => null,
    GpsSignal.weak => 'Weak GPS signal. The bus may be further along.',
    GpsSignal.lost =>
      'No location since $_seenTime. Showing last known position.',
  };

  /// "07:02", with the day in front when that was not today.
  String get _seenTime {
    String two(int number) => number.toString().padLeft(2, '0');
    final time = '${two(seenAt.hour)}:${two(seenAt.minute)}';
    final now = seenAt.add(age);
    return now.day == seenAt.day && age.inDays < 1
        ? time
        : '${seenAt.day} ${_months[seenAt.month - 1]}, $time';
  }

  static const _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  static DateTime? _time(Object? value) =>
      value is String ? DateTime.tryParse(value) : null;
}

/// What the screens ask. A plain variable, not a final one, so a test can put
/// a fake in its place.
BusLocationApi busLocations = BusLocationApi();
