import 'package:novasys_school_frontend/app/router.dart';
import 'package:novasys_school_frontend/features/auth/controllers/demo_auth_controller.dart';
import 'package:novasys_school_frontend/features/auth/models/email_verification.dart';

import 'fake_auth_api.dart';

/// The password every account made by [signInAs] is created with.
const testPassword = 'long-password';

/// Signs in the way the app does: POST /api/auth/login against [FakeAuthApi],
/// then the same session start and routing the real sign-in screen triggers.
///
/// This replaces the demo login, which no longer exists. It keeps the email
/// and name the demo login used, so screens that show either of them read the
/// same as before.
///
/// Pass [backend] when the test already has a [FakeAuthApi] it configures;
/// otherwise a fresh one is made and installed.
Future<void> signInAs(
  ProfileRole role, {
  FakeAuthApi? backend,
  String? email,
  String? fullName,
}) async {
  final address = email ?? '${role.name}@example.test';
  final name =
      fullName ?? (role == ProfileRole.parent ? 'Demo Parent' : 'Demo Driver');
  final api = backend ?? FakeAuthApi();
  api.addAccount(
    email: address,
    password: testPassword,
    fullName: name,
    role: role == ProfileRole.parent ? 'PARENT' : 'DRIVER',
  );
  demoAuth.api = api;
  final error = await demoAuth.signIn(appRouter, address, testPassword);
  if (error != null) {
    throw StateError('Test sign-in failed for ${role.name}: $error');
  }
}
