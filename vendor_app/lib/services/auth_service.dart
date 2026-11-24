import 'package:flutter/foundation.dart';
import 'api_client.dart';
import '../config/api_config.dart';
import '../models/models.dart';
import 'token_storage.dart';

/// Authentication service with state management
class AuthService extends ChangeNotifier {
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
  
  /// Login with email and password (Vendor/Driver)
  Future<bool> loginWithEmailPassword(String email, String password, String role) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    
    try {
      final endpoint = role == 'vendor' 
        ? '${ApiConfig.authEndpoint}/admin/login'
        : '${ApiConfig.authEndpoint}/driver/login';
      
      final response = await _apiClient.post<AuthResponse>(
        endpoint,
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
  
  /// Login with OTP (Customer)
  Future<bool> loginWithOTP(String phoneNumber, String code) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    
    try {
      final response = await _apiClient.post<AuthResponse>(
        '${ApiConfig.authEndpoint}/login/verify',
        data: {'phoneNumber': phoneNumber, 'code': code},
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
        _error = response.error ?? 'OTP verification failed';
        _isLoading = false;
        notifyListeners();
        return false;
      }
    } catch (e) {
      _error = 'OTP verification error: ${e.toString()}';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }
  
  /// Request OTP
  Future<bool> requestOTP(String phoneNumber) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    
    try {
      final response = await _apiClient.post<Map>(
        '${ApiConfig.authEndpoint}/otp',
        data: {'phoneNumber': phoneNumber},
        fromJson: (json) => json as Map,
      );
      
      _isLoading = false;
      if (response.success) {
        _error = null;
      } else {
        _error = response.error ?? 'Failed to send OTP';
      }
      notifyListeners();
      return response.success;
    } catch (e) {
      _error = 'OTP request error: ${e.toString()}';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }
  
  /// Register vendor
  Future<bool> registerVendor(String email, String password) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    
    try {
      final response = await _apiClient.post<AuthResponse>(
        '${ApiConfig.authEndpoint}/vendor/register',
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
        _error = response.error ?? 'Registration failed';
        _isLoading = false;
        notifyListeners();
        return false;
      }
    } catch (e) {
      _error = 'Registration error: ${e.toString()}';
      _isLoading = false;
      notifyListeners();
      return false;
    }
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
