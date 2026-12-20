import 'package:flutter/foundation.dart';

import '../models/verification.dart';

class VerificationController extends ChangeNotifier {
  VehicleType vehicleType = VehicleType.schoolVan;
  int seatCapacity = 12;
  VerificationStatus status = VerificationStatus.draft;
  AdminReview? adminReview;
  DateTime? submittedAt;
  int queuePosition = 3;
  int queueTotal = 7;

  final List<RequiredDocument> _docs = [
    const RequiredDocument(
      id: 'licence',
      name: 'Driving licence',
      meta: 'Front and back photo',
    ),
    const RequiredDocument(
      id: 'nic',
      name: 'National ID (NIC)',
      meta: 'Front and back photo',
    ),
    const RequiredDocument(
      id: 'police',
      name: 'Police clearance report',
      meta: 'Issued in the last 6 months',
    ),
    const RequiredDocument(
      id: 'cr',
      name: 'Vehicle registration (CR)',
      meta: 'Book or e-copy',
    ),
    const RequiredDocument(
      id: 'vphoto',
      name: 'Vehicle photo',
      meta: 'Front, left side, right side',
    ),
  ];

  List<RequiredDocument> get docs => List.unmodifiable(_docs);
  int get doneCount => _docs.where((d) => d.done).length;
  int get totalDocs => _docs.length;
  bool get allDone => doneCount == totalDocs;
  int get rejectedCount => _docs.where((d) => d.rejected).length;
  bool get allRejectedFixed =>
      _docs.every((d) => !d.rejected || (d.rejected && d.done));

  void markDone(String id) {
    final index = _docs.indexWhere((d) => d.id == id);
    if (index < 0 || _docs[index].done) return;
    _docs[index] = _docs[index].copyWith(done: true);
    notifyListeners();
  }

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

  void submit() {
    if (!allDone) return;
    status = VerificationStatus.underReview;
    submittedAt = DateTime.now();
    notifyListeners();
  }

  void simulateApproval() {
    status = VerificationStatus.approved;
    adminReview = null;
    notifyListeners();
  }

  void simulateRejection() {
    status = VerificationStatus.rejected;
    for (var i = 0; i < _docs.length; i++) {
      if (_docs[i].id == 'licence' || _docs[i].id == 'nic') {
        _docs[i] = _docs[i].copyWith(done: false, rejected: true);
      }
    }
    adminReview = const AdminReview(
      note: 'Photo on the licence is blurred and the NIC back side is '
          'missing. Please re-upload both and submit again.',
      adminName: 'Admin - Dilani F.',
      reviewedAt: 'Today 15:42',
    );
    notifyListeners();
  }

  void resubmit() {
    if (!allDone) return;
    for (var i = 0; i < _docs.length; i++) {
      if (_docs[i].rejected) {
        _docs[i] = _docs[i].copyWith(rejected: false);
      }
    }
    status = VerificationStatus.underReview;
    submittedAt = DateTime.now();
    adminReview = null;
    notifyListeners();
  }
}

final verificationController = VerificationController();
