import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:novasys_school_frontend/features/auth/controllers/demo_auth_controller.dart';
import 'package:novasys_school_frontend/features/auth/models/email_verification.dart';
import 'package:novasys_school_frontend/features/driver/controllers/home_point_controller.dart';
import 'package:novasys_school_frontend/features/driver/services/home_point_api.dart';
import 'package:novasys_school_frontend/features/driver/views/home_point_setup_screen.dart';

import 'support/fake_home_point_api.dart';
import 'support/sign_in.dart';

/// The driver's home point screen on the shared map.
void main() {
  setUp(() async {
    demoAuth.reset();
    await signInAs(ProfileRole.driver);
    homePointController.api = FakeHomePointApi()
      ..stored = const HomePointData(
        latitude: 6.9094,
        longitude: 79.894,
        address: 'Rajagiriya',
      );
  });
  tearDown(() {
    demoAuth.reset();
    homePointController.api = HomePointApi();
  });

  final map = find.byKey(const Key('pin-map'));

  Future<void> open(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(home: HomePointSetupScreen()));
    await tester.pumpAndSettle();
  }

  MapCamera camera(WidgetTester tester) =>
      tester.widget<FlutterMap>(map).mapController!.camera;

  testWidgets('opens at the saved home point', (tester) async {
    await open(tester);

    expect(find.text('Rajagiriya'), findsOneWidget);
    expect(camera(tester).center.latitude, closeTo(6.9094, 1e-6));
    expect(camera(tester).center.longitude, closeTo(79.894, 1e-6));
  });

  testWidgets('full screen keeps the pin and zoom, both ways', (tester) async {
    await open(tester);
    await tester.tap(find.byTooltip('Zoom in'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Open the map full screen'));
    await tester.pumpAndSettle();

    expect(find.text('Finish setup'), findsNothing);
    expect(camera(tester).zoom, 16);
    expect(camera(tester).center.latitude, closeTo(6.9094, 1e-6));

    await tester.dragFrom(tester.getCenter(map), const Offset(-60, 40));
    await tester.pumpAndSettle();
    final chosen = camera(tester).center;
    await tester.tap(find.text('Use this spot'));
    await tester.pumpAndSettle();

    expect(find.text('Finish setup'), findsOneWidget);
    expect(camera(tester).center.latitude, closeTo(chosen.latitude, 1e-9));
    expect(homePointController.latitude, closeTo(chosen.latitude, 1e-9));
    expect(homePointController.longitude, closeTo(chosen.longitude, 1e-9));
    // The old address does not describe the new spot.
    expect(find.text('Rajagiriya'), findsNothing);
  });

  testWidgets('the back button only closes full screen', (tester) async {
    await open(tester);
    await tester.tap(find.byTooltip('Open the map full screen'));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.text('Finish setup'), findsOneWidget);
  });
}
