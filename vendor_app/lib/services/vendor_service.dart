import 'package:flutter/foundation.dart';
import 'api_client.dart';
import '../config/api_config.dart';
import '../models/models.dart';

/// Vendor-specific API service
class VendorService extends ChangeNotifier {
  final ApiClient _apiClient = ApiClient();
  
  List<Order> _orders = [];
  DashboardSummary? _summary;
  bool _isLoading = false;
  String? _error;
  
  // Getters
  List<Order> get orders => _orders;
  DashboardSummary? get summary => _summary;
  bool get isLoading => _isLoading;
  String? get error => _error;
  
  /// Drop the previous vendor's data when a dashboard opens for a new sign-in.
  void reset() {
    _orders = [];
    _summary = null;
    _error = null;
  }

  /// Fetch vendor dashboard summary
  Future<void> fetchDashboardSummary() async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    
    try {
      final response = await _apiClient.get<DashboardSummary>(
        '${ApiConfig.vendorEndpoint}/summary',
        fromJson: (json) => DashboardSummary.fromJson(json as Map<String, dynamic>),
      );
      
      if (response.success && response.data != null) {
        _summary = response.data;
        _error = null;
      } else {
        _error = response.error ?? 'Failed to fetch summary';
      }
    } catch (e) {
      _error = e.toString();
    }
    
    _isLoading = false;
    notifyListeners();
  }
  
  /// Fetch vendor orders
  Future<void> fetchOrders() async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    
    try {
      final response = await _apiClient.get<List>(
        '${ApiConfig.vendorEndpoint}/orders',
        fromJson: (json) {
          final list = json as List?;
          return list ?? [];
        },
      );
      
      if (response.success && response.data != null) {
        _orders = (response.data as List)
          .map((item) => Order.fromJson(item as Map<String, dynamic>))
          .toList();
        _error = null;
      } else {
        _error = response.error ?? 'Failed to fetch orders';
      }
    } catch (e) {
      _error = e.toString();
    }
    
    _isLoading = false;
    notifyListeners();
  }
  
  /// Update order status
  Future<bool> updateOrderStatus(String orderId, String status) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    
    try {
      final response = await _apiClient.patch<Order>(
        '${ApiConfig.vendorEndpoint}/orders/$orderId/status',
        data: {'status': status},
        fromJson: (json) => Order.fromJson(json as Map<String, dynamic>),
      );
      
      if (response.success) {
        // Update local list
        final index = _orders.indexWhere((o) => o.id == orderId);
        if (index >= 0) {
          _orders[index] = response.data!;
        }
        _error = null;
        _isLoading = false;
        notifyListeners();
        await fetchDashboardSummary();
        return true;
      } else {
        _error = response.error ?? 'Failed to update order status';
        _isLoading = false;
        notifyListeners();
        return false;
      }
    } catch (e) {
      _error = e.toString();
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }
  
  /// Clear error
  void clearError() {
    _error = null;
    notifyListeners();
  }
}
