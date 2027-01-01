import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:novasys_school_frontend/features/parent/models/bus_path.dart';

/// A point some metres to the east and north of a place in Colombo.
LatLng _at(double east, double north) =>
    LatLng(6.9 + north / 110574, 79.88 + east / (111320 * cos(6.9 * pi / 180)));

/// 200 m north, a right turn, and 200 m east.
final _road = [_at(0, 0), _at(0, 200), _at(200, 200)];

const _north = 0.0;
const _east = pi / 2;

Matcher _near(LatLng place) => predicate<LatLng>(
  (point) => BusPath.metresBetween(point, place) < 1,
  'is within 1 m of $place',
);

void main() {
  test('the bus takes the corner and does not cut it', () {
    final path = BusPath.between(_at(0, 150), _at(50, 200), _road);

    expect(path.length, closeTo(100, .5));
    expect(path.at(0), _near(_at(0, 150)));
    expect(path.at(.5), _near(_at(0, 200)));
    expect(path.at(1), _near(_at(50, 200)));
  });

  test('it turns with the road', () {
    final path = BusPath.between(_at(0, 150), _at(50, 200), _road);

    expect(path.headingAt(.1), closeTo(_north, .01));
    // In the corner it is halfway through the turn.
    expect(path.headingAt(.5), closeTo(pi / 4, .01));
    expect(path.headingAt(.9), closeTo(_east, .01));
  });

  test('a position a little beside the road is put on it', () {
    final path = BusPath.between(_at(0, 50), _at(12, 100), _road);
    expect(path.at(1), _near(_at(0, 100)));
    expect(BusPath.onRoad(_at(12, 100), _road), _near(_at(0, 100)));
  });

  test('a bus on another street is not put on the road', () {
    final path = BusPath.between(_at(60, 50), _at(60, 100), _road);
    expect(path.at(1), _near(_at(60, 100)));
    expect(path.headingAt(.5), closeTo(_north, .01));
    expect(BusPath.onRoad(_at(60, 100), _road), _at(60, 100));
  });

  test('a waiting bus does not turn around when GPS wanders', () {
    final back = BusPath.between(_at(0, 100), _at(0, 85), _road);
    expect(back.at(1), _near(_at(0, 100)));
    expect(back.headingAt(1), isNull);

    final offRoad = BusPath.between(_at(60, 50), _at(65, 45), _road);
    expect(offRoad.headingAt(1), isNull);
  });

  test('a bus that really drives back follows the road back', () {
    final path = BusPath.between(_at(50, 200), _at(0, 150), _road);
    expect(path.at(.5), _near(_at(0, 200)));
    expect(path.headingAt(.9)!.abs(), closeTo(pi, .01));
  });

  test('a road that comes back past the same place is not driven twice', () {
    final loop = [
      _at(0, 0),
      _at(0, 300),
      _at(20, 300),
      _at(20, 0), // back down, 20 m beside the way up
    ];
    final path = BusPath.between(_at(0, 50), _at(18, 60), loop);
    expect(path.length, lessThan(30));
  });

  test('without a road it drives straight', () {
    final path = BusPath.between(_at(0, 0), _at(100, 0), const []);
    expect(path.at(.5), _near(_at(50, 0)));
    expect(path.headingAt(.5), closeTo(_east, .01));
    expect(BusPath.roadHeading(_at(0, 0), const []), 0);
  });
}
