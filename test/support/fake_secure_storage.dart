import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Stands in for the phone's secure storage in every test (installed by
/// test/flutter_test_config.dart). It answers the flutter_secure_storage
/// plugin's calls and keeps the values in [values], so tests can check
/// exactly what was saved. It starts empty for each test.
final fakeSecureStorage = FakeSecureStorage._();

class FakeSecureStorage {
  FakeSecureStorage._();

  static const _channel = MethodChannel(
    'plugins.it_nomads.com/flutter_secure_storage',
  );

  final values = <String, String>{};

  /// Empties the storage and answers the plugin's calls from now on.
  void install() {
    values.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, _handle);
  }

  Future<Object?> _handle(MethodCall call) async {
    final arguments = (call.arguments as Map?) ?? const {};
    final key = arguments['key'] as String?;
    switch (call.method) {
      case 'write':
        values[key!] = arguments['value'] as String;
        return null;
      case 'read':
        return values[key];
      case 'delete':
        values.remove(key);
        return null;
      case 'deleteAll':
        values.clear();
        return null;
      case 'containsKey':
        return values.containsKey(key);
      case 'readAll':
        return Map<String, String>.of(values);
      case 'isProtectedDataAvailable':
        return true;
    }
    return null;
  }
}
