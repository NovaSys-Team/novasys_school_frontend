import 'dart:math' as math;

import 'package:latlong2/latlong.dart' show LatLng;

/// The way the bus is drawn from one GPS position to the next: along the road
/// when it is on it, so it takes the corners, and straight when it is not.
class BusPath {
  BusPath._(this._points, {this.turns = true}) {
    var length = 0.0;
    _lengths.add(0);
    for (var i = 1; i < _points.length; i++) {
      length += metresBetween(_points[i - 1], _points[i]);
      _lengths.add(length);
    }
  }

  /// Stays where it is.
  factory BusPath.at(LatLng point) => BusPath._([point]);

  factory BusPath.between(LatLng from, LatLng to, List<LatLng> road) {
    final straight = metresBetween(from, to);
    final start = _nearest(from, road);
    final end = _nearest(to, road);
    if (start != null && end != null && start.isOnRoad && end.isOnRoad) {
      final way = end.along - start.along;
      // GPS wanders a little. A bus waiting at a stop must not turn around.
      if (way <= 0 && way > -_wander) return BusPath.at(from);
      // Where the road passes the same place twice, the nearest piece can be
      // the wrong one. The way is then much longer than it should be.
      if (way.abs() <= straight * 3 + 50) {
        return BusPath._([
          from,
          if (way > 0)
            ...road.sublist(start.piece + 1, end.piece + 1)
          else
            ...road.sublist(end.piece + 1, start.piece + 1).reversed,
          end.point,
        ]);
      }
    }
    return BusPath._([from, to], turns: straight >= _offRoadTurn);
  }

  /// How far from the road a GPS position may be to count as on it.
  static const _onRoad = 30.0;
  static const _wander = 30.0;

  /// Off the road, a shorter move says nothing about the direction.
  static const _offRoadTurn = 15.0;

  /// The bus looks this far back and ahead for its direction, so it turns
  /// through a corner and not on one spot.
  static const _look = 8.0;

  final List<LatLng> _points;
  final _lengths = <double>[];
  final bool turns;

  double get length => _lengths.last;

  /// The place after [part] of the way, from 0 to 1.
  LatLng at(double part) => _atMetres(part * length);

  /// The direction there in radians, clockwise from north. Null when the way
  /// is too short to tell, and the bus should keep the direction it had.
  double? headingAt(double part) {
    if (!turns) return null;
    final metres = part * length;
    final behind = _atMetres(metres - _look);
    final ahead = _atMetres(metres + _look);
    return metresBetween(behind, ahead) < 1 ? null : bearing(behind, ahead);
  }

  LatLng _atMetres(double metres) {
    if (metres <= 0) return _points.first;
    if (metres >= length) return _points.last;
    var i = 1;
    while (_lengths[i] < metres) {
      i++;
    }
    final part = (metres - _lengths[i - 1]) / (_lengths[i] - _lengths[i - 1]);
    return _between(_points[i - 1], _points[i], part);
  }

  /// [point] moved onto the road when it is close to it.
  static LatLng onRoad(LatLng point, List<LatLng> road) {
    final nearest = _nearest(point, road);
    return nearest != null && nearest.isOnRoad ? nearest.point : point;
  }

  /// The direction of the road near [point]. North without a road.
  static double roadHeading(LatLng point, List<LatLng> road) {
    final nearest = _nearest(point, road);
    return nearest == null
        ? 0
        : bearing(road[nearest.piece], road[nearest.piece + 1]);
  }

  static double metresBetween(LatLng a, LatLng b) {
    final (east, north) = _metres(a, b);
    return math.sqrt(east * east + north * north);
  }

  static double bearing(LatLng from, LatLng to) {
    final (east, north) = _metres(from, to);
    return math.atan2(east, north);
  }

  /// How far [b] is to the east and north of [a]. On a flat map, which is
  /// exact enough inside one city.
  static (double, double) _metres(LatLng a, LatLng b) => (
    (b.longitude - a.longitude) * 111320 * math.cos(a.latitude * math.pi / 180),
    (b.latitude - a.latitude) * 110574,
  );

  static LatLng _between(LatLng a, LatLng b, double part) => LatLng(
    a.latitude + (b.latitude - a.latitude) * part,
    a.longitude + (b.longitude - a.longitude) * part,
  );

  static _OnRoad? _nearest(LatLng point, List<LatLng> road) {
    _OnRoad? best;
    var along = 0.0;
    for (var i = 0; i + 1 < road.length; i++) {
      final (east, north) = _metres(road[i], road[i + 1]);
      final (toEast, toNorth) = _metres(road[i], point);
      final square = east * east + north * north;
      if (square == 0) continue;
      final part = (toEast * east + toNorth * north) / square;
      final onPiece = part < 1e-9
          ? road[i]
          : part > 1 - 1e-9
          ? road[i + 1]
          : _between(road[i], road[i + 1], part);
      final off = metresBetween(point, onPiece);
      final pieceLength = math.sqrt(square);
      if (best == null || off < best.off) {
        best = _OnRoad(
          i,
          onPiece,
          along + part.clamp(0.0, 1.0) * pieceLength,
          off,
        );
      }
      along += pieceLength;
    }
    return best;
  }
}

/// The place on the road nearest to a point.
class _OnRoad {
  const _OnRoad(this.piece, this.point, this.along, this.off);

  /// Between road point [piece] and the next one.
  final int piece;
  final LatLng point;

  /// Metres from the start of the road.
  final double along;

  /// Metres beside the road.
  final double off;

  bool get isOnRoad => off <= BusPath._onRoad;
}
