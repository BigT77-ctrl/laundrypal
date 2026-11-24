/// Configuration for the backend API
class ApiConfig {
  // Backend URL - change based on environment
  static const String baseUrl = 'http://localhost:3300'; // Development
  // static const String baseUrl = 'http://api.yourdomain.com'; // Production
  
  static const String authEndpoint = '/auth';
  static const String adminEndpoint = '/admin';
  static const String ordersEndpoint = '/orders';
  
  // Timeout
  static const int connectionTimeout = 30000; // 30 seconds
  static const int receiveTimeout = 30000;
}
