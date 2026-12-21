import 'package:flutter/foundation.dart';

import '../models/profile_setup.dart';

class ProfileSetupController extends ChangeNotifier {
  int _currentStep = 0;
  int get currentStep => _currentStep;
  int get totalSteps => 4;

  final profile = const DriverProfile();
  final vehicle = const VehicleSetup();
  PricingSetup pricing = const PricingSetup();

  void setPricePerKm(int value) {
    pricing = PricingSetup(pricePerKm: value);
    notifyListeners();
  }

  RouteSetup route = const RouteSetup();

  void _setRoute({List<SchoolEntry>? schools, List<String>? areas}) {
    route = RouteSetup(
      schools: schools ?? route.schools,
      areas: areas ?? route.areas,
      startPoint: route.startPoint,
    );
    notifyListeners();
  }

  void addSchool(SchoolEntry school) =>
      _setRoute(schools: [...route.schools, school]);

  void removeSchool(SchoolEntry school) => _setRoute(
    schools: route.schools.where((s) => s.name != school.name).toList(),
  );

  void addArea(String area) => _setRoute(areas: [...route.areas, area]);

  void removeArea(String area) =>
      _setRoute(areas: route.areas.where((a) => a != area).toList());

  HomePointSetup homePoint = const HomePointSetup();

  void setHomePoint(double latitude, double longitude) {
    homePoint = HomePointSetup(
      latitude: latitude,
      longitude: longitude,
      address: homePoint.address,
    );
    notifyListeners();
  }

  bool setupComplete = false;

  void completeSetup() {
    setupComplete = true;
    notifyListeners();
  }

  bool agreedToTerms = false;
  late bool airConditioned = vehicle.acAvailable;
  late bool femaleAttendant = vehicle.femaleAttendant;

  static const vehiclePhotoLabels = ['Front', 'Side', 'Inside', 'Plate'];
  final Set<String> _vehiclePhotos = {'Front', 'Side'};
  bool hasVehiclePhoto(String label) => _vehiclePhotos.contains(label);

  void toggleVehiclePhoto(String label) {
    if (!_vehiclePhotos.remove(label)) _vehiclePhotos.add(label);
    notifyListeners();
  }

  void toggleAirConditioned() {
    airConditioned = !airConditioned;
    notifyListeners();
  }

  void toggleFemaleAttendant() {
    femaleAttendant = !femaleAttendant;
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
}

final profileSetup = ProfileSetupController();
