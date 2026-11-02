/// Runtime configuration.
///
/// The backend base URL is compile-time configurable:
///   flutter run --dart-define=API_BASE=http://192.168.1.5:8002
/// Defaults to localhost so mobile emulators + desktop web work out of the box.
class ApiConfig {
  ApiConfig._();

  static const String baseUrl = String.fromEnvironment(
    'API_BASE',
    defaultValue: 'http://localhost:8002',
  );

  static const Duration requestTimeout = Duration(seconds: 20);
  static const Duration streamTimeout  = Duration(minutes: 30);
}
  
  /// Bypasses CORS for external images by routing through our backend
  String? proxyImage(String? url) {
    if (url == null || url.isEmpty) return null;
    if (url.startsWith('/')) return url;
    if (url.startsWith('http')) {
      return '${ApiConfig.baseUrl}/books/proxy-image?url=${Uri.encodeComponent(url)}';
    }
    return url;
  }
