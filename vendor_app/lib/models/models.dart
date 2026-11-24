/// User model
class User {
  final String id;
  final String email;
  final String? fullName;
  final String? phoneNumber;
  final String role;
  final DateTime createdAt;
  
  User({
    required this.id,
    required this.email,
    this.fullName,
    this.phoneNumber,
    required this.role,
    required this.createdAt,
  });
  
  factory User.fromJson(Map<String, dynamic> json) => User(
    id: json['sub'] ?? json['id'] ?? '',
    email: json['email'] ?? '',
    fullName: json['fullName'] ?? json['name'],
    phoneNumber: json['phoneNumber'],
    role: json['role'] ?? 'user',
    createdAt: json['createdAt'] != null 
      ? DateTime.parse(json['createdAt'].toString())
      : DateTime.now(),
  );
  
  Map<String, dynamic> toJson() => {
    'id': id,
    'email': email,
    'fullName': fullName,
    'phoneNumber': phoneNumber,
    'role': role,
    'createdAt': createdAt.toIso8601String(),
  };
}

/// Authentication response
class AuthResponse {
  final String accessToken;
  final String expiresIn;
  final User? user;
  
  AuthResponse({
    required this.accessToken,
    required this.expiresIn,
    this.user,
  });
  
  factory AuthResponse.fromJson(Map<String, dynamic> json) => AuthResponse(
    accessToken: json['access_token'] ?? '',
    expiresIn: json['expires_in'] ?? '24h',
    user: json['user'] != null ? User.fromJson(json['user']) : null,
  );
  
  Map<String, dynamic> toJson() => {
    'access_token': accessToken,
    'expires_in': expiresIn,
    'user': user?.toJson(),
  };
}

/// Order model
class Order {
  final String id;
  final String customerId;
  final String? vendorId;
  final String? riderId;
  final String status;
  final double totalAmount;
  final String? notes;
  final DateTime createdAt;
  final DateTime? updatedAt;
  
  Order({
    required this.id,
    required this.customerId,
    this.vendorId,
    this.riderId,
    required this.status,
    required this.totalAmount,
    this.notes,
    required this.createdAt,
    this.updatedAt,
  });
  
  factory Order.fromJson(Map<String, dynamic> json) => Order(
    id: json['id'] ?? '',
    customerId: json['customerId'] ?? json['customer_id'] ?? '',
    vendorId: json['vendorId'] ?? json['vendor_id'],
    riderId: json['riderId'] ?? json['rider_id'],
    status: json['status'] ?? 'pending',
    totalAmount: (json['totalAmount'] ?? json['total_amount'] ?? 0).toDouble(),
    notes: json['notes'],
    createdAt: json['createdAt'] != null 
      ? DateTime.parse(json['createdAt'].toString())
      : DateTime.now(),
    updatedAt: json['updatedAt'] != null
      ? DateTime.parse(json['updatedAt'].toString())
      : null,
  );
  
  Map<String, dynamic> toJson() => {
    'id': id,
    'customerId': customerId,
    'vendorId': vendorId,
    'riderId': riderId,
    'status': status,
    'totalAmount': totalAmount,
    'notes': notes,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt?.toIso8601String(),
  };
}

/// Dashboard summary
class DashboardSummary {
  final int totalOrders;
  final double totalRevenue;
  final int pendingOrders;
  final int completedToday;
  final double avgOrderValue;
  
  DashboardSummary({
    required this.totalOrders,
    required this.totalRevenue,
    required this.pendingOrders,
    required this.completedToday,
    required this.avgOrderValue,
  });
  
  factory DashboardSummary.fromJson(Map<String, dynamic> json) => DashboardSummary(
    totalOrders: json['totalOrders'] ?? 0,
    totalRevenue: (json['totalRevenue'] ?? 0).toDouble(),
    pendingOrders: json['pendingOrders'] ?? 0,
    completedToday: json['completedToday'] ?? 0,
    avgOrderValue: (json['avgOrderValue'] ?? 0).toDouble(),
  );
  
  Map<String, dynamic> toJson() => {
    'totalOrders': totalOrders,
    'totalRevenue': totalRevenue,
    'pendingOrders': pendingOrders,
    'completedToday': completedToday,
    'avgOrderValue': avgOrderValue,
  };
}
