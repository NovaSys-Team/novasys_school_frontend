import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'support/fake_secure_storage.dart';

/// Runs before every test file. Tests have no real phone storage, so the
/// saved sign-in goes to an empty in-memory stand-in for each test.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(fakeSecureStorage.install);
  await testMain();
}
