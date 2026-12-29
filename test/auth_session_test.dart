import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:novasys_school_frontend/app/app.dart';
import 'package:novasys_school_frontend/app/router.dart';
import 'package:novasys_school_frontend/core/api/session_refresher.dart';
import 'package:novasys_school_frontend/features/auth/controllers/demo_auth_controller.dart';
import 'package:novasys_school_frontend/features/auth/services/auth_api.dart';

import 'support/fake_auth_api.dart';
import 'support/fake_secure_storage.dart';

const _tokenKey = 'auth_token';
const _expiresAtKey = 'auth_token_expires_at';
const _refreshKey = 'auth_refresh_token';
const _refreshExpiresAtKey = 'auth_refresh_token_expires_at';
const _password = 'long-password';

void main() {
  late FakeAuthApi backend;
  final storage = fakeSecureStorage;

  setUp(() {
    backend = FakeAuthApi()
      ..addAccount(
        email: 'parent@example.test',
        password: _password,
        fullName: 'Demo Parent',
      );
    demoAuth
      ..api = backend
      ..reset();
    // The refresher is shared by every screen, so it has its own handle on
    // the backend: without this it would try a real HTTP call.
    sessionRefresher.authApi = backend;
    appRouter.go(AppRoutes.root);
  });

  /// Opens the app as if it was just launched and waits past the splash.
  Future<void> launch(WidgetTester tester) async {
    await tester.pumpWidget(const StarterApp());
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
  }

  Future<void> signIn(WidgetTester tester) async {
    await launch(tester);
    await tester.ensureVisible(find.text('I already have an account'));
    await tester.tap(find.text('I already have an account'));
    await tester.pumpAndSettle();
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'parent@example.test');
    await tester.enterText(fields.at(1), _password);
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pumpAndSettle();
  }

  testWidgets('Signing in saves only the tokens and their expiry', (
    tester,
  ) async {
    await signIn(tester);

    expect(find.text('Hi Demo Parent'), findsOneWidget);
    expect(
      storage.values.keys,
      unorderedEquals([
        _tokenKey,
        _expiresAtKey,
        _refreshKey,
        _refreshExpiresAtKey,
      ]),
    );
    expect(storage.values[_tokenKey], 'test-token-1');
    final expiresAt = DateTime.parse(storage.values[_expiresAtKey]!);
    expect(expiresAt.isAfter(DateTime.now()), isTrue);
    // The refresh token outlives the access token: that is the point of it.
    final refreshExpiresAt = DateTime.parse(
      storage.values[_refreshExpiresAtKey]!,
    );
    expect(refreshExpiresAt.isAfter(expiresAt), isTrue);
    for (final value in storage.values.values) {
      expect(value, isNot(contains(_password)));
    }
  });

  testWidgets('A saved, valid token opens home straight away', (tester) async {
    // Saved with no refresh token on purpose: this is a sign-in from before
    // refresh tokens existed, and it must still open home as it always did.
    storage.values[_tokenKey] = 'test-token-1';
    storage.values[_expiresAtKey] = DateTime.now()
        .add(const Duration(hours: 5))
        .toUtc()
        .toIso8601String();

    await launch(tester);

    expect(find.text('Hi Demo Parent'), findsOneWidget);
    expect(demoAuth.hasSession, isTrue);
    expect(demoAuth.token, 'test-token-1');
    expect(storage.values, hasLength(2));
  });

  testWidgets('An expired token is deleted and sign-in is shown', (
    tester,
  ) async {
    storage.values[_tokenKey] = 'test-token-1';
    storage.values[_expiresAtKey] = DateTime.now()
        .subtract(const Duration(minutes: 1))
        .toUtc()
        .toIso8601String();

    await launch(tester);

    expect(find.text('Welcome back to NovaSys.'), findsOneWidget);
    expect(demoAuth.hasSession, isFalse);
    expect(storage.values, isEmpty);
  });

  testWidgets('A token the backend refuses is deleted and sign-in is shown', (
    tester,
  ) async {
    storage.values[_tokenKey] = 'test-token-99';
    storage.values[_expiresAtKey] = DateTime.now()
        .add(const Duration(hours: 5))
        .toUtc()
        .toIso8601String();

    await launch(tester);

    expect(find.text('Welcome back to NovaSys.'), findsOneWidget);
    expect(demoAuth.hasSession, isFalse);
    expect(storage.values, isEmpty);
  });

  void saveValidToken() {
    storage.values[_tokenKey] = 'test-token-1';
    storage.values[_expiresAtKey] = DateTime.now()
        .add(const Duration(hours: 5))
        .toUtc()
        .toIso8601String();
    storage.values[_refreshKey] = 'test-refresh-1-saved';
    storage.values[_refreshExpiresAtKey] = DateTime.now()
        .add(const Duration(days: 30))
        .toUtc()
        .toIso8601String();
  }

  testWidgets('A token the backend forbids (403) is deleted too', (
    tester,
  ) async {
    saveValidToken();
    backend.meError = AuthApiException('Forbidden', statusCode: 403);

    await launch(tester);

    expect(find.text('Welcome back to NovaSys.'), findsOneWidget);
    expect(demoAuth.hasSession, isFalse);
    expect(storage.values, isEmpty);
  });

  testWidgets('No internet: the token is kept, home opens, with a message', (
    tester,
  ) async {
    saveValidToken();
    // What AuthApi throws when no reply comes back at all.
    backend.meError = AuthApiException(
      'Could not reach the server. Check your connection and try again.',
    );

    await launch(tester);

    expect(find.text('Hi parent'), findsOneWidget);
    expect(find.text(DemoAuthController.offlineNotice), findsOneWidget);
    expect(demoAuth.hasSession, isTrue);
    expect(demoAuth.token, 'test-token-1');
    expect(storage.values[_tokenKey], 'test-token-1');
    expect(storage.values, hasLength(4));
  });

  testWidgets('A server error (500) also keeps the token', (tester) async {
    saveValidToken();
    backend.meError = AuthApiException('Server error', statusCode: 500);

    await launch(tester);

    expect(find.text('Hi parent'), findsOneWidget);
    expect(storage.values[_tokenKey], 'test-token-1');
  });

  testWidgets('A server that never answers: home after 3 seconds, token kept', (
    tester,
  ) async {
    saveValidToken();
    final gate = backend.meGate = Completer<void>();

    await tester.pumpWidget(const StarterApp());
    await tester.pump(const Duration(milliseconds: 2900));
    expect(find.text('Hi parent'), findsNothing, reason: 'still on splash');

    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();
    expect(find.text('Hi parent'), findsOneWidget);
    expect(find.text(DemoAuthController.offlineNotice), findsOneWidget);
    expect(storage.values[_tokenKey], 'test-token-1');
    gate.complete();
  });

  testWidgets('With nothing saved the app opens Welcome as before', (
    tester,
  ) async {
    await launch(tester);
    expect(find.text('Safe rides to school, every day'), findsOneWidget);
  });

  testWidgets('Signing out deletes the saved tokens', (tester) async {
    await signIn(tester);
    expect(storage.values, isNotEmpty);

    await tester.tap(find.byIcon(Icons.person_outline));
    await tester.pumpAndSettle();
    final signOut = find.text('Log out');
    await tester.ensureVisible(signOut);
    await tester.tap(signOut);
    await tester.pumpAndSettle();

    expect(find.text('Safe rides to school, every day'), findsOneWidget);
    expect(storage.values, isEmpty);
  });

  testWidgets('Sign in shows a spinner and ignores extra taps', (tester) async {
    final gate = backend.loginGate = Completer<void>();
    await launch(tester);
    await tester.ensureVisible(find.text('I already have an account'));
    await tester.tap(find.text('I already have an account'));
    await tester.pumpAndSettle();
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'parent@example.test');
    await tester.enterText(fields.at(1), _password);
    final button = find.byType(FilledButton);
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pump();

    expect(find.text('Signing in…'), findsOneWidget);
    expect(
      find.descendant(
        of: button,
        matching: find.byType(CircularProgressIndicator),
      ),
      findsOneWidget,
    );
    expect(tester.widget<FilledButton>(button).onPressed, isNull);
    await tester.tap(button, warnIfMissed: false);
    await tester.pump();

    gate.complete();
    await tester.pumpAndSettle();
    expect(backend.loginCalls, 1);
    expect(find.text('Hi Demo Parent'), findsOneWidget);
  });
}
