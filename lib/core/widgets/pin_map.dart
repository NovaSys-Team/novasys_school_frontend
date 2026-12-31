import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:url_launcher/url_launcher.dart';

import '../api/map_config.dart';

/// What the pin stands for.
enum PinMapPin { van, home, school }

/// The map for choosing one place: the pin stays in the centre and dragging
/// moves the map under it, as in ride apps. It has zoom buttons, a pulsing
/// dot where the phone is, and a button that puts the pin there.
///
/// Used for the driver's home point and for a child's pickup point, so both
/// look and work the same. Give it a [GlobalKey] when it moves between two
/// layouts (such as a small box and full screen): its camera and the location
/// dot are then kept.
class PinMap extends StatefulWidget {
  const PinMap({
    super.key,
    required this.controller,
    required this.initialCentre,
    required this.onMoved,
    this.pin = PinMapPin.van,
    this.placed = true,
    this.markers = const [],
    this.hint,
    this.busy = false,
    this.fullScreen = false,
    this.onFullScreen,
    this.buttonsBottom = 12,
  });

  final MapController controller;
  final LatLng initialCentre;

  /// The pin's new position, after the person moved it.
  final ValueChanged<LatLng> onMoved;

  final PinMapPin pin;

  /// False shows the pin in grey: nobody has chosen this spot yet.
  final bool placed;

  /// Other places to show, for example the school.
  final List<Marker> markers;

  /// A short instruction in the bottom left corner.
  final String? hint;

  /// Shows a spinner and swallows touches, so the pin cannot move while its
  /// position is being loaded or saved.
  final bool busy;

  final bool fullScreen;

  /// Opens (true) or closes (false) full screen. Null hides the button.
  final ValueChanged<bool>? onFullScreen;

  /// Room left under the buttons, for a card that covers the map's foot.
  final double buttonsBottom;

  @override
  State<PinMap> createState() => PinMapState();
}

class PinMapState extends State<PinMap> {
  static const _ink = Color(0xFF0F2A29);
  static const _pinHeight = 52.0;

  /// Halves the map's colour saturation and lifts it 10% towards white:
  /// the busy OpenStreetMap palette becomes calm greys and pale roads.
  static const _softMapColours = ColorFilter.matrix(<double>[
    0.5457, 0.3218, 0.0325, 0, 25.5, //
    0.0957, 0.7718, 0.0325, 0, 25.5, //
    0.0957, 0.3218, 0.4825, 0, 25.5, //
    0, 0, 0, 1, 0, //
  ]);

  /// Where the phone is right now (the dot), or null when unknown.
  LatLng? _myLocation;
  StreamSubscription<Position>? _positionUpdates;

  /// Set for a few seconds when the phone cannot be found. Shown on the map
  /// itself: a snack bar would cover the buttons below it.
  bool _notFound = false;
  Timer? _notFoundTimer;

  @override
  void dispose() {
    _notFoundTimer?.cancel();
    _positionUpdates?.cancel();
    super.dispose();
  }

  /// Puts the map, and so the pin at its centre, on [point].
  void moveTo(LatLng point) {
    final zoom = widget.controller.camera.zoom;
    widget.controller.move(point, zoom < 16 ? 16 : zoom);
    widget.onMoved(point);
  }

  /// Asks for location permission if needed, shows the dot and keeps it
  /// moving. Returns where the phone is, or null when that is not available.
  Future<LatLng?> locate() async {
    final here = await _currentPosition();
    if (!mounted || here == null) return null;
    setState(() => _myLocation = here);
    _positionUpdates ??=
        Geolocator.getPositionStream(
          locationSettings: const LocationSettings(distanceFilter: 5),
        ).listen(
          (p) {
            if (mounted) {
              setState(() => _myLocation = LatLng(p.latitude, p.longitude));
            }
          },
          onError: (Object _) {}, // keep the last known dot
        );
    return here;
  }

  Future<LatLng?> _currentPosition() async {
    try {
      // A browser asks for permission by itself when the position is read.
      if (!kIsWeb) {
        if (!await Geolocator.isLocationServiceEnabled()) return null;
        var permission = await Geolocator.checkPermission();
        if (permission == LocationPermission.denied) {
          permission = await Geolocator.requestPermission();
        }
        if (permission != LocationPermission.always &&
            permission != LocationPermission.whileInUse) {
          return null;
        }
      }
      final p = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          timeLimit: Duration(seconds: 12),
        ),
      );
      return LatLng(p.latitude, p.longitude);
    } catch (_) {
      return null; // no fix in time, or the platform refused
    }
  }

  Future<void> _useMyLocation() async {
    final here = _myLocation ?? await locate();
    if (!mounted) return;
    if (here != null) {
      moveTo(here);
      return;
    }
    setState(() => _notFound = true);
    _notFoundTimer?.cancel();
    _notFoundTimer = Timer(const Duration(seconds: 5), () {
      if (mounted) setState(() => _notFound = false);
    });
  }

  void _zoom(double step) {
    final camera = widget.controller.camera;
    widget.controller.move(camera.center, (camera.zoom + step).clamp(3, 19));
  }

  @override
  Widget build(BuildContext context) {
    final fullScreen = widget.fullScreen;
    final top = fullScreen ? MediaQuery.paddingOf(context).top + 12 : 8.0;
    final side = fullScreen ? 12.0 : 8.0;
    return Stack(
      fit: StackFit.expand,
      children: [
        FlutterMap(
          key: const Key('pin-map'),
          mapController: widget.controller,
          options: MapOptions(
            initialCenter: widget.initialCentre,
            initialZoom: 15,
            minZoom: 3,
            maxZoom: 19,
            backgroundColor: const Color(0xFFEEF1EC),
            interactionOptions: const InteractionOptions(
              flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
            ),
            onPositionChanged: (camera, hasGesture) {
              if (hasGesture) widget.onMoved(camera.center);
            },
          ),
          children: [
            // MapTiler's clean style when a key is given at run time,
            // otherwise standard OpenStreetMap (see MapConfig).
            TileLayer(
              urlTemplate: MapConfig.tileUrl,
              userAgentPackageName: 'com.example.novasys_school_frontend',
              maxNativeZoom: 19,
              // The OSM fallback gets softer colours so the pin stands out;
              // MapTiler's style is already calm.
              tileBuilder: MapConfig.usesMapTiler
                  ? null
                  : (context, tileWidget, tile) => ColorFiltered(
                      colorFilter: _softMapColours,
                      child: tileWidget,
                    ),
            ),
            MarkerLayer(
              markers: [
                ...widget.markers,
                if (_myLocation case final here?)
                  Marker(
                    point: here,
                    width: 48,
                    height: 48,
                    child: const _MyLocationDot(),
                  ),
              ],
            ),
          ],
        ),
        // The bottom padding puts the tip of the pin on the map centre.
        IgnorePointer(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.only(bottom: _pinHeight),
              child: _Pin(kind: widget.pin, placed: widget.placed),
            ),
          ),
        ),
        if (widget.hint case final hint?)
          Positioned(
            left: 12,
            bottom: 12,
            child: IgnorePointer(
              child: _label(
                hint,
                const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: _ink,
                ),
              ),
            ),
          ),
        Positioned(
          top: top,
          right: side,
          child: GestureDetector(
            onTap: () => launchUrl(MapConfig.attributionUrl),
            child: _label(
              MapConfig.attribution,
              const TextStyle(fontSize: 10, color: _ink),
            ),
          ),
        ),
        if (widget.onFullScreen case final onFullScreen?)
          Positioned(
            top: top,
            left: side,
            child: _roundButton(
              fullScreen ? Icons.close_fullscreen : Icons.open_in_full,
              fullScreen ? 'Close full screen' : 'Open the map full screen',
              () => onFullScreen(!fullScreen),
            ),
          ),
        Positioned(
          right: 12,
          bottom: widget.buttonsBottom,
          child: Column(
            children: [
              _roundButton(
                Icons.my_location,
                'Use my current location',
                _useMyLocation,
              ),
              const SizedBox(height: 14),
              _roundButton(Icons.add, 'Zoom in', () => _zoom(1)),
              const SizedBox(height: 8),
              _roundButton(Icons.remove, 'Zoom out', () => _zoom(-1)),
            ],
          ),
        ),
        if (_notFound)
          Positioned(
            top: top + 56,
            left: side,
            right: side,
            child: IgnorePointer(
              child: Center(
                child: _label(
                  'Turn on location and allow NovaSys to use it to find you.',
                  const TextStyle(fontSize: 13, color: _ink),
                ),
              ),
            ),
          ),
        if (widget.busy)
          const AbsorbPointer(
            child: ColoredBox(
              color: Color(0x66FFFFFF),
              child: Center(
                child: SizedBox(
                  width: 28,
                  height: 28,
                  child: CircularProgressIndicator(strokeWidth: 2.4),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _roundButton(IconData icon, String tooltip, VoidCallback onPressed) =>
      Material(
        color: Colors.white,
        shape: const CircleBorder(),
        elevation: 2,
        child: IconButton(
          icon: Icon(icon, color: _ink),
          tooltip: tooltip,
          onPressed: onPressed,
        ),
      );

  Widget _label(String text, TextStyle style) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Text(text, style: style),
  );
}

/// The phone's own position: a NovaSys-teal dot in a white ring, with a
/// halo that gently pulses outwards — the "you are here" mark ride apps use.
class _MyLocationDot extends StatefulWidget {
  const _MyLocationDot();

  @override
  State<_MyLocationDot> createState() => _MyLocationDotState();
}

class _MyLocationDotState extends State<_MyLocationDot>
    with SingleTickerProviderStateMixin {
  static const _teal = Color(0xFF0A7C70);

  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  )..repeat();

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Your current location',
    child: Stack(
      alignment: Alignment.center,
      children: [
        // The halo grows from the dot to the full marker size and fades out.
        AnimatedBuilder(
          animation: _pulse,
          builder: (context, _) {
            final t = Curves.easeOut.transform(_pulse.value);
            final size = 16 + 28 * t;
            return Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _teal.withValues(alpha: 0.35 * (1 - t)),
              ),
            );
          },
        ),
        Container(
          width: 16,
          height: 16,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: _teal,
            border: Border.all(color: Colors.white, width: 2.5),
            boxShadow: const [
              BoxShadow(color: Color(0x33000000), blurRadius: 3),
            ],
          ),
        ),
      ],
    ),
  );
}

/// The map pin, in the colour of what it marks.
class _Pin extends StatelessWidget {
  const _Pin({required this.kind, required this.placed});

  final PinMapPin kind;
  final bool placed;

  @override
  Widget build(BuildContext context) => CustomPaint(
    key: const Key('map-pin'),
    size: const Size(40, PinMapState._pinHeight),
    painter: _PinPainter(
      colour: !placed
          ? const Color(0xFF7C8B89)
          : kind == PinMapPin.school
          ? const Color(0xFFB64A34)
          : const Color(0xFF0A7C70),
      van: kind == PinMapPin.van,
    ),
    child: SizedBox(
      width: 40,
      height: PinMapState._pinHeight,
      child: kind == PinMapPin.van
          ? null
          : Align(
              alignment: const Alignment(0, -0.6),
              child: Icon(
                kind == PinMapPin.home ? Icons.home : Icons.school,
                color: Colors.white,
                size: 22,
              ),
            ),
    ),
  );
}

/// A pin with a white outline and, for the driver, a van symbol.
class _PinPainter extends CustomPainter {
  const _PinPainter({required this.colour, required this.van});

  final Color colour;
  final bool van;

  @override
  void paint(Canvas canvas, Size size) {
    final pin = Path()
      ..moveTo(20, 52)
      ..cubicTo(20, 52, 0, 35, 0, 20)
      ..cubicTo(0, 9, 9, 0, 20, 0)
      ..cubicTo(31, 0, 40, 9, 40, 20)
      ..cubicTo(40, 35, 20, 52, 20, 52)
      ..close();
    final outline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = Colors.white;
    canvas
      ..drawPath(pin, Paint()..color = colour)
      ..drawPath(pin, outline);
    if (!van) return;
    outline.strokeWidth = 2.2;
    canvas
      ..drawRRect(
        RRect.fromLTRBR(12, 9, 28, 26, const Radius.circular(3.5)),
        outline,
      )
      ..drawLine(const Offset(12, 17), const Offset(28, 17), outline);
  }

  @override
  bool shouldRepaint(_PinPainter old) => old.colour != colour || old.van != van;
}
