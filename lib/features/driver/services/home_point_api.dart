import 'package:dio/dio.dart';

import '../../../core/api/api_config.dart';

/// Calls the backend's driver "home point" endpoints.
///
/// A home point is where the driver's van starts each morning and parks
/// after the afternoon trip — latitude, longitude and a human-readable
/// address. It is used for route planning and never shown to parents.
///
/// Every backend reply looks like {success, message, data, timestamp}. On
/// any failure a [HomePointApiException] is thrown, carrying the backend's
/// own message when there is one so the UI can show it.
///
/// The JWT login token is passed in to each call rather than read here,
/// so the service stays testable with a fake Dio.
class HomePointApi {
  HomePointApi({Dio? dio})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              baseUrl: ApiConfig.baseUrl,
              connectTimeout: const Duration(seconds: 10),
              receiveTimeout: const Duration(seconds: 20),
              contentType: Headers.jsonContentType,
              responseType: ResponseType.json,
            ),
          );

  final Dio _dio;

  /// GET /api/driver/home-point. Returns `null` when the driver has not
  /// set a home point yet (HTTP 404).
  Future<HomePointData?> getHomePoint(String token) async {
    try {
      final data = await _send(
        () => _dio.get<Object?>(
          '/api/driver/home-point',
          options: _auth(token),
        ),
      );
      return HomePointData.fromJson(data);
    } on HomePointApiException catch (error) {
      if (error.statusCode == 404) return null;
      rethrow;
    }
  }

  /// PUT /api/driver/home-point. Saves the driver's home point and
  /// returns the saved values from the backend's `data`.
  Future<HomePointData> saveHomePoint({
    required String token,
    required double latitude,
    required double longitude,
    String? address,
  }) async {
    final data = await _send(
      () => _dio.put<Object?>(
        '/api/driver/home-point',
        data: {
          'latitude': latitude,
          'longitude': longitude,
          'address': address,
        },
        options: _auth(token),
      ),
    );
    return HomePointData.fromJson(data);
  }

  // ────────────────────────── Internals ─────────────────────────────

  Options _auth(String token) =>
      Options(headers: {'Authorization': 'Bearer $token'});

  Future<Map<String, dynamic>> _send(
    Future<Response<Object?>> Function() call,
  ) async {
    final data = (await _reply(call))['data'];
    return data is Map<String, dynamic> ? data : const {};
  }

  Future<Map<String, dynamic>> _reply(
    Future<Response<Object?>> Function() call,
  ) async {
    final Response<Object?> response;
    try {
      response = await call();
    } on DioException catch (error) {
      final reply = error.response;
      if (reply == null) {
        throw HomePointApiException(
          'Could not reach the NovaSys server at ${ApiConfig.baseUrl}. '
          'Check that the backend is running.',
        );
      }
      throw HomePointApiException(
        _messageOf(reply.data) ??
            'Request failed (HTTP ${reply.statusCode ?? 'error'}).',
        statusCode: reply.statusCode,
      );
    }

    final body = response.data;
    if (body is! Map<String, dynamic> || body['success'] != true) {
      throw HomePointApiException(
        _messageOf(body) ?? 'The server sent an unexpected reply.',
        statusCode: response.statusCode,
      );
    }
    return body;
  }

  static String? _messageOf(Object? body) {
    if (body is Map && body['message'] is String) {
      final message = (body['message'] as String).trim();
      if (message.isNotEmpty) return message;
    }
    return null;
  }
}

/// A failed home-point call. [message] is safe to show to the user.
class HomePointApiException implements Exception {
  HomePointApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

/// The driver's saved home point, as returned by GET and PUT
/// /api/driver/home-point.
class HomePointData {
  const HomePointData({
    required this.latitude,
    required this.longitude,
    this.address,
    this.updatedAt,
  });

  factory HomePointData.fromJson(Map<String, dynamic> json) {
    final lat = json['latitude'];
    final lng = json['longitude'];
    if (lat is! num || lng is! num) {
      throw HomePointApiException('The server sent an unexpected reply.');
    }
    final rawAddress = json['address'];
    final address = rawAddress is String && rawAddress.trim().isNotEmpty
        ? rawAddress
        : null;
    return HomePointData(
      latitude: lat.toDouble(),
      longitude: lng.toDouble(),
      address: address,
      updatedAt: DateTime.tryParse(json['updatedAt']?.toString() ?? ''),
    );
  }

  final double latitude;
  final double longitude;
  final String? address;
  final DateTime? updatedAt;
}
