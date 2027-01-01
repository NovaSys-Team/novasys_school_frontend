import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../controllers/home_point_controller.dart';
import '../controllers/profile_setup_controller.dart';
import '../models/profile_setup.dart';

/// D15 read-only Price & route view. Pushed from D13's "Price & route" row.
/// Edit here opens the pricing setup flow at [AppRoutes.driverPricingSetup],
/// which cascades into the schools, areas and starting-point steps.
class DriverPriceRouteScreen extends StatefulWidget {
  const DriverPriceRouteScreen({super.key});

  @override
  State<DriverPriceRouteScreen> createState() => _DriverPriceRouteScreenState();
}

class _DriverPriceRouteScreenState extends State<DriverPriceRouteScreen> {
  // Colour tokens shared with D14 driver_vehicle_screen.dart.
  static const _bg = Color(0xFFF4F8F7);
  static const _ink = Color(0xFF0F2A29);
  static const _muted = Color(0xFF5E6F6D);
  static const _teal = Color(0xFF0A7C70);
  static const _tile = Color(0xFFEEF2F1);
  static const _avatarInk = Color(0xFF0B3B3A);
  static const _chipBg = Color(0xFFE3F1EE);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      profileSetup.fetchPricing();
      profileSetup.fetchSchools();
      profileSetup.fetchAreas();
      // The home point lives in its own controller, not in RouteSetup.
      homePointController.load();
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: _bg,
    body: SafeArea(
      child: ListenableBuilder(
        listenable: Listenable.merge([profileSetup, homePointController]),
        builder: (context, _) => SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _topBar(context),
              const SizedBox(height: 16),
              _rateCard(profileSetup.pricing),
              const SizedBox(height: 14),
              _schoolsCard(profileSetup.route),
              const SizedBox(height: 14),
              _areasCard(profileSetup.route),
              const SizedBox(height: 14),
              _startingPointCard(),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _topBar(BuildContext context) => Row(
    children: [
      _backButton(context),
      const SizedBox(width: 12),
      const Expanded(
        child: Text(
          'Price & route',
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: _ink),
        ),
      ),
      InkWell(
        onTap: () => context.push(AppRoutes.driverPricingSetup),
        borderRadius: BorderRadius.circular(8),
        child: const Padding(
          padding: EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          child: Text(
            'Edit',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: _teal),
          ),
        ),
      ),
    ],
  );

  Widget _backButton(BuildContext context) => InkWell(
    onTap: () {
      if (context.canPop()) {
        context.pop();
      } else {
        context.go(AppRoutes.driverAccount);
      }
    },
    borderRadius: BorderRadius.circular(10),
    child: Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
      ),
      child: const Icon(Icons.chevron_left, size: 20, color: _ink),
    ),
  );

  // ── Cards ──────────────────────────────────────────────────────────────

  Widget _card({required Widget child}) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
    ),
    child: child,
  );

  Widget _rateCard(PricingSetup p) => _card(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'YOUR RATE',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.6,
            color: _muted,
          ),
        ),
        const SizedBox(height: 10),
        if (p.pricePerKm <= 0)
          const Text(
            'Not set yet',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: _ink),
          )
        else
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              const Text(
                'LKR',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: _muted),
              ),
              const SizedBox(width: 6),
              Text(
                _thousands(p.pricePerKm),
                style: const TextStyle(fontSize: 36, fontWeight: FontWeight.w800, color: _ink, height: 1),
              ),
              const SizedBox(width: 6),
              const Text(
                'per km',
                style: TextStyle(fontSize: 15, color: _muted),
              ),
            ],
          ),
        const SizedBox(height: 10),
        const Text(
          'Parents see this when they search for transport.',
          style: TextStyle(fontSize: 13, color: _muted),
        ),
      ],
    ),
  );

  Widget _schoolsCard(RouteSetup r) {
    final schools = r.schools;
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'SCHOOLS YOU SERVE',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                    color: _muted,
                  ),
                ),
              ),
              if (schools.isNotEmpty)
                Text(
                  schools.length == 1 ? '1 school' : '${schools.length} schools',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: _teal,
                  ),
                ),
            ],
          ),
          if (schools.isEmpty) ...[
            const SizedBox(height: 10),
            const Text(
              'No schools added yet.',
              style: TextStyle(fontSize: 13, color: _muted),
            ),
          ] else
            for (final s in schools) _schoolRow(s),
        ],
      ),
    );
  }

  Widget _schoolRow(SchoolEntry s) => Container(
    decoration: const BoxDecoration(
      border: Border(top: BorderSide(color: _tile, width: 1)),
    ),
    padding: const EdgeInsets.symmetric(vertical: 13),
    margin: const EdgeInsets.only(top: 10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          s.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: _ink),
        ),
        const SizedBox(height: 4),
        Text(
          'Arrive ${s.arriveAt} · Leave ${s.leaveAt}',
          style: const TextStyle(fontSize: 12, color: _muted),
        ),
      ],
    ),
  );

  Widget _areasCard(RouteSetup r) {
    final areas = r.areas;
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'AREAS YOU COVER',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
              color: _muted,
            ),
          ),
          const SizedBox(height: 12),
          if (areas.isEmpty)
            const Text(
              'No areas added yet.',
              style: TextStyle(fontSize: 13, color: _muted),
            )
          else ...[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [for (final a in areas) _chip(a)],
            ),
            const SizedBox(height: 12),
            const Text(
              'Only parents in these areas can request a seat.',
              style: TextStyle(fontSize: 13, color: _muted),
            ),
          ],
        ],
      ),
    );
  }

  Widget _chip(String label) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
    decoration: BoxDecoration(
      color: _chipBg,
      borderRadius: BorderRadius.circular(999),
    ),
    child: Text(
      label,
      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _avatarInk),
    ),
  );

  /// The saved home point, read from [homePointController] rather than from
  /// [RouteSetup.startPoint] — nothing ever populates that field, so reading
  /// it showed "Not set yet" for every driver.
  Widget _startingPointCard() {
    final address = homePointController.address?.trim() ?? '';
    final start = !homePointController.hasSaved
        ? ''
        : address.isNotEmpty
        ? address
        : 'Pin: ${homePointController.coordinatesLabel}';
    return _card(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: _tile,
              borderRadius: BorderRadius.circular(12),
            ),
            alignment: Alignment.center,
            child: const Icon(Icons.home_outlined, size: 19, color: _teal),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Starting point',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: _ink),
                ),
                const SizedBox(height: 4),
                Text(
                  start.isEmpty ? 'Not set yet' : start,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, color: _muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Helpers ────────────────────────────────────────────────────────────

  static String _thousands(int n) {
    final digits = n.toString();
    final out = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) out.write(',');
      out.write(digits[i]);
    }
    return out.toString();
  }
}
