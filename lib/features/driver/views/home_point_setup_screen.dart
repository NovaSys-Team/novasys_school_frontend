import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:url_launcher/url_launcher.dart';

import '../../../app/routes.dart';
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
  static const _border = Color(0xFFDCE5E3);
  static const _pinHeight = 52.0;

  final MapController _map = MapController();

  /// True only when fetching the saved point failed, so "Try again" reloads.
  /// A failed save must not offer it: reloading could reset the pin the
  /// driver just placed back to the default.
  bool _loadFailed = false;

  @override
  void dispose() {
    _map.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    // Fetch the saved point after the first frame so the controller does
    // not notify listeners while the tree is still building.
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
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

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: homePointController,
    builder: (context, _) {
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
    },
  );

  /// The pin is fixed over the centre; dragging moves the map under it.
  Widget _mapBox() => SizedBox(
    height: 380,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: Stack(
        fit: StackFit.expand,
        children: [
          FlutterMap(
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
                homePointController.moveTo(
                  camera.center.latitude,
                  camera.center.longitude,
                );
              },
            ),
            children: [
              // Standard OpenStreetMap tiles: fine for light development use
              // under the OSM tile policy. Keyless alternatives were checked:
              // CARTO now needs an API key and OSM France blocks flutter_map.
              // For production, switch to a keyed provider such as MapTiler.
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.example.novasys_school_frontend',
                maxNativeZoom: 19,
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
            top: 8,
            right: 8,
            child: GestureDetector(
              onTap: () =>
                  launchUrl(Uri.https('www.openstreetmap.org', '/copyright')),
              child: _label(
                '© OpenStreetMap contributors',
                const TextStyle(fontSize: 10, color: _ink),
              ),
            ),
          ),
          Positioned(
            right: 12,
            bottom: 12,
            child: Column(
              children: [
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
      ),
    ),
  );

  /// A round +/- button. Zooming keeps the centre, so the pin stays put.
  Widget _zoomButton(IconData icon, String tooltip, double step) => Material(
    color: Colors.white,
    shape: const CircleBorder(),
    elevation: 2,
    child: IconButton(
      icon: Icon(icon, color: _ink),
      tooltip: tooltip,
      onPressed: () {
        final camera = _map.camera;
        _map.move(camera.center, (camera.zoom + step).clamp(3, 19));
      },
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
