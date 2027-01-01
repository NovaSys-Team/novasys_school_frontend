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
  BusLocationException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Where the bus was, and how long ago that is.
class BusPosition {
  BusPosition({
    required this.point,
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
      ageOnArrival: repliedAt.difference(seenAt),
    );
  }

  /// The same limit as in the backend's TrackingService.
  static const _liveFor = Duration(seconds: 30);

  final LatLng point;
  final Duration _ageOnArrival;
  final DateTime _receivedAt;

  /// Keeps growing while the position is on the screen.
  Duration get age => _ageOnArrival + DateTime.now().difference(_receivedAt);

  bool get isLive => age <= _liveFor;

  /// "Live · 8s ago" or "Last seen · 12 min ago".
  String get label => '${isLive ? 'Live' : 'Last seen'} · ${_ago(age)}';

  static String _ago(Duration age) {
    if (age.inMinutes < 1) return '${age.inSeconds}s ago';
    if (age.inHours < 1) return '${age.inMinutes} min ago';
    if (age.inDays < 1) return '${age.inHours} h ago';
    return age.inDays == 1 ? '1 day ago' : '${age.inDays} days ago';
  }

  static DateTime? _time(Object? value) =>
      value is String ? DateTime.tryParse(value) : null;
}

/// What the screens ask. A plain variable, not a final one, so a test can put
/// a fake in its place.
BusLocationApi busLocations = BusLocationApi();
