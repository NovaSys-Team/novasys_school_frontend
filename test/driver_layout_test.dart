import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:novasys_school_frontend/app/app.dart';
import 'package:novasys_school_frontend/app/router.dart';
import 'package:novasys_school_frontend/features/auth/controllers/demo_auth_controller.dart';
import 'package:novasys_school_frontend/features/auth/models/email_verification.dart';

import 'support/fake_driver_payment_api.dart';
import 'support/sign_in.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // Optional real-font screenshots for local visual review; normal CI needs no files.
  const fontDirectory = String.fromEnvironment('LAYOUT_FONTS');
  setUpAll(() async {
    if (fontDirectory.isNotEmpty) {
      final loader = FontLoader('Roboto');
      for (final weight in ['regular', 'medium', 'bold']) {
        loader.addFont(
          File('$fontDirectory/roboto-$weight.ttf')
              .readAsBytes()
              .then((bytes) => ByteData.sublistView(bytes)),
        );
      }
      await loader.load();
      final icons = FontLoader('MaterialIcons');
      icons.addFont(
        File('$fontDirectory/materialicons-regular.otf')
            .readAsBytes()
            .then((bytes) => ByteData.sublistView(bytes)),
      );
      await icons.load();
    }
  });

  setUp(() async {
    await useFakeDriverPayments();
  });

  for (final size in [
    const Size(320, 640),
    const Size(360, 800),
    const Size(390, 844),
    const Size(412, 915),
  ]) {
    testWidgets('Payments fits Android ${size.width} x ${size.height}', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.view.padding = const FakeViewPadding(top: 24, bottom: 24);
      addTearDown(tester.view.reset);
      await signInAs(ProfileRole.driver);
      addTearDown(demoAuth.reset);
      appRouter.go(AppRoutes.driverPayments);
      final boundaryKey = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(key: boundaryKey, child: const StarterApp()),
      );
      await tester.pumpAndSettle();
      final nav = find.byType(NavigationBar);
      final navTop = tester.getTopLeft(nav).dy;
      for (final label in ['Students (14)', 'My payouts', 'Due', 'Overdue']) {
        expect(find.text(label).hitTestable(), findsOneWidget);
        expect(tester.getBottomLeft(find.text(label)).dy, lessThan(navTop));
      }
      expect(find.text('Paid').hitTestable(), findsWidgets);
      expect(find.byTooltip('End demo session'), findsNothing);
      expect(find.textContaining('Help & support'), findsNothing);
      expect(tester.takeException(), isNull);

      Future<void> capture(String tab) async {
        if (fontDirectory.isEmpty) return;
        await tester.runAsync(() async {
          final boundary =
              boundaryKey.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary;
          final image = await boundary.toImage();
          final data = await image.toByteData(format: ui.ImageByteFormat.png);
          final file = File(
            'build/driver-layout/$tab-${size.width.toInt()}.png',
          );
          await file.parent.create(recursive: true);
          await file.writeAsBytes(data!.buffer.asUint8List());
          image.dispose();
        });
      }

      await capture('students');
      final scroll = find.byType(SingleChildScrollView).first;
      await tester.drag(scroll, const Offset(0, -1800));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(nav).dy, navTop);
      await tester.ensureVisible(find.text('Senal W.'));
      expect(find.text('Senal W.').hitTestable(), findsOneWidget);
      expect(tester.getBottomLeft(find.text('Senal W.')).dy, lessThan(navTop));
      await tester.drag(scroll, const Offset(0, 3000));
      await tester.pumpAndSettle();
      await tester.tap(find.text('My payouts'));
      await tester.pumpAndSettle();
      expect(find.text('LKR 96,900').hitTestable(), findsOneWidget);
      expect(tester.getTopLeft(nav).dy, navTop);
      await capture('payouts');
      await tester.ensureVisible(find.text('Change'));
      expect(find.text('Change').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}
