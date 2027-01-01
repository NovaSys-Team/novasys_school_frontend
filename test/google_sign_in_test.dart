import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:novasys_school_frontend/app/app.dart';
import 'package:novasys_school_frontend/app/router.dart';
import 'package:novasys_school_frontend/features/auth/controllers/demo_auth_controller.dart';
import 'package:novasys_school_frontend/features/auth/models/email_verification.dart';
import 'package:novasys_school_frontend/features/auth/services/auth_api.dart';
import 'package:novasys_school_frontend/features/auth/services/google_auth.dart';

import 'support/fake_auth_api.dart';
import 'support/fake_google_auth.dart';
import 'support/fake_secure_storage.dart';

const _googleToken = 'google-id-token';

void main() {
  late FakeAuthApi backend;
  late FakeGoogleAuth google;
  final storage = fakeSecureStorage;

  setUp(() {
    backend = FakeAuthApi()
      ..addAccount(
        email: 'parent@example.test',
        password: 'long-password',
        fullName: 'Demo Parent',
      );
    google = FakeGoogleAuth();
    demoAuth
      ..api = backend
      ..google = google
      ..reset();
    appRouter.go(AppRoutes.root);
  });

  /// Opens the app, waits past the splash, then opens sign-in or sign-up.
  Future<void> open(WidgetTester tester, String route) async {
    await tester.pumpWidget(const StarterApp());
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    appRouter.go(route);
    await tester.pumpAndSettle();
  }

  final googleButton = find.text('Continue with Google');

  Future<void> tapGoogle(WidgetTester tester) async {
    await tester.ensureVisible(googleButton);
    await tester.tap(googleButton);
    await tester.pumpAndSettle();
  }

  testWidgets('Existing account: signed in, token saved, no role sent', (
    tester,
  ) async {
    backend.googleTokens[_googleToken] = (
      email: 'parent@example.test',
      name: 'Demo Parent',
    );
    await open(tester, AppRoutes.login);

    await tapGoogle(tester);

    expect(find.text('Hi Demo Parent'), findsOneWidget);
    expect(backend.googleCalls, [(idToken: _googleToken, role: null)]);
    expect(storage.values['auth_token'], 'test-token-1');
    expect(
      storage.values.keys,
      unorderedEquals([
        'auth_token',
        'auth_token_expires_at',
        'auth_refresh_token',
        'auth_refresh_token_expires_at',
      ]),
    );
  });

  testWidgets('New user: Complete profile with Google name and email, '
      'read-only, then the role is sent with the same token', (tester) async {
    backend.googleTokens[_googleToken] = (
      email: 'new.parent@gmail.com',
      name: 'New Parent',
    );
    await open(tester, AppRoutes.signup);

    await tapGoogle(tester);

    expect(find.text('Complete your profile'), findsOneWidget);
    final fields = tester
        .widgetList<TextField>(find.byType(TextField))
        .toList();
    expect(fields, hasLength(2), reason: 'name and email only, no mobile');
    expect(fields[0].controller!.text, 'New Parent');
    expect(fields[0].readOnly, isTrue);
    expect(find.text('new.parent@gmail.com'), findsOneWidget);
    expect(fields[1].readOnly, isTrue);
    expect(find.text('Mobile number (optional)'), findsNothing);

    final save = find.text('Save profile');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();

    expect(backend.googleCalls, [
      (idToken: _googleToken, role: null),
      (idToken: _googleToken, role: 'PARENT'),
    ]);
    expect(find.text('Hi New Parent'), findsOneWidget);
    expect(storage.values['auth_token'], isNotEmpty);
  });

  testWidgets('New user can choose Driver', (tester) async {
    backend.googleTokens[_googleToken] = (
      email: 'new.driver@gmail.com',
      name: 'New Driver',
    );
    await open(tester, AppRoutes.login);
    await tapGoogle(tester);

    final driver = find.text('Driver');
    await tester.ensureVisible(driver);
    await tester.tap(driver);
    await tester.pumpAndSettle();
    final save = find.text('Save profile');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();

    expect(backend.googleCalls.last, (idToken: _googleToken, role: 'DRIVER'));
    // A new driver starts at verification; the backend decides the status.
    expect(
      appRouter.routerDelegate.currentConfiguration.last.matchedLocation,
      AppRoutes.driverVerifyDocuments,
    );
    expect(demoAuth.hasSession, isTrue);
  });

  testWidgets('Closing the Google window does nothing and shows no error', (
    tester,
  ) async {
    google.idToken = null;
    await open(tester, AppRoutes.login);

    await tapGoogle(tester);

    expect(google.calls, 1);
    expect(backend.googleCalls, isEmpty);
    expect(find.byType(SnackBar), findsNothing);
    expect(find.text('Welcome back to NovaSys.'), findsOneWidget);
    expect(demoAuth.hasSession, isFalse);
  });

  testWidgets('A backend error is shown exactly as sent', (tester) async {
    backend.googleError = AuthApiException(
      'Admin accounts must sign in on the admin web page.',
      statusCode: 403,
    );
    await open(tester, AppRoutes.login);

    await tapGoogle(tester);

    expect(
      find.widgetWithText(
        SnackBar,
        'Admin accounts must sign in on the admin web page.',
      ),
      findsOneWidget,
    );
    expect(demoAuth.hasSession, isFalse);
    expect(storage.values, isEmpty);
  });

  testWidgets('An error on Save profile is shown, and Save can be retried', (
    tester,
  ) async {
    backend.googleTokens[_googleToken] = (
      email: 'new.parent@gmail.com',
      name: 'New Parent',
    );
    await open(tester, AppRoutes.signup);
    await tapGoogle(tester);

    backend.googleError = AuthApiException(
      'Email already in use',
      statusCode: 409,
    );
    final save = find.text('Save profile');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(
      find.widgetWithText(SnackBar, 'Email already in use'),
      findsOneWidget,
    );
    expect(find.text('Complete your profile'), findsOneWidget);

    backend.googleError = null;
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.text('Hi New Parent'), findsOneWidget);
  });

  testWidgets('A Google problem is shown as a message', (tester) async {
    google.error = GoogleAuthException(GoogleAuth.notConfigured);
    await open(tester, AppRoutes.login);

    await tapGoogle(tester);

    expect(
      find.widgetWithText(SnackBar, GoogleAuth.notConfigured),
      findsOneWidget,
    );
    expect(backend.googleCalls, isEmpty);
  });

  testWidgets('The Google button shows the spinner and blocks other taps', (
    tester,
  ) async {
    backend.googleTokens[_googleToken] = (
      email: 'parent@example.test',
      name: 'Demo Parent',
    );
    final gate = google.gate = Completer<void>();
    await open(tester, AppRoutes.login);

    await tester.ensureVisible(googleButton);
    await tester.tap(googleButton);
    await tester.pump();

    expect(find.text('Signing in with Google…'), findsOneWidget);
    final busyButton = find.ancestor(
      of: find.text('Signing in with Google…'),
      matching: find.byType(OutlinedButton),
    );
    expect(
      find.descendant(
        of: busyButton,
        matching: find.byType(CircularProgressIndicator),
      ),
      findsOneWidget,
    );
    expect(tester.widget<OutlinedButton>(busyButton).onPressed, isNull);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
      reason: 'Sign in is disabled while Google sign-in runs',
    );

    gate.complete();
    await tester.pumpAndSettle();
    expect(google.calls, 1);
    expect(find.text('Hi Demo Parent'), findsOneWidget);
  });

  group('Phone in dark mode', () {
    /// The colour the text is really drawn in.
    Color textColor(WidgetTester tester, Finder text) =>
        tester.renderObject<RenderParagraph>(text).text.style!.color!;
    Color fieldTextColor(WidgetTester tester, int index) => tester
        .widget<EditableText>(find.byType(EditableText).at(index))
        .style
        .color!;
    bool isDark(Color color) => color.computeLuminance() < 0.1;

    setUp(() {
      final dispatcher = TestWidgetsFlutterBinding.instance.platformDispatcher;
      dispatcher.platformBrightnessTestValue = Brightness.dark;
      addTearDown(dispatcher.clearPlatformBrightnessTestValue);
    });

    testWidgets('Complete profile (Google): name, email and roles are dark, '
        'read-only fields are not disabled, roles can be tapped', (
      tester,
    ) async {
      backend.googleTokens[_googleToken] = (
        email: 'new.parent@gmail.com',
        name: 'New Parent',
      );
      await open(tester, AppRoutes.signup);
      await tapGoogle(tester);
      expect(find.text('Complete your profile'), findsOneWidget);

      for (final index in [0, 1]) {
        final field = tester.widget<TextField>(
          find.byType(TextField).at(index),
        );
        expect(field.readOnly, isTrue);
        expect(field.enabled, isNot(false), reason: 'read-only, not disabled');
        expect(
          isDark(fieldTextColor(tester, index)),
          isTrue,
          reason: 'field $index text must be the normal dark colour',
        );
      }
      for (final label in ['Parent', 'Driver', 'I am a']) {
        expect(
          isDark(textColor(tester, find.text(label))),
          isTrue,
          reason: '"$label" must be the normal dark colour',
        );
      }
      for (final tile in tester.widgetList<RadioListTile<ProfileRole>>(
        find.byType(RadioListTile<ProfileRole>),
      )) {
        expect(tile.enabled, isNot(false));
      }

      final driver = find.text('Driver');
      await tester.ensureVisible(driver);
      await tester.tap(driver);
      await tester.pumpAndSettle();
      final save = find.text('Save profile');
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(backend.googleCalls.last.role, 'DRIVER');
    });

    testWidgets('Create account: typed text and the terms label are dark', (
      tester,
    ) async {
      await open(tester, AppRoutes.signup);
      await tester.enterText(find.byType(TextFormField).first, 'Someone');
      await tester.pump();

      expect(isDark(fieldTextColor(tester, 0)), isTrue);
      expect(
        isDark(
          textColor(
            tester,
            find.text('I agree to the Terms and Privacy Policy'),
          ),
        ),
        isTrue,
      );
    });
  });

  test('Without a client ID the real GoogleAuth explains how to set it', () {
    expect(
      GoogleAuth(serverClientId: '').signIn(),
      throwsA(
        isA<GoogleAuthException>().having(
          (e) => e.message,
          'message',
          contains('NOVA_GOOGLE_SERVER_CLIENT_ID'),
        ),
      ),
    );
  });

  test(
    'A client ID that is not a Google one is refused with a clear message',
    () {
      // What Bash passes when the command uses PowerShell's $env: style.
      expect(
        GoogleAuth(serverClientId: ':NOVASYS_GOOGLE_CLIENT_ID').signIn(),
        throwsA(
          isA<GoogleAuthException>().having(
            (e) => e.message,
            'message',
            allOf(
              contains('NOVA_GOOGLE_SERVER_CLIENT_ID'),
              contains('.apps.googleusercontent.com'),
            ),
          ),
        ),
      );
    },
  );
}
