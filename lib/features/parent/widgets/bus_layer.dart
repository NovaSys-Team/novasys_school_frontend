import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart'
    show MapCamera, Marker, MarkerLayer;
import 'package:latlong2/latlong.dart' show LatLng;

import '../models/bus_path.dart';
import '../services/bus_location_api.dart';

/// The bus on the map, seen from above. It drives along the road to each new
/// position in the time until the next one is asked for.
class BusLayer extends StatefulWidget {
  const BusLayer({
    super.key,
    required this.bus,
    required this.road,
    required this.every,
  });

  final BusPosition bus;

  /// The road of the trip in driving direction. Empty when it is not known.
  final List<LatLng> road;

  /// How often a new position comes.
  final Duration every;

  @override
  State<BusLayer> createState() => _BusLayerState();
}

class _BusLayerState extends State<BusLayer>
    with SingleTickerProviderStateMixin {
  /// Further than a bus drives between two positions. After such a gap, for
  /// example without signal, driving there would show it racing.
  static const _tooFarToDrive = 500;

  /// The part of the drive in which it turns to its new direction.
  static const _turning = .2;

  late final _drive = AnimationController(vsync: this, duration: widget.every);
  late BusPath _path = BusPath.at(
    BusPath.onRoad(widget.bus.point, widget.road),
  );
  late double _startHeading = BusPath.roadHeading(
    widget.bus.point,
    widget.road,
  );

  LatLng get _point => _path.at(_drive.value);

  double get _heading {
    final heading = _path.headingAt(_drive.value);
    if (heading == null) return _startHeading;
    // The short way round: from 350° to 10° is 20°, not 340°.
    final turn = math.atan2(
      math.sin(heading - _startHeading),
      math.cos(heading - _startHeading),
    );
    return _startHeading + turn * math.min(1, _drive.value / _turning);
  }

  @override
  void didUpdateWidget(BusLayer old) {
    super.didUpdateWidget(old);
    final next = widget.bus.point;
    if (next == old.bus.point) return;
    final from = _point;
    final heading = _heading;
    if (BusPath.metresBetween(from, next) > _tooFarToDrive ||
        MediaQuery.disableAnimationsOf(context)) {
      final way = BusPath.between(from, next, widget.road);
      _startHeading = way.headingAt(1) ?? heading;
      _path = BusPath.at(way.at(1));
      _drive.value = 1;
    } else {
      _startHeading = heading;
      _path = BusPath.between(from, next, widget.road);
      _drive.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _drive.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Small over the whole city, larger between the houses.
    final zoom = ((MapCamera.of(context).zoom - 13) / 5).clamp(0.0, 1.0);
    final length = lerpDouble(36, 66, zoom)!;
    return AnimatedBuilder(
      animation: _drive,
      builder: (_, _) => MarkerLayer(
        markers: [
          Marker(
            point: _point,
            width: length,
            height: length,
            child: Semantics(
              label: 'Bus',
              child: Transform.rotate(
                angle: _heading,
                child: EverySecond(
                  builder: (_) =>
                      BusFromAbove(length: length, live: widget.bus.isLive),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A yellow school bus from above with its front up. Grey when its position is
/// old.
class BusFromAbove extends StatelessWidget {
  const BusFromAbove({super.key, required this.length, this.live = true});

  final double length;
  final bool live;

  @override
  Widget build(BuildContext context) => Center(
    child: CustomPaint(
      size: Size(length * _BusPainter.width / _BusPainter.height, length),
      painter: _BusPainter(live: live),
    ),
  );
}

class _BusPainter extends CustomPainter {
  const _BusPainter({required this.live});

  final bool live;

  /// The bus is drawn on a sheet of this size and then scaled.
  static const width = 42.0;
  static const height = 96.0;

  static const _glass = Color(0xFF22343D);
  static const _rubber = Color(0xFF1B1F22);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / width, size.height / height);
    final side = live ? const Color(0xFFE39A00) : const Color(0xFF7C8785);
    final roof = live ? const Color(0xFFFFC627) : const Color(0xFFA9B3B1);
    final light = live ? const Color(0xFFFFDB6E) : const Color(0xFFC3CBC9);
    final line = live ? const Color(0xFF8A5B00) : const Color(0xFF4F5957);
    final fill = Paint()..isAntiAlias = true;

    void box(double x, double y, double w, double h, double r, Color color) =>
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x, y, w, h),
            Radius.circular(r),
          ),
          fill..color = color,
        );

    final body = RRect.fromLTRBAndCorners(
      5,
      2,
      37,
      94,
      topLeft: const Radius.circular(11),
      topRight: const Radius.circular(11),
      bottomLeft: const Radius.circular(6),
      bottomRight: const Radius.circular(6),
    );
    canvas.drawRRect(
      body.inflate(2),
      Paint()
        ..color = const Color(0x73000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );

    for (final y in [19.0, 68.0]) {
      box(3, y, 5, 14, 2, _rubber);
      box(34, y, 5, 14, 2, _rubber);
    }
    // Mirrors.
    box(0, 15, 6, 4, 2, _rubber);
    box(36, 15, 6, 4, 2, _rubber);

    // The roof is round, so it is lighter in the middle.
    canvas.drawRRect(
      body,
      Paint()
        ..shader = LinearGradient(
          colors: [side, roof, light, roof, side],
          stops: const [0, .2, .5, .8, 1],
        ).createShader(body.outerRect),
    );
    canvas.drawRRect(
      body,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = line,
    );

    // Lights.
    box(8, 3.5, 7, 3.2, 1.6, const Color(0xFFFFFBE6));
    box(27, 3.5, 7, 3.2, 1.6, const Color(0xFFFFFBE6));
    box(8, 90.5, 7, 2.6, 1.2, const Color(0xFFD8332A));
    box(27, 90.5, 7, 2.6, 1.2, const Color(0xFFD8332A));

    // Windscreen, with a little sky in it.
    final windscreen = Path()
      ..moveTo(8.5, 17)
      ..quadraticBezierTo(21, 10, 33.5, 17)
      ..lineTo(31, 27)
      ..quadraticBezierTo(21, 23.5, 11, 27)
      ..close();
    canvas.drawPath(windscreen, fill..color = _glass);
    canvas.drawPath(
      Path()
        ..moveTo(12, 17)
        ..lineTo(18, 14.8)
        ..lineTo(15.5, 24.2)
        ..lineTo(13, 24.8)
        ..close(),
      fill..color = const Color(0x59FFFFFF),
    );

    // Side windows and the rear window.
    for (var y = 31.0; y < 78; y += 12) {
      box(6.4, y, 3, 10, 1, _glass);
      box(32.6, y, 3, 10, 1, _glass);
    }
    box(11, 84, 20, 4, 1.6, _glass);

    // Ribs and a hatch on the roof.
    final rib = Paint()
      ..strokeWidth = 1
      ..color = line.withValues(alpha: .35);
    for (final y in [34.0, 42.0, 66.0, 74.0]) {
      canvas.drawLine(Offset(13, y), Offset(29, y), rib);
    }
    box(15, 48, 12, 12, 2, light);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(15, 48, 12, 12),
        const Radius.circular(2),
      ),
      rib..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(_BusPainter old) => old.live != live;
}

/// Builds its child again every second, for what changes with the age of the
/// bus position.
class EverySecond extends StatefulWidget {
  const EverySecond({super.key, required this.builder});

  final WidgetBuilder builder;

  @override
  State<EverySecond> createState() => _EverySecondState();
}

class _EverySecondState extends State<EverySecond> {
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
