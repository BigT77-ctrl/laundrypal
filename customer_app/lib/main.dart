import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

void main() {
  runApp(const LaundryPalApp());
}

const _blue = Color(0xFF1769FF);
const _canvas = Color(0xFFF5F7FB);
const _apiUrl = String.fromEnvironment(
  'API_URL',
  defaultValue: 'http://10.0.2.2:3000',
);

class LaundryPalApp extends StatefulWidget {
  const LaundryPalApp({super.key});

  @override
  State<LaundryPalApp> createState() => _LaundryPalAppState();
}

class _LaundryPalAppState extends State<LaundryPalApp> {
  final _sessionStore = _SessionStore();
  _CustomerSession? _session;
  var _restoringSession = true;

  @override
  void initState() {
    super.initState();
    _restoreSession();
  }

  Future<void> _restoreSession() async {
    final session = await _sessionStore.read().timeout(
      const Duration(seconds: 2),
      onTimeout: () => null,
    );
    if (!mounted) return;
    setState(() {
      _session = session;
      _restoringSession = false;
    });
  }

  Future<void> _startSession(_CustomerSession session) async {
    await _sessionStore.save(session);
    if (mounted) setState(() => _session = session);
  }

  Future<void> _endSession() async {
    await _sessionStore.clear();
    if (mounted) setState(() => _session = null);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'LaundryPal',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: _blue,
          brightness: Brightness.light,
        ),
        scaffoldBackgroundColor: _canvas,
        cardTheme: const CardThemeData(
          elevation: 0,
          margin: EdgeInsets.zero,
          surfaceTintColor: Colors.transparent,
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(54),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
        ),
      ),
      home: _restoringSession
          ? const Scaffold(body: Center(child: CircularProgressIndicator()))
          : _session == null
          ? _AuthenticationScreen(onAuthenticated: _startSession)
          : _HomeScreen(session: _session!, onSignOut: _endSession),
    );
  }
}

class _CustomerSession {
  const _CustomerSession({
    required this.fullName,
    required this.phoneNumber,
    required this.accessToken,
  });

  final String fullName;
  final String phoneNumber;
  final String accessToken;

  factory _CustomerSession.fromJson(Map<String, dynamic> json) {
    final customer = json['customer'] as Map<String, dynamic>;
    return _CustomerSession(
      fullName: customer['fullName'] as String,
      phoneNumber: customer['phoneNumber'] as String,
      accessToken: json['accessToken'] as String,
    );
  }

  Map<String, String> toJson() => {
    'fullName': fullName,
    'phoneNumber': phoneNumber,
    'accessToken': accessToken,
  };
}

class _SessionStore {
  static const _key = 'customer_session';
  final _storage = const FlutterSecureStorage();

  Future<_CustomerSession?> read() async {
    final serialized = await _storage.read(key: _key);
    if (serialized == null) return null;
    try {
      return _CustomerSession.fromJson(
        jsonDecode(serialized) as Map<String, dynamic>,
      );
    } on FormatException {
      await clear();
      return null;
    }
  }

  Future<void> save(_CustomerSession session) {
    return _storage.write(key: _key, value: jsonEncode(session.toJson()));
  }

  Future<void> clear() => _storage.delete(key: _key);
}

class _AuthenticationException implements Exception {
  const _AuthenticationException(this.message);

  final String message;

  @override
  String toString() => message;
}

class _CustomerOrder {
  const _CustomerOrder({
    required this.id,
    required this.service,
    required this.status,
    required this.address,
  });

  final String id;
  final String service;
  final String status;
  final String address;

  factory _CustomerOrder.fromApi(Map<String, dynamic> json) {
    return _CustomerOrder(
      id: json['id'] as String,
      service: json['service'] as String,
      status: json['status'] as String,
      address: json['address'] as String,
    );
  }

  String get statusLabel => switch (status) {
    'new' => 'Order received',
    'confirmed' => 'Provider confirmed',
    'washing' => 'Being cleaned',
    'ready' => 'Ready for pickup',
    'picked_up' => 'On the way',
    'delivered' => 'Delivered',
    _ => 'Being updated',
  };

  String get detail => switch (status) {
    'picked_up' => 'Your fresh laundry is on its way to you.',
    'delivered' => 'Your order has been delivered.',
    _ => 'We will notify you when your order is on the way.',
  };

  bool get canTrack => status == 'picked_up';
}

class _AuthenticationApi {
  Future<void> requestCode({
    required bool isRegistration,
    required String fullName,
    required String phoneNumber,
  }) async {
    await _post(
      isRegistration ? '/auth/register/otp' : '/auth/login/otp',
      isRegistration
          ? {'fullName': fullName, 'phoneNumber': phoneNumber}
          : {'phoneNumber': phoneNumber},
      expectedStatusCode: 202,
    );
  }

  Future<_CustomerSession> verifyCode({
    required bool isRegistration,
    required String fullName,
    required String phoneNumber,
    required String code,
  }) async {
    final response = await _post(
      isRegistration ? '/auth/register/verify' : '/auth/login/verify',
      isRegistration
          ? {'fullName': fullName, 'phoneNumber': phoneNumber, 'code': code}
          : {'phoneNumber': phoneNumber, 'code': code},
      expectedStatusCode: isRegistration ? 201 : 200,
    );
    try {
      return _CustomerSession.fromJson(response);
    } on TypeError {
      throw const _AuthenticationException(
        'The server returned an incomplete session. Please try again.',
      );
    }
  }

  Future<Map<String, dynamic>> _post(
    String path,
    Map<String, String> body, {
    required int expectedStatusCode,
  }) async {
    final response = await http.post(
      Uri.parse('$_apiUrl$path'),
      headers: const {'Content-Type': 'application/json'},
      body: jsonEncode(body),
    );
    final decoded = _decodeResponse(response);
    if (response.statusCode != expectedStatusCode) {
      throw _AuthenticationException(
        decoded['message'] as String? ?? 'Unable to complete this request.',
      );
    }
    return decoded;
  }

  Map<String, dynamic> _decodeResponse(http.Response response) {
    try {
      return jsonDecode(response.body) as Map<String, dynamic>;
    } on FormatException {
      throw const _AuthenticationException(
        'The server returned an invalid response. Please try again.',
      );
    }
  }
}

class _AuthenticationScreen extends StatefulWidget {
  const _AuthenticationScreen({required this.onAuthenticated});

  final Future<void> Function(_CustomerSession session) onAuthenticated;

  @override
  State<_AuthenticationScreen> createState() => _AuthenticationScreenState();
}

class _AuthenticationScreenState extends State<_AuthenticationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _fullNameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _codeController = TextEditingController();
  final _api = _AuthenticationApi();

  var _isRegistration = true;
  var _codeSent = false;
  var _submitting = false;

  @override
  void dispose() {
    _fullNameController.dispose();
    _phoneController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _submitting = true);
    try {
      if (_codeSent) {
        final session = await _api.verifyCode(
          isRegistration: _isRegistration,
          fullName: _fullNameController.text.trim(),
          phoneNumber: _phoneController.text.trim(),
          code: _codeController.text.trim(),
        );
        await widget.onAuthenticated(session);
      } else {
        await _api.requestCode(
          isRegistration: _isRegistration,
          fullName: _fullNameController.text.trim(),
          phoneNumber: _phoneController.text.trim(),
        );
        if (mounted) setState(() => _codeSent = true);
      }
    } on _AuthenticationException catch (error) {
      _showError(error.message);
    } on http.ClientException {
      _showError(
        'Unable to reach LaundryPal. Check your connection and try again.',
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  void _changeMode(bool isRegistration) {
    setState(() {
      _isRegistration = isRegistration;
      _codeSent = false;
      _codeController.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final title = _codeSent
        ? 'Enter your code'
        : _isRegistration
        ? 'Create your account'
        : 'Welcome back';
    final subtitle = _codeSent
        ? 'We sent a verification code to ${_phoneController.text.trim()}.'
        : _isRegistration
        ? 'Get started with a faster, simpler laundry day.'
        : 'Sign in to manage your laundry and track every order.';

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const _AuthBrand(),
                    const SizedBox(height: 40),
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.7,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: Colors.black54,
                        fontSize: 15,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 28),
                    if (!_codeSent) ...[
                      _AuthModeToggle(
                        isRegistration: _isRegistration,
                        onChanged: _changeMode,
                      ),
                      const SizedBox(height: 24),
                    ],
                    if (_isRegistration && !_codeSent) ...[
                      TextFormField(
                        controller: _fullNameController,
                        textCapitalization: TextCapitalization.words,
                        autofillHints: const [AutofillHints.name],
                        decoration: const InputDecoration(
                          labelText: 'Full name',
                          prefixIcon: Icon(Icons.person_outline),
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) {
                          if (value == null || value.trim().length < 2) {
                            return 'Enter your full name.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                    ],
                    if (!_codeSent)
                      TextFormField(
                        controller: _phoneController,
                        keyboardType: TextInputType.phone,
                        autofillHints: const [AutofillHints.telephoneNumber],
                        decoration: const InputDecoration(
                          labelText: 'Mobile number',
                          hintText: '+2348012345678',
                          prefixIcon: Icon(Icons.phone_outlined),
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) {
                          if (value == null ||
                              !RegExp(r'^\+[1-9]\d{7,14}$')
                                  .hasMatch(value.trim().replaceAll(' ', ''))) {
                            return 'Use an international number, e.g. +2348012345678.';
                          }
                          return null;
                        },
                      )
                    else
                      TextFormField(
                        controller: _codeController,
                        autofocus: true,
                        keyboardType: TextInputType.number,
                        autofillHints: const [AutofillHints.oneTimeCode],
                        maxLength: 10,
                        decoration: const InputDecoration(
                          labelText: 'Verification code',
                          prefixIcon: Icon(Icons.lock_outline),
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) {
                          if (value == null ||
                              !RegExp(r'^\d{4,10}$').hasMatch(value.trim())) {
                            return 'Enter the 4 to 10 digit code.';
                          }
                          return null;
                        },
                      ),
                    const SizedBox(height: 24),
                    SizedBox(
                      height: 52,
                      child: FilledButton(
                        onPressed: _submitting ? null : _submit,
                        child: _submitting
                            ? const SizedBox(
                                height: 22,
                                width: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : Text(
                                _codeSent
                                    ? _isRegistration
                                          ? 'Verify and create account'
                                          : 'Verify and sign in'
                                    : 'Send verification code',
                              ),
                      ),
                    ),
                    if (_codeSent)
                      TextButton(
                        onPressed: _submitting
                            ? null
                            : () => setState(() {
                                _codeSent = false;
                                _codeController.clear();
                              }),
                        child: const Text('Use a different phone number'),
                      ),
                    const SizedBox(height: 12),
                    const Text(
                      'By continuing, you agree to receive a one-time SMS verification code.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.black45, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AuthBrand extends StatelessWidget {
  const _AuthBrand();

  @override
  Widget build(BuildContext context) {
    return const Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        CircleAvatar(
          radius: 24,
          backgroundColor: _blue,
          child: Icon(Icons.local_laundry_service, color: Colors.white),
        ),
        SizedBox(width: 12),
        Text(
          'LaundryPal',
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
        ),
      ],
    );
  }
}

class _AuthModeToggle extends StatelessWidget {
  const _AuthModeToggle({
    required this.isRegistration,
    required this.onChanged,
  });

  final bool isRegistration;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<bool>(
      segments: const [
        ButtonSegment(value: true, label: Text('Create account')),
        ButtonSegment(value: false, label: Text('Sign in')),
      ],
      selected: {isRegistration},
      onSelectionChanged: (selection) => onChanged(selection.single),
    );
  }
}

class _HomeScreen extends StatefulWidget {
  const _HomeScreen({required this.session, required this.onSignOut});

  final _CustomerSession session;
  final Future<void> Function() onSignOut;

  @override
  State<_HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<_HomeScreen> {
  late Future<List<_CustomerOrder>> _orders = _loadOrders();

  Future<List<_CustomerOrder>> _loadOrders() async {
    final customer = Uri.encodeQueryComponent(widget.session.fullName);
    final response = await http.get(
      Uri.parse('$_apiUrl/orders?role=customer&customer=$customer'),
      headers: {'Authorization': 'Bearer ${widget.session.accessToken}'},
    );
    if (response.statusCode != 200) {
      throw FormatException('Orders are unavailable (${response.statusCode}).');
    }
    return (jsonDecode(response.body) as List<dynamic>)
        .cast<Map<String, dynamic>>()
        .map(_CustomerOrder.fromApi)
        .toList();
  }

  void _openTracker(_CustomerOrder order) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LiveOrderTrackingScreen(
          orderId: order.id,
          address: order.address,
          accessToken: widget.session.accessToken,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _blue,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.local_laundry_service,
                    color: Colors.white,
                    size: 30,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'LaundryPal',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        'Laundry made effortless',
                        style: TextStyle(color: Colors.grey),
                      ),
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  tooltip: 'Account menu',
                  onSelected: (_) => widget.onSignOut(),
                  itemBuilder: (context) => const [
                    PopupMenuItem(value: 'sign-out', child: Text('Sign out')),
                  ],
                  child: const CircleAvatar(
                    backgroundColor: Colors.white,
                    child: Icon(Icons.person_outline),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 28),
            Text(
              'Hello, ${widget.session.fullName.split(' ').first}!',
              style: const TextStyle(fontSize: 27, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            const Text(
              'What would you like us to wash today?',
              style: TextStyle(fontSize: 15, color: Colors.black54),
            ),
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: _blue,
                borderRadius: BorderRadius.circular(22),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Fresh clothes, zero stress.',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 23,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(height: 8),
                  Text(
                    'Book a trusted laundry provider and let us handle the rest.',
                    style: TextStyle(color: Colors.white, fontSize: 14),
                  ),
                  SizedBox(height: 18),
                  Row(
                    children: [
                      Icon(Icons.local_shipping_outlined, color: Colors.white),
                      SizedBox(width: 8),
                      Text(
                        'Pickup and delivery available',
                        style: TextStyle(color: Colors.white),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),
            const Text(
              'Our Services',
              style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            const Row(
              children: [
                Expanded(
                  child: ServiceCard(
                    icon: Icons.local_laundry_service,
                    title: 'Wash & Fold',
                    subtitle: 'Everyday laundry',
                  ),
                ),
                SizedBox(width: 12),
                Expanded(
                  child: ServiceCard(
                    icon: Icons.iron,
                    title: 'Ironing',
                    subtitle: 'Crisp and neat',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Row(
              children: [
                Expanded(
                  child: ServiceCard(
                    icon: Icons.dry_cleaning,
                    title: 'Dry Cleaning',
                    subtitle: 'Special garments',
                  ),
                ),
                SizedBox(width: 12),
                Expanded(
                  child: ServiceCard(
                    icon: Icons.local_shipping,
                    title: 'Pickup',
                    subtitle: 'At your doorstep',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 28),
            const Text(
              'Your Orders',
              style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            FutureBuilder<List<_CustomerOrder>>(
              future: _orders,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return _OrderLoadError(
                    onRetry: () => setState(() => _orders = _loadOrders()),
                  );
                }
                if (!snapshot.hasData) {
                  return const Padding(
                    padding: EdgeInsets.all(20),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                if (snapshot.data!.isEmpty) {
                  return const _NoOrdersCard();
                }
                final order = snapshot.data!.firstWhere(
                  (order) => order.status != 'delivered',
                  orElse: () => snapshot.data!.first,
                );
                return _ActiveOrderCard(
                  order: order,
                  onTrack: order.canTrack ? () => _openTracker(order) : null,
                );
              },
            ),
            const SizedBox(height: 24),
            SizedBox(
              height: 54,
              child: ElevatedButton.icon(
                onPressed: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Booking will be available in our next step!',
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.add),
                label: const Text(
                  'Book a Laundry Service',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _blue,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActiveOrderCard extends StatelessWidget {
  const _ActiveOrderCard({required this.order, required this.onTrack});

  final _CustomerOrder order;
  final VoidCallback? onTrack;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Order ${order.id}',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF0FF),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  order.statusLabel,
                  style: const TextStyle(
                    color: _blue,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '${order.service}. ${order.detail}',
            style: const TextStyle(color: Colors.black54),
          ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: onTrack,
            icon: const Icon(Icons.location_on_outlined),
            label: Text(
              onTrack == null ? 'Tracking unavailable' : 'Track live order',
            ),
          ),
        ],
      ),
    );
  }
}

class _NoOrdersCard extends StatelessWidget {
  const _NoOrdersCard();

  @override
  Widget build(BuildContext context) {
    return const Card(
      child: Padding(
        padding: EdgeInsets.all(20),
        child: Row(
          children: [
            Icon(Icons.inventory_2_outlined, color: _blue),
            SizedBox(width: 12),
            Expanded(
              child: Text(
                'You have no orders yet. Book a service when you are ready.',
                style: TextStyle(color: Colors.black54),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OrderLoadError extends StatelessWidget {
  const _OrderLoadError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            const Icon(Icons.cloud_off_outlined, color: Colors.black54),
            const SizedBox(width: 12),
            const Expanded(child: Text('Could not load your orders.')),
            TextButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }
}

class LiveOrderTrackingScreen extends StatefulWidget {
  const LiveOrderTrackingScreen({
    super.key,
    required this.orderId,
    required this.address,
    required this.accessToken,
  });

  final String orderId;
  final String address;
  final String accessToken;

  @override
  State<LiveOrderTrackingScreen> createState() =>
      _LiveOrderTrackingScreenState();
}

class _LiveOrderTrackingScreenState extends State<LiveOrderTrackingScreen> {
  static final _route = <LatLng>[
    LatLng(40.7184, -74.0058),
    LatLng(40.7193, -74.0070),
    LatLng(40.7206, -74.0084),
    LatLng(40.7219, -74.0096),
    LatLng(40.7230, -74.0106),
  ];

  Timer? _trackingTimer;
  LatLng _riderLocation = _route[2];
  String? _trackingError;

  @override
  void initState() {
    super.initState();
    _refreshLocation();
    _trackingTimer = Timer.periodic(
      const Duration(seconds: 8),
      (_) => _refreshLocation(),
    );
  }

  @override
  void dispose() {
    _trackingTimer?.cancel();
    super.dispose();
  }

  Future<void> _refreshLocation() async {
    try {
      final response = await http.get(
        Uri.parse('$_apiUrl/tracking/${widget.orderId}'),
        headers: {'Authorization': 'Bearer ${widget.accessToken}'},
      );
      if (response.statusCode != 200) {
        throw FormatException(
          'Tracking is unavailable (${response.statusCode}).',
        );
      }
      final location = jsonDecode(response.body) as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        _riderLocation = LatLng(
          (location['latitude'] as num).toDouble(),
          (location['longitude'] as num).toDouble(),
        );
        _trackingError = null;
      });
    } on Exception catch (error) {
      if (!mounted) return;
      setState(
        () => _trackingError = 'Unable to refresh rider location: $error',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final arrived =
        const Distance().as(LengthUnit.Meter, _riderLocation, _route.last) < 40;
    return Scaffold(
      appBar: AppBar(title: Text('Track order ${widget.orderId}')),
      body: Column(
        children: [
          Expanded(
            child: FlutterMap(
              options: MapOptions(initialCenter: _route[2], initialZoom: 14.5),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.laundrypal.customer',
                ),
                PolylineLayer(
                  polylines: [
                    Polyline(
                      points: _route,
                      strokeWidth: 5,
                      color: _blue.withValues(alpha: 0.75),
                    ),
                  ],
                ),
                MarkerLayer(
                  markers: [
                    Marker(
                      point: _route.last,
                      width: 56,
                      height: 56,
                      child: const _MapMarker(
                        icon: Icons.home,
                        color: Color(0xFF16805B),
                      ),
                    ),
                    Marker(
                      point: _riderLocation,
                      width: 64,
                      height: 64,
                      child: const _MapMarker(
                        icon: Icons.local_shipping,
                        color: _blue,
                      ),
                    ),
                  ],
                ),
                const RichAttributionWidget(
                  attributions: [
                    TextSourceAttribution('OpenStreetMap contributors'),
                  ],
                ),
              ],
            ),
          ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 28),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const CircleAvatar(
                      backgroundColor: Color(0xFFEAF0FF),
                      child: Icon(Icons.local_shipping, color: _blue),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        arrived
                            ? 'Your rider has arrived'
                            : 'Jordan is on the way',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    Text(
                      arrived ? 'Arrived' : '12 min',
                      style: const TextStyle(
                        color: _blue,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  _trackingError ??
                      (arrived
                          ? 'Please meet your rider at the delivery address.'
                          : 'Live location updates automatically every few seconds.'),
                  style: const TextStyle(color: Colors.black54),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Icon(Icons.location_on_outlined, size: 18),
                    const SizedBox(width: 7),
                    Text(widget.address),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MapMarker extends StatelessWidget {
  const _MapMarker({required this.icon, required this.color});

  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 8)],
        ),
        child: Icon(icon, color: Colors.white),
      ),
    );
  }
}

class ServiceCard extends StatelessWidget {
  const ServiceCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 32, color: _blue),
          const SizedBox(height: 14),
          Text(
            title,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 5),
          Text(
            subtitle,
            style: const TextStyle(color: Colors.grey, fontSize: 12),
          ),
        ],
      ),
    );
  }
}
