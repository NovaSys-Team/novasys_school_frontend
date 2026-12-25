import 'package:dio/dio.dart';

import '../../../core/api/api_config.dart';
import '../../auth/services/token_store.dart';

/// Calls the backend's parent student endpoints - the parent's own children.
///
/// Every backend reply looks like {success, message, data, timestamp}.
/// When a call fails, a [StudentApiException] carries the backend's own
/// message (for example "That child was not found."), so the UI can show it.
///
/// Every endpoint here sits under /api/parent and needs a PARENT login token.
/// The token is read from [TokenStore] for each call, so a parent who signs
/// out stops being able to read anything.
///
/// Built to match lib/features/parent/services/payment_api.dart: same helpers,
/// same error type, same shape, so the two read as one piece of work.
class StudentApi {
  StudentApi({Dio? dio, TokenStore? tokenStore})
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

  static const _path = '/api/parent/students';

  final Dio _dio;
  final TokenStore _tokenStore;

  /// GET /api/parent/students
  ///
  /// Every child of this parent that is still on the service. A child the
  /// parent has removed is not returned at all.
  Future<List<Child>> children() async {
    final rows = await _sendForList(
      (options) => _dio.get<Object?>(_path, options: options),
    );
    return rows.map(Child.fromJson).toList();
  }

  /// GET /api/parent/students/{id}
  ///
  /// A child that belongs to another parent answers 404, exactly as one that
  /// does not exist, so this never confirms that an id is real.
  Future<Child> child(int id) async {
    final data = await _sendForMap(
      (options) => _dio.get<Object?>('$_path/$id', options: options),
    );
    return Child.fromJson(data);
  }

  /// POST /api/parent/students
  ///
  /// The parent is never sent: the backend takes it from the login token, so
  /// the app cannot add a child to somebody else.
  Future<Child> add(ChildDetails details) async {
    final data = await _sendForMap(
      (options) =>
          _dio.post<Object?>(_path, data: details.toJson(), options: options),
    );
    return Child.fromJson(data);
  }

  /// PUT /api/parent/students/{id}
  Future<Child> edit(int id, ChildDetails details) async {
    final data = await _sendForMap(
      (options) => _dio.put<Object?>(
        '$_path/$id',
        data: details.toJson(),
        options: options,
      ),
    );
    return Child.fromJson(data);
  }

  /// DELETE /api/parent/students/{id}
  ///
  /// The backend keeps the row and only marks it inactive, because routes and
  /// past invoices still point at it. The child simply stops being returned
  /// by [children].
  Future<void> remove(int id) async {
    await _reply((options) => _dio.delete<Object?>('$_path/$id', options: options));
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
  /// successful reply, or throws a [StudentApiException].
  Future<Map<String, dynamic>> _reply(
    Future<Response<Object?>> Function(Options options) call,
  ) async {
    final session = await _tokenStore.read();
    if (session == null) {
      throw StudentApiException('Please sign in again.', statusCode: 401);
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
        throw StudentApiException(
          'Could not reach the NovaSys server at ${ApiConfig.baseUrl}. '
          'Check that the backend is running.',
        );
      }
      throw StudentApiException(
        _messageOf(reply.data) ??
            'Request failed (HTTP ${reply.statusCode ?? 'error'}).',
        statusCode: reply.statusCode,
      );
    }

    final body = response.data;
    if (body is! Map<String, dynamic> || body['success'] != true) {
      throw StudentApiException(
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
class StudentApiException implements Exception {
  StudentApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  /// True when the child is not there, rather than something having gone
  /// wrong. The backend also answers this for another parent's child.
  bool get isNotFound => statusCode == 404;

  @override
  String toString() => message;
}

/// One child, as GET /api/parent/students returns it.
class Child {
  const Child({
    required this.id,
    required this.fullName,
    required this.school,
    required this.grade,
    required this.pickupAddress,
    required this.pickupLatitude,
    required this.pickupLongitude,
    required this.dropoffAddress,
    required this.dropoffLatitude,
    required this.dropoffLongitude,
    required this.healthNote,
    required this.active,
    required this.createdAt,
  });

  factory Child.fromJson(Map<String, dynamic> json) => Child(
    id: (json['id'] as num?)?.toInt() ?? 0,
    fullName: json['fullName'] as String? ?? '',
    school: json['school'] as String? ?? '',
    grade: (json['grade'] as num?)?.toInt(),
    pickupAddress: json['pickupAddress'] as String? ?? '',
    pickupLatitude: _coordinate(json['pickupLatitude']),
    pickupLongitude: _coordinate(json['pickupLongitude']),
    dropoffAddress: json['dropoffAddress'] as String? ?? '',
    dropoffLatitude: _coordinate(json['dropoffLatitude']),
    dropoffLongitude: _coordinate(json['dropoffLongitude']),
    healthNote: _text(json['healthNote']),
    active: json['active'] != false,
    createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? ''),
  );

  final int id;
  final String fullName;
  final String school;

  /// 1 to 13. Null only if the stored value is not a plain number, which this
  /// app never writes.
  final int? grade;

  final String pickupAddress;
  final double pickupLatitude;
  final double pickupLongitude;
  final String dropoffAddress;
  final double dropoffLatitude;
  final double dropoffLongitude;

  /// Allergies, medication, anything a driver should know. Null when none.
  final String? healthNote;

  /// False once the parent removes the child. The list never carries those.
  final bool active;

  final DateTime? createdAt;

  /// True when there is something a driver needs to know.
  bool get hasHealthNote => (healthNote ?? '').trim().isNotEmpty;

  /// "Grade 5", or just the school when the grade is unreadable.
  String get gradeLabel => grade == null ? '' : 'Grade $grade';

  /// The first letter, for the avatar.
  String get initial =>
      fullName.trim().isEmpty ? '?' : fullName.trim()[0].toUpperCase();

  /// The details of this child, ready to put back on an edit form.
  ChildDetails get details => ChildDetails(
    fullName: fullName,
    school: school,
    grade: grade ?? 1,
    pickupAddress: pickupAddress,
    pickupLatitude: pickupLatitude,
    pickupLongitude: pickupLongitude,
    dropoffAddress: dropoffAddress,
    dropoffLatitude: dropoffLatitude,
    dropoffLongitude: dropoffLongitude,
    healthNote: healthNote,
  );
}

/// What POST and PUT /api/parent/students send.
///
/// The grade goes as a NUMBER 1 to 13. The backend stores it as the bare
/// digits, so "Grade 5" is never written anywhere.
class ChildDetails {
  const ChildDetails({
    required this.fullName,
    required this.school,
    required this.grade,
    required this.pickupAddress,
    required this.pickupLatitude,
    required this.pickupLongitude,
    required this.dropoffAddress,
    required this.dropoffLatitude,
    required this.dropoffLongitude,
    this.healthNote,
  });

  final String fullName;
  final String school;
  final int grade;
  final String pickupAddress;
  final double pickupLatitude;
  final double pickupLongitude;
  final String dropoffAddress;
  final double dropoffLatitude;
  final double dropoffLongitude;
  final String? healthNote;

  Map<String, Object?> toJson() => {
    'fullName': fullName.trim(),
    'school': school.trim(),
    'grade': grade,
    'pickupAddress': pickupAddress.trim(),
    'pickupLatitude': pickupLatitude,
    'pickupLongitude': pickupLongitude,
    'dropoffAddress': dropoffAddress.trim(),
    'dropoffLatitude': dropoffLatitude,
    'dropoffLongitude': dropoffLongitude,
    // Left out entirely when there is no note, rather than sent as "".
    if ((healthNote ?? '').trim().isNotEmpty) 'healthNote': healthNote!.trim(),
  };
}

/// Reads a coordinate, which arrives as a JSON number.
double _coordinate(Object? value) =>
    value is num ? value.toDouble() : double.tryParse('$value') ?? 0;

/// Reads an optional string, turning a blank one into nothing.
String? _text(Object? value) {
  if (value is! String) return null;
  final text = value.trim();
  return text.isEmpty ? null : text;
}
