/// Compile-time API configuration.
///
/// Desktop web defaults to localhost. Android emulators should use
/// `http://10.0.2.2:8002`; physical devices should use the computer's LAN IP.
class ApiConfig {
  ApiConfig._();

  static const String baseUrl = String.fromEnvironment(
    'API_BASE',
    defaultValue: 'http://localhost:8002',
  );

  static const Duration requestTimeout = Duration(seconds: 20);
  static const Duration streamTimeout = Duration(minutes: 30);
}
