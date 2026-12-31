import 'package:flutter/foundation.dart';
import 'api_client.dart';
import '../config/api_config.dart';
import '../models/models.dart';
import 'token_storage.dart';

/// Authentication service with state management
class AuthService extends ChangeNotifier {
  AuthService() {
    ApiClient.onUnauthorized = _handleUnauthorized;
  }

  final ApiClient _apiClient = ApiClient();
  
  User? _currentUser;
  bool _isAuthenticated = false;
  bool _isLoading = false;
  String? _error;
  
  // Getters
  User? get currentUser => _currentUser;
  bool get isAuthenticated => _isAuthenticated;
  bool get isLoading => _isLoading;
  String? get error => _error;
  
  /// Initialize auth state from token storage
  Future<void> initializeAuth() async {
    final hasToken = await TokenStorage.hasToken();
    _isAuthenticated = hasToken;
    notifyListeners();
  }
  
  void _handleUnauthorized() {
    if (!_isAuthenticated) return;
    _isAuthenticated = false;
    _error = 'Your session has ended. Please sign in again.';
    notifyListeners();
  }

  @override
  void dispose() {
    if (ApiClient.onUnauthorized == _handleUnauthorized) {
      ApiClient.onUnauthorized = null;
    }
    super.dispose();
  }

  /// Login with email and password
  Future<bool> loginWithEmailPassword(String email, String password) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    
    try {
      final response = await _apiClient.post<AuthResponse>(
        '${ApiConfig.authEndpoint}/vendor/login',
        data: {'email': email, 'password': password},
        fromJson: (json) => AuthResponse.fromJson(json as Map<String, dynamic>),
      );
      
      if (response.success && response.data != null) {
        await TokenStorage.saveToken(response.data!.accessToken);
        _isAuthenticated = true;
        _error = null;
        _isLoading = false;
        notifyListeners();
        return true;
      } else {
        _error = response.error ?? 'Login failed';
        _isLoading = false;
        notifyListeners();
        return false;
      }
    } catch (e) {
      _error = 'Login error: ${e.toString()}';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }
  
  /// Create a vendor account. It can sign in once an admin approves it.
  Future<bool> registerVendor(
    String businessName,
    String address,
    String email,
    String password,
  ) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    
    final response = await _apiClient.post<Map>(
      '${ApiConfig.authEndpoint}/vendor/register',
      data: {
        'businessName': businessName,
        'address': address,
        'email': email,
        'password': password,
      },
      fromJson: (json) => json as Map,
    );
    
    _isLoading = false;
    _error = response.success ? null : response.error ?? 'Registration failed';
    notifyListeners();
    return response.success;
  }
  
  /// Logout
  Future<void> logout() async {
    await TokenStorage.clearAll();
    _isAuthenticated = false;
    _currentUser = null;
    _error = null;
    notifyListeners();
  }
  
  /// Clear error
  void clearError() {
    _error = null;
    notifyListeners();
  }
}
