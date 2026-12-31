import 'package:dio/dio.dart';
import '../config/api_config.dart';
import 'token_storage.dart';

/// API Response wrapper
class ApiResponse<T> {
  final T? data;
  final String? error;
  final int? statusCode;
  final bool success;
  
  ApiResponse({
    this.data,
    this.error,
    this.statusCode,
    this.success = false,
  });
  
  factory ApiResponse.success(T data, {int? statusCode}) => ApiResponse(
    data: data,
    success: true,
    statusCode: statusCode ?? 200,
  );
  
  factory ApiResponse.error(String error, {int? statusCode}) => ApiResponse(
    error: error,
    success: false,
    statusCode: statusCode ?? 500,
  );
}

/// Dio interceptor for adding auth token
class AuthInterceptor extends Interceptor {
  @override
  Future<void> onRequest(RequestOptions options, RequestInterceptorHandler handler) async {
    final token = await TokenStorage.getToken();
    if (token != null) {
      options.headers['Authorization'] = 'Bearer $token';
    }
    options.headers['Content-Type'] = 'application/json';
    return handler.next(options);
  }
  
  @override
  Future<void> onError(DioException err, ErrorInterceptorHandler handler) async {
    // Handle 401 - Unauthorized
    if (err.response?.statusCode == 401) {
      await TokenStorage.clearAll();
      ApiClient.onUnauthorized?.call();
    }
    return handler.next(err);
  }
}

/// Main API client using Dio
class ApiClient {
  /// Called when the server no longer accepts the saved session.
  static void Function()? onUnauthorized;

  static final ApiClient _instance = ApiClient._internal();
  late Dio _dio;
  
  factory ApiClient() {
    return _instance;
  }
  
  ApiClient._internal() {
    _dio = Dio(
      BaseOptions(
        baseUrl: ApiConfig.baseUrl,
        connectTimeout: Duration(milliseconds: ApiConfig.connectionTimeout),
        receiveTimeout: Duration(milliseconds: ApiConfig.receiveTimeout),
      ),
    );
    
    // Add interceptors
    _dio.interceptors.add(AuthInterceptor());
  }
  
  static String _errorMessage(DioException error) {
    final body = error.response?.data;
    if (body is Map && body['message'] is String) return body['message'];
    return error.response == null
        ? 'Unable to reach LaundryPal. Check your connection and try again.'
        : 'Something went wrong. Please try again.';
  }

  /// GET request
  Future<ApiResponse<T>> get<T>(
    String endpoint, {
    Map<String, dynamic>? queryParameters,
    required T Function(dynamic) fromJson,
  }) async {
    try {
      final response = await _dio.get(
        endpoint,
        queryParameters: queryParameters,
      );
      
      if (response.statusCode == 200 || response.statusCode == 201) {
        return ApiResponse.success(
          fromJson(response.data),
          statusCode: response.statusCode,
        );
      }
      return ApiResponse.error(
        response.data?['message'] ?? 'Unknown error',
        statusCode: response.statusCode,
      );
    } on DioException catch (e) {
      return ApiResponse.error(
        _errorMessage(e),
        statusCode: e.response?.statusCode,
      );
    } catch (e) {
      return ApiResponse.error(e.toString());
    }
  }
  
  /// POST request
  Future<ApiResponse<T>> post<T>(
    String endpoint, {
    dynamic data,
    required T Function(dynamic) fromJson,
  }) async {
    try {
      final response = await _dio.post(
        endpoint,
        data: data,
      );
      
      if (response.statusCode == 200 || response.statusCode == 201 || response.statusCode == 202) {
        return ApiResponse.success(
          fromJson(response.data),
          statusCode: response.statusCode,
        );
      }
      return ApiResponse.error(
        response.data?['message'] ?? 'Unknown error',
        statusCode: response.statusCode,
      );
    } on DioException catch (e) {
      return ApiResponse.error(
        _errorMessage(e),
        statusCode: e.response?.statusCode,
      );
    } catch (e) {
      return ApiResponse.error(e.toString());
    }
  }
  
  /// PATCH request
  Future<ApiResponse<T>> patch<T>(
    String endpoint, {
    dynamic data,
    required T Function(dynamic) fromJson,
  }) async {
    try {
      final response = await _dio.patch(
        endpoint,
        data: data,
      );
      
      if (response.statusCode == 200 || response.statusCode == 201) {
        return ApiResponse.success(
          fromJson(response.data),
          statusCode: response.statusCode,
        );
      }
      return ApiResponse.error(
        response.data?['message'] ?? 'Unknown error',
        statusCode: response.statusCode,
      );
    } on DioException catch (e) {
      return ApiResponse.error(
        _errorMessage(e),
        statusCode: e.response?.statusCode,
      );
    } catch (e) {
      return ApiResponse.error(e.toString());
    }
  }
  
  /// DELETE request
  Future<ApiResponse<T>> delete<T>(
    String endpoint, {
    required T Function(dynamic) fromJson,
  }) async {
    try {
      final response = await _dio.delete(endpoint);
      
      if (response.statusCode == 200 || response.statusCode == 204) {
        return ApiResponse.success(
          fromJson(response.data ?? {}),
          statusCode: response.statusCode,
        );
      }
      return ApiResponse.error(
        response.data?['message'] ?? 'Unknown error',
        statusCode: response.statusCode,
      );
    } on DioException catch (e) {
      return ApiResponse.error(
        _errorMessage(e),
        statusCode: e.response?.statusCode,
      );
    } catch (e) {
      return ApiResponse.error(e.toString());
    }
  }
}
