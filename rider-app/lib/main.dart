import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

void main() {
  runApp(const LaundryPalRiderApp());
}

const _blue = Color(0xFF1769FF);
const _navy = Color(0xFF14243A);
const _canvas = Color(0xFFF5F7FB);
const _apiUrl = String.fromEnvironment(
  'API_URL',
  defaultValue: 'http://localhost:8889', // netlify dev --port 8889
);

String _formatNgn(num amount) =>
    'NGN ${NumberFormat('#,##0.00').format(amount)}';

class LaundryPalRiderApp extends StatefulWidget {
  const LaundryPalRiderApp({super.key});

  @override
  State<LaundryPalRiderApp> createState() => _LaundryPalRiderAppState();
}

class _LaundryPalRiderAppState extends State<LaundryPalRiderApp> {
  final _sessionStore = _DriverSessionStore();
  _DriverSession? _session;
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

  Future<void> _startSession(_DriverSession session) async {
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
      title: 'LaundryPal Rider',
      debugShowCheckedModeBanner: false,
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
        navigationBarTheme: NavigationBarThemeData(
          indicatorColor: _blue.withValues(alpha: 0.12),
          labelTextStyle: WidgetStatePropertyAll(
            TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
      ),
      home: _restoringSession
          ? const Scaffold(body: Center(child: CircularProgressIndicator()))
          : _session == null
          ? _DriverLoginScreen(onAuthenticated: _startSession)
          : _RiderHome(session: _session!, onSignOut: _endSession),
    );
  }
}

class _DriverSession {
  const _DriverSession({required this.email, required this.accessToken});

  final String email;
  final String accessToken;

  factory _DriverSession.fromJson(Map<String, dynamic> json) {
    return _DriverSession(
      email: json['email'] as String,
      accessToken: json['accessToken'] as String,
    );
  }

  Map<String, String> toJson() => {'email': email, 'accessToken': accessToken};
}

class _DriverSessionStore {
  static const _key = 'driver_session';
  final _storage = const FlutterSecureStorage();

  Future<_DriverSession?> read() async {
    final serialized = await _storage.read(key: _key);
    if (serialized == null) return null;
    try {
      return _DriverSession.fromJson(
        jsonDecode(serialized) as Map<String, dynamic>,
      );
    } on FormatException {
      await clear();
      return null;
    } on TypeError {
      await clear();
      return null;
    }
  }

  Future<void> save(_DriverSession session) {
    return _storage.write(key: _key, value: jsonEncode(session.toJson()));
  }

  Future<void> clear() => _storage.delete(key: _key);
}

class _DriverAuthenticationException implements Exception {
  const _DriverAuthenticationException(this.message);

  final String message;
}

class _DriverAuthenticationApi {
  Future<_DriverSession> signIn({
    required String email,
    required String password,
  }) async {
    final body = await _post('/auth/rider/login', 200, {
      'email': email,
      'password': password,
    });
    try {
      return _DriverSession(
        email: email.trim().toLowerCase(),
        accessToken: body['accessToken'] as String,
      );
    } on TypeError {
      throw const _DriverAuthenticationException(
        'The server returned an incomplete session. Please try again.',
      );
    }
  }

  /// Creates an account. It can sign in once LaundryPal has approved it.
  Future<void> register({
    required String fullName,
    required String email,
    required String password,
  }) => _post('/auth/rider/register', 201, {
    'fullName': fullName,
    'email': email,
    'password': password,
  });

  Future<Map<String, dynamic>> _post(
    String path,
    int expectedStatusCode,
    Map<String, String> details,
  ) async {
    final response = await http.post(
      Uri.parse('$_apiUrl$path'),
      headers: const {'Content-Type': 'application/json'},
      body: jsonEncode(details),
    );
    final body = _decodeResponse(response);
    if (response.statusCode != expectedStatusCode) {
      throw _DriverAuthenticationException(
        body['message'] as String? ?? 'Unable to complete this request.',
      );
    }
    return body;
  }

  Map<String, dynamic> _decodeResponse(http.Response response) {
    try {
      return jsonDecode(response.body) as Map<String, dynamic>;
    } on FormatException {
      throw const _DriverAuthenticationException(
        'The server returned an invalid response. Please try again.',
      );
    }
  }
}

class _DriverLoginScreen extends StatefulWidget {
  const _DriverLoginScreen({required this.onAuthenticated});

  final Future<void> Function(_DriverSession session) onAuthenticated;

  @override
  State<_DriverLoginScreen> createState() => _DriverLoginScreenState();
}

class _DriverLoginScreenState extends State<_DriverLoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _api = _DriverAuthenticationApi();
  var _submitting = false;
  var _obscurePassword = true;
  var _isRegistration = false;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _submitting = true);
    try {
      if (_isRegistration) {
        await _api.register(
          fullName: _nameController.text,
          email: _emailController.text,
          password: _passwordController.text,
        );
        _passwordController.clear();
        if (mounted) setState(() => _isRegistration = false);
        _showMessage(
          'Account created. You can sign in once LaundryPal has approved it.',
        );
        return;
      }
      final session = await _api.signIn(
        email: _emailController.text,
        password: _passwordController.text,
      );
      await widget.onAuthenticated(session);
    } on _DriverAuthenticationException catch (error) {
      _showMessage(error.message);
    } on http.ClientException {
      _showMessage(
        'Unable to reach LaundryPal. Check your connection and try again.',
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _showMessage(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = _isRegistration ? 'Create driver account' : 'Driver sign in';
    final subtitle = _isRegistration
        ? 'Create your account to start delivering. LaundryPal approves new riders.'
        : 'Sign in to find and manage your deliveries.';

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
                    const CircleAvatar(
                      radius: 32,
                      backgroundColor: _blue,
                      child: Icon(
                        Icons.local_shipping_outlined,
                        color: Colors.white,
                        size: 34,
                      ),
                    ),
                    const SizedBox(height: 32),
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w800,
                        color: _navy,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      subtitle,
                      style: const TextStyle(color: Colors.black54),
                    ),
                    const SizedBox(height: 28),
                    SegmentedButton<bool>(
                      segments: const [
                        ButtonSegment(value: false, label: Text('Sign in')),
                        ButtonSegment(
                          value: true,
                          label: Text('Create account'),
                        ),
                      ],
                      selected: {_isRegistration},
                      onSelectionChanged: _submitting
                          ? null
                          : (selection) {
                              setState(
                                () => _isRegistration = selection.single,
                              );
                            },
                    ),
                    const SizedBox(height: 24),
                    if (_isRegistration) ...[
                      TextFormField(
                        controller: _nameController,
                        textCapitalization: TextCapitalization.words,
                        autofillHints: const [AutofillHints.name],
                        decoration: const InputDecoration(
                          labelText: 'Full name',
                          prefixIcon: Icon(Icons.person_outline),
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) =>
                            value == null || value.trim().length < 2
                            ? 'Enter your full name.'
                            : null,
                      ),
                      const SizedBox(height: 16),
                    ],
                    TextFormField(
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      autofillHints: const [AutofillHints.email],
                      decoration: const InputDecoration(
                        labelText: 'Email address',
                        prefixIcon: Icon(Icons.email_outlined),
                        border: OutlineInputBorder(),
                      ),
                      validator: (value) {
                        if (value == null ||
                            !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                                .hasMatch(value.trim())) {
                          return 'Enter a valid email address.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _passwordController,
                      obscureText: _obscurePassword,
                      autofillHints: const [AutofillHints.password],
                      onFieldSubmitted: (_) => _submit(),
                      decoration: InputDecoration(
                        labelText: 'Password',
                        prefixIcon: const Icon(Icons.lock_outline),
                        border: const OutlineInputBorder(),
                        suffixIcon: IconButton(
                          tooltip: _obscurePassword
                              ? 'Show password'
                              : 'Hide password',
                          icon: Icon(
                            _obscurePassword
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                          onPressed: () {
                            setState(
                              () => _obscurePassword = !_obscurePassword,
                            );
                          },
                        ),
                      ),
                      validator: (value) {
                        if (value == null || value.length < 8) {
                          return 'Use at least 8 characters.';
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
                                _isRegistration ? 'Create account' : 'Sign in',
                              ),
                      ),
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

enum DeliveryState { available, accepted, pickedUp, delivered }

extension DeliveryStateDetails on DeliveryState {
  String get label => switch (this) {
    DeliveryState.available => 'Ready for pickup',
    DeliveryState.accepted => 'Collect from laundry',
    DeliveryState.pickedUp => 'Out for delivery',
    DeliveryState.delivered => 'Delivered',
  };

  String get action => switch (this) {
    DeliveryState.available => 'Accept delivery',
    DeliveryState.accepted => 'Mark collected',
    DeliveryState.pickedUp => 'Mark delivered',
    DeliveryState.delivered => 'Completed',
  };

  Color get color => switch (this) {
    DeliveryState.available => const Color(0xFFB96A0A),
    DeliveryState.accepted => const Color(0xFF6D3FC0),
    DeliveryState.pickedUp => _blue,
    DeliveryState.delivered => const Color(0xFF16805B),
  };

  Color get background => switch (this) {
    DeliveryState.available => const Color(0xFFFFF3DE),
    DeliveryState.accepted => const Color(0xFFF1EAFE),
    DeliveryState.pickedUp => const Color(0xFFEAF0FF),
    DeliveryState.delivered => const Color(0xFFE7F7F0),
  };
}

class Delivery {
  const Delivery({
    required this.id,
    required this.customer,
    required this.customerPhone,
    required this.address,
    required this.laundry,
    required this.laundryAddress,
    required this.service,
    required this.fee,
    required this.deliveredAt,
    required this.state,
  });

  final String id;

  /// Only known once the rider has accepted the order.
  final String? customer;
  final String? customerPhone;
  final String address;
  final String? laundry;
  final String? laundryAddress;
  final String service;

  /// What the rider earns, or null until LaundryPal has set the fee.
  final num? fee;
  final DateTime? deliveredAt;
  final DeliveryState state;

  factory Delivery.fromApi(Map<String, dynamic> json) {
    final deliveredAt = json['deliveredAt'] as String?;
    return Delivery(
      id: json['id'] as String,
      customer: json['customer'] as String?,
      customerPhone: json['customerPhone'] as String?,
      address: json['address'] as String,
      laundry: json['laundry'] as String?,
      laundryAddress: json['laundryAddress'] as String?,
      service: json['service'] as String,
      fee: json['fee'] as num?,
      deliveredAt: deliveredAt == null
          ? null
          : DateTime.parse(deliveredAt).toLocal(),
      state: switch (json['status']) {
        'picked_up' => DeliveryState.pickedUp,
        'delivered' => DeliveryState.delivered,
        _ =>
          json['riderId'] == null
              ? DeliveryState.available
              : DeliveryState.accepted,
      },
    );
  }
}

class _RiderTasks {
  const _RiderTasks({
    required this.riderName,
    required this.fee,
    required this.available,
    required this.active,
    required this.delivered,
    required this.earnedToday,
    required this.earnedThisWeek,
  });

  final String riderName;
  final num? fee;
  final List<Delivery> available;
  final List<Delivery> active;
  final List<Delivery> delivered;
  final num earnedToday;
  final num earnedThisWeek;

  factory _RiderTasks.fromApi(Map<String, dynamic> json) {
    List<Delivery> deliveries(String key) => (json[key] as List<dynamic>)
        .cast<Map<String, dynamic>>()
        .map(Delivery.fromApi)
        .toList();
    return _RiderTasks(
      riderName: json['rider'] as String,
      fee: json['fee'] as num?,
      available: deliveries('available'),
      active: deliveries('active'),
      delivered: deliveries('delivered'),
      earnedToday: json['earnedToday'] as num,
      earnedThisWeek: json['earnedThisWeek'] as num,
    );
  }
}

class _RiderHome extends StatefulWidget {
  const _RiderHome({required this.session, required this.onSignOut});

  final _DriverSession session;
  final Future<void> Function() onSignOut;

  @override
  State<_RiderHome> createState() => _RiderHomeState();
}

class _RiderHomeState extends State<_RiderHome> {
  int _selectedTab = 0;
  bool _isOnline = true;
  _RiderTasks? _tasks;
  String? _loadError;
  String? _locationProblem;
  var _sharingLocation = false;

  /// Orders with a change on its way to the server.
  final _busy = <String>{};

  Timer? _refreshTimer;
  Timer? _locationTimer;

  @override
  void initState() {
    super.initState();
    _loadTasks();
    // New deliveries appear, and taken ones go, without the rider refreshing.
    _refreshTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _loadTasks(),
    );
    _locationTimer = Timer.periodic(
      const Duration(seconds: 15),
      (_) => _shareLocation(),
    );
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _locationTimer?.cancel();
    super.dispose();
  }

  /// Sends a request with the rider's session. Throws a [FormatException] with
  /// a message for the rider if the server refuses it.
  Future<Map<String, dynamic>> _send(
    String method,
    String path, [
    Map<String, dynamic>? body,
  ]) async {
    final request = http.Request(method, Uri.parse('$_apiUrl$path'));
    request.headers['Authorization'] = 'Bearer ${widget.session.accessToken}';
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }
    final response = await http.Response.fromStream(await request.send());
    if (response.statusCode == 401 && mounted) {
      _showMessage('Your session has ended. Please sign in again.');
      await widget.onSignOut();
    }
    final json = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw FormatException(
        json['message'] as String? ?? 'Something went wrong. Please try again.',
      );
    }
    return json;
  }

  String _describe(Exception error) => error is FormatException
      ? error.message
      : 'Unable to reach LaundryPal. Check your connection and try again.';

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  Future<void> _loadTasks() async {
    try {
      final tasks = _RiderTasks.fromApi(await _send('GET', '/rider/tasks'));
      if (!mounted) return;
      setState(() {
        _tasks = tasks;
        _loadError = null;
      });
      _shareLocation();
    } on Exception catch (error) {
      if (mounted) setState(() => _loadError = _describe(error));
    }
  }

  /// Runs a change to an order, then shows the result and the updated tasks.
  Future<void> _change(
    Delivery delivery,
    String done,
    Future<void> Function(String path) request,
  ) async {
    if (!_busy.add(delivery.id)) return;
    setState(() {});
    String message;
    try {
      await request('/rider/orders/${Uri.encodeComponent(delivery.id)}');
      message = done;
    } on Exception catch (error) {
      message = _describe(error);
    }
    if (!mounted) return;
    await _loadTasks();
    if (!mounted) return;
    setState(() => _busy.remove(delivery.id));
    _showMessage(message);
  }

  Future<void> _advanceDelivery(Delivery delivery) {
    final id = delivery.id;
    return switch (delivery.state) {
      DeliveryState.available => _change(
        delivery,
        '$id is yours. Collect it from the laundry.',
        (path) => _send('POST', '$path/accept'),
      ),
      DeliveryState.accepted => _change(
        delivery,
        '$id is out for delivery.',
        (path) => _send('PATCH', '$path/status', {'status': 'picked_up'}),
      ),
      DeliveryState.pickedUp => _change(
        delivery,
        '$id is delivered.',
        (path) => _send('PATCH', '$path/status', {'status': 'delivered'}),
      ),
      DeliveryState.delivered => Future.value(),
    };
  }

  Future<void> _giveBack(Delivery delivery) => _change(
    delivery,
    '${delivery.id} is available to other riders again.',
    (path) => _send('POST', '$path/give-back'),
  );

  /// Lets customers follow their order, only while the rider is carrying one.
  Future<void> _shareLocation() async {
    final carrying =
        _tasks?.active.any((task) => task.state == DeliveryState.pickedUp) ??
        false;
    if (!carrying || _sharingLocation) return;
    _sharingLocation = true;
    String? problem;
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        problem =
            'Location is off. Allow it for LaundryPal so your customer can follow the delivery.';
      } else {
        final position = await Geolocator.getCurrentPosition(
          timeLimit: const Duration(seconds: 12),
        );
        await _send('PUT', '/rider/location', {
          'latitude': position.latitude,
          'longitude': position.longitude,
        });
      }
    } catch (_) {
      problem = 'Your location could not be shared. Trying again shortly.';
    } finally {
      _sharingLocation = false;
    }
    if (mounted && problem != _locationProblem) {
      setState(() => _locationProblem = problem);
    }
  }

  List<Delivery> get _active => _tasks?.active ?? const [];

  List<Delivery> get _available =>
      _isOnline ? _tasks?.available ?? const [] : const [];

  bool get _isCarrying =>
      _active.any((task) => task.state == DeliveryState.pickedUp);

  @override
  Widget build(BuildContext context) {
    final tasks = _tasks;
    return Scaffold(
      body: SafeArea(
        child: tasks == null
            ? _loadingPage()
            : RefreshIndicator(
                onRefresh: _loadTasks,
                child: switch (_selectedTab) {
                  0 => _dashboard(tasks),
                  1 => _deliveriesPage(tasks),
                  2 => _earningsPage(tasks),
                  _ => _profilePage(tasks),
                },
              ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedTab,
        onDestinationSelected: (index) => setState(() => _selectedTab = index),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.local_shipping_outlined),
            selectedIcon: Icon(Icons.local_shipping),
            label: 'Tasks',
          ),
          NavigationDestination(
            icon: Icon(Icons.account_balance_wallet_outlined),
            selectedIcon: Icon(Icons.account_balance_wallet),
            label: 'Earnings',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profile',
          ),
        ],
      ),
    );
  }

  Widget _loadingPage() {
    final error = _loadError;
    if (error == null) return const Center(child: CircularProgressIndicator());
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_outlined, size: 42, color: _blue),
            const SizedBox(height: 12),
            Text(error, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton(onPressed: _loadTasks, child: const Text('Try again')),
          ],
        ),
      ),
    );
  }

  Widget _page(List<Widget> children) {
    final problem = _loadError ?? (_isCarrying ? _locationProblem : null);
    return ListView(
      key: ValueKey(_selectedTab), // Each tab opens at its top.
      padding: const EdgeInsets.all(20),
      children: [
        if (problem != null)
          Container(
            margin: const EdgeInsets.only(bottom: 16),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF3DE),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              problem,
              style: const TextStyle(color: Color(0xFF7A4705)),
            ),
          ),
        ...children,
      ],
    );
  }

  Widget _heading(String text, {double size = 18}) => Text(
    text,
    style: TextStyle(
      fontSize: size,
      fontWeight: FontWeight.bold,
      color: _navy,
    ),
  );

  Widget _dashboard(_RiderTasks tasks) {
    final hour = DateTime.now().hour;
    final greeting = hour < 12
        ? 'Good morning'
        : hour < 17
        ? 'Good afternoon'
        : 'Good evening';
    final next = _active.firstOrNull ?? _available.firstOrNull;
    return _page([
      Row(
        children: [
          const CircleAvatar(
            radius: 24,
            backgroundColor: _blue,
            child: Icon(Icons.local_shipping_outlined, color: Colors.white),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _heading(
                  '$greeting, ${tasks.riderName.split(' ').first}',
                  size: 20,
                ),
                Text(
                  _active.isEmpty
                      ? 'Ready for your next delivery?'
                      : 'You have a delivery to finish.',
                  style: const TextStyle(color: Colors.black54),
                ),
              ],
            ),
          ),
          Semantics(
            label: 'Available for new deliveries',
            child: Switch(
              value: _isOnline,
              activeTrackColor: const Color(0xFFB9D1FF),
              activeThumbColor: _blue,
              onChanged: (value) => setState(() => _isOnline = value),
            ),
          ),
        ],
      ),
      const SizedBox(height: 24),
      _statusCard(),
      const SizedBox(height: 24),
      _heading('Today at a glance'),
      const SizedBox(height: 12),
      Row(
        children: [
          Expanded(
            child: _metricCard(
              '${_active.length}',
              'Active tasks',
              Icons.assignment_outlined,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _metricCard(
              _formatNgn(tasks.earnedToday),
              'Earned today',
              Icons.payments_outlined,
            ),
          ),
        ],
      ),
      const SizedBox(height: 28),
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _heading('Next task'),
          TextButton(
            onPressed: () => setState(() => _selectedTab = 1),
            child: const Text('View all'),
          ),
        ],
      ),
      if (next == null) const _EmptyTasks() else _deliveryCard(next),
    ]);
  }

  Widget _statusCard() {
    final count = _available.length;
    final status = _isOnline ? 'You are online' : 'You are offline';
    final detail = !_isOnline
        ? 'Switch on to see new deliveries.'
        : count == 0
        ? 'New deliveries will appear here.'
        : count == 1
        ? '1 delivery is waiting for a rider.'
        : '$count deliveries are waiting for a rider.';
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _isOnline ? _blue : const Color(0xFF647184),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Icon(
            _isOnline ? Icons.radio_button_checked : Icons.pause_circle_outline,
            color: Colors.white,
            size: 32,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  status,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(detail, style: const TextStyle(color: Colors.white)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _metricCard(String value, String label, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: _blue),
          const SizedBox(height: 14),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.bold,
                color: _navy,
              ),
            ),
          ),
          Text(label, style: const TextStyle(color: Colors.black54)),
        ],
      ),
    );
  }

  Widget _deliveriesPage(_RiderTasks tasks) {
    List<Widget> cards(List<Delivery> deliveries) => [
      for (final delivery in deliveries)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: _deliveryCard(delivery),
        ),
    ];
    return _page([
      _heading('Your tasks', size: 26),
      const SizedBox(height: 4),
      const Text(
        'Collect from the laundry, then deliver to the customer.',
        style: TextStyle(color: Colors.black54),
      ),
      const SizedBox(height: 20),
      if (_active.isEmpty && _available.isEmpty) const _EmptyTasks(),
      if (_active.isNotEmpty) ...[
        _heading('In progress'),
        const SizedBox(height: 12),
        ...cards(_active),
        const SizedBox(height: 12),
      ],
      if (_available.isNotEmpty) ...[
        _heading('Available deliveries'),
        const SizedBox(height: 12),
        ...cards(_available),
      ],
    ]);
  }

  Widget _deliveryCard(Delivery delivery) {
    final fee = delivery.fee;
    final busy = _busy.contains(delivery.id);
    final laundry = [
      delivery.laundry ?? 'Laundry not assigned',
      ?delivery.laundryAddress,
    ].join(' · ');
    return Container(
      key: ValueKey(delivery.id),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE8ECF3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  delivery.id,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: _navy,
                  ),
                ),
              ),
              _statePill(delivery.state),
            ],
          ),
          const SizedBox(height: 14),
          _heading(delivery.customer ?? delivery.service),
          const SizedBox(height: 5),
          _detail(Icons.storefront_outlined, 'From $laundry'),
          _detail(Icons.location_on_outlined, 'To ${delivery.address}'),
          if (delivery.customerPhone case final phone?)
            _detail(Icons.phone_outlined, phone),
          if (delivery.customer != null)
            _detail(Icons.local_laundry_service_outlined, delivery.service),
          const SizedBox(height: 14),
          _heading(fee == null ? 'Fee not set yet' : 'You earn ${_formatNgn(fee)}'),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton(
                onPressed: busy ? null : () => _advanceDelivery(delivery),
                child: Text(delivery.state.action),
              ),
              if (delivery.state == DeliveryState.accepted)
                TextButton(
                  onPressed: busy ? null : () => _giveBack(delivery),
                  child: const Text('Give back'),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _statePill(DeliveryState state) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: state.background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        state.label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: state.color,
        ),
      ),
    );
  }

  Widget _detail(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.only(top: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: const Color(0xFF778397), size: 18),
          const SizedBox(width: 8),
          Expanded(
            // Lets riders copy an address or phone number.
            child: SelectionArea(
              child: Text(text, style: const TextStyle(color: Colors.black54)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _earningsPage(_RiderTasks tasks) {
    final fee = tasks.fee;
    return _page([
      _heading('Earnings', size: 26),
      const SizedBox(height: 20),
      Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: _navy,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('This week', style: TextStyle(color: Colors.white70)),
            const SizedBox(height: 6),
            Text(
              _formatNgn(tasks.earnedThisWeek),
              style: const TextStyle(
                fontSize: 34,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              fee == null
                  ? 'LaundryPal has not set the delivery fee yet.'
                  : '${_formatNgn(fee)} for each delivery',
              style: const TextStyle(color: Colors.white),
            ),
          ],
        ),
      ),
      const SizedBox(height: 24),
      _heading('Recent deliveries'),
      const SizedBox(height: 12),
      if (tasks.delivered.isEmpty)
        const Text(
          'Your finished deliveries will appear here.',
          style: TextStyle(color: Colors.black54),
        ),
      for (final delivery in tasks.delivered) _earningsRow(delivery),
    ]);
  }

  Widget _earningsRow(Delivery delivery) {
    final fee = delivery.fee;
    final deliveredAt = delivery.deliveredAt;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          const Icon(Icons.check_circle, color: Color(0xFF16805B)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  delivery.id,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                Text(
                  deliveredAt == null
                      ? 'Delivered'
                      : 'Delivered ${DateFormat('d MMM, h:mm a').format(deliveredAt)}',
                  style: const TextStyle(color: Colors.black54),
                ),
              ],
            ),
          ),
          Text(
            fee == null ? 'Not set yet' : _formatNgn(fee),
            style: const TextStyle(fontWeight: FontWeight.bold, color: _navy),
          ),
        ],
      ),
    );
  }

  Widget _profilePage(_RiderTasks tasks) {
    final fee = tasks.fee;
    return _page([
      _heading('Profile', size: 26),
      const SizedBox(height: 24),
      const Center(
        child: CircleAvatar(
          radius: 42,
          backgroundColor: _blue,
          child: Icon(Icons.person, size: 48, color: Colors.white),
        ),
      ),
      const SizedBox(height: 12),
      Center(child: _heading(tasks.riderName, size: 21)),
      Center(
        child: Text(
          widget.session.email,
          style: const TextStyle(color: Colors.black54),
        ),
      ),
      const SizedBox(height: 28),
      _profileOption(
        Icons.payments_outlined,
        'Delivery fee',
        fee == null ? 'Not set yet' : '${_formatNgn(fee)} for each delivery',
      ),
      _profileOption(
        Icons.my_location_outlined,
        'Location sharing',
        'Only while you are carrying an order and this app is open',
      ),
      _profileOption(
        Icons.logout,
        'Sign out',
        'End this driver session',
        onTap: widget.onSignOut,
      ),
    ]);
  }

  Widget _profileOption(
    IconData icon,
    String title,
    String subtitle, {
    VoidCallback? onTap,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
      ),
      child: ListTile(
        leading: Icon(icon, color: _blue),
        title: Text(title),
        subtitle: Text(subtitle),
        trailing: onTap == null ? null : const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}

class _EmptyTasks extends StatelessWidget {
  const _EmptyTasks();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(32),
        child: Column(
          children: [
            Icon(Icons.task_alt, size: 48, color: _blue),
            SizedBox(height: 12),
            Text(
              'All caught up',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
            ),
            Text(
              'New delivery tasks will appear here.',
              style: TextStyle(color: Colors.black54),
            ),
          ],
        ),
      ),
    );
  }
}
