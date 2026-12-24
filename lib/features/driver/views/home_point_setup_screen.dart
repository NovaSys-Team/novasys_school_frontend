import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:url_launcher/url_launcher.dart';

import '../../../app/routes.dart';
import '../controllers/profile_setup_controller.dart';
import '../widgets/setup_page.dart';

class HomePointSetupScreen extends StatelessWidget {
  const HomePointSetupScreen({super.key});

  static const _ink = Color(0xFF0F2A29);
  static const _border = Color(0xFFDCE5E3);
  static const _pinHeight = 52.0;

  @override
  Widget build(BuildContext context) => SetupPage(
    currentStep: 3,
    title: 'Your home point',
    nextLabel: 'Finish setup',
    onBack: () {
      if (context.canPop()) {
        context.pop();
      } else {
        context.go(AppRoutes.driverSchoolsSetup);
      }
    },
    onNext: () => _finish(context),
    onFinishLater: () {
      if (context.canPop()) context.pop();
    },
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Where your van starts each morning and parks after the afternoon '
          'trip. It’s used to plan your route and is never shown to parents.',
          style: TextStyle(fontSize: 14, height: 1.4, color: Color(0xFF4A5D5B)),
        ),
        const SizedBox(height: 16),
        _map(),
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
            profileSetup.homePoint.address,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: _ink,
            ),
          ),
        ),
      ],
    ),
  );

  /// The pin is fixed over the centre; dragging moves the map under it.
  Widget _map() => SizedBox(
    height: 260,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: Stack(
        fit: StackFit.expand,
        children: [
          FlutterMap(
            options: MapOptions(
              initialCenter: LatLng(
                profileSetup.homePoint.latitude,
                profileSetup.homePoint.longitude,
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
                profileSetup.setHomePoint(
                  camera.center.latitude,
                  camera.center.longitude,
                );
              },
            ),
            children: [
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
        ],
      ),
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
    final ok = await profileSetup.completeSetup();
    debugPrint('Profile setup complete!');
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
