import 'dart:io';

import 'package:dio/dio.dart';

import '../../../core/api/api_config.dart';

/// Calls the backend's driver endpoints: verification, profile, vehicle,
/// pricing, schools and areas.
///
/// Every backend reply looks like {success, message, data, timestamp}. The
/// helpers here peel off the `data` the same way [AuthApi] does for the
/// auth endpoints. On any failure a [DriverApiException] is thrown, with
/// the backend's own message if there was one.
///
/// The JWT login token comes from the auth session (`demoAuth.token`) and
/// is passed in to the service — this file does not read it directly, so
/// the service stays testable with a fake Dio.
class DriverApi {
  DriverApi({Dio? dio})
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

  // ────────────────────────── Verification ──────────────────────────

  /// POST /api/driver/verification/submit.
  /// [vehicleType] is 'SCHOOL_VAN', 'MINI_BUS' or 'BUS'.
  Future<DriverVerificationStatus> submitVerification({
    required String token,
    required String vehicleType,
    required int seatCapacity,
  }) async {
    final data = await _send(
      () => _dio.post<Object?>(
        '/api/driver/verification/submit',
        data: {'vehicleType': vehicleType, 'seatCapacity': seatCapacity},
        options: _auth(token),
      ),
    );
    return DriverVerificationStatus.fromJson(data);
  }

  /// POST /api/driver/verification/documents/{type}.
  /// [type] must be one of 'LICENCE', 'NIC', 'POLICE_CLEARANCE', 'CR_BOOK',
  /// 'VEHICLE_PHOTO'.
  Future<void> uploadVerificationDocument({
    required String token,
    required String type,
    required String filePath,
    String? filename,
  }) async {
    final form = FormData.fromMap({
      'file': await MultipartFile.fromFile(
        filePath,
        filename: filename ?? _basename(filePath),
      ),
    });
    await _send(
      () => _dio.post<Object?>(
        '/api/driver/verification/documents/$type',
        data: form,
        options: _authMultipart(token),
      ),
    );
  }

  /// GET /api/driver/verification/status. Returns `null` when the driver
  /// has not started verification yet (HTTP 404).
  Future<DriverVerificationStatus?> getVerificationStatus(String token) async {
    try {
      final data = await _send(
        () => _dio.get<Object?>(
          '/api/driver/verification/status',
          options: _auth(token),
        ),
      );
      return DriverVerificationStatus.fromJson(data);
    } on DriverApiException catch (error) {
      if (error.statusCode == 404) return null;
      rethrow;
    }
  }

  // ────────────────────────── Profile ───────────────────────────────

  /// GET /api/driver/profile. Returns `null` if the driver has no profile
  /// yet (HTTP 404).
  Future<DriverProfileData?> getProfile(String token) async {
    try {
      final data = await _send(
        () => _dio.get<Object?>('/api/driver/profile', options: _auth(token)),
      );
      return DriverProfileData.fromJson(data);
    } on DriverApiException catch (error) {
      if (error.statusCode == 404) return null;
      rethrow;
    }
  }

  /// PUT /api/driver/profile. The backend returns 403 while verification
  /// is still PENDING — a [DriverApiException] with `statusCode: 403` is
  /// thrown so the caller can show "Wait until approved".
  Future<DriverProfileData> saveProfile({
    required String token,
    required DriverProfileData profile,
  }) async {
    final data = await _send(
      () => _dio.put<Object?>(
        '/api/driver/profile',
        data: profile.toSaveJson(),
        options: _auth(token),
      ),
    );
    return DriverProfileData.fromJson(data);
  }

  /// POST /api/driver/profile/photo. Returns the stored photo URL.
  Future<String> uploadProfilePhoto({
    required String token,
    required String filePath,
    String? filename,
  }) async {
    final form = FormData.fromMap({
      'file': await MultipartFile.fromFile(
        filePath,
        filename: filename ?? _basename(filePath),
      ),
    });
    final data = await _send(
      () => _dio.post<Object?>(
        '/api/driver/profile/photo',
        data: form,
        options: _authMultipart(token),
      ),
    );
    return data['photoUrl'] as String? ?? '';
  }

  // ────────────────────────── Vehicle ───────────────────────────────

  /// GET /api/driver/vehicle. Returns `null` if the driver has not added
  /// a vehicle yet.
  Future<DriverVehicleData?> getVehicle(String token) async {
    try {
      final data = await _send(
        () => _dio.get<Object?>('/api/driver/vehicle', options: _auth(token)),
      );
      return DriverVehicleData.fromJson(data);
    } on DriverApiException catch (error) {
      if (error.statusCode == 404) return null;
      rethrow;
    }
  }

  /// POST /api/driver/vehicle: creates or updates the vehicle.
  Future<DriverVehicleData> saveVehicle({
    required String token,
    required DriverVehicleData vehicle,
  }) async {
    final data = await _send(
      () => _dio.post<Object?>(
        '/api/driver/vehicle',
        data: vehicle.toSaveJson(),
        options: _auth(token),
      ),
    );
    return DriverVehicleData.fromJson(data);
  }

  /// POST /api/driver/vehicle/photos/{label}. [label] must be uppercase
  /// ('FRONT', 'SIDE', 'INSIDE', 'PLATE').
  Future<void> uploadVehiclePhoto({
    required String token,
    required String label,
    required String filePath,
    String? filename,
  }) async {
    final form = FormData.fromMap({
      'file': await MultipartFile.fromFile(
        filePath,
        filename: filename ?? _basename(filePath),
      ),
    });
    await _send(
      () => _dio.post<Object?>(
        '/api/driver/vehicle/photos/$label',
        data: form,
        options: _authMultipart(token),
      ),
    );
  }

  // ────────────────────────── Pricing ───────────────────────────────

  /// GET /api/driver/setup/pricing. `null` if not set yet.
  Future<int?> getPricing(String token) async {
    try {
      final data = await _send(
        () => _dio.get<Object?>(
          '/api/driver/setup/pricing',
          options: _auth(token),
        ),
      );
      return (data['pricePerKm'] as num?)?.toInt();
    } on DriverApiException catch (error) {
      if (error.statusCode == 404) return null;
      rethrow;
    }
  }

  /// PUT /api/driver/setup/pricing (not POST).
  Future<int> savePricing({
    required String token,
    required int pricePerKm,
  }) async {
    final data = await _send(
      () => _dio.put<Object?>(
        '/api/driver/setup/pricing',
        data: {'pricePerKm': pricePerKm},
        options: _auth(token),
      ),
    );
    return (data['pricePerKm'] as num?)?.toInt() ?? pricePerKm;
  }

  // ────────────────────────── Schools ───────────────────────────────

  /// GET /api/driver/setup/schools.
  Future<List<DriverSchoolEntry>> getSchools(String token) async {
    final body = await _reply(
      () =>
          _dio.get<Object?>('/api/driver/setup/schools', options: _auth(token)),
    );
    return _listOf(body, DriverSchoolEntry.fromJson);
  }

  /// POST /api/driver/setup/schools.
  Future<DriverSchoolEntry> addSchool({
    required String token,
    required String schoolName,
    required String arriveAt,
    required String leaveAt,
  }) async {
    final data = await _send(
      () => _dio.post<Object?>(
        '/api/driver/setup/schools',
        data: {
          'schoolName': schoolName,
          'arriveAt': arriveAt,
          'leaveAt': leaveAt,
        },
        options: _auth(token),
      ),
    );
    return DriverSchoolEntry.fromJson(data);
  }

  /// DELETE /api/driver/setup/schools/{id}.
  Future<void> removeSchool({required String token, required int id}) async {
    await _send(
      () => _dio.delete<Object?>(
        '/api/driver/setup/schools/$id',
        options: _auth(token),
      ),
    );
  }

  // ────────────────────────── Areas ─────────────────────────────────

  /// GET /api/driver/setup/areas.
  Future<List<String>> getAreas(String token) async {
    final body = await _reply(
      () => _dio.get<Object?>('/api/driver/setup/areas', options: _auth(token)),
    );
    final data = body['data'];
    if (data is List) {
      return [for (final item in data) item.toString()];
    }
    return const [];
  }

  /// POST /api/driver/setup/areas.
  Future<void> addArea({
    required String token,
    required String areaName,
  }) async {
    await _send(
      () => _dio.post<Object?>(
        '/api/driver/setup/areas',
        data: {'areaName': areaName},
        options: _auth(token),
      ),
    );
  }

  /// DELETE /api/driver/setup/areas/{name}. The name is URL-encoded so
  /// areas such as "Colombo 07" with spaces still match.
  Future<void> removeArea({
    required String token,
    required String areaName,
  }) async {
    await _send(
      () => _dio.delete<Object?>(
        '/api/driver/setup/areas/${Uri.encodeComponent(areaName)}',
        options: _auth(token),
      ),
    );
  }

  // ────────────────────────── Setup status ──────────────────────────

  /// GET /api/driver/setup/status.
  Future<DriverSetupStatus> getSetupStatus(String token) async {
    final data = await _send(
      () =>
          _dio.get<Object?>('/api/driver/setup/status', options: _auth(token)),
    );
    return DriverSetupStatus.fromJson(data);
  }

  /// POST /api/driver/setup/complete: marks the wizard finished.
  Future<DriverSetupStatus> completeSetup(String token) async {
    final data = await _send(
      () => _dio.post<Object?>(
        '/api/driver/setup/complete',
        options: _auth(token),
      ),
    );
    return DriverSetupStatus.fromJson(data);
  }

  // ────────────────────────── Internals ─────────────────────────────

  Options _auth(String token) =>
      Options(headers: {'Authorization': 'Bearer $token'});

  /// Multipart requests must not force JSON as the content type; Dio sets
  /// `multipart/form-data` itself from the [FormData] payload.
  Options _authMultipart(String token) =>
      Options(headers: {'Authorization': 'Bearer $token'}, contentType: null);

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
        throw DriverApiException(
          'Could not reach the NovaSys server at ${ApiConfig.baseUrl}. '
          'Check that the backend is running.',
        );
      }
      throw DriverApiException(
        _messageOf(reply.data) ??
            'Request failed (HTTP ${reply.statusCode ?? 'error'}).',
        statusCode: reply.statusCode,
      );
    }

    final body = response.data;
    if (body is! Map<String, dynamic> || body['success'] != true) {
      throw DriverApiException(
        _messageOf(body) ?? 'The server sent an unexpected reply.',
        statusCode: response.statusCode,
      );
    }
    return body;
  }

  static List<T> _listOf<T>(
    Map<String, dynamic> body,
    T Function(Map<String, dynamic>) from,
  ) {
    final data = body['data'];
    if (data is! List) return const [];
    return [
      for (final item in data)
        if (item is Map<String, dynamic>) from(item),
    ];
  }

  static String? _messageOf(Object? body) {
    if (body is Map && body['message'] is String) {
      final message = (body['message'] as String).trim();
      if (message.isNotEmpty) return message;
    }
    return null;
  }

  static String _basename(String path) {
    final slash = path.lastIndexOf(Platform.pathSeparator);
    final alt = path.lastIndexOf('/');
    final i = slash > alt ? slash : alt;
    return i < 0 ? path : path.substring(i + 1);
  }
}

/// A failed backend call. [message] is safe to show to the user.
class DriverApiException implements Exception {
  DriverApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

// ────────────────────────── Data classes ────────────────────────────

/// GET /api/driver/verification/status and the reply of /submit.
class DriverVerificationStatus {
  const DriverVerificationStatus({
    required this.driverId,
    required this.verificationStatus,
    required this.vehicleType,
    required this.seatCapacity,
    required this.documents,
    this.reviewNote,
    this.reviewedBy,
    this.submittedAt,
    this.reviewedAt,
  });

  factory DriverVerificationStatus.fromJson(Map<String, dynamic> json) {
    final docs = json['documents'];
    return DriverVerificationStatus(
      driverId: (json['driverId'] as num?)?.toInt() ?? 0,
      verificationStatus: json['verificationStatus'] as String? ?? '',
      vehicleType: json['vehicleType'] as String? ?? '',
      seatCapacity: (json['seatCapacity'] as num?)?.toInt() ?? 0,
      documents: [
        if (docs is List)
          for (final item in docs)
            if (item is Map<String, dynamic>)
              DriverDocumentStatus.fromJson(item),
      ],
      reviewNote: json['reviewNote'] as String?,
      reviewedBy: json['reviewedBy'] as String?,
      submittedAt: DateTime.tryParse(json['submittedAt']?.toString() ?? ''),
      reviewedAt: DateTime.tryParse(json['reviewedAt']?.toString() ?? ''),
    );
  }

  final int driverId;
  final String verificationStatus;
  final String vehicleType;
  final int seatCapacity;
  final List<DriverDocumentStatus> documents;
  final String? reviewNote;
  final String? reviewedBy;
  final DateTime? submittedAt;
  final DateTime? reviewedAt;
}

class DriverDocumentStatus {
  const DriverDocumentStatus({
    required this.documentType,
    required this.documentStatus,
    this.rejectionNote,
    this.originalFileName,
    this.uploadedAt,
  });

  factory DriverDocumentStatus.fromJson(Map<String, dynamic> json) =>
      DriverDocumentStatus(
        documentType: json['documentType'] as String? ?? '',
        documentStatus: json['documentStatus'] as String? ?? '',
        rejectionNote: json['rejectionNote'] as String?,
        originalFileName: json['originalFileName'] as String?,
        uploadedAt: DateTime.tryParse(json['uploadedAt']?.toString() ?? ''),
      );

  final String documentType;
  final String documentStatus;
  final String? rejectionNote;
  final String? originalFileName;
  final DateTime? uploadedAt;
}

/// Shared shape of GET and PUT /api/driver/profile.
class DriverProfileData {
  const DriverProfileData({
    this.driverId,
    this.firstName,
    this.lastName,
    this.phone,
    this.email,
    this.nic,
    this.licenseNo,
    this.address,
    this.bankName,
    this.bankBranch,
    this.accountNumber,
    this.accountHolder,
    this.photoUrl,
    this.profileCompleted = false,
    this.setupCompleted = false,
    this.verificationStatus,
  });

  factory DriverProfileData.fromJson(Map<String, dynamic> json) =>
      DriverProfileData(
        driverId: (json['driverId'] as num?)?.toInt(),
        firstName: json['firstName'] as String?,
        lastName: json['lastName'] as String?,
        phone: json['phone'] as String?,
        email: json['email'] as String?,
        nic: json['nic'] as String?,
        licenseNo: json['licenseNo'] as String?,
        address: json['address'] as String?,
        bankName: json['bankName'] as String?,
        bankBranch: json['bankBranch'] as String?,
        accountNumber: json['accountNumber'] as String?,
        accountHolder: json['accountHolder'] as String?,
        photoUrl: json['photoUrl'] as String?,
        profileCompleted: json['profileCompleted'] as bool? ?? false,
        setupCompleted: json['setupCompleted'] as bool? ?? false,
        verificationStatus: json['verificationStatus'] as String?,
      );

  final int? driverId;
  final String? firstName;
  final String? lastName;
  final String? phone;
  final String? email;
  final String? nic;
  final String? licenseNo;
  final String? address;
  final String? bankName;
  final String? bankBranch;
  final String? accountNumber;
  final String? accountHolder;
  final String? photoUrl;
  final bool profileCompleted;
  final bool setupCompleted;
  final String? verificationStatus;

  /// Only the writable fields, in the shape PUT /api/driver/profile wants.
  Map<String, dynamic> toSaveJson() => {
    'firstName': firstName ?? '',
    'lastName': lastName ?? '',
    'phone': phone ?? '',
    'nic': nic ?? '',
    'licenseNo': licenseNo ?? '',
    'address': address ?? '',
    'bankName': bankName ?? '',
    'bankBranch': bankBranch ?? '',
    'accountNumber': accountNumber ?? '',
    'accountHolder': accountHolder ?? '',
  };
}

/// Shared shape of GET and POST /api/driver/vehicle.
class DriverVehicleData {
  const DriverVehicleData({
    this.vehicleId,
    this.make,
    this.model,
    this.year,
    this.plateNumber,
    this.color,
    this.seatCapacity = 0,
    this.availableSeats,
    this.vehicleType,
    this.acAvailable = false,
    this.femaleAttendant = false,
    this.photos = const [],
  });

  factory DriverVehicleData.fromJson(Map<String, dynamic> json) {
    final photos = json['photos'];
    return DriverVehicleData(
      vehicleId: (json['vehicleId'] as num?)?.toInt(),
      make: json['make'] as String?,
      model: json['model'] as String?,
      year: json['year']?.toString(),
      plateNumber: json['plateNumber'] as String?,
      color: json['color'] as String?,
      seatCapacity: (json['seatCapacity'] as num?)?.toInt() ?? 0,
      availableSeats: (json['availableSeats'] as num?)?.toInt(),
      vehicleType: json['vehicleType'] as String?,
      acAvailable: json['acAvailable'] as bool? ?? false,
      femaleAttendant: json['femaleAttendant'] as bool? ?? false,
      photos: [
        if (photos is List)
          for (final item in photos)
            if (item is Map<String, dynamic>) DriverVehiclePhoto.fromJson(item),
      ],
    );
  }

  final int? vehicleId;
  final String? make;
  final String? model;
  final String? year;
  final String? plateNumber;
  final String? color;
  final int seatCapacity;
  final int? availableSeats;
  final String? vehicleType;
  final bool acAvailable;
  final bool femaleAttendant;
  final List<DriverVehiclePhoto> photos;

  Map<String, dynamic> toSaveJson() => {
    'make': make ?? '',
    'model': model ?? '',
    'year': year ?? '',
    'plateNumber': plateNumber ?? '',
    'seatCapacity': seatCapacity,
    'acAvailable': acAvailable,
    'femaleAttendant': femaleAttendant,
    'color': color ?? '',
  };
}

class DriverVehiclePhoto {
  const DriverVehiclePhoto({
    required this.label,
    required this.storedPath,
    this.uploadedAt,
  });

  factory DriverVehiclePhoto.fromJson(Map<String, dynamic> json) =>
      DriverVehiclePhoto(
        label: json['label'] as String? ?? '',
        storedPath: json['storedPath'] as String? ?? '',
        uploadedAt: DateTime.tryParse(json['uploadedAt']?.toString() ?? ''),
      );

  final String label;
  final String storedPath;
  final DateTime? uploadedAt;
}

class DriverSchoolEntry {
  const DriverSchoolEntry({
    required this.id,
    required this.schoolName,
    required this.arriveAt,
    required this.leaveAt,
  });

  factory DriverSchoolEntry.fromJson(Map<String, dynamic> json) =>
      DriverSchoolEntry(
        id: (json['id'] as num?)?.toInt() ?? 0,
        schoolName: json['schoolName'] as String? ?? '',
        arriveAt: json['arriveAt'] as String? ?? '',
        leaveAt: json['leaveAt'] as String? ?? '',
      );

  final int id;
  final String schoolName;
  final String arriveAt;
  final String leaveAt;
}

class DriverSetupStatus {
  const DriverSetupStatus({
    required this.profileCompleted,
    required this.vehicleCompleted,
    required this.pricingCompleted,
    required this.schoolsCompleted,
    required this.areasCompleted,
    required this.setupCompleted,
  });

  factory DriverSetupStatus.fromJson(Map<String, dynamic> json) =>
      DriverSetupStatus(
        profileCompleted: json['profileCompleted'] as bool? ?? false,
        vehicleCompleted: json['vehicleCompleted'] as bool? ?? false,
        pricingCompleted: json['pricingCompleted'] as bool? ?? false,
        schoolsCompleted: json['schoolsCompleted'] as bool? ?? false,
        areasCompleted: json['areasCompleted'] as bool? ?? false,
        setupCompleted: json['setupCompleted'] as bool? ?? false,
      );

  final bool profileCompleted;
  final bool vehicleCompleted;
  final bool pricingCompleted;
  final bool schoolsCompleted;
  final bool areasCompleted;
  final bool setupCompleted;

  /// True when every step is done, regardless of what the backend says
  /// about [setupCompleted]. Useful for UI that needs to know "can I
  /// mark complete now?".
  bool get allStepsDone =>
      profileCompleted &&
      vehicleCompleted &&
      pricingCompleted &&
      schoolsCompleted &&
      areasCompleted;
}
