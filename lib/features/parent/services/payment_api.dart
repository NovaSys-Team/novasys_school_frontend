import 'package:dio/dio.dart';

import '../../../core/api/api_config.dart';
import '../../auth/services/token_store.dart';

/// Calls the backend's parent payment endpoints.
///
/// Every backend reply looks like {success, message, data, timestamp}.
/// When a call fails, a [PaymentApiException] carries the backend's own
/// message (for example "Invoice not found."), so the UI can show it.
///
/// Every endpoint here sits under /api/parent and needs a PARENT login token.
/// The token is read from [TokenStore] for each call, so a parent who signs
/// out stops being able to read anything.
///
/// Built to match lib/features/driver/services/driver_payment_api.dart: same
/// helpers, same error type, same shape, so the two read as one piece of work.
class PaymentApi {
  PaymentApi({Dio? dio, TokenStore? tokenStore})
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

  final Dio _dio;
  final TokenStore _tokenStore;

  /// GET /api/parent/payments/summary
  ///
  /// How much is owed in total, which invoice to pay next, and when it is due.
  Future<PaymentSummary> summary() async {
    final data = await _sendForMap(
      (options) =>
          _dio.get<Object?>('/api/parent/payments/summary', options: options),
    );
    return PaymentSummary.fromJson(data);
  }

  /// GET /api/parent/payments/invoices
  ///
  /// Every invoice of this parent, newest month first.
  ///
  /// Not in Task 17's list, but the backend has always exposed it and the
  /// screen needs it: [summary] only returns the NEXT UNPAID invoice, so once
  /// a parent has settled everything it returns nothing at all, and the
  /// payments screen would fall back to "No active transport subscription"
  /// instead of "All payments completed". This is how the paid month stays on
  /// screen.
  Future<List<InvoiceData>> invoices() async {
    final rows = await _sendForList(
      (options) =>
          _dio.get<Object?>('/api/parent/payments/invoices', options: options),
    );
    return rows.map(InvoiceData.fromJson).toList();
  }

  /// GET /api/parent/payments/history
  ///
  /// The parent's confirmed payments, newest first. Each one carries a
  /// reference; [receipt] turns a reference into the full details.
  Future<List<PaymentRecord>> history() async {
    final rows = await _sendForList(
      (options) =>
          _dio.get<Object?>('/api/parent/payments/history', options: options),
    );
    return rows.map(PaymentRecord.fromJson).toList();
  }

  /// POST /api/parent/payments/{invoiceId}/pay
  ///
  /// Pays one invoice in full. The amount is never sent: the backend takes it
  /// from the invoice, so the app cannot ask to pay a different figure.
  ///
  /// [simulateFailure] asks the backend for a declined payment. Every payment
  /// is simulated while no real gateway is connected, and this is how the
  /// checkout screen's "simulate a failure" switch is honoured on the server
  /// instead of being faked on the device.
  Future<PaymentRecord> pay(
    int invoiceId,
    String method, {
    bool simulateFailure = false,
  }) async {
    final data = await _sendForMap(
      (options) => _dio.post<Object?>(
        '/api/parent/payments/$invoiceId/pay',
        data: {'method': method, 'simulateFailure': simulateFailure},
        options: options,
      ),
    );
    return PaymentRecord.fromJson(data);
  }

  /// GET /api/parent/payments/receipts/{reference}
  Future<Receipt> receipt(String reference) async {
    final data = await _sendForMap(
      (options) => _dio.get<Object?>(
        '/api/parent/payments/receipts/$reference',
        options: options,
      ),
    );
    return Receipt.fromJson(data);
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
  /// successful reply, or throws a [PaymentApiException].
  Future<Map<String, dynamic>> _reply(
    Future<Response<Object?>> Function(Options options) call,
  ) async {
    final session = await _tokenStore.read();
    if (session == null) {
      throw PaymentApiException('Please sign in again.', statusCode: 401);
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
        throw PaymentApiException(
          'Could not reach the NovaSys server at ${ApiConfig.baseUrl}. '
          'Check that the backend is running.',
        );
      }
      throw PaymentApiException(
        _messageOf(reply.data) ??
            'Request failed (HTTP ${reply.statusCode ?? 'error'}).',
        statusCode: reply.statusCode,
      );
    }

    final body = response.data;
    if (body is! Map<String, dynamic> || body['success'] != true) {
      throw PaymentApiException(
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
class PaymentApiException implements Exception {
  PaymentApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  /// True when the parent simply has nothing there yet, rather than something
  /// having gone wrong.
  bool get isNotFound => statusCode == 404;

  @override
  String toString() => message;
}

/// The "data" of GET /api/parent/payments/summary.
class PaymentSummary {
  const PaymentSummary({
    required this.outstanding,
    required this.currentInvoice,
    required this.nearestDueDate,
  });

  factory PaymentSummary.fromJson(Map<String, dynamic> json) => PaymentSummary(
    outstanding: _money(json['outstanding']),
    currentInvoice: json['currentInvoice'] is Map<String, dynamic>
        ? InvoiceData.fromJson(json['currentInvoice'] as Map<String, dynamic>)
        : null,
    nearestDueDate: DateTime.tryParse(json['nearestDueDate']?.toString() ?? ''),
  );

  final double outstanding;

  /// Null when the parent owes nothing, which is also how "no active
  /// subscription" arrives.
  final InvoiceData? currentInvoice;
  final DateTime? nearestDueDate;
}

/// One month's bill for one parent, with a line per child.
class InvoiceData {
  const InvoiceData({
    required this.id,
    required this.invoiceNo,
    required this.billingMonth,
    required this.totalAmount,
    required this.amountPaid,
    required this.dueDate,
    required this.status,
    required this.lines,
  });

  factory InvoiceData.fromJson(Map<String, dynamic> json) => InvoiceData(
    id: (json['id'] as num?)?.toInt() ?? 0,
    invoiceNo: json['invoiceNo'] as String? ?? '',
    billingMonth: DateTime.tryParse(json['billingMonth']?.toString() ?? ''),
    totalAmount: _money(json['totalAmount']),
    amountPaid: _money(json['amountPaid']),
    dueDate: DateTime.tryParse(json['dueDate']?.toString() ?? ''),
    status: json['status'] as String? ?? '',
    lines: [
      for (final line in (json['lines'] as List? ?? const []))
        if (line is Map<String, dynamic>) InvoiceLineData.fromJson(line),
    ],
  );

  /// The backend's own invoice id. Paying needs it.
  final int id;
  final String invoiceNo;
  final DateTime? billingMonth;
  final double totalAmount;
  final double amountPaid;
  final DateTime? dueDate;

  /// PENDING, PAID, OVERDUE, PARTIAL or FAILED.
  final String status;
  final List<InvoiceLineData> lines;
}

/// One child's line on a parent's invoice.
class InvoiceLineData {
  const InvoiceLineData({
    required this.studentId,
    required this.studentName,
    required this.driverName,
    required this.tripOption,
    required this.distanceKm,
    required this.ratePerKm,
    required this.amount,
  });

  factory InvoiceLineData.fromJson(Map<String, dynamic> json) =>
      InvoiceLineData(
        studentId: (json['studentId'] as num?)?.toInt() ?? 0,
        studentName: json['studentName'] as String? ?? '',
        driverName: json['driverName'] as String? ?? '',
        tripOption: json['tripOption'] as String? ?? '',
        distanceKm: _money(json['distanceKm']),
        ratePerKm: _money(json['ratePerKm']),
        amount: _money(json['amount']),
      );

  final int studentId;
  final String studentName;
  final String driverName;

  /// BOTH_TRIPS, MORNING or AFTERNOON.
  final String tripOption;
  final double distanceKm;
  final double ratePerKm;
  final double amount;
}

/// One payment attempt, as POST .../pay and GET .../history return it.
class PaymentRecord {
  const PaymentRecord({
    required this.reference,
    required this.receiptNumber,
    required this.status,
    required this.method,
    required this.amount,
    required this.paidAt,
    required this.failureReason,
    required this.simulated,
  });

  factory PaymentRecord.fromJson(Map<String, dynamic> json) => PaymentRecord(
    reference: json['reference'] as String? ?? '',
    receiptNumber: json['receiptNumber'] as String? ?? '',
    status: json['status'] as String? ?? '',
    method: json['method'] as String? ?? '',
    amount: _money(json['amount']),
    paidAt: DateTime.tryParse(json['paidAt']?.toString() ?? ''),
    failureReason: json['failureReason'] as String?,
    simulated: json['simulated'] == true,
  );

  final String reference;
  final String receiptNumber;

  /// PROCESSING, CONFIRMED or FAILED.
  final String status;

  /// CARD, BANK or WALLET.
  final String method;
  final double amount;
  final DateTime? paidAt;
  final String? failureReason;

  /// Always true for now: no real money moves.
  final bool simulated;

  bool get isConfirmed => status.toUpperCase() == 'CONFIRMED';
  bool get isFailed => status.toUpperCase() == 'FAILED';
}

/// The "data" of GET /api/parent/payments/receipts/{reference}.
class Receipt {
  const Receipt({
    required this.receiptNumber,
    required this.reference,
    required this.paidAt,
    required this.method,
    required this.amount,
    required this.parentName,
    required this.invoice,
  });

  factory Receipt.fromJson(Map<String, dynamic> json) => Receipt(
    receiptNumber: json['receiptNumber'] as String? ?? '',
    reference: json['reference'] as String? ?? '',
    paidAt: DateTime.tryParse(json['paidAt']?.toString() ?? ''),
    method: json['method'] as String? ?? '',
    amount: _money(json['amount']),
    parentName: json['parentName'] as String? ?? '',
    invoice: json['invoice'] is Map<String, dynamic>
        ? InvoiceData.fromJson(json['invoice'] as Map<String, dynamic>)
        : null,
  );

  final String receiptNumber;
  final String reference;
  final DateTime? paidAt;
  final String method;
  final double amount;
  final String parentName;

  /// The invoice that was paid, with its line per child.
  final InvoiceData? invoice;
}

/// Reads a money field, which arrives as a JSON number.
double _money(Object? value) =>
    value is num ? value.toDouble() : double.tryParse('$value') ?? 0;
