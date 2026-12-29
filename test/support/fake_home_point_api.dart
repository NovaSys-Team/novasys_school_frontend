import 'dart:async';

import 'package:novasys_school_frontend/features/driver/services/home_point_api.dart';

/// A stand-in for the backend in home-point tests.
///
/// Answers like the real `/api/driver/home-point` endpoints without any
/// network: [getHomePoint] returns [stored] (null meaning "not set yet"),
/// and [saveHomePoint] replaces [stored] with the values it was handed
/// and echoes them back the way the backend does on a successful PUT.
///
/// Set [failWith] to make every call throw it, so tests can exercise the
/// controller's error branches. Set [holdSave] to keep a save "in flight"
/// — the method only returns once that completer is completed, letting a
/// test send a second tap while the first is still pending.
class FakeHomePointApi extends HomePointApi {
  /// What the next GET will return. `null` means the driver has not set a
  /// home point yet, so the real backend would answer 404 and the service
  /// turns that into `null`.
  HomePointData? stored;

  /// If non-null, every call throws this exception instead of answering.
  HomePointApiException? failWith;

  /// How many times [saveHomePoint] was called.
  int saveCalls = 0;

  /// The values passed to the last [saveHomePoint] call.
  double? lastSavedLatitude;
  double? lastSavedLongitude;
  String? lastSavedAddress;

  /// If set, [saveHomePoint] waits for this completer before answering.
  /// Lets a test start a save, send a second tap while the first is still
  /// pending, then release the first by completing the completer.
  Completer<void>? holdSave;

  @override
  Future<HomePointData?> getHomePoint(String token) async {
    final error = failWith;
    if (error != null) throw error;
    return stored;
  }

  @override
  Future<HomePointData> saveHomePoint({
    required String token,
    required double latitude,
    required double longitude,
    String? address,
  }) async {
    saveCalls += 1;
    lastSavedLatitude = latitude;
    lastSavedLongitude = longitude;
    lastSavedAddress = address;

    final hold = holdSave;
    if (hold != null) await hold.future;

    final error = failWith;
    if (error != null) throw error;

    final saved = HomePointData(
      latitude: latitude,
      longitude: longitude,
      address: address,
      updatedAt: DateTime.now(),
    );
    stored = saved;
    return saved;
  }
}
