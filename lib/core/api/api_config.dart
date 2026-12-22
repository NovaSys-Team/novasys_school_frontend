/// Where the NovaSys backend runs.
///
/// Default: http://localhost:8080, which works for Flutter web in Chrome on
/// the same computer as the backend.
///
/// Change it without editing code by passing a dart-define, for example:
///   flutter run -d chrome --dart-define=NOVA_API_BASE_URL=http://localhost:8080
///   flutter run -d emulator-5554 --dart-define=NOVA_API_BASE_URL=http://10.0.2.2:8080
/// (The Android emulator cannot reach "localhost" on your computer; it uses
/// the special address 10.0.2.2 for it instead.)
abstract final class ApiConfig {
  static const baseUrl = String.fromEnvironment(
    'NOVA_API_BASE_URL',
    defaultValue: 'http://localhost:8080',
  );
}
