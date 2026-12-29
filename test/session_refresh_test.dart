import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:novasys_school_frontend/app/app.dart';
import 'package:novasys_school_frontend/app/router.dart';
import 'package:novasys_school_frontend/core/api/authenticated_client.dart';
import 'package:novasys_school_frontend/core/api/session_refresher.dart';
import 'package:novasys_school_frontend/features/auth/controllers/demo_auth_controller.dart';
import 'package:novasys_school_frontend/features/auth/services/auth_api.dart';

import 'support/fake_auth_api.dart';
import 'support/fake_secure_storage.dart';

const _tokenKey = 'auth_token';
const _expiresAtKey = 'auth_token_expires_at';
const _refreshKey = 'auth_refresh_token';
const _refreshExpiresAtKey = 'auth_refresh_token_expires_at';
const _email = 'parent@example.test';
const _password = 'long-password';

void main() {
  late FakeAuthApi backend;
  final storage = fakeSecureStorage;

  setUp(() {
    backend = FakeAuthApi()
      ..addAccount(email: _email, password: _password, fullName: 'Demo Parent');
    demoAuth
      ..api = backend
      ..reset();
    sessionRefresher.authApi = backend;
    appRouter.go(AppRoutes.root);
  });

  /// Signs in through the fake backend and writes the result to storage, with
  /// the access token already expired: a parent coming back the next day.
  Future<LoginResult> saveYesterdaysSession() async {
    final login = await backend.login(email: _email, password: _password);
    storage.values[_tokenKey] = login.token;
    storage.values[_expiresAtKey] = DateTime.now()
        .subtract(const Duration(minutes: 5))
        .toUtc()
        .toIso8601String();
    storage.values[_refreshKey] = login.refreshToken!;
    storage.values[_refreshExpiresAtKey] = login.refreshExpiresAt!
        .toUtc()
        .toIso8601String();
    return login;
  }

  Future<void> launch(WidgetTester tester) async {
    await tester.pumpWidget(const StarterApp());
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
  }

  group('Coming back after the access token has run out', () {
    testWidgets('the sign-in is renewed and home opens, not sign-in', (
      tester,
    ) async {
      final yesterday = await saveYesterdaysSession();

      await launch(tester);

      expect(find.text('Hi Demo Parent'), findsOneWidget);
      expect(demoAuth.hasSession, isTrue);
      expect(backend.refreshCalls, 1);
      // The rotated pair replaced the old one in storage.
      expect(storage.values[_tokenKey], isNot(yesterday.token));
      expect(storage.values[_refreshKey], isNot(yesterday.refreshToken));
      expect(
        DateTime.parse(storage.values[_expiresAtKey]!).isAfter(DateTime.now()),
        isTrue,
      );
      // The token used by the rest of the app is the new one.
      expect(demoAuth.token, storage.values[_tokenKey]);
    });

    testWidgets('the old refresh token stops working once it is rotated', (
      tester,
    ) async {
      final yesterday = await saveYesterdaysSession();

      await launch(tester);

      expect(backend.refreshTokenWorks(yesterday.refreshToken!), isFalse);
      expect(backend.refreshTokenWorks(storage.values[_refreshKey]!), isTrue);
    });

    testWidgets('a refused refresh token deletes the sign-in and asks again', (
      tester,
    ) async {
      storage.values[_tokenKey] = 'test-token-1';
      storage.values[_expiresAtKey] = DateTime.now()
          .subtract(const Duration(minutes: 5))
          .toUtc()
          .toIso8601String();
      storage.values[_refreshKey] = 'a-refresh-token-the-server-never-issued';
      storage.values[_refreshExpiresAtKey] = DateTime.now()
          .add(const Duration(days: 30))
          .toUtc()
          .toIso8601String();

      await launch(tester);

      expect(find.text('Welcome back to NovaSys.'), findsOneWidget);
      expect(demoAuth.hasSession, isFalse);
      expect(storage.values, isEmpty);
    });

    testWidgets('a refresh token that has itself run out is not even tried', (
      tester,
    ) async {
      await saveYesterdaysSession();
      storage.values[_refreshExpiresAtKey] = DateTime.now()
          .subtract(const Duration(days: 1))
          .toUtc()
          .toIso8601String();

      await launch(tester);

      expect(find.text('Welcome back to NovaSys.'), findsOneWidget);
      expect(backend.refreshCalls, 0, reason: 'no point asking the server');
      expect(storage.values, isEmpty);
    });

    testWidgets('an unreachable server at start-up asks for the password', (
      tester,
    ) async {
      await saveYesterdaysSession();
      backend.refreshError = AuthApiException(
        'Could not reach the server. Check your connection and try again.',
      );

      await launch(tester);

      expect(find.text('Welcome back to NovaSys.'), findsOneWidget);
      expect(demoAuth.hasSession, isFalse);
    });
  });

  group('Signing out', () {
    Future<void> signIn(WidgetTester tester) async {
      await launch(tester);
      await tester.ensureVisible(find.text('I already have an account'));
      await tester.tap(find.text('I already have an account'));
      await tester.pumpAndSettle();
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), _email);
      await tester.enterText(fields.at(1), _password);
      await tester.ensureVisible(find.widgetWithText(FilledButton, 'Sign in'));
      await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
      await tester.pumpAndSettle();
    }

    Future<void> tapLogOut(WidgetTester tester) async {
      await tester.tap(find.byIcon(Icons.person_outline));
      await tester.pumpAndSettle();
      final logOut = find.text('Log out');
      await tester.ensureVisible(logOut);
      await tester.tap(logOut);
      await tester.pumpAndSettle();
    }

    testWidgets('revokes the refresh token on the server, not just locally', (
      tester,
    ) async {
      await signIn(tester);
      final refreshToken = storage.values[_refreshKey]!;
      expect(backend.refreshTokenWorks(refreshToken), isTrue);

      await tapLogOut(tester);

      expect(backend.loggedOut, [refreshToken]);
      expect(
        backend.refreshTokenWorks(refreshToken),
        isFalse,
        reason: 'anyone holding a copy must not be able to use it',
      );
      expect(storage.values, isEmpty);
      expect(find.text('Safe rides to school, every day'), findsOneWidget);
    });

    testWidgets('still signs out of this phone when the server is down', (
      tester,
    ) async {
      await signIn(tester);
      backend.logoutError = AuthApiException('Could not reach the server.');

      await tapLogOut(tester);

      expect(storage.values, isEmpty);
      expect(demoAuth.hasSession, isFalse);
      expect(find.text('Safe rides to school, every day'), findsOneWidget);
    });
  });

  group('A 401 while the app is in use', () {
    late SessionRefresher refresher;
    late _ReplayAdapter adapter;
    late AuthenticatedClient client;
    var signedOut = 0;

    setUp(() async {
      signedOut = 0;
      refresher = SessionRefresher(authApi: backend)
        ..onSignedOut = () async => signedOut++;
      adapter = _ReplayAdapter();
      client = AuthenticatedClient(
        dio: Dio(BaseOptions(baseUrl: 'http://test.invalid')),
        refresher: refresher,
      );
      client.dio.httpClientAdapter = adapter;

      final login = await backend.login(email: _email, password: _password);
      storage.values[_tokenKey] = login.token;
      storage.values[_expiresAtKey] = login.expiresAt!
          .toUtc()
          .toIso8601String();
      storage.values[_refreshKey] = login.refreshToken!;
      storage.values[_refreshExpiresAtKey] = login.refreshExpiresAt!
          .toUtc()
          .toIso8601String();
    });

    test('the call is retried with a new token and the screen sees no error', () async {
      final response = await client.dio.get<Object?>('/api/parent/students');

      expect(response.statusCode, 200);
      expect(backend.refreshCalls, 1);
      // Two attempts: the 401, then the retry with the renewed token.
      expect(adapter.attempts, 2);
      expect(
        adapter.sentTokens.last,
        storage.values[_tokenKey],
        reason: 'the retry carried the renewed token',
      );
      expect(adapter.sentTokens.first, isNot(adapter.sentTokens.last));
    });

    test('several calls failing together share one refresh', () async {
      final gate = backend.refreshGate = Completer<void>();

      final calls = [
        client.dio.get<Object?>('/api/parent/students'),
        client.dio.get<Object?>('/api/parent/payments'),
        client.dio.get<Object?>('/api/parent/support/tickets'),
      ];
      // Let all three reach their 401 and queue behind the one refresh.
      for (var i = 0; i < 20; i++) {
        await Future<void>.delayed(Duration.zero);
      }
      gate.complete();
      final responses = await Future.wait(calls);

      expect(responses.map((r) => r.statusCode), everyElement(200));
      expect(
        backend.refreshCalls,
        1,
        reason: 'a second refresh would present a token already rotated away, '
            'which the backend reads as the token having been copied',
      );
    });

    test('a refused refresh ends the session and passes the 401 on', () async {
      // Rotate the saved token away behind the app's back, so the one it
      // holds is refused: what a stolen-token revoke looks like from here.
      await backend.refresh(storage.values[_refreshKey]!);

      await expectLater(
        client.dio.get<Object?>('/api/parent/students'),
        throwsA(
          isA<DioException>().having(
            (e) => e.response?.statusCode,
            'statusCode',
            401,
          ),
        ),
      );
      expect(signedOut, 1);
      expect(storage.values, isEmpty);
    });

    test('a request is retried once only, never in a loop', () async {
      adapter.alwaysRefuse = true;

      await expectLater(
        client.dio.get<Object?>('/api/parent/students'),
        throwsA(isA<DioException>()),
      );
      expect(adapter.attempts, 2, reason: 'the first try and one retry');
      expect(backend.refreshCalls, 1);
    });

    test('with nothing saved the call is refused before it is sent', () async {
      storage.values.clear();

      await expectLater(
        client.dio.get<Object?>('/api/parent/students'),
        throwsA(
          isA<DioException>().having(
            (e) => e.response?.statusCode,
            'statusCode',
            401,
          ),
        ),
      );
      expect(adapter.attempts, 0, reason: 'nothing left the phone');
      expect(backend.refreshCalls, 0);
    });
  });
}

/// A stand-in for the network: refuses the first attempt at each path with a
/// 401, then accepts the retry, and records the token each attempt carried.
class _ReplayAdapter implements HttpClientAdapter {
  /// The token each attempt carried, without the "Bearer " prefix.
  final sentTokens = <String?>[];
  int attempts = 0;

  /// When true every attempt is refused, so a retry loop would never end.
  bool alwaysRefuse = false;

  final _seen = <String>{};

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    attempts++;
    final header = options.headers['Authorization'] as String?;
    sentTokens.add(header?.replaceFirst('Bearer ', ''));
    final refuse = alwaysRefuse || _seen.add(options.path);
    return ResponseBody.fromString(
      jsonEncode(
        refuse
            ? {'success': false, 'message': 'Token has expired'}
            : {'success': true, 'message': 'ok', 'data': <Object?>[]},
      ),
      refuse ? 401 : 200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
