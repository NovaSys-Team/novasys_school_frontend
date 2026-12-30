import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '../../auth/controllers/demo_auth_controller.dart';
import '../models/driver_home.dart';
import 'profile_setup_controller.dart';

/// Backing state for the D02 driver home screen.
///
/// Trip, absence and transport-request data do not have a backend yet, so
/// every one of those values is a placeholder kept in a single block below
/// (see "PLACEHOLDER DATA"). When those APIs land, replace the placeholders
/// with real fetches — the rest of the controller (name, plate, step count)
/// already reads from the live controllers.
class DriverHomeController extends ChangeNotifier {
  // ── Values derived from live controllers ──────────────────────────

  /// Display name shown after "Hi ". Falls back to a generic label.
  String get firstName {
    final profileFirst = profileSetup.profile.firstName.trim();
    if (profileFirst.isNotEmpty) return profileFirst;
    final authName = demoAuth.name.trim();
    if (authName.isEmpty) return 'there';
    return authName.split(' ').first;
  }

  /// Two-letter initials for the header avatar. Uses the saved profile's
  /// first + last name when both are present, otherwise the first two
  /// letters of whatever name we do have.
  String get initials {
    final first = profileSetup.profile.firstName.trim();
    final last = profileSetup.profile.lastName.trim();
    if (first.isNotEmpty && last.isNotEmpty) {
      return '${first[0]}${last[0]}'.toUpperCase();
    }
    final source = first.isNotEmpty ? first : demoAuth.name.trim();
    if (source.isEmpty) return 'D';
    final parts = source.split(RegExp(r'\s+'));
    if (parts.length >= 2 && parts[1].isNotEmpty) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return source.substring(0, source.length >= 2 ? 2 : 1).toUpperCase();
  }

  /// Plate from the saved vehicle, or an empty string when none.
  String get plate => profileSetup.vehicle.plateNumber.trim();

  /// How many of the four numbered setup steps the driver has finished.
  /// Returns null when the backend hasn't told us yet.
  int? get setupStepsDone {
    final s = profileSetup.setupStatus;
    if (s == null) return null;
    var done = 0;
    if (s.vehicleCompleted) done++;
    if (s.pricingCompleted) done++;
    if (s.schoolsCompleted) done++;
    if (s.areasCompleted) done++;
    return done;
  }

  /// Total numbered setup steps. Mirrors [ProfileSetupController.totalSteps].
  int get setupStepsTotal => profileSetup.totalSteps;

  /// Whether to show the "Complete your account" banner.
  ///
  /// An unknown status counts as unfinished. Treating it as finished hid the
  /// banner whenever the backend was slow or unreachable, which is most of
  /// the time while the app is worked on on its own, and a driver who has
  /// not finished setup is exactly who the banner is for.
  bool get showSetupBanner {
    final done = setupStepsDone;
    if (done == null) return true;
    return done < setupStepsTotal;
  }

  // ── PLACEHOLDER DATA ──────────────────────────────────────────────
  //
  // Everything below is sample content for D02. Replace it with the real
  // trip / absence / request APIs when they're ready. Keep the field names
  // and types; the UI only reads from this controller.

  final DriverTrip nextTrip = const DriverTrip(
    type: 'Morning trip',
    time: '06:30',
    studentCount: 10,
    schoolCount: 2,
    minutesUntilStart: 12,
  );

  final List<AbsentStudent> absences = const [
    AbsentStudent(
      name: 'Tharushi M.',
      initial: 'T',
      tripType: 'morning',
      reason: 'Sick',
      stopInfo: 'Pita Kotte stop skipped',
      avatarColor: Color(0xFFE8DDF5),
    ),
    AbsentStudent(
      name: 'Kavindu P.',
      initial: 'K',
      tripType: 'morning',
      reason: 'Family trip',
      stopInfo: 'Nugegoda stop skipped',
      avatarColor: Color(0xFFCFE8DC),
    ),
  ];

  /// How many of the absences came from parents (vs the driver marking).
  int get parentReportedAbsences => 2;

  final DriverHomeStats stats = const DriverHomeStats(
    newRequests: 2,
    unpaidFees: 2,
  );
}

final driverHomeController = DriverHomeController();
