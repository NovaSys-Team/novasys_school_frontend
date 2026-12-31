import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';

import '../api/map_config.dart';

/// The background every map in the app draws: MapTiler's clean style when a
/// key is given at run time, otherwise OpenStreetMap in softer colours (see
/// [MapConfig]).
class MapTiles extends StatelessWidget {
  const MapTiles({super.key});

  /// Halves the map's colour saturation and lifts it 10% towards white:
  /// the busy OpenStreetMap palette becomes calm greys and pale roads, so
  /// pins and routes stand out.
  static const _softColours = ColorFilter.matrix(<double>[
    0.5457, 0.3218, 0.0325, 0, 25.5, //
    0.0957, 0.7718, 0.0325, 0, 25.5, //
    0.0957, 0.3218, 0.4825, 0, 25.5, //
    0, 0, 0, 1, 0, //
  ]);

  @override
  Widget build(BuildContext context) => TileLayer(
    urlTemplate: MapConfig.tileUrl,
    userAgentPackageName: 'com.example.novasys_school_frontend',
    maxNativeZoom: 19,
    tileBuilder: MapConfig.usesMapTiler
        ? null
        : (context, tile, _) =>
              ColorFiltered(colorFilter: _softColours, child: tile),
  );
}
