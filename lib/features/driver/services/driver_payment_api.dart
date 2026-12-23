import 'package:dio/dio.dart';

import '../../../core/api/api_config.dart';
import '../../auth/services/token_store.dart';

/// Calls the backend's driver payment endpoints.
///
/// Every backend reply looks like {success, message, data, timestamp}.
/// When a call fails, a [DriverPaymentApiException] carries the backend's own
/// message (for example "A reminder has already been sent."), so the UI can
/// show it.
///
/// Every endpoint here sits under /api/driver and needs a DRIVER login token.
/// The token is read from [TokenStore] for each call, so a driver who signs
/// out stops being able to read anything.
class DriverPaymentApi {
  DriverPaymentApi({Dio? dio, TokenStore? tokenStore})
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

  /// GET /api/driver/payments/summary?month=YYYY-MM
  Future<DriverMonthSummary> monthSummary(String month) async {
    final data = await _sendForMap(
      (options) => _dio.get<Object?>(
        '/api/driver/payments/summary',
        queryParameters: {'month': month},
        options: options,
      ),
    );
    return DriverMonthSummary.fromJson(data);
  }

  /// GET /api/driver/payments/students?month=YYYY-MM&query=&status=
  ///
  /// [status] is 'PAID', 'DUE' or 'OVERDUE'. A null or empty [query] or
  /// [status] is left out, so the backend returns everything.
  Future<List<DriverStudentRow>> students(
    String month, {
    String? query,
    String? status,
  }) async {
    final rows = await _sendForList(
      (options) => _dio.get<Object?>(
        '/api/driver/payments/students',
        queryParameters: {
          'month': month,
          if (query != null && query.trim().isNotEmpty) 'query': query.trim(),
          if (status != null && status.isNotEmpty) 'status': status,
        },
        options: options,
      ),
    );
    return rows.map(DriverStudentRow.fromJson).toList();
  }

  /// POST /api/driver/payments/students/{invoiceLineId}/reminder
  ///
  /// Returns the backend's message. A second reminder for the same invoice,
  /// or one for an invoice already paid, throws with the backend's message.
  Future<String> sendReminder(int invoiceLineId) => _sendForMessage(
    (options) => _dio.post<Object?>(
      '/api/driver/payments/students/$invoiceLineId/reminder',
      options: options,
    ),
  );

  /// GET /api/driver/payments/settlements?month=YYYY-MM
  Future<DriverSettlementData> settlement(String month) async {
    final data = await _sendForMap(
      (options) => _dio.get<Object?>(
        '/api/driver/payments/settlements',
        queryParameters: {'month': month},
        options: options,
      ),
    );
    return DriverSettlementData.fromJson(data);
  }

  /// GET /api/driver/payments/settlements/history
  Future<List<DriverSettlementData>> settlementHistory() async {
    final rows = await _sendForList(
      (options) => _dio.get<Object?>(
        '/api/driver/payments/settlements/history',
        options: options,
      ),
    );
    return rows.map(DriverSettlementData.fromJson).toList();
  }

  /// GET /api/driver/payments/bank-account
  ///
  /// Throws with "No bank account saved yet." when the driver has not saved
  /// one, which the UI treats as "empty", not as an error.
  Future<DriverBankAccountData> bankAccount() async {
    final data = await _sendForMap(
      (options) => _dio.get<Object?>(
        '/api/driver/payments/bank-account',
        options: options,
      ),
    );
    return DriverBankAccountData.fromJson(data);
  }

  /// PUT /api/driver/payments/bank-account
  ///
  /// The full [accountNumber] is sent once so the backend can keep its last
  /// four digits. The backend never stores or returns the whole number.
  Future<DriverBankAccountData> updateBankAccount({
    required String bankName,
    required String accountHolder,
    required String accountNumber,
    required String branch,
  }) async {
    final data = await _sendForMap(
      (options) => _dio.put<Object?>(
        '/api/driver/payments/bank-account',
        data: {
          'bankName': bankName.trim(),
          'accountHolder': accountHolder.trim(),
          'accountNumber': accountNumber.trim(),
          'branch': branch.trim(),
        },
        options: options,
      ),
    );
    return DriverBankAccountData.fromJson(data);
  }

  /// GET /api/driver/payments/pricing
  Future<DriverPricingData> pricing() async {
    final data = await _sendForMap(
      (options) =>
          _dio.get<Object?>('/api/driver/payments/pricing', options: options),
    );
    return DriverPricingData.fromJson(data);
  }

  /// PUT /api/driver/payments/pricing
  Future<DriverPricingData> updatePricing(num pricePerKm) async {
    final data = await _sendForMap(
      (options) => _dio.put<Object?>(
        '/api/driver/payments/pricing',
        data: {'pricePerKm': pricePerKm},
        options: options,
      ),
    );
    return DriverPricingData.fromJson(data);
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

  /// Runs one call and returns the reply's "message" (empty if it has none).
  Future<String> _sendForMessage(
    Future<Response<Object?>> Function(Options options) call,
  ) async => _messageOf(await _reply(call)) ?? '';

  /// Runs one call with the login token attached and returns the whole
  /// successful reply, or throws a [DriverPaymentApiException].
  Future<Map<String, dynamic>> _reply(
    Future<Response<Object?>> Function(Options options) call,
  ) async {
    final session = await _tokenStore.read();
    if (session == null) {
      throw DriverPaymentApiException('Please sign in again.', statusCode: 401);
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
        throw DriverPaymentApiException(
          'Could not reach the NovaSys server at ${ApiConfig.baseUrl}. '
          'Check that the backend is running.',
        );
      }
      throw DriverPaymentApiException(
        _messageOf(reply.data) ??
            'Request failed (HTTP ${reply.statusCode ?? 'error'}).',
        statusCode: reply.statusCode,
      );
    }

    final body = response.data;
    if (body is! Map<String, dynamic> || body['success'] != true) {
      throw DriverPaymentApiException(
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
class DriverPaymentApiException implements Exception {
  DriverPaymentApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  /// True when the driver simply has nothing saved yet, rather than
  /// something having gone wrong.
  bool get isNotFound => statusCode == 404;

  @override
  String toString() => message;
}

/// The "data" of GET /api/driver/payments/summary.
class DriverMonthSummary {
  const DriverMonthSummary({
    required this.month,
    required this.grossEarnings,
    required this.feePercent,
    required this.feeAmount,
    required this.netAmount,
    required this.paidCount,
    required this.unpaidCount,
    required this.unpaidAmount,
  });

  factory DriverMonthSummary.fromJson(Map<String, dynamic> json) =>
      DriverMonthSummary(
        month: json['month'] as String? ?? '',
        grossEarnings: _money(json['grossEarnings']),
        feePercent: _money(json['feePercent']),
        feeAmount: _money(json['feeAmount']),
        netAmount: _money(json['netAmount']),
        paidCount: (json['paidCount'] as num?)?.toInt() ?? 0,
        unpaidCount: (json['unpaidCount'] as num?)?.toInt() ?? 0,
        unpaidAmount: _money(json['unpaidAmount']),
      );

  /// Looks like "2026-10".
  final String month;
  final double grossEarnings;
  final double feePercent;
  final double feeAmount;
  final double netAmount;
  final int paidCount;
  final int unpaidCount;
  final double unpaidAmount;
}

/// One row of GET /api/driver/payments/students.
class DriverStudentRow {
  const DriverStudentRow({
    required this.invoiceLineId,
    required this.studentName,
    required this.parentName,
    required this.amount,
    required this.distanceKm,
    required this.tripOption,
    required this.dueDate,
    required this.status,
  });

  factory DriverStudentRow.fromJson(Map<String, dynamic> json) =>
      DriverStudentRow(
        invoiceLineId: (json['invoiceLineId'] as num?)?.toInt() ?? 0,
        studentName: json['studentName'] as String? ?? '',
        parentName: json['parentName'] as String? ?? '',
        amount: _money(json['amount']),
        distanceKm: _money(json['distanceKm']),
        tripOption: json['tripOption'] as String? ?? '',
        dueDate: DateTime.tryParse(json['dueDate']?.toString() ?? ''),
        status: json['status'] as String? ?? '',
      );

  final int invoiceLineId;
  final String studentName;
  final String parentName;
  final double amount;
  final double distanceKm;

  /// 'BOTH_TRIPS', 'MORNING' or 'AFTERNOON'.
  final String tripOption;
  final DateTime? dueDate;

  /// 'PAID', 'DUE' or 'OVERDUE'.
  final String status;
}

/// The "data" of the settlement endpoints.
class DriverSettlementData {
  const DriverSettlementData({
    required this.settlementCode,
    required this.settlementMonth,
    required this.settlementDate,
    required this.grossEarnings,
    required this.feePercent,
    required this.feeAmount,
    required this.netAmount,
    required this.paidCount,
    required this.unpaidCount,
    required this.unpaidAmount,
    required this.status,
    required this.note,
    required this.bankName,
    required this.maskedAccount,
    required this.accountHolder,
    required this.branch,
  });

  factory DriverSettlementData.fromJson(Map<String, dynamic> json) =>
      DriverSettlementData(
        settlementCode: json['settlementCode'] as String? ?? '',
        settlementMonth: DateTime.tryParse(
          json['settlementMonth']?.toString() ?? '',
        ),
        settlementDate: DateTime.tryParse(
          json['settlementDate']?.toString() ?? '',
        ),
        grossEarnings: _money(json['grossEarnings']),
        feePercent: _money(json['feePercent']),
        feeAmount: _money(json['feeAmount']),
        netAmount: _money(json['netAmount']),
        paidCount: (json['paidCount'] as num?)?.toInt() ?? 0,
        unpaidCount: (json['unpaidCount'] as num?)?.toInt() ?? 0,
        unpaidAmount: _money(json['unpaidAmount']),
        status: json['status'] as String? ?? '',
        note: json['note'] as String? ?? '',
        bankName: json['bankName'] as String? ?? '',
        maskedAccount: json['maskedAccount'] as String? ?? '',
        accountHolder: json['accountHolder'] as String? ?? '',
        branch: json['branch'] as String? ?? '',
      );

  final String settlementCode;
  final DateTime? settlementMonth;
  final DateTime? settlementDate;
  final double grossEarnings;
  final double feePercent;

  /// The fee and net the BACKEND worked out. The app shows these rather than
  /// calculating 5% itself, so the app and the real payout always agree.
  final double feeAmount;
  final double netAmount;
  final int paidCount;
  final int unpaidCount;
  final double unpaidAmount;

  /// 'DRAFT', 'SCHEDULED', 'PROCESSING', 'PAID' or 'FAILED'.
  final String status;
  final String note;

  /// The account this payout went into, as it stood when the settlement was
  /// built. Empty when the driver had no account on file then. A settlement
  /// past DRAFT keeps the account it really paid into, so a driver changing
  /// banks never rewrites where past money went.
  final String bankName;
  final String maskedAccount;
  final String accountHolder;
  final String branch;
}

/// The "data" of the bank account endpoints.
class DriverBankAccountData {
  const DriverBankAccountData({
    required this.bankName,
    required this.accountHolder,
    required this.maskedAccount,
    required this.branch,
  });

  factory DriverBankAccountData.fromJson(Map<String, dynamic> json) =>
      DriverBankAccountData(
        bankName: json['bankName'] as String? ?? '',
        accountHolder: json['accountHolder'] as String? ?? '',
        maskedAccount: json['maskedAccount'] as String? ?? '',
        branch: json['branch'] as String? ?? '',
      );

  final String bankName;
  final String accountHolder;

  /// Looks like "Bank of Ceylon ••3456". The full number is never sent back.
  final String maskedAccount;
  final String branch;

  /// The last four digits, read off the end of [maskedAccount].
  String get lastFour {
    final digits = RegExp(r'(\d{4})\s*$').firstMatch(maskedAccount);
    return digits?.group(1) ?? '';
  }
}

/// The "data" of the pricing endpoints.
class DriverPricingData {
  const DriverPricingData({required this.pricePerKm});

  factory DriverPricingData.fromJson(Map<String, dynamic> json) =>
      DriverPricingData(pricePerKm: _money(json['pricePerKm']));

  final double pricePerKm;
}

/// Reads a money field, which arrives as a JSON number.
double _money(Object? value) =>
    value is num ? value.toDouble() : double.tryParse('$value') ?? 0;
