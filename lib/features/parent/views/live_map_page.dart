import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart' show MapController;
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:url_launcher/url_launcher.dart';

import '../../../core/widgets/route_map.dart';
import '../../auth/widgets/auth_scaffold.dart';
import '../services/child_trip_api.dart';
import '../services/road_route_api.dart';
import '../widgets/payment_widgets.dart';

/// P04, the live map of one child's running trip: the child's stop, the school
/// and the road between them, with the driver below.
class LiveMapPage extends StatefulWidget {
  const LiveMapPage({super.key, required this.trip});

  final ChildTrip trip;

  @override
  State<LiveMapPage> createState() => _LiveMapPageState();
}

class _LiveMapPageState extends State<LiveMapPage> {
  static const _homeColor = paymentCoral;
  static const _schoolColor = Color(0xFF0D3939);

  final _map = MapController();
  RoadRoute? _road;

  ChildTrip get _trip => widget.trip;

  @override
  void initState() {
    super.initState();
    _findRoad();
  }

  @override
  void dispose() {
    _map.dispose();
    super.dispose();
  }

  /// The map is useful without the road, so a failed lookup only leaves the
  /// line and the distance out.
  Future<void> _findRoad() async {
    final (from, to) = _trip.toSchool
        ? (_trip.home, _trip.schoolPoint)
        : (_trip.schoolPoint, _trip.home);
    try {
      final road = await roadRoutes.find(from, to);
      if (mounted) setState(() => _road = road);
    } on RoadRouteException {
      return;
    }
  }

  List<LatLng> get _line => _road?.points ?? const [];

  void _showWholeWay() => _map.fitCamera(
    RouteMap.wholeWay(_trip.home, _trip.schoolPoint, _line),
  );

  @override
  Widget build(BuildContext context) => PaymentTheme(
    child: Builder(
      builder: (context) => Scaffold(
        body: Column(
          children: [
            Expanded(
              child: Stack(
                children: [
                  RouteMap(
                    controller: _map,
                    points: _line,
                    home: _trip.home,
                    school: _trip.schoolPoint,
                    homeColor: _homeColor,
                    schoolColor: _schoolColor,
                    interactive: true,
                  ),
                  SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Stack(
                        children: [
                          Align(
                            alignment: Alignment.topLeft,
                            child: _MapButton(
                              icon: Icons.arrow_back_ios_new,
                              tooltip: 'Back',
                              onPressed: () => Navigator.of(context).pop(),
                            ),
                          ),
                          Align(
                            alignment: const Alignment(1, .8),
                            child: _MapButton(
                              icon: Icons.my_location,
                              tooltip: 'Show the whole way',
                              onPressed: _showWholeWay,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // With very large text the panel scrolls, and the map stays visible.
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * .6,
              ),
              child: _details(context),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _details(BuildContext context) {
    final theme = Theme.of(context);
    final quiet = TextStyle(color: theme.colorScheme.onSurfaceVariant);
    final road = _road;
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // The status moves below the text when they do not fit side by side.
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 10,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${_trip.childName} · ${_trip.tripLabel}',
                      style: quiet.copyWith(fontWeight: FontWeight.w600),
                    ),
                    Text(
                      _trip.toSchool
                          ? 'To ${_trip.school}'
                          : 'Home from ${_trip.school}',
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (road != null)
                      Text(
                        '${road.kilometres.toStringAsFixed(1)} km by road',
                        style: quiet,
                      ),
                  ],
                ),
                _StatusChip(_trip.status),
              ],
            ),
            const SizedBox(height: 14),
            const Wrap(
              spacing: 16,
              runSpacing: 6,
              children: [
                _Key(color: _homeColor, label: 'Home'),
                _Key(color: _schoolColor, label: 'School'),
              ],
            ),
            const SizedBox(height: 14),
            _DriverCard(trip: _trip),
          ],
        ),
      ),
    );
  }
}

/// A white square button on the map. The map is always light, so these are
/// too, also when the phone is in dark mode.
class _MapButton extends StatelessWidget {
  const _MapButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    icon: Icon(icon, size: 20),
    tooltip: tooltip,
    onPressed: onPressed,
    style: IconButton.styleFrom(
      backgroundColor: Colors.white,
      foregroundColor: authInk,
      fixedSize: const Size.square(46),
      elevation: 2,
      shadowColor: Colors.black38,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
  );
}

class _StatusChip extends StatelessWidget {
  const _StatusChip(this.status);

  final ChildTripStatus status;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.primaryContainer,
        borderRadius: BorderRadius.circular(15),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Text(
          status.label,
          style: TextStyle(
            color: scheme.primary,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

/// What a colour on the map stands for.
class _Key extends StatelessWidget {
  const _Key({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      // The white edge keeps the dark school dot visible in dark mode.
      CircleAvatar(
        radius: 7,
        backgroundColor: Colors.white,
        child: CircleAvatar(radius: 6, backgroundColor: color),
      ),
      const SizedBox(width: 6),
      Text(label, style: Theme.of(context).textTheme.bodySmall),
    ],
  );
}

class _DriverCard extends StatelessWidget {
  const _DriverCard({required this.trip});

  final ChildTrip trip;

  Future<void> _call(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    var opened = false;
    try {
      opened = await launchUrl(Uri(scheme: 'tel', path: trip.driverPhone));
    } on Exception {
      // No phone app on this device; told below.
    }
    if (!opened) {
      messenger.showSnackBar(
        SnackBar(content: Text('Call the driver on ${trip.driverPhone}.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final initials = trip.driverName
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .take(2)
        .map((word) => word.characters.first.toUpperCase())
        .join();
    return PaymentCard(
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          CircleAvatar(
            radius: 22,
            backgroundColor: theme.colorScheme.primaryContainer,
            foregroundColor: theme.colorScheme.primary,
            child: Text(
              initials,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(trip.driverName, style: theme.textTheme.titleMedium),
                Text(trip.vehicle, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
          if (trip.driverPhone != null)
            IconButton.filled(
              icon: const Icon(Icons.call_outlined, size: 20),
              tooltip: 'Call the driver',
              onPressed: () => _call(context),
              style: IconButton.styleFrom(
                fixedSize: const Size.square(44),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
