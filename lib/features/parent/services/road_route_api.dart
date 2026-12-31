import 'package:dio/dio.dart';
import 'package:latlong2/latlong.dart' show LatLng;

import '../../../core/api/api_config.dart';
import '../../../core/api/authenticated_client.dart';

/// Asks the backend for the way by road between two places.
///
/// The map service and its key stay in the backend. The places are sent in
/// the body, never in the address, so a home does not end up in a log.
class RoadRouteApi {
  RoadRouteApi({Dio? dio}) : _dio = dio ?? authenticatedClient.dio;

  final Dio _dio;

  /// POST /api/tracking/road-route
  Future<RoadRoute> find(LatLng from, LatLng to) async {
    final Object? body;
    try {
      final response = await _dio.post<Object?>(
        '/api/tracking/road-route',
        data: {'from': _place(from), 'to': _place(to)},
      );
      body = response.data;
    } on DioException catch (error) {
      final reply = error.response;
      if (reply == null) {
        throw RoadRouteException(
          'Could not reach the NovaSys server at ${ApiConfig.baseUrl}.',
        );
      }
      // 400 names fields ("from.latitude: …"), which means nothing here.
      final message = reply.statusCode == 400 ? null : _messageOf(reply.data);
      throw RoadRouteException(message ?? _unavailable);
    }

    final data = body is Map && body['success'] == true ? body['data'] : null;
    final route = data is Map<String, dynamic>
        ? RoadRoute.tryParse(data)
        : null;
    if (route == null) throw RoadRouteException(_unavailable);
    return route;
  }

  static const _unavailable = 'The road route is not available for this place.';

  static Map<String, double> _place(LatLng point) => {
    'latitude': point.latitude,
    'longitude': point.longitude,
  };

  static String? _messageOf(Object? body) {
    final message = body is Map ? body['message'] : null;
    return message is String && message.trim().isNotEmpty
        ? message.trim()
        : null;
  }
}

/// Why there is no route. [message] is safe to show to the parent.
class RoadRouteException implements Exception {
  RoadRouteException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// The way by road between two places.
class RoadRoute {
  const RoadRoute({
    required this.kilometres,
    required this.minutes,
    required this.points,
  });

  /// Null when the reply is not a usable route.
  static RoadRoute? tryParse(Map<String, dynamic> json) {
    final kilometres = json['distanceKm'];
    final minutes = json['durationMinutes'];
    final line = json['points'];
    if (kilometres is! num || minutes is! num || line is! List) return null;
    final points = <LatLng>[
      for (final point in line)
        if (point case {
          'latitude': final num latitude,
          'longitude': final num longitude,
        })
          LatLng(latitude.toDouble(), longitude.toDouble()),
    ];
    if (points.length < 2) return null;
    return RoadRoute(
      kilometres: kilometres.toDouble(),
      minutes: minutes.round(),
      points: points,
    );
  }

  final double kilometres;

  /// Driving time without traffic.
  final int minutes;
  final List<LatLng> points;
}

/// What the screens ask. A plain variable, not a final one, so a test can put
/// a fake in its place.
RoadRouteApi roadRoutes = RoadRouteApi();
