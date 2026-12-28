import 'package:dio/dio.dart';

import '../../../core/api/api_config.dart';
import '../../auth/services/token_store.dart';
import '../../parent/services/support_api.dart'
    show NewTicket, TicketData, TicketMessageData;

export '../../parent/services/support_api.dart'
    show NewTicket, TicketData, TicketMessageData;

/// Calls the backend's driver support endpoints - complaints, service
/// requests, and payment or payout problems.
///
/// Every backend reply looks like {success, message, data, timestamp}.
/// When a call fails, a [DriverSupportApiException] carries the backend's own
/// message (for example "Topic is required on a driver ticket."), so the UI can
/// show it.
///
/// Every endpoint here sits under /api/driver and needs a DRIVER login token.
/// The token is read from [TokenStore] for each call, so a driver who signs
/// out stops being able to read anything.
///
/// Built to match lib/features/driver/services/driver_payment_api.dart: same
/// helpers, same error type, same shape.
///
/// The request and reply classes are NOT written again here. One backend table
/// and one pair of DTOs serve both apps, so [TicketData], [TicketMessageData]
/// and [NewTicket] come from the parent support client and are re-exported, the
/// way `driver_support.dart` already re-exports the shared `TicketStatus`. Two
/// identical copies would only drift apart. What differs per role - the login
/// token, the path and the error type - is here.
class DriverSupportApi {
  DriverSupportApi({Dio? dio, TokenStore? tokenStore})
    : _tokenStore = tokenStore ?? TokenStore(),
      _dio =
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

  static const _path = '/api/driver/support/tickets';

  final Dio _dio;
  final TokenStore _tokenStore;

  /// GET /api/driver/support/tickets
  ///
  /// Every ticket this driver raised, newest first, each with its whole
  /// timeline already attached.
  Future<List<TicketData>> tickets() async {
    final rows = await _sendForList(
      (options) => _dio.get<Object?>(_path, options: options),
    );
    return rows.map(TicketData.fromJson).toList();
  }

  /// GET /api/driver/support/tickets/{id}
  ///
  /// Somebody else's ticket answers 404, exactly as one that does not exist,
  /// so this never confirms that an id is real.
  Future<TicketData> ticket(int id) async {
    final data = await _sendForMap(
      (options) => _dio.get<Object?>('$_path/$id', options: options),
    );
    return TicketData.fromJson(data);
  }

  /// POST /api/driver/support/tickets
  ///
  /// The driver is never sent: the backend takes it from the login token. The
  /// reply already carries the ticket number (DS-0042) and the opening
  /// "Submitted successfully" line.
  Future<TicketData> open(NewTicket ticket) async {
    final data = await _sendForMap(
      (options) =>
          _dio.post<Object?>(_path, data: ticket.toJson(), options: options),
    );
    return TicketData.fromJson(data);
  }

  /// POST /api/driver/support/tickets/{id}/messages
  ///
  /// One more line on a ticket this driver already owns. An ordinary message
  /// does not change the ticket's status - only an admin can do that.
  Future<TicketMessageData> addMessage(int id, String text) async {
    final data = await _sendForMap(
      (options) => _dio.post<Object?>(
        '$_path/$id/messages',
        data: {'text': text.trim()},
        options: options,
      ),
    );
    return TicketMessageData.fromJson(data);
  }

  /// Runs one call and returns the reply's "data" object.
  Future<Map<String, dynamic>> _sendForMap(
    Future<Response<Object?>> Function(Options options) call,
  ) async {
    final data = (await _reply(call))['data'];
    return data is Map<String, dynamic> ? data : const {};
  }

  /// Runs one call and returns the reply's "data" list.
  Future<List<Map<String, dynamic>>> _sendForList(
    Future<Response<Object?>> Function(Options options) call,
  ) async {
    final data = (await _reply(call))['data'];
    if (data is! List) return const [];
    return [
      for (final row in data)
        if (row is Map<String, dynamic>) row,
    ];
  }

  /// Runs one call with the login token attached and returns the whole
  /// successful reply, or throws a [DriverSupportApiException].
  Future<Map<String, dynamic>> _reply(
    Future<Response<Object?>> Function(Options options) call,
  ) async {
    final session = await _tokenStore.read();
    if (session == null) {
      throw DriverSupportApiException('Please sign in again.', statusCode: 401);
    }

    final Response<Object?> response;
    try {
      response = await call(
        Options(headers: {'Authorization': 'Bearer ${session.token}'}),
      );
    } on DioException catch (error) {
      final reply = error.response;
      if (reply == null) {
        // No reply at all: backend not running, wrong address, or the
        // browser blocked the call (CORS).
        throw DriverSupportApiException(
          'Could not reach the NovaSys server at ${ApiConfig.baseUrl}. '
          'Check that the backend is running.',
        );
      }
      throw DriverSupportApiException(
        _messageOf(reply.data) ??
            'Request failed (HTTP ${reply.statusCode ?? 'error'}).',
        statusCode: reply.statusCode,
      );
    }

    final body = response.data;
    if (body is! Map<String, dynamic> || body['success'] != true) {
      throw DriverSupportApiException(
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

/// A failed backend call. [message] is safe to show to the user.
class DriverSupportApiException implements Exception {
  DriverSupportApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  /// True when the ticket is not there, rather than something having gone
  /// wrong. The backend also answers this for somebody else's ticket.
  bool get isNotFound => statusCode == 404;

  @override
  String toString() => message;
}
