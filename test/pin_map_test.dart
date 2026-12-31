import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:novasys_school_frontend/core/widgets/pin_map.dart';

/// The one map behind the driver's home point and a child's pickup point.
void main() {
  const start = LatLng(6.9, 79.9);
  final map = find.byKey(const Key('pin-map'));

  late MapController controller;
  late List<LatLng> moves;
  setUp(() {
    controller = MapController();
    moves = [];
  });

  Widget screen({bool busy = false, ValueChanged<bool>? onFullScreen}) =>
      MaterialApp(
        home: Scaffold(
          body: PinMap(
            controller: controller,
            initialCentre: start,
            onMoved: moves.add,
            busy: busy,
            onFullScreen: onFullScreen,
          ),
        ),
      );

  Future<void> drag(WidgetTester tester) async {
    await tester.dragFrom(tester.getCenter(map), const Offset(-60, 40));
    await tester.pump(const Duration(milliseconds: 500));
  }

  testWidgets('reports exactly the point under the pin', (tester) async {
    await tester.pumpWidget(screen());
    await drag(tester);

    expect(moves, isNotEmpty);
    expect(moves.last, controller.camera.center);
    expect(moves.last, isNot(start));
  });

  testWidgets('zooming keeps the pin where it is', (tester) async {
    await tester.pumpWidget(screen());
    await tester.tap(find.byTooltip('Zoom in'));
    await tester.tap(find.byTooltip('Zoom in'));
    await tester.pump();

    expect(controller.camera.zoom, 17);
    expect(controller.camera.center.latitude, closeTo(start.latitude, 1e-9));
    expect(moves, isEmpty);
  });

  testWidgets('cannot be moved while busy', (tester) async {
    await tester.pumpWidget(screen(busy: true));
    await drag(tester);
    expect(moves, isEmpty);
  });

  testWidgets('says so on the map when the phone cannot be found', (
    tester,
  ) async {
    final messenger = tester.binding.defaultBinaryMessenger;
    for (final name in ['geolocator', 'geolocator_android']) {
      final channel = MethodChannel('flutter.baseflow.com/$name');
      messenger.setMockMethodCallHandler(channel, (_) async => false);
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    }
    await tester.pumpWidget(screen());
    await tester.tap(find.byTooltip('Use my current location'));
    await tester.pump();
    await tester.pump();

    expect(find.textContaining('Turn on location'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
    expect(moves, isEmpty);

    await tester.pump(const Duration(seconds: 6));
    expect(find.textContaining('Turn on location'), findsNothing);
  });

  testWidgets('offers full screen only where the screen supports it', (
    tester,
  ) async {
    await tester.pumpWidget(screen());
    expect(find.byTooltip('Open the map full screen'), findsNothing);

    final asked = <bool>[];
    await tester.pumpWidget(screen(onFullScreen: asked.add));
    await tester.tap(find.byTooltip('Open the map full screen'));
    expect(asked, [true]);
  });
}
