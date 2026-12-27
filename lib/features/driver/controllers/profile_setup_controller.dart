import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';

import '../../auth/controllers/demo_auth_controller.dart';
import '../models/profile_setup.dart';
import '../services/driver_api.dart';

/// Single controller for the four setup wizard steps (profile, vehicle,
/// pricing, schools/areas) plus the home-point map step. State the UI
/// reads from ([profile], [vehicle], [pricing], [route], [homePoint]) is
/// updated from the backend by the `fetch*` methods and sent back by the
/// `save*` / `upload*` / `add*` / `remove*` methods.
class ProfileSetupController extends ChangeNotifier {
  ProfileSetupController({DriverApi? api, String? Function()? tokenProvider})
    : _api = api ?? DriverApi(),
      _tokenProvider = tokenProvider ?? (() => demoAuth.token);

  final DriverApi _api;
  final String? Function() _tokenProvider;

  // ── Wizard step index (0-based). The UI drives it manually. ───────
  int _currentStep = 0;
  int get currentStep => _currentStep;
  int get totalSteps => 4;

  // ── Data the screens read. Start empty; populated by fetch*(). ────
  DriverProfile profile = const DriverProfile();
  VehicleSetup vehicle = const VehicleSetup();
  PricingSetup pricing = const PricingSetup();
  RouteSetup route = const RouteSetup();
  HomePointSetup homePoint = const HomePointSetup();
  DriverSetupStatus? setupStatus;
  bool setupComplete = false;

  // ── Loading / error state, per concern. ───────────────────────────
  bool loadingProfile = false;
  bool loadingVehicle = false;

  /// Whether the backend holds a vehicle for this driver. Photos attach to a
  /// vehicle, so there is nothing to attach them to until this is true.
  bool vehicleSaved = false;
  bool loadingPricing = false;
  bool loadingSchools = false;
  bool loadingAreas = false;
  bool busy = false; // true during save / upload / add / remove
  String? error;

  // ── UI toggles that don't live on the backend. ────────────────────
  bool agreedToTerms = false;
  late bool airConditioned = vehicle.acAvailable;
  late bool femaleAttendant = vehicle.femaleAttendant;

  static const vehiclePhotoLabels = ['Front', 'Side', 'Inside', 'Plate'];
  final Set<String> _vehiclePhotos = {};
  final Map<String, String> _vehiclePhotoUrls = {};
  bool hasVehiclePhoto(String label) => _vehiclePhotos.contains(label);
  String? vehiclePhotoUrl(String label) => _vehiclePhotoUrls[label];

  void toggleVehiclePhoto(String label) {
    if (!_vehiclePhotos.remove(label)) _vehiclePhotos.add(label);
    notifyListeners();
  }

  void toggleAirConditioned() {
    airConditioned = !airConditioned;
    vehicle = vehicle.copyWith(acAvailable: airConditioned);
    notifyListeners();
  }

  void toggleFemaleAttendant() {
    femaleAttendant = !femaleAttendant;
    vehicle = vehicle.copyWith(femaleAttendant: femaleAttendant);
    notifyListeners();
  }

  void toggleTerms() {
    agreedToTerms = !agreedToTerms;
    notifyListeners();
  }

  void nextStep() {
    if (_currentStep < totalSteps - 1) {
      _currentStep++;
      notifyListeners();
    }
  }

  void previousStep() {
    if (_currentStep > 0) {
      _currentStep--;
      notifyListeners();
    }
  }

  void goToStep(int step) {
    if (step >= 0 && step < totalSteps) {
      _currentStep = step;
      notifyListeners();
    }
  }

  // ── Profile ───────────────────────────────────────────────────────

  Future<void> fetchProfile() async {
    final token = _tokenOrSignIn();
    if (token == null) return;
    loadingProfile = true;
    notifyListeners();
    try {
      final data = await _api.getProfile(token);
      if (data != null) {
        profile = _profileFromApi(data);
        setupComplete = data.setupCompleted;
      }
    } on DriverApiException catch (e) {
      error = e.message;
    } finally {
      loadingProfile = false;
      notifyListeners();
    }
  }

  Future<bool> saveProfile(DriverProfile next) async => _write(() async {
    final token = _tokenOrSignIn();
    if (token == null) return;
    final remote = await _api.saveProfile(
      token: token,
      profile: _profileToApi(next),
    );
    profile = _profileFromApi(remote);
    setupComplete = remote.setupCompleted;
  });

  Future<bool> uploadProfilePhoto(XFile file) async => _write(() async {
    final token = _tokenOrSignIn();
    if (token == null) return;
    final bytes = await file.readAsBytes();
    final url = await _api.uploadProfilePhoto(
      token: token,
      bytes: bytes,
      filename: file.name,
    );
    profile = profile.copyWith(photoUrl: url);
  });

  // ── Vehicle ───────────────────────────────────────────────────────

  Future<void> fetchVehicle() async {
    final token = _tokenOrSignIn();
    if (token == null) return;
    loadingVehicle = true;
    notifyListeners();
    try {
      final data = await _api.getVehicle(token);
      if (data != null) {
        vehicleSaved = true;
        vehicle = _vehicleFromApi(data);
        airConditioned = vehicle.acAvailable;
        femaleAttendant = vehicle.femaleAttendant;
        _vehiclePhotos.clear();
        _vehiclePhotoUrls.clear();
        for (final p in data.photos) {
          final label = _labelFromApi(p);
          _vehiclePhotos.add(label);
          if (p.storedPath.isNotEmpty) _vehiclePhotoUrls[label] = p.storedPath;
        }
      }
    } on DriverApiException catch (e) {
      error = e.message;
    } finally {
      loadingVehicle = false;
      notifyListeners();
    }
  }

  Future<bool> saveVehicle(VehicleSetup next) async => _write(() async {
    final token = _tokenOrSignIn();
    if (token == null) return;
    final remote = await _api.saveVehicle(
      token: token,
      vehicle: _vehicleToApi(next),
    );
    vehicleSaved = true;
    vehicle = _vehicleFromApi(remote);
    airConditioned = vehicle.acAvailable;
    femaleAttendant = vehicle.femaleAttendant;
  });

  /// [label] is the UI string ('Front', 'Side', 'Inside', 'Plate') —
  /// uppercased for the backend inside this method.
  Future<bool> uploadVehiclePhoto(String label, XFile file) async =>
      _write(() async {
        final token = _tokenOrSignIn();
        if (token == null) return;
        final bytes = await file.readAsBytes();
        await _api.uploadVehiclePhoto(
          token: token,
          label: label.toUpperCase(),
          bytes: bytes,
          filename: file.name,
        );
        _vehiclePhotos.add(label);
      });

  // ── Pricing ───────────────────────────────────────────────────────

  Future<void> fetchPricing() async {
    final token = _tokenOrSignIn();
    if (token == null) return;
    loadingPricing = true;
    notifyListeners();
    try {
      final price = await _api.getPricing(token);
      if (price != null) pricing = PricingSetup(pricePerKm: price);
    } on DriverApiException catch (e) {
      error = e.message;
    } finally {
      loadingPricing = false;
      notifyListeners();
    }
  }

  /// Local-only update so a text field feels responsive while the driver
  /// types. [savePricing] pushes it to the backend.
  void setPricePerKm(int value) {
    pricing = PricingSetup(pricePerKm: value);
    notifyListeners();
  }

  Future<bool> savePricing(int pricePerKm) async => _write(() async {
    final token = _tokenOrSignIn();
    if (token == null) return;
    final saved = await _api.savePricing(token: token, pricePerKm: pricePerKm);
    pricing = PricingSetup(pricePerKm: saved);
  });

  // ── Schools ───────────────────────────────────────────────────────

  Future<void> fetchSchools() async {
    final token = _tokenOrSignIn();
    if (token == null) return;
    loadingSchools = true;
    notifyListeners();
    try {
      final remote = await _api.getSchools(token);
      route = RouteSetup(
        schools: [for (final s in remote) _schoolFromApi(s)],
        areas: route.areas,
        startPoint: route.startPoint,
      );
    } on DriverApiException catch (e) {
      error = e.message;
    } finally {
      loadingSchools = false;
      notifyListeners();
    }
  }

  Future<bool> addSchool(SchoolEntry school) async => _write(() async {
    final token = _tokenOrSignIn();
    if (token == null) return;
    final saved = await _api.addSchool(
      token: token,
      schoolName: school.name,
      arriveAt: school.arriveAt,
      leaveAt: school.leaveAt,
    );
    route = RouteSetup(
      schools: [...route.schools, _schoolFromApi(saved)],
      areas: route.areas,
      startPoint: route.startPoint,
    );
  });

  Future<bool> removeSchool(SchoolEntry school) async {
    if (school.id == null) {
      // Not saved on the backend yet — just drop locally.
      route = RouteSetup(
        schools: [
          for (final s in route.schools)
            if (!identical(s, school) && s.name != school.name) s,
        ],
        areas: route.areas,
        startPoint: route.startPoint,
      );
      notifyListeners();
      return true;
    }
    return _write(() async {
      final token = _tokenOrSignIn();
      if (token == null) return;
      await _api.removeSchool(token: token, id: school.id!);
      route = RouteSetup(
        schools: route.schools.where((s) => s.id != school.id).toList(),
        areas: route.areas,
        startPoint: route.startPoint,
      );
    });
  }

  // ── Areas ─────────────────────────────────────────────────────────

  Future<void> fetchAreas() async {
    final token = _tokenOrSignIn();
    if (token == null) return;
    loadingAreas = true;
    notifyListeners();
    try {
      final remote = await _api.getAreas(token);
      route = RouteSetup(
        schools: route.schools,
        areas: remote,
        startPoint: route.startPoint,
      );
    } on DriverApiException catch (e) {
      error = e.message;
    } finally {
      loadingAreas = false;
      notifyListeners();
    }
  }

  Future<bool> addArea(String area) async => _write(() async {
    final token = _tokenOrSignIn();
    if (token == null) return;
    await _api.addArea(token: token, areaName: area);
    route = RouteSetup(
      schools: route.schools,
      areas: [...route.areas, area],
      startPoint: route.startPoint,
    );
  });

  Future<bool> removeArea(String area) async => _write(() async {
    final token = _tokenOrSignIn();
    if (token == null) return;
    await _api.removeArea(token: token, areaName: area);
    route = RouteSetup(
      schools: route.schools,
      areas: route.areas.where((a) => a != area).toList(),
      startPoint: route.startPoint,
    );
  });

  // ── Setup status / completion ────────────────────────────────────

  Future<void> fetchSetupStatus() async {
    final token = _tokenOrSignIn();
    if (token == null) return;
    try {
      setupStatus = await _api.getSetupStatus(token);
      setupComplete = setupStatus!.setupCompleted;
      notifyListeners();
    } on DriverApiException catch (e) {
      error = e.message;
      notifyListeners();
    }
  }

  Future<bool> completeSetup() async => _write(() async {
    final token = _tokenOrSignIn();
    if (token == null) return;
    setupStatus = await _api.completeSetup(token);
    setupComplete = setupStatus!.setupCompleted;
  });

  // ── Home point: UI-only for now; no backend endpoint yet. ─────────

  void setHomePoint(double latitude, double longitude) {
    homePoint = HomePointSetup(
      latitude: latitude,
      longitude: longitude,
      address: homePoint.address,
    );
    notifyListeners();
  }

  // ── Internals ─────────────────────────────────────────────────────

  String? _tokenOrSignIn() {
    final token = _tokenProvider();
    if (token == null || token.isEmpty) {
      error = 'Please sign in again.';
      return null;
    }
    return token;
  }

  Future<bool> _write(Future<void> Function() body) async {
    busy = true;
    error = null;
    notifyListeners();
    try {
      await body();
      busy = false;
      notifyListeners();
      return true;
    } on DriverApiException catch (e) {
      busy = false;
      error = e.message;
      notifyListeners();
      return false;
    } catch (e) {
      busy = false;
      error = e.toString();
      notifyListeners();
      return false;
    }
  }

  static DriverProfile _profileFromApi(DriverProfileData d) => DriverProfile(
    firstName: d.firstName ?? '',
    lastName: d.lastName ?? '',
    phone: d.phone ?? '',
    email: d.email ?? '',
    nic: d.nic ?? '',
    licenseNo: d.licenseNo ?? '',
    address: d.address ?? '',
    bankName: d.bankName ?? '',
    bankBranch: d.bankBranch ?? '',
    accountNumber: d.accountNumber ?? '',
    accountHolder: d.accountHolder ?? '',
    photoUrl: d.photoUrl,
  );

  static DriverProfileData _profileToApi(DriverProfile p) => DriverProfileData(
    firstName: p.firstName,
    lastName: p.lastName,
    phone: p.phone,
    nic: p.nic,
    licenseNo: p.licenseNo,
    address: p.address,
    bankName: p.bankName,
    bankBranch: p.bankBranch,
    accountNumber: p.accountNumber,
    accountHolder: p.accountHolder,
  );

  static VehicleSetup _vehicleFromApi(DriverVehicleData v) => VehicleSetup(
    make: v.make ?? '',
    model: v.model ?? '',
    year: v.year ?? '',
    plateNumber: v.plateNumber ?? '',
    color: v.color ?? '',
    seatCapacity: v.seatCapacity,
    acAvailable: v.acAvailable,
    femaleAttendant: v.femaleAttendant,
  );

  static DriverVehicleData _vehicleToApi(VehicleSetup v) => DriverVehicleData(
    make: v.make,
    model: v.model,
    year: v.year,
    plateNumber: v.plateNumber,
    color: v.color,
    seatCapacity: v.seatCapacity,
    acAvailable: v.acAvailable,
    femaleAttendant: v.femaleAttendant,
  );

  static SchoolEntry _schoolFromApi(DriverSchoolEntry s) => SchoolEntry(
    id: s.id,
    name: s.schoolName,
    arriveAt: s.arriveAt,
    leaveAt: s.leaveAt,
  );

  /// Backend returns photo entries with uppercase labels; the UI uses
  /// title-case. Convert FRONT → Front, etc., and ignore anything else.
  static String _labelFromApi(DriverVehiclePhoto p) {
    const map = {
      'FRONT': 'Front',
      'SIDE': 'Side',
      'INSIDE': 'Inside',
      'PLATE': 'Plate',
    };
    return map[p.label.toUpperCase()] ?? p.label;
  }
}

final profileSetup = ProfileSetupController();
