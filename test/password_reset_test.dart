import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:novasys_school_frontend/app/app.dart';
import 'package:novasys_school_frontend/app/router.dart';
import 'package:novasys_school_frontend/features/auth/controllers/demo_auth_controller.dart';
import 'package:novasys_school_frontend/features/auth/services/auth_api.dart';

import 'support/fake_auth_api.dart';

/// "Forgot password?" -> "Check your email" -> "Set a new password", against
/// a stand-in for POST /api/auth/forgot-password and /api/auth/reset-password.
void main() {
  late FakeAuthApi backend;

  setUp(() {
    backend = FakeAuthApi()
      ..addAccount(
        email: 'parent@example.test',
        password: 'old-password',
        fullName: 'Demo Parent',
      );
    demoAuth
      ..api = backend
      ..reset();
    appRouter.go(AppRoutes.root);
  });

  Future<void> tapText(WidgetTester tester, String text) async {
    final target = find.text(text);
    await tester.ensureVisible(target);
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  /// Opens "Forgot password?" from sign-in and asks for a code for [email].
  Future<void> askForCode(WidgetTester tester, String email) async {
    await tester.pumpWidget(const StarterApp());
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    appRouter.go(AppRoutes.login);
    await tester.pumpAndSettle();
    await tapText(tester, 'Forgot password?');
    await tester.enterText(find.byType(TextFormField), email);
    await tapText(tester, 'Send reset code');
  }

  Future<void> enterCode(WidgetTester tester, String code) async {
    await tester.enterText(find.byType(TextField), code);
    await tester.pump();
    await tapText(tester, 'Verify & continue');
  }

  Future<void> enterNewPassword(WidgetTester tester, String password) async {
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), password);
    await tester.enterText(fields.at(1), password);
    await tapText(tester, 'Reset password');
  }

  testWidgets('The whole reset works and the new password signs in', (
    tester,
  ) async {
    await askForCode(tester, ' parent@example.test ');
    expect(backend.resetCodesRequestedBy, ['parent@example.test']);
    expect(find.text('Check your email'), findsOneWidget);
    expect(find.text(FakeAuthApi.resetCodeSent), findsOneWidget);
    expect(find.textContaining('UI preview'), findsNothing);

    await enterCode(tester, FakeAuthApi.code);
    expect(find.text('Set a new password'), findsOneWidget);
    await enterNewPassword(tester, 'brand-new-password');

    expect(backend.resetCalls.single, (
      email: 'parent@example.test',
      code: FakeAuthApi.code,
      newPassword: 'brand-new-password',
    ));
    expect(find.widgetWithText(FilledButton, 'Sign in'), findsOneWidget);
    expect(find.text(FakeAuthApi.passwordChanged), findsOneWidget);
    expect(appRouter.canPop(), isFalse);

    Future<void> tapSignIn() async {
      await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
      await tester.pumpAndSettle();
    }

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'parent@example.test');
    await tester.enterText(fields.at(1), 'old-password');
    await tapSignIn();
    expect(find.text('Invalid email or password'), findsOneWidget);
    await tester.enterText(fields.at(1), 'brand-new-password');
    await tapSignIn();
    expect(find.text('Hi Demo Parent'), findsOneWidget);
  });

  testWidgets('An unknown email gets the same message and the same screens', (
    tester,
  ) async {
    await askForCode(tester, 'nobody@example.test');

    expect(find.text(FakeAuthApi.resetCodeSent), findsOneWidget);
    expect(find.text('Check your email'), findsOneWidget);
    expect(find.text('nobody@example.test'), findsOneWidget);
  });

  testWidgets('A failed request shows the error and stays on the screen', (
    tester,
  ) async {
    backend.forgotError = AuthApiException(
      'Could not reach the NovaSys server at http://localhost:8080. '
      'Check that the backend is running.',
    );
    await askForCode(tester, 'parent@example.test');

    expect(
      find.textContaining('Could not reach the NovaSys server'),
      findsOneWidget,
    );
    expect(find.text('Forgot your password?'), findsOneWidget);
    expect(find.text('Check your email'), findsNothing);
  });

  testWidgets('A wrong code shows the backend message; Back fixes the code', (
    tester,
  ) async {
    await askForCode(tester, 'parent@example.test');
    await enterCode(tester, '111111');
    await enterNewPassword(tester, 'brand-new-password');

    expect(find.text('Wrong code. You have 4 attempts left.'), findsOneWidget);
    expect(find.text('Set a new password'), findsOneWidget);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Check your email'), findsOneWidget);
    await enterCode(tester, FakeAuthApi.code);
    await enterNewPassword(tester, 'brand-new-password');

    expect(find.text(FakeAuthApi.passwordChanged), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Sign in'), findsOneWidget);
  });

  testWidgets('The new password needs 8 characters and must match', (
    tester,
  ) async {
    await askForCode(tester, 'parent@example.test');
    await enterCode(tester, FakeAuthApi.code);

    await enterNewPassword(tester, 'short');
    expect(find.text('Use at least 8 characters'), findsOneWidget);
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'brand-new-password');
    await tester.enterText(fields.at(1), 'something-else');
    await tapText(tester, 'Reset password');
    expect(find.text('Passwords must match'), findsOneWidget);
    expect(backend.resetCalls, isEmpty);
  });

  testWidgets('Reset password shows the spinner and cannot be sent twice', (
    tester,
  ) async {
    await askForCode(tester, 'parent@example.test');
    await enterCode(tester, FakeAuthApi.code);
    final gate = backend.resetGate = Completer<void>();
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'brand-new-password');
    await tester.enterText(fields.at(1), 'brand-new-password');
    await tester.tap(find.text('Reset password'));
    await tester.pump();

    expect(find.text('Saving password…'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    final button = find.ancestor(
      of: find.text('Saving password…'),
      matching: find.byType(FilledButton),
    );
    expect(tester.widget<FilledButton>(button).onPressed, isNull);

    gate.complete();
    await tester.pumpAndSettle();
    expect(backend.resetCalls, hasLength(1));
    expect(find.text(FakeAuthApi.passwordChanged), findsOneWidget);
  });

  testWidgets('Resend asks forgot-password again and shows its message', (
    tester,
  ) async {
    await askForCode(tester, 'parent@example.test');
    ScaffoldMessenger.of(tester.element(find.text('Check your email')))
        .hideCurrentSnackBar();
    await tester.pumpAndSettle();
    expect(find.text(FakeAuthApi.resetCodeSent), findsNothing);

    await tester.pump(const Duration(seconds: 60));
    await tapText(tester, 'Resend code');

    expect(backend.resetCodesRequestedBy, [
      'parent@example.test',
      'parent@example.test',
    ]);
    expect(backend.codesSentTo, isEmpty);
    expect(find.text(FakeAuthApi.resetCodeSent), findsOneWidget);
    expect(find.text('Resend code in 60s'), findsOneWidget);
  });
}
