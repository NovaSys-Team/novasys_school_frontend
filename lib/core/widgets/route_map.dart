import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:url_launcher/url_launcher.dart';

import '../api/map_config.dart';
import 'map_tiles.dart';

/// A road route from a home to a school, drawn on the app's map with the
/// whole way in view.
class RouteMap extends StatelessWidget {
  const RouteMap({
    super.key,
    required this.points,
    required this.home,
    required this.school,
    this.interactive = false,
  });

  /// The road's line, in order.
  final List<LatLng> points;
  final LatLng home;
  final LatLng school;

  /// False for a small preview inside a scrolling page, where dragging the
  /// map would stop the page from scrolling.
  final bool interactive;

  static const _teal = Color(0xFF0A7C70);
  static const _coral = Color(0xFFB64A34);

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      FlutterMap(
        // A new route needs a new view of the whole way.
        key: ValueKey((home, school, points.length)),
        options: MapOptions(
          initialCameraFit: CameraFit.coordinates(
            coordinates: [home, school, ...points],
            padding: const EdgeInsets.fromLTRB(36, 44, 36, 36),
            maxZoom: 16,
          ),
          minZoom: 3,
          maxZoom: 19,
          backgroundColor: const Color(0xFFEEF1EC),
          interactionOptions: InteractionOptions(
            flags: interactive
                ? InteractiveFlag.all & ~InteractiveFlag.rotate
                : InteractiveFlag.none,
          ),
        ),
        children: [
          const MapTiles(),
          PolylineLayer(
            polylines: [
              Polyline(
                points: points,
                strokeWidth: 5,
                color: _teal,
                borderStrokeWidth: 2,
                borderColor: Colors.white,
              ),
            ],
          ),
          MarkerLayer(
            markers: [
              _marker(home, 'Home', Icons.home, _teal),
              _marker(school, 'School', Icons.school, _coral),
            ],
          ),
        ],
      ),
      Positioned(
        right: 0,
        bottom: 0,
        child: GestureDetector(
          onTap: () => launchUrl(MapConfig.attributionUrl),
          child: ColoredBox(
            color: const Color(0xE6FFFFFF),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
              child: Text(
                MapConfig.attribution,
                style: const TextStyle(fontSize: 10, color: Color(0xFF0F2A29)),
              ),
            ),
          ),
        ),
      ),
    ],
  );

  static Marker _marker(
    LatLng point,
    String label,
    IconData icon,
    Color color,
  ) => Marker(
    point: point,
    width: 34,
    height: 34,
    child: Semantics(
      label: label,
      child: CircleAvatar(
        backgroundColor: Colors.white,
        child: CircleAvatar(
          radius: 14,
          backgroundColor: color,
          foregroundColor: Colors.white,
          child: Icon(icon, size: 17),
        ),
      ),
    ),
  );
}
