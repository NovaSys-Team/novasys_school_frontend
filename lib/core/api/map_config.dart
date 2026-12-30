/// Which map pictures (tiles) the app's maps draw.
///
/// With a MapTiler key the maps use MapTiler's clean "Bright" style, the
/// familiar look of ride apps. The key is never written in code; pass it when
/// running the app, for example from a private file outside the project:
///   flutter run --dart-define-from-file=C:\path\outside\repo\novasys_maps.json
/// where that file holds `{"MAPTILER_KEY": "your-key"}`.
///
/// Without a key (a teammate's build, the tests) the maps fall back to the
/// standard OpenStreetMap tiles, so nothing breaks.
abstract final class MapConfig {
  static const _mapTilerKey = String.fromEnvironment('MAPTILER_KEY');

  /// MapTiler style id. bright-v2 (default) is the familiar ride-app look:
  /// light cream ground, yellow main roads, blue water, green parks, faint
  /// buildings. Others to try: streets-v2, bright-v2-pastel, streets-v2-light
  /// (all grey).
  static const _mapTilerStyle = String.fromEnvironment(
    'MAPTILER_STYLE',
    defaultValue: 'bright-v2',
  );

  static bool get usesMapTiler => _mapTilerKey.isNotEmpty;

  /// Tile URL for flutter_map's TileLayer.
  static String get tileUrl => usesMapTiler
      ? 'https://api.maptiler.com/maps/$_mapTilerStyle/256/{z}/{x}/{y}@2x.png'
            '?key=$_mapTilerKey'
      : 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';

  /// The credit the map provider requires on screen.
  static String get attribution => usesMapTiler
      ? '© MapTiler © OpenStreetMap contributors'
      : '© OpenStreetMap contributors';

  /// Where tapping the credit leads.
  static Uri get attributionUrl => usesMapTiler
      ? Uri.https('www.maptiler.com', '/copyright/')
      : Uri.https('www.openstreetmap.org', '/copyright');
}
