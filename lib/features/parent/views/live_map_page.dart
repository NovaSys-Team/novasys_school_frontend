import 'dart:async';
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart'
    show MapController, Marker, MarkerLayer;
import 'package:latlong2/latlong.dart' show Distance, LatLng;
import 'package:url_launcher/url_launcher.dart';

import '../../../core/widgets/route_map.dart';
import '../../auth/widgets/auth_scaffold.dart';
import '../services/bus_location_api.dart';
import '../services/child_trip_api.dart';
import '../services/road_route_api.dart';
import '../widgets/payment_widgets.dart';

const _busColor = Color(0xFF0A7C70);

/// The bus when its position is no longer live.
const _oldColor = Color(0xFF6B7B7A);

/// How often the bus position is asked for.
const _busEvery = Duration(seconds: 5);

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

  Timer? _busTimer;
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
    _findBus();
    _busTimer = Timer.periodic(_busEvery, (_) => _findBus());
  }

  /// Nobody sees the map while the app is in the background, so asking then
  /// would only use the parent's battery and data.
  void _stopFollowingBus() => _busTimer?.cancel();

  /// Without a new position the last one stays, and its label shows its age.
  Future<void> _findBus() async {
    // On a slow network the last question may still be waiting.
    if (_askingForBus) return;
    _askingForBus = true;
    final BusPosition? bus;
    try {
      bus = await busLocations.latest(_trip.tripId);
    } on BusLocationException {
      return;
    } finally {
      _askingForBus = false;
    }
    if (!mounted || bus == null) return;
    final first = _bus == null;
    setState(() => _bus = bus);
    // The bus may be outside the view of the home and the school. Only the
    // first time, or the map would jump away while the parent looks around.
    if (first) _showWholeWay();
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
                    layers: [if (_bus case final bus?) _BusLayer(bus)],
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
                                  child: switch (_bus) {
                                    final bus? => _SeenPill(bus),
                                    null => null,
                                  },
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
            Wrap(
              spacing: 16,
              runSpacing: 6,
              children: [
                if (_bus != null)
                  const _Key(color: _busColor, label: 'Bus', square: true),
                const _Key(color: _homeColor, label: 'Home'),
                const _Key(color: _schoolColor, label: 'School'),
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

/// The bus on the map. It slides to each new position in the time until the
/// next one is asked for, so it seems to drive and not to jump.
class _BusLayer extends StatefulWidget {
  const _BusLayer(this.bus);

  final BusPosition bus;

  @override
  State<_BusLayer> createState() => _BusLayerState();
}

class _BusLayerState extends State<_BusLayer>
    with SingleTickerProviderStateMixin {
  /// Further than a bus drives between two positions. After such a gap, for
  /// example without signal, sliding would show it racing through houses.
  static const _tooFarToSlide = 500;

  late final _slide = AnimationController(vsync: this, duration: _busEvery);
  late LatLng _from = widget.bus.point;
  late LatLng _to = widget.bus.point;

  LatLng get _shown => LatLng(
    lerpDouble(_from.latitude, _to.latitude, _slide.value)!,
    lerpDouble(_from.longitude, _to.longitude, _slide.value)!,
  );

  @override
  void didUpdateWidget(_BusLayer old) {
    super.didUpdateWidget(old);
    final next = widget.bus.point;
    if (next == _to) return;
    final jump =
        const Distance()(_shown, next) > _tooFarToSlide ||
        MediaQuery.disableAnimationsOf(context);
    _from = jump ? next : _shown;
    _to = next;
    if (jump) {
      _slide.value = 1;
    } else {
      _slide.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _slide.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _slide,
    builder: (_, _) => MarkerLayer(markers: [_busMarker(widget.bus, _shown)]),
  );
}

Marker _busMarker(BusPosition bus, LatLng point) => Marker(
  point: point,
  width: 68,
  height: 68,
  child: Semantics(
    label: 'Bus',
    child: _EverySecond(
      builder: (_) {
        final color = bus.isLive ? _busColor : _oldColor;
        return DecoratedBox(
          decoration: BoxDecoration(
            color: color.withValues(alpha: .22),
            shape: BoxShape.circle,
          ),
          child: Center(
            child: Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(13),
                border: Border.all(color: Colors.white, width: 3),
              ),
              child: const Icon(
                Icons.directions_bus_outlined,
                size: 22,
                color: Colors.white,
              ),
            ),
          ),
        );
      },
    ),
  ),
);

/// How old the bus position is, for example "Live · 8s ago". White like the
/// buttons, as it is on the map too.
class _SeenPill extends StatelessWidget {
  const _SeenPill(this.bus);

  final BusPosition bus;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    elevation: 2,
    shadowColor: Colors.black38,
    borderRadius: BorderRadius.circular(20),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      child: _EverySecond(
        builder: (_) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 4.5,
              backgroundColor: bus.isLive ? _busColor : _oldColor,
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                bus.label,
                style: const TextStyle(
                  color: authInk,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Builds its child again every second, for what changes with the age of the
/// bus position.
class _EverySecond extends StatefulWidget {
  const _EverySecond({required this.builder});

  final WidgetBuilder builder;

  @override
  State<_EverySecond> createState() => _EverySecondState();
}

class _EverySecondState extends State<_EverySecond> {
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context);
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
  const _Key({required this.color, required this.label, this.square = false});

  final Color color;
  final String label;

  /// The bus is a square on the map, the places are round.
  final bool square;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      // The white edge keeps the dark school dot visible in dark mode.
      Container(
        width: 14,
        height: 14,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(square ? 4 : 7),
          border: Border.all(color: Colors.white),
        ),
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
