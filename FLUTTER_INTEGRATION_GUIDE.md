# Flutter Apps Backend Integration Guide

Complete integration guide for Vendor, Customer, and Rider Flutter apps connecting to the NestJS admin backend.

---

## 📱 Apps Overview

### 1. **Vendor App** ✅ (Complete)
- Login with email/password
- Dashboard with orders and revenue
- Order status management
- Real-time order tracking

### 2. **Customer App** (Ready to implement)
- Login with OTP (phone)
- Browse services
- Place orders
- Track orders in real-time
- Order history

### 3. **Rider App** (Ready to implement)
- Login with email/password
- Accept deliveries
- Real-time tracking
- Complete deliveries
- Earnings summary

---

## 🔧 Setup Instructions

### Prerequisites

```bash
# Install Flutter SDK
# https://flutter.dev/docs/get-started/install

# Check Flutter version
flutter --version

# Check dependencies
flutter doctor
```

### Backend URL Configuration

All three apps use the same API client. Update the base URL in each app:

**File:** `lib/config/api_config.dart`

```dart
class ApiConfig {
  // Local development
  static const String baseUrl = 'http://localhost:3300';
  
  // Or production
  // static const String baseUrl = 'http://api.yourdomain.com';
}
```

**For Android/Emulator:**
- Use `10.0.2.2:3300` instead of `localhost:3300`

**For iOS Simulator:**
- Use `http://localhost:3300` (default)

**For Physical Device:**
- Use your machine's IP: `http://192.168.x.x:3300`

---

## 📂 Project Structure

Each app follows this structure:

```
lib/
├── config/
│   └── api_config.dart          # Backend URL configuration
├── models/
│   └── models.dart              # Data models (User, Order, etc.)
├── services/
│   ├── api_client.dart          # Main API client with Dio
│   ├── token_storage.dart       # Secure token storage
│   ├── auth_service.dart        # Authentication service
│   └── [app]_service.dart       # App-specific service
├── screens/
│   ├── login_screen.dart
│   ├── dashboard_screen.dart
│   └── [other_screens].dart
└── main.dart                    # Entry point
```

---

## 🔐 Authentication Flow

### Vendor App (Email/Password)

```
1. User enters email & password
   ↓
2. Login endpoint: POST /auth/admin/login
   Body: {email, password}
   ↓
3. Response: {access_token, expires_in}
   ↓
4. Token saved to secure storage
   ↓
5. All future requests include: Authorization: Bearer {token}
   ↓
6. 401 response → Token cleared → Logout
```

### Customer App (OTP)

```
1. User enters phone number
   ↓
2. Request OTP: POST /auth/otp
   Body: {phoneNumber}
   ↓
3. Backend sends SMS with code
   ↓
4. User enters code
   ↓
5. Verify OTP: POST /auth/otp/verify
   Body: {phoneNumber, code}
   ↓
6. Response: {access_token, expires_in}
   ↓
7. Token saved → Authenticated
```

### Rider App (Email/Password)

```
1. User enters email & password
   ↓
2. Login endpoint: POST /auth/driver/login
   Body: {email, password}
   ↓
3. Response: {access_token, expires_in}
   ↓
4. Token saved → Authenticated
```

---

## 📡 API Endpoints Used

### Authentication (`/auth`)

```
POST /auth/admin/login              # Vendor login
POST /auth/driver/login             # Rider login
POST /auth/driver/register          # Rider registration
POST /auth/otp                      # Request OTP (Customer)
POST /auth/otp/verify               # Verify OTP (Customer)
```

### Admin Dashboard (`/admin`)

```
GET /admin/summary                  # Dashboard KPIs
GET /admin/metrics                  # Detailed metrics
GET /admin/activity                 # Activity log
GET /admin/orders                   # Order list
GET /admin/health                   # Health check
PATCH /admin/orders/:id/status      # Update order status
```

### Orders (`/orders`)

```
GET /orders                         # Get all orders
GET /orders/:id                     # Get order details
PATCH /orders/:id/status            # Update status
GET /tracking/:orderId              # Track order
PATCH /tracking/:orderId            # Update tracking
```

---

## 🛠️ Vendor App Implementation

### 1. Install Dependencies

```bash
cd vendor_app
flutter pub get
```

### 2. Available Services

**AuthService** - Handles authentication
```dart
final authService = context.read<AuthService>();

// Login
await authService.loginWithEmailPassword(email, password, 'vendor');

// Logout
await authService.logout();

// Check status
bool isAuthenticated = authService.isAuthenticated;
String? error = authService.error;
```

**VendorService** - Vendor-specific operations
```dart
final vendorService = context.read<VendorService>();

// Get dashboard
await vendorService.fetchDashboardSummary();
// vendorService.summary -> DashboardSummary

// Get orders
await vendorService.fetchOrders();
// vendorService.orders -> List<Order>

// Update order
await vendorService.updateOrderStatus(orderId, 'completed');
```

### 3. Run the App

```bash
# Run on emulator/device
flutter run

# Run with specific device
flutter devices
flutter run -d <device_id>

# Run with logs
flutter run -v

# Hot reload during development
Press 'r' to reload
Press 'R' for full restart
```

### 4. Test the App

Default credentials:
```
Email: admin@example.com
Password: admin
```

---

## 🛠️ Customer App Implementation

### 1. Install Dependencies

```bash
cd customer_app
flutter pub get
```

### 2. Create Customer Service

Create `lib/services/customer_service.dart`:

```dart
import 'package:flutter/foundation.dart';
import 'api_client.dart';
import '../config/api_config.dart';
import '../models/models.dart';

class CustomerService extends ChangeNotifier {
  final ApiClient _apiClient = ApiClient();
  
  List<Order> _myOrders = [];
  Order? _currentOrder;
  bool _isLoading = false;
  String? _error;
  
  List<Order> get myOrders => _myOrders;
  Order? get currentOrder => _currentOrder;
  bool get isLoading => _isLoading;
  String? get error => _error;
  
  /// Get customer orders
  Future<void> fetchMyOrders() async {
    _isLoading = true;
    notifyListeners();
    
    try {
      final response = await _apiClient.get<List>(
        '${ApiConfig.ordersEndpoint}',
        fromJson: (json) => json as List? ?? [],
      );
      
      if (response.success) {
        _myOrders = (response.data as List)
          .map((item) => Order.fromJson(item as Map<String, dynamic>))
          .toList();
        _error = null;
      } else {
        _error = response.error;
      }
    } catch (e) {
      _error = e.toString();
    }
    
    _isLoading = false;
    notifyListeners();
  }
  
  /// Place new order
  Future<bool> createOrder(Map<String, dynamic> orderData) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    
    try {
      final response = await _apiClient.post<Order>(
        '${ApiConfig.ordersEndpoint}',
        data: orderData,
        fromJson: (json) => Order.fromJson(json as Map<String, dynamic>),
      );
      
      if (response.success) {
        _currentOrder = response.data;
        _error = null;
        _isLoading = false;
        notifyListeners();
        return true;
      } else {
        _error = response.error;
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
  
  /// Track order
  Future<void> trackOrder(String orderId) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    
    try {
      final response = await _apiClient.get<Order>(
        '${ApiConfig.ordersEndpoint}/tracking/$orderId',
        fromJson: (json) => Order.fromJson(json as Map<String, dynamic>),
      );
      
      if (response.success) {
        _currentOrder = response.data;
        _error = null;
      } else {
        _error = response.error;
      }
    } catch (e) {
      _error = e.toString();
    }
    
    _isLoading = false;
    notifyListeners();
  }
}
```

### 3. Create Customer Main App

Create `lib/main.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'services/auth_service.dart';
import 'services/customer_service.dart';
import 'screens/login_screen.dart';
import 'screens/home_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const CustomerApp());
}

class CustomerApp extends StatelessWidget {
  const CustomerApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthService()),
        ChangeNotifierProvider(create: (_) => CustomerService()),
      ],
      child: MaterialApp(
        title: 'Customer App',
        theme: ThemeData(
          primarySwatch: Colors.green,
          useMaterial3: true,
        ),
        home: const AuthWrapper(),
      ),
    );
  }
}

class AuthWrapper extends StatefulWidget {
  const AuthWrapper({Key? key}) : super(key: key);

  @override
  State<AuthWrapper> createState() => _AuthWrapperState();
}

class _AuthWrapperState extends State<AuthWrapper> {
  @override
  void initState() {
    super.initState();
    context.read<AuthService>().initializeAuth();
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<AuthService>(
      builder: (context, authService, _) => 
        authService.isAuthenticated ? const HomeScreen() : const LoginScreen(),
    );
  }
}
```

---

## 🛠️ Rider App Implementation

### 1. Install Dependencies

```bash
cd rider-app
flutter pub get
```

### 2. Create Rider Service

Create `lib/services/rider_service.dart`:

```dart
import 'package:flutter/foundation.dart';
import 'api_client.dart';
import '../config/api_config.dart';
import '../models/models.dart';

class RiderService extends ChangeNotifier {
  final ApiClient _apiClient = ApiClient();
  
  List<Order> _availableDeliveries = [];
  List<Order> _completedDeliveries = [];
  Order? _currentDelivery;
  bool _isLoading = false;
  String? _error;
  
  List<Order> get availableDeliveries => _availableDeliveries;
  List<Order> get completedDeliveries => _completedDeliveries;
  Order? get currentDelivery => _currentDelivery;
  bool get isLoading => _isLoading;
  String? get error => _error;
  
  /// Fetch available deliveries
  Future<void> fetchAvailableDeliveries() async {
    _isLoading = true;
    notifyListeners();
    
    try {
      final response = await _apiClient.get<List>(
        '${ApiConfig.ordersEndpoint}?status=accepted',
        fromJson: (json) => json as List? ?? [],
      );
      
      if (response.success) {
        _availableDeliveries = (response.data as List)
          .map((item) => Order.fromJson(item as Map<String, dynamic>))
          .toList();
        _error = null;
      } else {
        _error = response.error;
      }
    } catch (e) {
      _error = e.toString();
    }
    
    _isLoading = false;
    notifyListeners();
  }
  
  /// Accept delivery
  Future<bool> acceptDelivery(String orderId) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    
    try {
      final response = await _apiClient.patch<Order>(
        '${ApiConfig.ordersEndpoint}/$orderId/status',
        data: {'status': 'in_transit', 'riderId': 'rider_id'},
        fromJson: (json) => Order.fromJson(json as Map<String, dynamic>),
      );
      
      if (response.success) {
        _currentDelivery = response.data;
        _availableDeliveries.removeWhere((o) => o.id == orderId);
        _error = null;
        _isLoading = false;
        notifyListeners();
        return true;
      } else {
        _error = response.error;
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
  
  /// Complete delivery
  Future<bool> completeDelivery(String orderId) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    
    try {
      final response = await _apiClient.patch<Order>(
        '${ApiConfig.ordersEndpoint}/$orderId/status',
        data: {'status': 'completed'},
        fromJson: (json) => Order.fromJson(json as Map<String, dynamic>),
      );
      
      if (response.success) {
        _completedDeliveries.add(response.data!);
        _currentDelivery = null;
        _error = null;
        _isLoading = false;
        notifyListeners();
        return true;
      } else {
        _error = response.error;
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
}
```

### 3. Create Rider Main App

Create `lib/main.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'services/auth_service.dart';
import 'services/rider_service.dart';
import 'screens/login_screen.dart';
import 'screens/delivery_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const RiderApp());
}

class RiderApp extends StatelessWidget {
  const RiderApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthService()),
        ChangeNotifierProvider(create: (_) => RiderService()),
      ],
      child: MaterialApp(
        title: 'Rider App',
        theme: ThemeData(
          primarySwatch: Colors.red,
          useMaterial3: true,
        ),
        home: const AuthWrapper(),
      ),
    );
  }
}

class AuthWrapper extends StatefulWidget {
  const AuthWrapper({Key? key}) : super(key: key);

  @override
  State<AuthWrapper> createState() => _AuthWrapperState();
}

class _AuthWrapperState extends State<AuthWrapper> {
  @override
  void initState() {
    super.initState();
    context.read<AuthService>().initializeAuth();
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<AuthService>(
      builder: (context, authService, _) => 
        authService.isAuthenticated ? const DeliveryScreen() : const LoginScreen(),
    );
  }
}
```

---

## 🌐 Network Configuration

### For Android Emulator

The emulator can't access `localhost`. Use `10.0.2.2`:

```dart
// android/app/build.gradle
static const String baseUrl = 'http://10.0.2.2:3300';
```

### For iOS Simulator

iOS simulator can access `localhost`:

```dart
static const String baseUrl = 'http://localhost:3300';
```

### For Physical Device

Find your machine's IP:

```bash
# macOS/Linux
ifconfig

# Windows
ipconfig

# Then use in app
static const String baseUrl = 'http://192.168.1.100:3300';
```

### Allow Cleartext Traffic (Development Only)

**android/app/src/main/AndroidManifest.xml:**
```xml
<application android:usesCleartextTraffic="true">
  ...
</application>
```

---

## 🧪 Testing

### Manual Testing

```bash
# Terminal 1: Start backend
docker compose -f docker-compose.yml up

# Terminal 2: Run vendor app
cd vendor_app && flutter run

# Terminal 3: Run customer app (different device/port)
cd customer_app && flutter run

# Terminal 4: Run rider app
cd rider-app && flutter run
```

### API Testing Tools

Test endpoints before integrating:

```bash
# Login
curl -X POST http://localhost:3300/auth/admin/login \
  -H "Content-Type: application/json" \
  -d '{"email":"admin@example.com","password":"admin"}'

# Get summary
curl -X GET http://localhost:3300/admin/summary \
  -H "Authorization: Bearer YOUR_TOKEN"

# Get orders
curl -X GET http://localhost:3300/admin/orders \
  -H "Authorization: Bearer YOUR_TOKEN"
```

### Flutter Debugging

```bash
# Enable verbose logging
flutter run -v

# Run with Observatory (Dart DevTools)
flutter run --observatory

# Hot reload
Press 'r'

# Hot restart
Press 'R'

# Full rebuild
flutter clean && flutter pub get && flutter run
```

---

## 🐛 Troubleshooting

### "Connection refused" Error

**Problem:** App can't connect to backend

**Solution:**
1. Check backend is running: `docker compose ps`
2. Verify URL in `api_config.dart`
3. For emulator, use `10.0.2.2:3300`
4. Check firewall on your machine

### "Cleartext traffic not supported" Error

**Problem:** HTTPS required but using HTTP

**Solution (Development):**
1. Android: Add cleartext config (see above)
2. iOS: Add App Transport Security exception

### "401 Unauthorized" Error

**Problem:** Token invalid or missing

**Solution:**
1. Check token is saved: `TokenStorage.getToken()`
2. Verify token format in headers
3. Try re-logging in
4. Check backend token validation

### "CORS Error"

**Problem:** Browser blocking requests

**Solution:**
1. This shouldn't happen in Flutter (native app)
2. If using web, check CORS in backend

### App Crashes on Startup

**Problem:** Provider initialization error

**Solution:**
1. Check all providers in `main.dart`
2. Verify model imports
3. Run `flutter clean`
4. Rebuild: `flutter pub get`

---

## 📚 Additional Resources

- [Flutter Documentation](https://flutter.dev/docs)
- [Dio Package](https://pub.dev/packages/dio)
- [Provider Pattern](https://pub.dev/packages/provider)
- [Flutter Security Best Practices](https://flutter.dev/docs/testing/best-practices)
- [Backend API Docs](./ADMIN_BACKEND_SETUP.md)

---

## ✅ Implementation Checklist

- [ ] Backend running (`docker compose up`)
- [ ] Vendor app: Dependencies installed
- [ ] Vendor app: API config updated with correct URL
- [ ] Vendor app: Can login and see dashboard
- [ ] Vendor app: Can update order status
- [ ] Customer app: Dependencies installed
- [ ] Customer app: OTP login working
- [ ] Customer app: Can place order
- [ ] Rider app: Dependencies installed
- [ ] Rider app: Can login with email/password
- [ ] Rider app: Can accept deliveries
- [ ] All apps: Tokens persist after restart
- [ ] All apps: Logout clears tokens
- [ ] All apps: Error messages display correctly

---

**Next Step:** Choose which app to implement first and follow the specific setup instructions above!
