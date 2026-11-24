import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Secure token storage
class TokenStorage {
  static const String _keyToken = 'auth_token';
  static const String _keyRefreshToken = 'refresh_token';
  static const String _keyUserId = 'user_id';
  
  static const FlutterSecureStorage _storage = FlutterSecureStorage();
  
  /// Save authentication token
  static Future<void> saveToken(String token) async {
    await _storage.write(key: _keyToken, value: token);
  }
  
  /// Get authentication token
  static Future<String?> getToken() async {
    return await _storage.read(key: _keyToken);
  }
  
  /// Save refresh token
  static Future<void> saveRefreshToken(String token) async {
    await _storage.write(key: _keyRefreshToken, value: token);
  }
  
  /// Get refresh token
  static Future<String?> getRefreshToken() async {
    return await _storage.read(key: _keyRefreshToken);
  }
  
  /// Save user ID
  static Future<void> saveUserId(String userId) async {
    await _storage.write(key: _keyUserId, value: userId);
  }
  
  /// Get user ID
  static Future<String?> getUserId() async {
    return await _storage.read(key: _keyUserId);
  }
  
  /// Clear all tokens (logout)
  static Future<void> clearAll() async {
    await _storage.delete(key: _keyToken);
    await _storage.delete(key: _keyRefreshToken);
    await _storage.delete(key: _keyUserId);
  }
  
  /// Check if user is authenticated
  static Future<bool> hasToken() async {
    final token = await getToken();
    return token != null && token.isNotEmpty;
  }
}
