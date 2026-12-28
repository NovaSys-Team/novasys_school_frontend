import 'package:dio/dio.dart';

import '../../../core/api/api_config.dart';
import '../../auth/services/token_store.dart';

/// Calls the backend's parent support endpoints - complaints, service
/// requests and payment problems.
///
/// Every backend reply looks like {success, message, data, timestamp}.
/// When a call fails, a [SupportApiException] carries the backend's own
/// message (for example "That child was not found."), so the UI can show it.
///
/// Every endpoint here sits under /api/parent and needs a PARENT login token.
/// The token is read from [TokenStore] for each call, so a parent who signs
/// out stops being able to read anything.
///
/// Built to match lib/features/parent/services/payment_api.dart: same helpers,
/// same error type, same shape, so the two read as one piece of work.
class SupportApi {
  SupportApi({Dio? dio, TokenStore? tokenStore})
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

  static const _path = '/api/parent/support/tickets';

  final Dio _dio;
  final TokenStore _tokenStore;

  /// GET /api/parent/support/tickets
  ///
  /// Every ticket this parent raised, newest first, each with its whole
  /// timeline already attached.
  Future<List<TicketData>> tickets() async {
    final rows = await _sendForList(
      (options) => _dio.get<Object?>(_path, options: options),
    );
    return rows.map(TicketData.fromJson).toList();
  }

  /// GET /api/parent/support/tickets/{id}
  ///
  /// Another parent's ticket answers 404, exactly as one that does not exist,
  /// so this never confirms that an id is real.
  Future<TicketData> ticket(int id) async {
    final data = await _sendForMap(
      (options) => _dio.get<Object?>('$_path/$id', options: options),
    );
    return TicketData.fromJson(data);
  }

  /// POST /api/parent/support/tickets
  ///
  /// The parent is never sent: the backend takes it from the login token, so
  /// the app cannot raise a ticket as somebody else. The reply already carries
  /// the ticket number and the opening "Submitted successfully" line.
  Future<TicketData> open(NewTicket ticket) async {
    final data = await _sendForMap(
      (options) =>
          _dio.post<Object?>(_path, data: ticket.toJson(), options: options),
    );
    return TicketData.fromJson(data);
  }

  /// POST /api/parent/support/tickets/{id}/messages
  ///
  /// One more line on a ticket this parent already owns. An ordinary message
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
  /// successful reply, or throws a [SupportApiException].
  Future<Map<String, dynamic>> _reply(
    Future<Response<Object?>> Function(Options options) call,
  ) async {
    final session = await _tokenStore.read();
    if (session == null) {
      throw SupportApiException('Please sign in again.', statusCode: 401);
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
        throw SupportApiException(
          'Could not reach the NovaSys server at ${ApiConfig.baseUrl}. '
          'Check that the backend is running.',
        );
      }
      throw SupportApiException(
        _messageOf(reply.data) ??
            'Request failed (HTTP ${reply.statusCode ?? 'error'}).',
        statusCode: reply.statusCode,
      );
    }

    final body = response.data;
    if (body is! Map<String, dynamic> || body['success'] != true) {
      throw SupportApiException(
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
class SupportApiException implements Exception {
  SupportApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  /// True when the ticket is not there, rather than something having gone
  /// wrong. The backend also answers this for another person's ticket.
  bool get isNotFound => statusCode == 404;

  @override
  String toString() => message;
}

/// What POST /support/tickets sends.
///
/// One shape serves both apps, exactly like the backend's single
/// `CreateTicketRequest`: a parent sends [category], [studentId] and may send
/// [serviceType] with [reason]; a driver sends [topic]. A field that belongs to
/// the other role is REFUSED by the backend rather than ignored, so the
/// controllers only ever fill in their own.
///
/// The codes are the backend's own enum names, uppercase, so this class stays a
/// thin mirror of the JSON. Turning a Dart enum into its code is the
/// controller's job, the same way PaymentApi.pay takes 'CARD'.
class NewTicket {
  const NewTicket({
    required this.kind,
    required this.subject,
    required this.description,
    this.category,
    this.topic,
    this.studentId,
    this.serviceType,
    this.reason,
    this.reference,
    this.attachmentName,
  });

  /// COMPLAINT, SERVICE_REQUEST, PAYMENT_ISSUE or PAYOUT_ISSUE. A parent
  /// cannot raise PAYOUT_ISSUE: a payout is money NovaSys pays a driver.
  final String kind;

  final String subject;
  final String description;

  /// Parent only. PAYMENT, DRIVER, PICKUP, ACCOUNT, COMPLAINT or OTHER.
  final String? category;

  /// Driver only. PAYMENTS, PAYOUTS, FITNESS_CERTIFICATE, ROUTE, ABSENCE or
  /// OTHER.
  final String? topic;

  /// Parent only, and only ever their own child.
  final int? studentId;

  /// PICKUP, TIME or DRIVER. When it is set a [reason] is required too.
  final String? serviceType;

  final String? reason;
  final String? reference;
  final String? attachmentName;

  /// Only the fields that have a value are sent, so the backend sees a field
  /// as "not given" rather than as an empty string.
  Map<String, Object?> toJson() => {
    'kind': kind,
    'subject': subject.trim(),
    'description': description.trim(),
    if (category != null) 'category': category,
    if (topic != null) 'topic': topic,
    if (studentId != null) 'studentId': studentId,
    if (serviceType != null) 'serviceType': serviceType,
    if ((reason ?? '').trim().isNotEmpty) 'reason': reason!.trim(),
    if ((reference ?? '').trim().isNotEmpty) 'reference': reference!.trim(),
    if ((attachmentName ?? '').trim().isNotEmpty)
      'attachmentName': attachmentName!.trim(),
  };
}

/// One ticket with its whole timeline, as the support endpoints return it.
///
/// The role-specific fields are simply null for the other role, because one
/// backend table and one DTO serve parents and drivers alike.
class TicketData {
  const TicketData({
    required this.id,
    required this.ticketNo,
    required this.raisedByRole,
    required this.kind,
    required this.category,
    required this.topic,
    required this.studentId,
    required this.studentName,
    required this.serviceType,
    required this.reason,
    required this.subject,
    required this.description,
    required this.reference,
    required this.attachmentName,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    required this.updates,
  });

  factory TicketData.fromJson(Map<String, dynamic> json) => TicketData(
    id: (json['id'] as num?)?.toInt() ?? 0,
    ticketNo: json['ticketNo'] as String? ?? '',
    raisedByRole: json['raisedByRole'] as String? ?? '',
    kind: json['kind'] as String? ?? '',
    category: _text(json['category']),
    topic: _text(json['topic']),
    studentId: (json['studentId'] as num?)?.toInt(),
    studentName: _text(json['studentName']),
    serviceType: _text(json['serviceType']),
    reason: _text(json['reason']),
    subject: json['subject'] as String? ?? '',
    description: json['description'] as String? ?? '',
    reference: _text(json['reference']),
    attachmentName: _text(json['attachmentName']),
    status: json['status'] as String? ?? '',
    createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? ''),
    updatedAt: DateTime.tryParse(json['updatedAt']?.toString() ?? ''),
    updates: [
      for (final row in (json['updates'] as List? ?? const []))
        if (row is Map<String, dynamic>) TicketMessageData.fromJson(row),
    ],
  );

  /// The backend's own row id. Adding a message needs it; the screens show
  /// [ticketNo] instead.
  final int id;

  /// T-0042 for a parent ticket, DS-0042 for a driver's.
  final String ticketNo;

  /// PARENT or DRIVER: which app the ticket came from.
  final String raisedByRole;

  /// COMPLAINT, SERVICE_REQUEST, PAYMENT_ISSUE or PAYOUT_ISSUE.
  final String kind;

  /// Parent tickets only.
  final String? category;

  /// Driver tickets only.
  final String? topic;

  final int? studentId;
  final String? studentName;
  final String? serviceType;
  final String? reason;
  final String subject;
  final String description;
  final String? reference;
  final String? attachmentName;

  /// PENDING, IN_PROGRESS, RESOLVED, APPROVED or REJECTED. This column is the
  /// source of truth, and it agrees with the last message that carries one.
  final String status;

  final DateTime? createdAt;
  final DateTime? updatedAt;

  /// The timeline, oldest first. Never empty: every new ticket is created with
  /// one opening SYSTEM message.
  final List<TicketMessageData> updates;
}

/// One line of a ticket's timeline.
class TicketMessageData {
  const TicketMessageData({
    required this.id,
    required this.senderRole,
    required this.senderName,
    required this.text,
    required this.status,
    required this.sentAt,
  });

  factory TicketMessageData.fromJson(Map<String, dynamic> json) =>
      TicketMessageData(
        id: (json['id'] as num?)?.toInt() ?? 0,
        senderRole: json['senderRole'] as String? ?? '',
        senderName: _text(json['senderName']),
        text: json['text'] as String? ?? '',
        status: _text(json['status']),
        sentAt: DateTime.tryParse(json['sentAt']?.toString() ?? ''),
      );

  final int id;

  /// PARENT, DRIVER, ADMIN or SYSTEM.
  final String senderRole;

  /// The admin's or the owner's name. Null on a SYSTEM line.
  final String? senderName;

  final String text;

  /// Filled in ONLY when this message is what changed the ticket's status. An
  /// ordinary reply leaves it null, which is why the app carries the previous
  /// status forward.
  final String? status;

  final DateTime? sentAt;

  /// True when an admin wrote this line.
  bool get fromAdmin => senderRole.toUpperCase() == 'ADMIN';
}

/// Reads an optional string, turning a blank one into nothing.
String? _text(Object? value) {
  if (value is! String) return null;
  final text = value.trim();
  return text.isEmpty ? null : text;
}
