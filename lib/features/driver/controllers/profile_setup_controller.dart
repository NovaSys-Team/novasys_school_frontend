import 'package:flutter/foundation.dart';

import '../models/profile_setup.dart';

class ProfileSetupController extends ChangeNotifier {
  int _currentStep = 0;
  int get currentStep => _currentStep;
  int get totalSteps => 4;

  final profile = const DriverProfile();
  final vehicle = const VehicleSetup();
  final pricing = const PricingSetup();
  final route = const RouteSetup();
  final homePoint = const HomePointSetup();

  bool agreedToTerms = false;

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
