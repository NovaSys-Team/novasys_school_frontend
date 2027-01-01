import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart' show MapController;
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:url_launcher/url_launcher.dart';

import '../../../core/widgets/route_map.dart';
import '../../auth/widgets/auth_scaffold.dart';
import '../services/bus_location_api.dart';
import '../services/child_trip_api.dart';
import '../services/road_route_api.dart';
import '../widgets/bus_layer.dart';
import '../widgets/payment_widgets.dart';

/// The dot beside the age of the bus position.
const _liveColor = Color(0xFF0A7C70);
const _oldColor = Color(0xFF6B7B7A);

/// For weak GPS, the same in light and dark mode.
const _amber = Color(0xFFC98512);
const _amberLight = Color(0xFFFFF1DC);
const _amberInk = Color(0xFF7A4A00);

/// How often the bus position is asked for.
const _busEvery = Duration(seconds: 5);

/// How often the child's status is asked for. It changes only twice a trip.
const _statusEvery = Duration(seconds: 15);

/// P04, the live map of one child's running trip: the child's stop, the school,
/// the road between them and the bus where it was last seen, with the driver
/// below.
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
  BusPosition? _bus;
  late ChildTripStatus _status = _trip.status;

  /// What the last answer about the bus said.
  bool _answered = false;
  bool _failed = false;
  bool _ended = false;

  Timer? _busTimer;
  Timer? _statusTimer;
  bool _askingForBus = false;
  late final AppLifecycleListener _lifecycle;

  ChildTrip get _trip => widget.trip;

  @override
  void initState() {
    super.initState();
    _findRoad();
    _followBus();
    _lifecycle = AppLifecycleListener(
      onResume: _followBus,
      onPause: _stopFollowingBus,
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _stopFollowingBus();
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

  void _followBus() {
    _stopFollowingBus();
    if (_ended) return;
    _findBus();
    _findStatus();
    _busTimer = Timer.periodic(_busEvery, (_) => _findBus());
    _statusTimer = Timer.periodic(_statusEvery, (_) => _findStatus());
  }

  /// Nobody sees the map while the app is in the background, so asking then
  /// would only use the parent's battery and data.
  void _stopFollowingBus() {
    _busTimer?.cancel();
    _statusTimer?.cancel();
  }

  /// Without a new position the last one stays, and the map says how old it is.
  Future<void> _findBus() async {
    // On a slow network the last question may still be waiting.
    if (_askingForBus) return;
    _askingForBus = true;
    BusPosition? bus;
    BusLocationException? failure;
    try {
      bus = await busLocations.latest(_trip.tripId);
    } on BusLocationException catch (error) {
      failure = error;
    } finally {
      _askingForBus = false;
    }
    if (!mounted) return;
    final first = _bus == null && bus != null;
    setState(() {
      _answered = true;
      _failed = failure != null;
      _ended = failure?.tripEnded ?? false;
      // After the trip the bus is no longer the parent's to follow.
      _bus = _ended ? null : bus ?? _bus;
    });
    if (_ended) _stopFollowingBus();
    // The bus may be outside the view of the home and the school. Only the
    // first time, or the map would jump away while the parent looks around.
    if (first) _showWholeWay();
  }

  /// The driver confirms the child while the parent looks at the map.
  Future<void> _findStatus() async {
    final List<ChildTrip> trips;
    try {
      trips = await childTrips.running();
    } on ChildTripException {
      return; // The last known status stays, and it is asked for again.
    }
    for (final trip in trips) {
      if (mounted &&
          trip.tripId == _trip.tripId &&
          trip.childId == _trip.childId) {
        setState(() => _status = trip.status);
      }
    }
  }

  /// The label at the top of the map. Null until the first answer.
  (String, GpsSignal)? get _label {
    if (_ended) return ('Trip ended', GpsSignal.lost);
    if (_bus case final bus?) return (bus.label, bus.signal);
    return _answered ? ('Location unavailable', GpsSignal.lost) : null;
  }

  /// Why there is no live bus. Null when there is one.
  String? get _notice {
    if (_ended) return 'This trip has ended.';
    final bus = _bus;
    if (bus != null && bus.isLive) return null;
    // The parent's own connection can be the problem and not the bus.
    if (_failed) {
      return 'The bus position can’t be loaded right now. Trying again.';
    }
    if (bus != null) return bus.notice;
    return _answered ? 'The bus has not sent its position yet.' : null;
  }

  List<LatLng> get _line => _road?.points ?? const [];

  void _showWholeWay() => _map.fitCamera(
    RouteMap.wholeWay(_trip.home, _trip.schoolPoint, [..._line, ?_bus?.point]),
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
                    layers: [
                      if (_bus case final bus?)
                        BusLayer(bus: bus, road: _line, every: _busEvery),
                    ],
                    alsoInView: [?_bus?.point],
                    interactive: true,
                  ),
                  SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Stack(
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _MapButton(
                                icon: Icons.arrow_back_ios_new,
                                tooltip: 'Back',
                                onPressed: () => Navigator.of(context).pop(),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Align(
                                  alignment: Alignment.topRight,
                                  child: EverySecond(
                                    builder: (_) => switch (_label) {
                                      (final label, final signal) =>
                                        _SignalPill(label, signal),
                                      null => const SizedBox.shrink(),
                                    },
                                  ),
                                ),
                              ),
                            ],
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
            EverySecond(
              builder: (_) => switch (_notice) {
                final notice? => _Notice(notice),
                null => const SizedBox.shrink(),
              },
            ),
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
                // After the trip it is no longer updated, and "On the bus" would
                // then be wrong.
                if (!_ended) _StatusChip(_status),
              ],
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 16,
              runSpacing: 6,
              children: [
                if (_bus != null)
                  const _Key(label: 'Bus', sign: BusFromAbove(length: 22)),
                const _Key(label: 'Home', sign: _Dot(_homeColor)),
                const _Key(label: 'School', sign: _Dot(_schoolColor)),
              ],
            ),
            const SizedBox(height: 14),
            _DriverCard(trip: _trip),
            if (_bus != null) ...[
              const SizedBox(height: 14),
              Text(
                'The bus position comes from the driver’s phone GPS. '
                '“On the bus” is confirmed by the driver at pickup.',
                style: theme.textTheme.bodySmall?.merge(quiet),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// How old the bus position is, for example "Live · 8s ago". Light like the
/// buttons, as it is on the map too.
class _SignalPill extends StatelessWidget {
  const _SignalPill(this.label, this.signal);

  final String label;
  final GpsSignal signal;

  @override
  Widget build(BuildContext context) {
    final (background, dot, text) = switch (signal) {
      GpsSignal.live => (Colors.white, _liveColor, authInk),
      GpsSignal.weak => (_amberLight, _amber, _amberInk),
      GpsSignal.lost => (const Color(0xFFE9EEEC), _oldColor, authInk),
    };
    return Material(
      color: background,
      elevation: 2,
      shadowColor: Colors.black38,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(radius: 4.5, backgroundColor: dot),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                label,
                style: TextStyle(
                  color: text,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Tells the parent why the bus is not live. Read out by a screen reader when
/// it appears.
class _Notice extends StatelessWidget {
  const _Notice(this.message);

  final String message;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: _amberLight,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        message,
        style: const TextStyle(
          color: _amberInk,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
  );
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

/// What a sign on the map stands for.
class _Key extends StatelessWidget {
  const _Key({required this.label, required this.sign});

  final String label;
  final Widget sign;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      SizedBox(width: 14, height: 22, child: Center(child: sign)),
      const SizedBox(width: 6),
      Text(label, style: Theme.of(context).textTheme.bodySmall),
    ],
  );
}

class _Dot extends StatelessWidget {
  const _Dot(this.color);

  final Color color;

  // The white edge keeps the dark school dot visible in dark mode.
  @override
  Widget build(BuildContext context) => CircleAvatar(
    radius: 7,
    backgroundColor: Colors.white,
    child: CircleAvatar(radius: 6, backgroundColor: color),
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
