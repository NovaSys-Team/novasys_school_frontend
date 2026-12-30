import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../../auth/controllers/demo_auth_controller.dart';
import '../controllers/driver_home_controller.dart';
import '../controllers/profile_setup_controller.dart';
import '../models/driver_home.dart';

class DriverHomeScreen extends StatefulWidget {
  const DriverHomeScreen({super.key});

  @override
  State<DriverHomeScreen> createState() => _DriverHomeScreenState();
}

class _DriverHomeScreenState extends State<DriverHomeScreen> {
  // Colour tokens from the D02 spec.
  static const _ink = Color(0xFF0F2A29);
  static const _muted = Color(0xFF5E6F6D);
  static const _avatarBg = Color(0xFFCFE8E4);
  static const _cardTeal = Color(0xFF0F3B38);
  static const _tripAccent = Color(0xFF7FB3AD);
  static const _orange = Color(0xFFF4704A);
  static const _amberBg = Color(0xFFFFF4DD);
  static const _amberLine = Color(0xFFF2D9A0);
  static const _amberInk = Color(0xFF8A5A00);
  static const _border = Color(0xFFDCE5E3);
  static const _pillBg = Color(0xFFFDEAE3);
  static const _pillInk = Color(0xFFD95A3A);

  @override
  void initState() {
    super.initState();
    // Setup status drives the amber banner. Fetch it so the "X/4" is real.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (profileSetup.setupStatus == null) profileSetup.fetchSetupStatus();
      profileSetup.fetchVehicle();
    });
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([
      driverHomeController,
      profileSetup,
      demoAuth,
    ]),
    builder: (context, _) => SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _header(context),
          const SizedBox(height: 20),
          if (driverHomeController.showSetupBanner) ...[
            _setupBanner(context),
            const SizedBox(height: 16),
          ],
          _tripCard(context, driverHomeController.nextTrip),
          const SizedBox(height: 16),
          _absentCard(driverHomeController.absences),
          const SizedBox(height: 16),
          _statsRow(context, driverHomeController.stats),
        ],
      ),
    ),
  );

  Widget _header(BuildContext context) {
    final plate = driverHomeController.plate;
    final subtitle = plate.isEmpty
        ? 'Monday, 19 Oct'
        : 'Monday, 19 Oct · $plate';
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                subtitle,
                style: const TextStyle(fontSize: 13, color: _muted),
              ),
              const SizedBox(height: 4),
              Text(
                'Hi ${driverHomeController.firstName}',
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  color: _ink,
                ),
              ),
            ],
          ),
        ),
        CircleAvatar(
          radius: 22,
          backgroundColor: _avatarBg,
          child: Text(
            driverHomeController.initials,
            style: const TextStyle(
              color: Color(0xFF0B3B3A),
              fontSize: 14,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }

  Widget _setupBanner(BuildContext context) {
    // Null means the backend has not answered yet. Show the banner, but not
    // a made-up count: "0/4" would claim nothing is done.
    final done = driverHomeController.setupStepsDone;
    final total = driverHomeController.setupStepsTotal;
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () => _openFirstIncompleteStep(context),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: _amberBg,
          border: Border.all(color: _amberLine, width: 0.8),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
              ),
              alignment: Alignment.center,
              child: Text(
                done == null ? '…' : '$done/$total',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: _amberInk,
                ),
              ),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Complete your account',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: _amberInk,
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    'Add schools and home point to get requests',
                    style: TextStyle(fontSize: 13, color: _amberInk),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: _amberInk),
          ],
        ),
      ),
    );
  }

  Widget _tripCard(BuildContext context, DriverTrip trip) => Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: _cardTeal,
      borderRadius: BorderRadius.circular(22),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              trip.type,
              style: const TextStyle(fontSize: 13, color: _tripAccent),
            ),
            Text(
              'Starts in ${trip.minutesUntilStart} min',
              style: const TextStyle(fontSize: 13, color: _tripAccent),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              trip.time,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 44,
                fontWeight: FontWeight.w800,
                height: 1,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  '${trip.studentCount} students · ${trip.schoolCount} schools',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.7),
                    fontSize: 14,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        SizedBox(
          height: 52,
          width: double.infinity,
          child: ElevatedButton.icon(
            // Trips are not built yet. An enabled button that silently does
            // nothing reads as a broken app, so say what is actually going on.
            onPressed: () => ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(
                const SnackBar(
                  content: Text("Starting trips isn't built yet."),
                ),
              ),
            icon: const Icon(Icons.navigation_outlined, color: Colors.white),
            label: const Text(
              'Start trip',
              style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: _orange,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _absentCard(List<AbsentStudent> absences) {
    final parentCount = driverHomeController.parentReportedAbsences;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: _border),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Absent today',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: _ink,
                  ),
                ),
              ),
              if (parentCount > 0)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: _pillBg,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '$parentCount reported by parents',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: _pillInk,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < absences.length; i++) ...[
            if (i > 0) const SizedBox(height: 12),
            _absenceRow(absences[i]),
          ],
        ],
      ),
    );
  }

  Widget _absenceRow(AbsentStudent a) => Row(
    children: [
      CircleAvatar(
        radius: 20,
        backgroundColor: a.avatarColor,
        child: Text(
          a.initial,
          style: const TextStyle(
            fontWeight: FontWeight.w800,
            color: Color(0xFF3F3254),
            fontSize: 14,
          ),
        ),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${a.name} · ${a.tripType}',
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: _ink,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '${a.reason} · ${a.stopInfo}',
              style: const TextStyle(fontSize: 13, color: _muted),
            ),
          ],
        ),
      ),
    ],
  );

  Widget _statsRow(BuildContext context, DriverHomeStats stats) => Row(
    children: [
      Expanded(
        child: _statCard(
          context,
          value: '${stats.newRequests}',
          label: 'New requests',
          valueColor: _amberInk,
          onTap: () => context.go(AppRoutes.driverRequests),
        ),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: _statCard(
          context,
          value: '${stats.unpaidFees}',
          label: 'Unpaid fees',
          valueColor: const Color(0xFFC0392B),
          onTap: () => context.go(AppRoutes.driverPayments),
        ),
      ),
    ],
  );

  Widget _statCard(
    BuildContext context, {
    required String value,
    required String label,
    required Color valueColor,
    required VoidCallback onTap,
  }) => InkWell(
    borderRadius: BorderRadius.circular(20),
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: _border),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              color: valueColor,
            ),
          ),
          const SizedBox(height: 2),
          Text(label, style: const TextStyle(fontSize: 14, color: _muted)),
        ],
      ),
    ),
  );

  void _openFirstIncompleteStep(BuildContext context) {
    final s = profileSetup.setupStatus;
    if (s == null) return;
    final target = !s.profileCompleted
        ? AppRoutes.driverFinishProfile
        : !s.vehicleCompleted
        ? AppRoutes.driverVehicleSetup
        : !s.pricingCompleted
        ? AppRoutes.driverPricingSetup
        : !s.schoolsCompleted || !s.areasCompleted
        ? AppRoutes.driverSchoolsSetup
        : AppRoutes.driverHomePoint;
    context.go(target);
  }
}
