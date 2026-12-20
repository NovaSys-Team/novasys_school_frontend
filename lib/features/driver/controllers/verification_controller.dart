import 'package:flutter/foundation.dart';

import '../models/verification.dart';

class VerificationController extends ChangeNotifier {
  VehicleType vehicleType = VehicleType.schoolVan;
  int seatCapacity = 12;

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
  bool get allDone => doneCount == _docs.length;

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
}

final verificationController = VerificationController();
