import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../../../core/api/api_config.dart';
import '../controllers/profile_setup_controller.dart';
import '../models/profile_setup.dart';

/// D14 read-only vehicle view. Pushed from D13's "My vehicle" row. Edit here
/// opens the full setup flow at [AppRoutes.driverVehicleSetup].
class DriverVehicleScreen extends StatefulWidget {
  const DriverVehicleScreen({super.key});

  @override
  State<DriverVehicleScreen> createState() => _DriverVehicleScreenState();
}

class _DriverVehicleScreenState extends State<DriverVehicleScreen> {
  // Colour tokens from the D14 spec.
  static const _bg = Color(0xFFF4F8F7);
  static const _ink = Color(0xFF0F2A29);
  static const _muted = Color(0xFF5E6F6D);
  static const _teal = Color(0xFF0A7C70);
  static const _tile = Color(0xFFEEF2F1);
  static const _avatarBg = Color(0xFFCFE8E4);
  static const _avatarInk = Color(0xFF0B3B3A);
  static const _chipBg = Color(0xFFE3F1EE);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      profileSetup.fetchVehicle();
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: _bg,
    body: SafeArea(
      child: ListenableBuilder(
        listenable: profileSetup,
        builder: (context, _) => SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _topBar(context),
              const SizedBox(height: 16),
              _identityCard(profileSetup.vehicle),
              const SizedBox(height: 14),
              _seatsCard(profileSetup.vehicle),
              const SizedBox(height: 14),
              _detailsCard(profileSetup.vehicle),
              if (_hasBoardFeatures(profileSetup.vehicle)) ...[
                const SizedBox(height: 14),
                _onBoardCard(profileSetup.vehicle),
              ],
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
          'My vehicle',
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: _ink),
        ),
      ),
      InkWell(
        onTap: () => context.push(AppRoutes.driverVehicleSetup),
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
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
    ),
    child: child,
  );

  Widget _identityCard(VehicleSetup v) {
    final nameParts = [v.make, v.model].where((s) => s.trim().isNotEmpty);
    final title = nameParts.isEmpty ? 'Not set yet' : nameParts.join(' ');
    final subParts = [
      if (v.vehicleType.isNotEmpty) _vehicleTypeLabel(v.vehicleType),
      if (v.color.trim().isNotEmpty) v.color.trim(),
      if (v.year.trim().isNotEmpty) v.year.trim(),
    ];
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _frontPhoto(),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: _ink),
                    ),
                    if (subParts.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        subParts.join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13, color: _muted),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: _tile,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                const Text(
                  'PLATE',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                    color: _muted,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    v.plateNumber.trim().isEmpty ? 'Not set yet' : v.plateNumber.trim(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: _ink),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _frontPhoto() {
    const width = 88.0;
    const height = 66.0;
    final path = profileSetup.vehiclePhotoUrl('Front');
    final hasPath = path != null && path.isNotEmpty;
    final placeholder = Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: _avatarBg,
        borderRadius: BorderRadius.circular(12),
      ),
      alignment: Alignment.center,
      child: const Icon(Icons.directions_bus_outlined, color: _avatarInk, size: 24),
    );
    if (!hasPath) return placeholder;
    return SizedBox(
      width: width,
      height: height,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Image.network(
          '${ApiConfig.baseUrl}$path',
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => placeholder,
        ),
      ),
    );
  }

  Widget _seatsCard(VehicleSetup v) {
    final capacity = v.seatCapacity;
    final available = v.availableSeats;
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'SEATS',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
              color: _muted,
            ),
          ),
          const SizedBox(height: 8),
          if (available == null)
            Text(
              capacity > 0 ? '$capacity seats' : 'Not set yet',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: _ink),
            )
          else
            _availableSeats(capacity, available),
        ],
      ),
    );
  }

  Widget _availableSeats(int capacity, int available) {
    final taken = (capacity - available).clamp(0, capacity);
    final fraction = capacity <= 0 ? 0.0 : taken / capacity;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              '$available',
              style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w800, color: _ink, height: 1),
            ),
            const SizedBox(width: 8),
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                'free of $capacity',
                style: const TextStyle(fontSize: 14, color: _muted),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: fraction,
            minHeight: 8,
            backgroundColor: _tile,
            valueColor: const AlwaysStoppedAnimation(_teal),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          '$taken students assigned',
          style: const TextStyle(fontSize: 12, color: _muted),
        ),
      ],
    );
  }

  Widget _detailsCard(VehicleSetup v) => _card(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _detailRow('Make', v.make, isFirst: true),
        _detailRow('Model', v.model),
        _detailRow('Year', v.year),
        _detailRow('Colour', v.color),
      ],
    ),
  );

  Widget _detailRow(String label, String value, {bool isFirst = false}) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (!isFirst) const Divider(height: 1, thickness: 1, color: _tile),
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(fontSize: 14, color: _muted),
              ),
            ),
            const SizedBox(width: 12),
            Text(
              value.trim().isEmpty ? 'Not set yet' : value.trim(),
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: _ink),
            ),
          ],
        ),
      ),
    ],
  );

  Widget _onBoardCard(VehicleSetup v) => _card(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'ON BOARD',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.6,
            color: _muted,
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (v.acAvailable) _chip('Air conditioned'),
            if (v.femaleAttendant) _chip('Female attendant'),
          ],
        ),
      ],
    ),
  );

  Widget _chip(String label) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
    decoration: BoxDecoration(
      color: _chipBg,
      borderRadius: BorderRadius.circular(999),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.check, size: 14, color: _avatarInk),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _avatarInk),
        ),
      ],
    ),
  );

  // ── Helpers ────────────────────────────────────────────────────────────

  static bool _hasBoardFeatures(VehicleSetup v) => v.acAvailable || v.femaleAttendant;

  static String _vehicleTypeLabel(String apiValue) => switch (apiValue) {
    'SCHOOL_VAN' => 'School van',
    'MINI_BUS' => 'Mini bus',
    'BUS' => 'Bus',
    _ => apiValue,
  };
}
