/// Configuration for the backend API
class ApiConfig {
  // Set with --dart-define=API_URL=... The website build leaves it empty, so the
  // app calls the address it is served from.
  static const String baseUrl = String.fromEnvironment(
    'API_URL',
    defaultValue: 'http://localhost:8889', // netlify dev --port 8889
  );
  
  static const String authEndpoint = '/auth';
  static const String vendorEndpoint = '/vendor';
  
  // Timeout
  static const int connectionTimeout = 30000; // 30 seconds
  static const int receiveTimeout = 30000;
}
