import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:novasys_school_frontend/app/app.dart';
import 'package:novasys_school_frontend/app/router.dart';
import 'package:novasys_school_frontend/features/auth/controllers/demo_auth_controller.dart';
import 'package:novasys_school_frontend/features/auth/models/email_verification.dart';

import 'support/fake_auth_api.dart';

/// A small phone (360 x 640) with a 280-pixel on-screen keyboard.
const _screen = Size(360, 640);
const _keyboard = 280.0;

void main() {
  setUp(() {
    demoAuth.api = FakeAuthApi();
    demoAuth.reset();
  });

  Future<void> open(WidgetTester tester, String route, {Object? extra}) async {
    tester.view.physicalSize = _screen;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    appRouter.go(AppRoutes.root);
    await tester.pumpWidget(const StarterApp());
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    appRouter.go(route, extra: extra);
    await tester.pumpAndSettle();
  }

  /// Taps the field like a user would, then the keyboard opens. The field
  /// must end up fully above the keyboard without any extra scrolling.
  Future<void> expectAboveKeyboard(WidgetTester tester, Finder field) async {
    await tester.ensureVisible(field);
    await tester.pumpAndSettle();
    await tester.showKeyboard(field);
    tester.view.viewInsets = const FakeViewPadding(bottom: _keyboard);
    await tester.pumpAndSettle();

    final box = tester.getRect(field);
    expect(
      box.bottom,
      lessThanOrEqualTo(_screen.height - _keyboard),
      reason: 'the field is hidden behind the keyboard',
    );
    expect(box.top, greaterThanOrEqualTo(0));
    expect(tester.takeException(), isNull);
  }

  /// Drags the form like a finger until [target] can be tapped.
  /// (dragUntilVisible is not used: it did not close the keyboard the way a
  /// real finger drag does, so it hid the problem seen on the phone.)
  Future<void> dragUntilShown(
    WidgetTester tester,
    Finder target,
    Offset step,
  ) async {
    for (var i = 0; i < 20 && target.hitTestable().evaluate().isEmpty; i++) {
      await tester.drag(find.byType(SingleChildScrollView), step);
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(target.hitTestable(), findsOneWidget);
  }

  testWidgets('Sign in: the password field stays above the keyboard', (
    tester,
  ) async {
    await open(tester, AppRoutes.login);
    await expectAboveKeyboard(tester, find.byType(TextField).last);
  });

  testWidgets('Create account: the last field stays above the keyboard', (
    tester,
  ) async {
    await open(tester, AppRoutes.signup);
    await expectAboveKeyboard(tester, find.byType(TextField).last);
  });

  testWidgets(
    'Create account: with the keyboard open, scrolling reaches the button '
    'and keeps the keyboard open',
    (tester) async {
      await open(tester, AppRoutes.signup);
      final password = find.byType(TextField).at(2);
      await tester.ensureVisible(password);
      await tester.pumpAndSettle();
      await tester.showKeyboard(password);
      tester.view.viewInsets = const FakeViewPadding(bottom: _keyboard);
      await tester.pumpAndSettle();

      // The button starts hidden behind the keyboard...
      final button = find.widgetWithText(FilledButton, 'Create account');
      expect(
        tester.getRect(button).top,
        greaterThan(_screen.height - _keyboard),
      );
      final focused = FocusManager.instance.primaryFocus;
      expect(focused, isNotNull);

      // ...so drag the form up, like a finger, until it is in view.
      await dragUntilShown(tester, button, const Offset(0, -80));
      await tester.pumpAndSettle();

      expect(
        focused!.hasFocus,
        isTrue,
        reason: 'scrolling closed the keyboard',
      );
      expect(
        tester.getRect(button).bottom,
        lessThanOrEqualTo(_screen.height - _keyboard),
        reason: 'the button is hidden behind the keyboard',
      );
      // Everything between the password and the button can be reached too.
      for (final target in [
        find.text('I agree to the Terms and Privacy Policy'),
        find.byType(TextField).at(3), // Confirm password
      ]) {
        await dragUntilShown(tester, target, const Offset(0, 80));
        expect(
          tester.getRect(target).bottom,
          lessThanOrEqualTo(_screen.height - _keyboard),
        );
        expect(focused.hasFocus, isTrue);
      }
    },
  );

  testWidgets('Verify code: the code box stays above the keyboard', (
    tester,
  ) async {
    await open(
      tester,
      AppRoutes.verify,
      extra: const EmailVerification(
        email: 'parent@example.test',
        name: 'Demo Parent',
        purpose: EmailVerificationPurpose.registration,
      ),
    );
    await expectAboveKeyboard(tester, find.byType(TextField));
  });

  testWidgets('Complete profile: the mobile field stays above the keyboard', (
    tester,
  ) async {
    await open(
      tester,
      AppRoutes.completeProfile,
      extra: const EmailVerification(
        email: 'parent@example.test',
        name: 'Demo Parent',
        purpose: EmailVerificationPurpose.registration,
      ),
    );
    await expectAboveKeyboard(tester, find.byType(TextField).last);
  });
}
