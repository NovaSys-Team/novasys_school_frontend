import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:novasys_school_frontend/app/app.dart';
import 'package:novasys_school_frontend/app/router.dart';
import 'package:novasys_school_frontend/features/auth/controllers/demo_auth_controller.dart';
import 'package:novasys_school_frontend/features/auth/views/splash_page.dart';

import 'support/fake_auth_api.dart';
import 'support/fake_secure_storage.dart';

void main() {
  late FakeAuthApi backend;
  final storage = fakeSecureStorage;

  setUp(() {
    backend = FakeAuthApi();
    demoAuth.api = backend;
    demoAuth.reset();
    appRouter.go(AppRoutes.root);
  });

  Future<void> start(WidgetTester tester) async {
    await tester.pumpWidget(const StarterApp());
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    final target = find.text(text);
    await tester.ensureVisible(target);
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  testWidgets('Splash shows the brand for two seconds and exits the stack', (
    tester,
  ) async {
    await tester.pumpWidget(const StarterApp());
    expect(find.text('NovaSys'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 1999));
    expect(find.text('NovaSys'), findsOneWidget);
    expect(find.text('Safe rides to school, every day'), findsNothing);

    await tester.pump(const Duration(milliseconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('Safe rides to school, every day'), findsOneWidget);
    expect(find.byType(SplashPage), findsNothing);
    expect(appRouter.canPop(), isFalse);
  });

  testWidgets('Registration validates, verifies and carries profile details', (
    tester,
  ) async {
    await start(tester);
    await tapText(tester, 'Get started');
    await tapText(tester, 'Create account');
    expect(find.text('Enter your full name'), findsOneWidget);
    expect(find.text('Enter a valid email'), findsOneWidget);
    expect(
      find.text('Accept the Terms and Privacy Policy to continue'),
      findsOneWidget,
    );

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Demo Parent');
    await tester.enterText(fields.at(1), 'parent@example.test');
    await tester.enterText(fields.at(2), 'long-password');
    await tester.enterText(fields.at(3), 'different');
    await tapText(tester, 'Create account');
    expect(find.text('Passwords must match'), findsOneWidget);
    await tester.enterText(fields.at(3), 'long-password');
    await tapText(tester, 'I agree to the Terms and Privacy Policy');
    await tapText(tester, 'Create account');

    expect(find.text('Check your email'), findsOneWidget);
    expect(find.text('parent@example.test'), findsOneWidget);
    expect(backend.codesSentTo, ['parent@example.test']);
    expect(
      find.text('UI preview. Enter six digits to continue.'),
      findsNothing,
    );
    final verify = find.widgetWithText(FilledButton, 'Verify & continue');
    expect(tester.widget<FilledButton>(verify).onPressed, isNull);
    final code = find.byType(TextField);
    expect(tester.widget<TextField>(code).controller!.text, isEmpty);
    expect(tester.widget<TextField>(code).focusNode!.hasFocus, isTrue);
    await tester.enterText(code, '904');
    await tester.pump();
    expect(tester.widget<FilledButton>(verify).onPressed, isNull);
    await tester.enterText(code, '904 752');
    await tester.pump();
    await tapText(tester, 'Verify & continue');

    expect(find.text('Complete your profile'), findsOneWidget);
    expect(find.text('Demo Parent'), findsOneWidget);
    expect(find.text('parent@example.test'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).last, '+94 77 123 4567');
    await tapText(tester, 'Save profile');
    expect(find.text('Hi Demo Parent'), findsOneWidget);
    expect(demoAuth.mobile, '+94 77 123 4567');
    // Registration keeps the parent signed in: only the token is saved.
    expect(storage.values['auth_token'], isNotEmpty);
    expect(storage.values.values, isNot(contains('long-password')));
    await tapText(tester, 'Find');
    await tapText(tester, 'Track trips');
    expect(find.text('No demo trips yet'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.notifications_none).last);
    await tester.pumpAndSettle();
    expect(find.text('Sanuli dropped at home'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.person_outline));
    await tester.pumpAndSettle();
    await tapText(tester, 'End demo session');
    expect(find.text('Safe rides to school, every day'), findsOneWidget);
    expect(demoAuth.email, isEmpty);
    expect(storage.values, isEmpty);
  });

  testWidgets('Login works on a small screen with keyboard inset', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    backend.addAccount(
      email: 'parent@example.test',
      password: 'long-password',
      fullName: 'Demo Parent',
    );

    await start(tester);
    await tapText(tester, 'I already have an account');
    tester.view.viewInsets = const FakeViewPadding(bottom: 240);
    await tester.pumpAndSettle();
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'parent@example.test');
    await tester.enterText(fields.at(1), 'long-password');
    final signIn = find.widgetWithText(FilledButton, 'Sign in');
    await tester.ensureVisible(signIn);
    await tester.tap(signIn);
    await tester.pumpAndSettle();
    tester.view.resetViewInsets();
    await tester.pumpAndSettle();
    expect(find.text('Hi Demo Parent'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('A wrong sign-up code shows the backend message', (tester) async {
    await start(tester);
    await tapText(tester, 'Get started');
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Demo Parent');
    await tester.enterText(fields.at(1), 'parent@example.test');
    await tester.enterText(fields.at(2), 'long-password');
    await tester.enterText(fields.at(3), 'long-password');
    await tapText(tester, 'I agree to the Terms and Privacy Policy');
    await tapText(tester, 'Create account');

    await tester.enterText(find.byType(TextField), '111111');
    await tester.pump();
    await tapText(tester, 'Verify & continue');
    expect(find.text('Wrong code. You have 4 attempts left.'), findsOneWidget);
    expect(find.text('Check your email'), findsOneWidget);

    await tester.pump(const Duration(seconds: 60));
    await tapText(tester, 'Resend code');
    expect(backend.codesSentTo, ['parent@example.test', 'parent@example.test']);
  });

  testWidgets('Sign-in shows the backend error message', (tester) async {
    backend.addAccount(
      email: 'parent@example.test',
      password: 'long-password',
      fullName: 'Demo Parent',
    );
    await start(tester);
    await tapText(tester, 'I already have an account');
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'parent@example.test');
    await tester.enterText(fields.at(1), 'wrong-password');
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pumpAndSettle();
    expect(find.text('Invalid email or password'), findsOneWidget);
    expect(demoAuth.hasSession, isFalse);
  });

  testWidgets(
    'Recovery reuses verification, enables resend and resets password',
    (tester) async {
      await start(tester);
      await tapText(tester, 'I already have an account');
      await tapText(tester, 'Forgot password?');
      await tester.enterText(find.byType(TextFormField), 'parent@example.test');
      await tapText(tester, 'Send reset code');
      expect(find.text('Check your email'), findsOneWidget);
      final countdown = find.widgetWithText(TextButton, 'Resend code in 60s');
      expect(tester.widget<TextButton>(countdown).onPressed, isNull);
      await tester.pump(const Duration(seconds: 60));
      await tapText(tester, 'Resend code');
      expect(countdown, findsOneWidget);
      expect(backend.resetCodesRequestedBy, [
        'parent@example.test',
        'parent@example.test',
      ]);
      await tester.enterText(find.byType(TextField), FakeAuthApi.code);
      await tester.pump();
      await tapText(tester, 'Verify & continue');
      expect(find.text('Set a new password'), findsOneWidget);
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'new-password');
      await tester.enterText(fields.at(1), 'different');
      await tapText(tester, 'Reset password');
      expect(find.text('Passwords must match'), findsOneWidget);
      await tester.enterText(fields.at(1), 'new-password');
      await tapText(tester, 'Reset password');
      expect(find.text('Sign in'), findsWidgets);
      expect(find.text(FakeAuthApi.passwordChanged), findsOneWidget);
      expect(demoAuth.email, isEmpty);
    },
  );

  testWidgets('Direct verification without a request returns to Welcome', (
    tester,
  ) async {
    await start(tester);
    appRouter.go(AppRoutes.verify);
    await tester.pumpAndSettle();
    expect(find.text('Safe rides to school, every day'), findsOneWidget);
  });
}
