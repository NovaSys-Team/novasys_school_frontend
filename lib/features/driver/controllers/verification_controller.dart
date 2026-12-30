import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';

import '../../auth/controllers/demo_auth_controller.dart';
import '../models/verification.dart';
import '../services/driver_api.dart';

/// Drives the D01 "Verify documents" flow by calling the backend
/// [DriverApi]. The controller still holds all state the UI binds to
/// ([status], [docs], [vehicleType], [seatCapacity], [adminReview],
/// [loading], [error]) — screens call [fetchStatus] on open and the
/// `upload*` / [submit] methods when the driver taps.
class VerificationController extends ChangeNotifier {
  VerificationController({DriverApi? api, String? Function()? tokenProvider})
    : _api = api ?? DriverApi(),
      _tokenProvider = tokenProvider ?? (() => demoAuth.token);

  final DriverApi _api;
  final String? Function() _tokenProvider;

  /// Wired for the five fixed document rows the screen renders. [apiType]
  /// is the backend's enum value, used with POST /verification/documents.
  final List<RequiredDocument> _docs = [
    const RequiredDocument(
      id: 'licence',
      name: 'Driving licence',
      meta: 'Front and back photo',
      apiType: 'LICENCE',
    ),
    const RequiredDocument(
      id: 'nic',
      name: 'National ID (NIC)',
      meta: 'Front and back photo',
      apiType: 'NIC',
    ),
    const RequiredDocument(
      id: 'police',
      name: 'Police clearance report',
      meta: 'Issued in the last 6 months',
      apiType: 'POLICE_CLEARANCE',
    ),
    const RequiredDocument(
      id: 'cr',
      name: 'Vehicle registration (CR)',
      meta: 'Book or e-copy',
      apiType: 'VEHICLE_REGISTRATION',
    ),
    const RequiredDocument(
      id: 'vphoto',
      name: 'Vehicle photo',
      meta: 'Front, left side, right side',
      apiType: 'VEHICLE_PHOTO',
    ),
  ];

  VehicleType vehicleType = VehicleType.schoolVan;
  int seatCapacity = 12;
  VerificationStatus status = VerificationStatus.draft;
  AdminReview? adminReview;
  DateTime? submittedAt;
  DateTime? reviewedAt;

  /// Still shown on the "under review" screen. The backend doesn't return
  /// it, so these stay as display-only estimates until it does.
  int queuePosition = 3;
  int queueTotal = 7;

  /// True while any backend call is in flight.
  bool loading = false;

  /// Last error message, or null. Cleared by the next successful call.
  String? error;

  List<RequiredDocument> get docs => List.unmodifiable(_docs);
  int get doneCount => _docs.where((d) => d.done).length;
  int get totalDocs => _docs.length;
  bool get allDone => doneCount == totalDocs;
  int get rejectedCount => _docs.where((d) => d.rejected).length;
  /// True once every document the admin rejected has actually been replaced.
  ///
  /// A rejected document keeps its old file, so [allDone] stays true the
  /// whole time and cannot answer this: the old test allowed a resubmission
  /// that sent the admin back the very file they had just turned down.
  /// uploadDocument clears `rejected` once the replacement is stored.
  bool get allRejectedFixed => allDone && _docs.every((d) => !d.rejected);

  void setVehicleType(VehicleType v) {
    if (v == vehicleType) return;
    vehicleType = v;
    notifyListeners();
  }

  void setSeatCapacity(int n) {
    if (n < 6 || n > 40 || n == seatCapacity) return;
    seatCapacity = n;
    notifyListeners();
  }

  /// GET /api/driver/verification/status. Safe to call on screen open and
  /// again on pull-to-refresh. When the driver has nothing on the server
  /// yet (HTTP 404) state is left as the local defaults.
  Future<void> fetchStatus() async {
    final token = _tokenProvider();
    if (token == null || token.isEmpty) return;
    await _run(() async {
      final remote = await _api.getVerificationStatus(token);
      if (remote != null) _applyRemote(remote);
    });
  }

  /// POST /api/driver/verification/documents/{type} with a file the driver
  /// just picked. Returns true when the upload succeeded.
  Future<bool> uploadDocument(String docId, XFile file) async {
    final doc = _docById(docId);
    if (doc == null) return false;
    final token = _tokenProvider();
    if (token == null || token.isEmpty) {
      error = 'Please sign in again.';
      notifyListeners();
      return false;
    }
    return _run(() async {
      final bytes = await file.readAsBytes();
      await _api.uploadVerificationDocument(
        token: token,
        type: doc.apiType,
        bytes: bytes,
        filename: file.name,
      );
      // Mark the doc done locally so the screen updates straight away.
      final i = _docs.indexWhere((d) => d.id == docId);
      _docs[i] = _docs[i].copyWith(
        done: true,
        rejected: false,
        originalFileName: file.name,
      );
      // Refresh in the background so document statuses stay accurate; we
      // don't await it so the UI reacts to the upload immediately.
      await fetchStatus();
    });
  }

  /// POST /api/driver/verification/submit. The caller is responsible for
  /// navigating to the "under review" screen after this returns true.
  Future<bool> submit() async {
    if (!allDone) return false;
    final token = _tokenProvider();
    if (token == null || token.isEmpty) {
      error = 'Please sign in again.';
      notifyListeners();
      return false;
    }
    return _run(() async {
      final result = await _api.submitVerification(
        token: token,
        vehicleType: vehicleType.apiValue,
        seatCapacity: seatCapacity,
      );
      _applyRemote(result);
    });
  }

  /// Convenience for the rejected → upload again → submit flow.
  Future<bool> resubmit() => submit();

  void _applyRemote(DriverVerificationStatus remote) {
    status = VerificationStatus.fromApi(remote.verificationStatus);
    submittedAt = remote.submittedAt;
    reviewedAt = remote.reviewedAt;
    final vt = VehicleType.fromApi(remote.vehicleType);
    if (vt != null) vehicleType = vt;
    if (remote.seatCapacity > 0) seatCapacity = remote.seatCapacity;

    // Merge per-document status.
    final byType = {for (final d in remote.documents) d.documentType: d};
    for (var i = 0; i < _docs.length; i++) {
      final match = byType[_docs[i].apiType];
      _docs[i] = _docs[i].copyWith(
        done: match != null,
        rejected: match?.documentStatus == 'REJECTED',
        rejectionNote: match?.rejectionNote,
        originalFileName: match?.originalFileName,
      );
    }

    if (status == VerificationStatus.rejected && remote.reviewNote != null) {
      adminReview = AdminReview(
        note: remote.reviewNote!,
        adminName: remote.reviewedBy ?? 'NovaSys admin',
        reviewedAt: _formatReviewed(remote.reviewedAt),
      );
    } else {
      adminReview = null;
    }
  }

  RequiredDocument? _docById(String id) {
    for (final d in _docs) {
      if (d.id == id) return d;
    }
    return null;
  }

  /// Runs an API call, flipping [loading], saving the error, notifying
  /// listeners before and after, and returning true on success.
  Future<bool> _run(Future<void> Function() body) async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      await body();
      loading = false;
      notifyListeners();
      return true;
    } on DriverApiException catch (e) {
      loading = false;
      error = e.message;
      notifyListeners();
      return false;
    } catch (e) {
      loading = false;
      error = e.toString();
      notifyListeners();
      return false;
    }
  }

  static String _formatReviewed(DateTime? when) {
    if (when == null) return '';
    final hh = when.hour.toString().padLeft(2, '0');
    final mm = when.minute.toString().padLeft(2, '0');
    return '${when.year}-${when.month.toString().padLeft(2, '0')}-'
        '${when.day.toString().padLeft(2, '0')} $hh:$mm';
  }
}

final verificationController = VerificationController();
