import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:url_launcher/url_launcher.dart';

import '../../../app/routes.dart';
import '../../../core/api/map_config.dart';
import '../controllers/home_point_controller.dart';
import '../controllers/profile_setup_controller.dart';
import '../widgets/setup_page.dart';

class HomePointSetupScreen extends StatefulWidget {
  const HomePointSetupScreen({super.key});

  @override
  State<HomePointSetupScreen> createState() => _HomePointSetupScreenState();
}

class _HomePointSetupScreenState extends State<HomePointSetupScreen> {
  static const _ink = Color(0xFF0F2A29);
  static const _teal = Color(0xFF0A7C70);
  static const _border = Color(0xFFDCE5E3);
  static const _pinHeight = 52.0;

  /// Halves the map's colour saturation and lifts it 10% towards white:
  /// the busy OpenStreetMap palette becomes calm greys and pale roads.
  static const _softMapColours = ColorFilter.matrix(<double>[
    0.5457, 0.3218, 0.0325, 0, 25.5, //
    0.0957, 0.7718, 0.0325, 0, 25.5, //
    0.0957, 0.3218, 0.4825, 0, 25.5, //
    0, 0, 0, 1, 0, //
  ]);

  final MapController _map = MapController();

  /// True only when fetching the saved point failed, so "Try again" reloads.
  /// A failed save must not offer it: reloading could reset the pin the
  /// driver just placed back to the default.
  bool _loadFailed = false;

  /// Where the phone is right now (the blue dot), or null when unknown.
  LatLng? _myLocation;
  StreamSubscription<Position>? _positionUpdates;

  /// Set once the driver drags the map, so a late GPS fix never yanks the
  /// pin away from a spot they chose.
  bool _driverMovedPin = false;

  @override
  void dispose() {
    _positionUpdates?.cancel();
    _map.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    // Fetch the saved point after the first frame so the controller does
    // not notify listeners while the tree is still building. Then find the
    // phone: a driver with no saved point starts with the pin where they are.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _load();
      await _startMyLocation(centreIfNew: true);
    });
  }

  /// Asks for location permission if needed, shows the blue dot and keeps
  /// it moving. Returns false when the location is not available.
  Future<bool> _startMyLocation({bool centreIfNew = false}) async {
    final here = await _currentPosition();
    if (!mounted || here == null) return false;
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
    if (centreIfNew &&
        !homePointController.hasSaved &&
        !_loadFailed &&
        !_driverMovedPin) {
      _moveTo(here);
    }
    return true;
  }

  Future<LatLng?> _currentPosition() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return null;
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission != LocationPermission.always &&
          permission != LocationPermission.whileInUse) {
        return null;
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

  /// Puts the map, and so the pin at its centre, on [point].
  void _moveTo(LatLng point) {
    final zoom = _map.camera.zoom < 16 ? 16.0 : _map.camera.zoom;
    _map.move(point, zoom);
    homePointController.moveTo(point.latitude, point.longitude);
  }

  /// The "my location" button: pin to where the phone is now.
  Future<void> _useMyLocation() async {
    final messenger = ScaffoldMessenger.of(context);
    final here = _myLocation;
    if (here != null) {
      _moveTo(here);
      return;
    }
    final found = await _startMyLocation();
    if (!mounted) return;
    if (found && _myLocation != null) {
      _moveTo(_myLocation!);
    } else {
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Turn on location and allow NovaSys to use it to find you.',
          ),
        ),
      );
    }
  }

  Future<void> _load() async {
    await homePointController.load();
    if (!mounted) return;
    setState(() => _loadFailed = homePointController.error != null);
    _map.move(
      LatLng(homePointController.latitude, homePointController.longitude),
      15,
    );
  }

  /// True while the map fills the whole screen for precise placement.
  bool _fullScreen = false;

  /// Keeps the one FlutterMap (and its camera) alive when it moves between
  /// the small box and the full-screen view.
  final _mapKey = GlobalKey();

  void _setFullScreen(bool value) => setState(() => _fullScreen = value);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: homePointController,
    builder: (context, _) => PopScope(
      // In full screen, the system back button only closes full screen.
      canPop: !_fullScreen,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _fullScreen) _setFullScreen(false);
      },
      child: _fullScreen ? _fullScreenView() : _setupView(context),
    ),
  );

  Widget _setupView(BuildContext context) {
    final busy = homePointController.loading || homePointController.saving;
    return SetupPage(
      currentStep: 3,
      title: 'Your home point',
      nextLabel: homePointController.saving ? 'Saving…' : 'Finish setup',
      onBack: () {
        if (context.canPop()) {
          context.pop();
        } else {
          context.go(AppRoutes.driverSchoolsSetup);
        }
      },
      onNext: busy ? null : () => _finish(context),
      onFinishLater: () {
        if (context.canPop()) context.pop();
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Where your van starts each morning and parks after the '
            'afternoon trip. It’s used to plan your route and is never '
            'shown to parents.',
            style: TextStyle(
              fontSize: 14,
              height: 1.4,
              color: Color(0xFF4A5D5B),
            ),
          ),
          const SizedBox(height: 16),
          _mapBox(),
          const SizedBox(height: 16),
          const Text(
            'Address',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: _ink,
            ),
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _border),
            ),
            child: Text(
              homePointController.address ??
                  'Pin: ${homePointController.coordinatesLabel}',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: _ink,
              ),
            ),
          ),
          if (homePointController.error != null) ...[
            const SizedBox(height: 10),
            Text(
              homePointController.error!,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Color(0xFFC0392B),
              ),
            ),
            if (_loadFailed)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: _load,
                  child: const Text('Try again'),
                ),
              ),
          ],
        ],
      ),
    );
  }

  /// The map filling the screen, with a card to confirm the spot.
  Widget _fullScreenView() => Scaffold(
    body: Stack(
      children: [
        Positioned.fill(child: _mapStack(fullScreen: true)),
        Positioned(left: 0, right: 0, bottom: 0, child: _confirmCard()),
      ],
    ),
  );

  Widget _confirmCard() => Container(
    decoration: const BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      boxShadow: [BoxShadow(color: Color(0x22000000), blurRadius: 12)],
    ),
    child: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Your home point',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: _ink,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Drag the map to put the pin where your van parks.',
              style: TextStyle(fontSize: 13, color: Color(0xFF4A5D5B)),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(Icons.location_on, color: _teal, size: 22),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    homePointController.address ??
                        'Pin: ${homePointController.coordinatesLabel}',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: _ink,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 52,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: _teal,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                onPressed: () => _setFullScreen(false),
                child: const Text(
                  'Use this spot',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  /// The small map in the setup page.
  Widget _mapBox() => SizedBox(
    height: 380,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: _mapStack(fullScreen: false),
    ),
  );

  /// The map with its pin and buttons. The pin is fixed over the centre;
  /// dragging moves the map under it. Shared by the small box and full
  /// screen, so switching keeps the same camera, pin and location dot.
  Widget _mapStack({required bool fullScreen}) {
    final top = fullScreen ? MediaQuery.paddingOf(context).top + 12 : 8.0;
    // In full screen the buttons sit above the confirm card.
    final buttonsBottom = fullScreen ? 250.0 : 12.0;
    return Stack(
      fit: StackFit.expand,
      children: [
        FlutterMap(
          key: _mapKey,
          mapController: _map,
          options: MapOptions(
            initialCenter: LatLng(
              homePointController.latitude,
              homePointController.longitude,
            ),
            initialZoom: 15,
            minZoom: 3,
            maxZoom: 19,
            backgroundColor: const Color(0xFFEEF1EC),
            interactionOptions: const InteractionOptions(
              flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
            ),
            onPositionChanged: (camera, hasGesture) {
              if (!hasGesture) return;
              _driverMovedPin = true;
              homePointController.moveTo(
                camera.center.latitude,
                camera.center.longitude,
              );
            },
          ),
          children: [
            // MapTiler's clean style when a key is given at run time,
            // otherwise standard OpenStreetMap (see MapConfig).
            TileLayer(
              urlTemplate: MapConfig.tileUrl,
              userAgentPackageName: 'com.example.novasys_school_frontend',
              maxNativeZoom: 19,
              // The OSM fallback gets softer colours so the teal pin
              // stands out; MapTiler's style is already calm.
              tileBuilder: MapConfig.usesMapTiler
                  ? null
                  : (context, tileWidget, tile) => ColorFiltered(
                      colorFilter: _softMapColours,
                      child: tileWidget,
                    ),
            ),
            // The blue "you are here" dot, like ride apps.
            if (_myLocation != null)
              MarkerLayer(
                markers: [
                  Marker(
                    point: _myLocation!,
                    width: 48,
                    height: 48,
                    child: const _MyLocationDot(),
                  ),
                ],
              ),
          ],
        ),
        // The bottom padding puts the tip of the pin on the map centre.
        const IgnorePointer(
          child: Center(
            child: Padding(
              padding: EdgeInsets.only(bottom: _pinHeight),
              child: CustomPaint(
                key: Key('home-point-pin'),
                size: Size(40, _pinHeight),
                painter: _PinPainter(),
              ),
            ),
          ),
        ),
        if (!fullScreen)
          Positioned(
            left: 12,
            bottom: 12,
            child: IgnorePointer(
              child: _label(
                'Drag the map to move the pin',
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
          right: fullScreen ? 12 : 8,
          child: GestureDetector(
            onTap: () => launchUrl(MapConfig.attributionUrl),
            child: _label(
              MapConfig.attribution,
              const TextStyle(fontSize: 10, color: _ink),
            ),
          ),
        ),
        // Open / close full screen.
        Positioned(
          top: fullScreen ? top : 8,
          left: fullScreen ? 12 : 8,
          child: fullScreen
              ? _roundButton(
                  Icons.close_fullscreen,
                  'Close full screen',
                  () => _setFullScreen(false),
                )
              : _roundButton(
                  Icons.open_in_full,
                  'Open the map full screen',
                  () => _setFullScreen(true),
                ),
        ),
        Positioned(
          right: 12,
          bottom: buttonsBottom,
          child: Column(
            children: [
              _roundButton(
                Icons.my_location,
                'Use my current location',
                _useMyLocation,
              ),
              const SizedBox(height: 14),
              _zoomButton(Icons.add, 'Zoom in', 1),
              const SizedBox(height: 8),
              _zoomButton(Icons.remove, 'Zoom out', -1),
            ],
          ),
        ),
        // While loading or saving, this overlay swallows touches: a drag now
        // would be overwritten by the loaded point, or would leave the map
        // showing a different spot from the one being saved.
        if (homePointController.loading || homePointController.saving)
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

  /// A round +/- button. Zooming keeps the centre, so the pin stays put.
  Widget _zoomButton(IconData icon, String tooltip, double step) =>
      _roundButton(icon, tooltip, () {
        final camera = _map.camera;
        _map.move(camera.center, (camera.zoom + step).clamp(3, 19));
      });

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

  Future<void> _finish(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);

    final saved = await homePointController.save();
    if (!saved) {
      if (!mounted) return;
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            homePointController.error ?? 'Could not save your home point.',
          ),
        ),
      );
      return;
    }

    final ok = await profileSetup.completeSetup();
    debugPrint('Profile setup complete!');
    if (!mounted) return;
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Setup complete! Driver home coming soon.'
              : profileSetup.error ?? 'Could not mark setup complete.',
        ),
      ),
    );
  }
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

/// Teal map pin with a white outline and a van symbol.
class _PinPainter extends CustomPainter {
  const _PinPainter();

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
      ..drawPath(pin, Paint()..color = const Color(0xFF0A7C70))
      ..drawPath(pin, outline);
    outline.strokeWidth = 2.2;
    canvas
      ..drawRRect(
        RRect.fromLTRBR(12, 9, 28, 26, const Radius.circular(3.5)),
        outline,
      )
      ..drawLine(const Offset(12, 17), const Offset(28, 17), outline);
  }

  @override
  bool shouldRepaint(_PinPainter oldDelegate) => false;
}
