import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

void main() {
  runApp(const LaundryPalAdminApp());
}

const _apiUrl = String.fromEnvironment(
  'API_URL',
  defaultValue: 'http://localhost:3000',
);

const _navy = Color(0xFF111827);
const _blue = Color(0xFF246BFD);
const _canvas = Color(0xFFF4F6FA);
const _muted = Color(0xFF667085);
const _border = Color(0xFFE5E9F1);

class LaundryPalAdminApp extends StatelessWidget {
  const LaundryPalAdminApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'LaundryPal Admin',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: _blue,
          brightness: Brightness.light,
        ),
        scaffoldBackgroundColor: _canvas,
        dividerColor: _border,
        textTheme: const TextTheme(
          bodyMedium: TextStyle(color: _navy),
          bodySmall: TextStyle(color: _muted),
        ),
        cardTheme: const CardThemeData(
          elevation: 0,
          margin: EdgeInsets.zero,
          surfaceTintColor: Colors.transparent,
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
      ),
      home: const _AdminAccess(),
    );
  }
}

class _AdminSessionStore {
  static const _key = 'admin_access_token';
  static const _storage = FlutterSecureStorage();

  Future<String?> read() => _storage.read(key: _key);

  Future<void> save(String token) => _storage.write(key: _key, value: token);

  Future<void> clear() => _storage.delete(key: _key);
}

class _AdminAccess extends StatefulWidget {
  const _AdminAccess();

  @override
  State<_AdminAccess> createState() => _AdminAccessState();
}

class _AdminAccessState extends State<_AdminAccess> {
  final _sessionStore = _AdminSessionStore();
  String? _accessToken;
  var _restoringSession = true;

  @override
  void initState() {
    super.initState();
    _restoreSession();
  }

  Future<void> _restoreSession() async {
    final accessToken = await _sessionStore.read();
    if (!mounted) return;
    setState(() {
      _accessToken = accessToken;
      _restoringSession = false;
    });
  }

  Future<void> _startSession(String accessToken) async {
    await _sessionStore.save(accessToken);
    if (mounted) setState(() => _accessToken = accessToken);
  }

  Future<void> _endSession() async {
    await _sessionStore.clear();
    if (mounted) setState(() => _accessToken = null);
  }

  @override
  Widget build(BuildContext context) {
    if (_restoringSession) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_accessToken == null) {
      return _AdminSignIn(onAuthenticated: _startSession);
    }
    return AdminDashboard(
      accessToken: _accessToken!,
      onSignOut: _endSession,
    );
  }
}

class _AdminSignIn extends StatefulWidget {
  const _AdminSignIn({required this.onAuthenticated});

  final Future<void> Function(String accessToken) onAuthenticated;

  @override
  State<_AdminSignIn> createState() => _AdminSignInState();
}

class _AdminSignInState extends State<_AdminSignIn> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  var _isSubmitting = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSubmitting = true);
    try {
      final response = await http.post(
        Uri.parse('$_apiUrl/auth/admin/login'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'email': _emailController.text,
          'password': _passwordController.text,
        }),
      );
      if (response.statusCode == 401) {
        throw const FormatException('Wrong email or password.');
      }
      if (response.statusCode != 200) {
        throw FormatException('Sign-in failed (${response.statusCode}).');
      }
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      await widget.onAuthenticated(body['accessToken'] as String);
    } on Exception catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Unable to sign in: $error')));
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Icon(
                        Icons.admin_panel_settings_outlined,
                        color: _blue,
                        size: 48,
                      ),
                      const SizedBox(height: 20),
                      const Text(
                        'LaundryPal Admin',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: _navy,
                          fontSize: 26,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Sign in to manage operations.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: _muted),
                      ),
                      const SizedBox(height: 28),
                      TextFormField(
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(
                          labelText: 'Email',
                          prefixIcon: Icon(Icons.email_outlined),
                        ),
                        validator: (value) =>
                            value == null || value.trim().isEmpty
                            ? 'Enter your email address.'
                            : null,
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _passwordController,
                        obscureText: true,
                        decoration: const InputDecoration(
                          labelText: 'Password',
                          prefixIcon: Icon(Icons.lock_outline),
                        ),
                        validator: (value) => value == null || value.isEmpty
                            ? 'Enter your password.'
                            : null,
                      ),
                      const SizedBox(height: 24),
                      FilledButton(
                        onPressed: _isSubmitting ? null : _signIn,
                        child: _isSubmitting
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text('Sign in'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class AdminDashboard extends StatefulWidget {
  const AdminDashboard({
    super.key,
    required this.accessToken,
    required this.onSignOut,
  });

  final String accessToken;
  final Future<void> Function() onSignOut;

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  late Future<Map<String, dynamic>> _summary = _loadSummary();

  Future<Map<String, dynamic>> _loadSummary() async {
    final response = await http.get(
      Uri.parse('$_apiUrl/admin/summary'),
      headers: {'Authorization': 'Bearer ${widget.accessToken}'},
    );
    if (response.statusCode == 401) await widget.onSignOut();
    if (response.statusCode != 200) {
      throw FormatException(
        'Dashboard is unavailable (${response.statusCode}).',
      );
    }
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Future<void> _refresh() async {
    setState(() {
      _summary = _loadSummary();
    });
    await _summary;
  }

  Future<void> _update(String path, Map<String, dynamic> change) async {
    String? problem;
    try {
      final response = await http.patch(
        Uri.parse('$_apiUrl$path'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${widget.accessToken}',
        },
        body: jsonEncode(change),
      );
      if (response.statusCode == 401) return await widget.onSignOut();
      if (response.statusCode != 200) {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        problem = body['message'] as String?;
      }
    } on Exception {
      problem = 'Unable to save. Check your connection and try again.';
    }
    if (!mounted) return;
    if (problem != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(problem)));
    }
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Row(
          children: [
            const _Sidebar(),
            Expanded(
              child: FutureBuilder<Map<String, dynamic>>(
                future: _summary,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return _DashboardError(
                      error: snapshot.error!,
                      onRetry: _refresh,
                    );
                  }
                  if (!snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  return _DashboardContent(
                    summary: snapshot.data!,
                    onRefresh: _refresh,
                    onUpdate: _update,
                    onSignOut: widget.onSignOut,
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

typedef _UpdateRecord =
    Future<void> Function(String path, Map<String, dynamic> change);

class _DashboardContent extends StatelessWidget {
  const _DashboardContent({
    required this.summary,
    required this.onRefresh,
    required this.onUpdate,
    required this.onSignOut,
  });

  final Map<String, dynamic> summary;
  final Future<void> Function() onRefresh;
  final _UpdateRecord onUpdate;
  final Future<void> Function() onSignOut;

  @override
  Widget build(BuildContext context) {
    final orders = (summary['orders'] as List<dynamic>)
        .cast<Map<String, dynamic>>();
    final vendors = (summary['vendors'] as List<dynamic>? ?? const [])
        .cast<Map<String, dynamic>>();
    final riders = (summary['riders'] as List<dynamic>? ?? const [])
        .cast<Map<String, dynamic>>();
    final totalOrders = summary['totalOrders'] as num;
    final activeOrders = summary['activeOrders'] as num;
    final readyForPickup = summary['readyForPickup'] as num;
    final deliveredOrders = summary['deliveredOrders'] as num;
    final revenue = summary['revenue'] as num;
    final completionRate = totalOrders == 0
        ? 0.0
        : deliveredOrders.toDouble() / totalOrders.toDouble();

    return RefreshIndicator(
      onRefresh: onRefresh,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 760;
          return ListView(
            padding: EdgeInsets.fromLTRB(
              compact ? 20 : 40,
              compact ? 24 : 32,
              compact ? 20 : 40,
              40,
            ),
            children: [
              _Header(
                compact: compact,
                onRefresh: onRefresh,
                onSignOut: onSignOut,
              ),
              const SizedBox(height: 30),
              _OperationsBanner(
                activeOrders: activeOrders,
                readyForPickup: readyForPickup,
              ),
              const SizedBox(height: 32),
              _SectionLabel(
                title: 'Business snapshot',
                subtitle: 'A live read on the health of your operations.',
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 16,
                runSpacing: 16,
                children: [
                  _MetricCard(
                    label: 'Total orders',
                    value: '$totalOrders',
                    detail: 'All orders in the system',
                    icon: Icons.receipt_long_outlined,
                    color: _blue,
                  ),
                  _MetricCard(
                    label: 'Orders in progress',
                    value: '$activeOrders',
                    detail: 'Awaiting completion',
                    icon: Icons.autorenew_rounded,
                    color: const Color(0xFF8B5CF6),
                  ),
                  _MetricCard(
                    label: 'Ready for pickup',
                    value: '$readyForPickup',
                    detail: 'Require rider collection',
                    icon: Icons.inventory_2_outlined,
                    color: const Color(0xFFF59E0B),
                  ),
                  _MetricCard(
                    label: 'Revenue',
                    value: _formatNaira(revenue),
                    detail: 'Across all recorded orders',
                    icon: Icons.account_balance_wallet_outlined,
                    color: const Color(0xFF16A56B),
                  ),
                ],
              ),
              const SizedBox(height: 28),
              LayoutBuilder(
                builder: (context, constraints) {
                  final stacked = constraints.maxWidth < 940;
                  final performance = _PerformanceCard(
                    completedOrders: deliveredOrders,
                    totalOrders: totalOrders,
                    completionRate: completionRate,
                  );
                  final queue = _QueueCard(
                    activeOrders: activeOrders,
                    readyForPickup: readyForPickup,
                  );
                  if (stacked) {
                    return Column(
                      children: [
                        performance,
                        const SizedBox(height: 16),
                        queue,
                      ],
                    );
                  }
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 3, child: performance),
                      const SizedBox(width: 16),
                      Expanded(flex: 2, child: queue),
                    ],
                  );
                },
              ),
              const SizedBox(height: 28),
              _OrdersCard(
                orders: orders,
                vendors: vendors,
                riders: riders,
                onUpdate: onUpdate,
              ),
              const SizedBox(height: 28),
              _AccountsCard(
                title: 'Vendors',
                subtitle: 'Approve laundries before they can sign in.',
                emptyText: 'No vendors have signed up yet.',
                accounts: vendors,
                nameField: 'businessName',
                path: '/admin/vendors',
                onUpdate: onUpdate,
              ),
              const SizedBox(height: 28),
              _AccountsCard(
                title: 'Riders',
                subtitle: 'Approve riders before they can accept deliveries.',
                emptyText: 'No riders have signed up yet.',
                accounts: riders,
                nameField: 'fullName',
                path: '/admin/riders',
                onUpdate: onUpdate,
                header: _RiderFee(
                  fee: summary['riderFee'] as num?,
                  onUpdate: onUpdate,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final visible = MediaQuery.sizeOf(context).width >= 960;
        if (!visible) return const SizedBox.shrink();
        return Container(
          width: 272,
          color: _navy,
          padding: const EdgeInsets.fromLTRB(18, 28, 18, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  _BrandMark(),
                  SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'LaundryPal',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 18,
                        ),
                      ),
                      Text(
                        'ADMIN CONSOLE',
                        style: TextStyle(
                          color: Color(0xFF9EABC2),
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.2,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 48),
              const _SidebarLabel('WORKSPACE'),
              const _NavItem(
                icon: Icons.grid_view_rounded,
                label: 'Dashboard',
                selected: true,
              ),
              const _NavItem(
                icon: Icons.receipt_long_outlined,
                label: 'Orders',
              ),
              const _NavItem(
                icon: Icons.storefront_outlined,
                label: 'Partners',
              ),
              const SizedBox(height: 24),
              const _SidebarLabel('OPERATIONS'),
              const _NavItem(
                icon: Icons.local_shipping_outlined,
                label: 'Dispatch',
              ),
              const _NavItem(
                icon: Icons.people_outline_rounded,
                label: 'Customers',
              ),
              const Spacer(),
              const Divider(color: Color(0xFF2C3950)),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFF202C42),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Row(
                  children: [
                    CircleAvatar(
                      radius: 16,
                      backgroundColor: Color(0xFF6C8CFA),
                      child: Text(
                        'A',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Administrator',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            'Operations team',
                            style: TextStyle(
                              color: Color(0xFF9EABC2),
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.compact,
    required this.onRefresh,
    required this.onSignOut,
  });

  final bool compact;
  final Future<void> Function() onRefresh;
  final Future<void> Function() onSignOut;

  @override
  Widget build(BuildContext context) {
    final heading = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'OPERATIONS CONTROL CENTER',
          style: TextStyle(
            color: _blue,
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.1,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Good afternoon, Admin',
          style: TextStyle(
            color: _navy,
            fontSize: compact ? 27 : 34,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.9,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Here is what needs your attention across LaundryPal today.',
          style: TextStyle(color: _muted, fontSize: 15),
        ),
      ],
    );
    final actions = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xFFEAF8F1),
            borderRadius: BorderRadius.circular(20),
          ),
          child: const Row(
            children: [
              Icon(Icons.circle, color: Color(0xFF12A66A), size: 8),
              SizedBox(width: 7),
              Text(
                'Live data',
                style: TextStyle(
                  color: Color(0xFF087A4E),
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        IconButton(
          onPressed: onRefresh,
          tooltip: 'Refresh dashboard',
          icon: const Icon(Icons.refresh_rounded),
          style: IconButton.styleFrom(
            foregroundColor: _navy,
            backgroundColor: Colors.white,
            side: const BorderSide(color: _border),
          ),
        ),
        const SizedBox(width: 8),
        IconButton(
          onPressed: onSignOut,
          tooltip: 'Sign out',
          icon: const Icon(Icons.logout_rounded),
          style: IconButton.styleFrom(
            foregroundColor: _navy,
            backgroundColor: Colors.white,
            side: const BorderSide(color: _border),
          ),
        ),
      ],
    );
    if (compact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [heading, const SizedBox(height: 20), actions],
      );
    }
    return Row(
      children: [
        Expanded(child: heading),
        const SizedBox(width: 20),
        actions,
      ],
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: _navy,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        Text(subtitle, style: const TextStyle(color: Color(0xFF6B7280))),
      ],
    );
  }
}

class _OperationsBanner extends StatelessWidget {
  const _OperationsBanner({
    required this.activeOrders,
    required this.readyForPickup,
  });

  final num activeOrders;
  final num readyForPickup;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF1A3C8F), Color(0xFF246BFD)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33246BFD),
            blurRadius: 24,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 560;
          final message = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'OPERATIONAL PULSE',
                style: TextStyle(
                  color: Color(0xFFBCD0FF),
                  fontWeight: FontWeight.w800,
                  fontSize: 11,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '$activeOrders orders are currently being processed.',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                readyForPickup == 0
                    ? 'The dispatch queue is clear.'
                    : '$readyForPickup order${readyForPickup == 1 ? '' : 's'} are ready for collection.',
                style: const TextStyle(color: Color(0xFFDCE7FF), fontSize: 13),
              ),
            ],
          );
          final icon = Container(
            height: 52,
            width: 52,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(
              Icons.insights_rounded,
              color: Colors.white,
              size: 28,
            ),
          );
          if (compact) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [icon, const SizedBox(height: 18), message],
            );
          }
          return Row(
            children: [
              Expanded(child: message),
              const SizedBox(width: 24),
              icon,
            ],
          );
        },
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    required this.detail,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final String detail;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 238,
      child: Card(
        elevation: 0,
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: _border),
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      color: Color(0xFF687086),
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(icon, color: color, size: 20),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              Text(
                value,
                style: const TextStyle(
                  color: _navy,
                  fontSize: 27,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                detail,
                style: const TextStyle(color: Color(0xFF8A94A8), fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PerformanceCard extends StatelessWidget {
  const _PerformanceCard({
    required this.completedOrders,
    required this.totalOrders,
    required this.completionRate,
  });

  final num completedOrders;
  final num totalOrders;
  final double completionRate;

  @override
  Widget build(BuildContext context) {
    return _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Fulfilment performance',
            style: TextStyle(
              color: _navy,
              fontSize: 17,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Progress toward completed orders',
            style: TextStyle(color: Color(0xFF6B7280), fontSize: 13),
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              SizedBox(
                height: 96,
                width: 96,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CircularProgressIndicator(
                      value: completionRate,
                      strokeWidth: 9,
                      color: _blue,
                      backgroundColor: const Color(0xFFE7ECFA),
                      strokeCap: StrokeCap.round,
                    ),
                    Center(
                      child: Text(
                        '${(completionRate * 100).round()}%',
                        style: const TextStyle(
                          color: _navy,
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 24),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$completedOrders of $totalOrders orders delivered',
                      style: const TextStyle(
                        color: _navy,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Keep an eye on the active queue to maintain turnaround time.',
                      style: TextStyle(
                        color: Color(0xFF6B7280),
                        fontSize: 13,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _QueueCard extends StatelessWidget {
  const _QueueCard({required this.activeOrders, required this.readyForPickup});

  final num activeOrders;
  final num readyForPickup;

  @override
  Widget build(BuildContext context) {
    return _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Queue health',
            style: TextStyle(
              color: _navy,
              fontSize: 17,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 20),
          _QueueItem(
            color: const Color(0xFF8B5CF6),
            label: 'In progress',
            value: '$activeOrders',
          ),
          const SizedBox(height: 14),
          _QueueItem(
            color: const Color(0xFFF59E0B),
            label: 'Awaiting pickup',
            value: '$readyForPickup',
          ),
          const SizedBox(height: 14),
          const _QueueItem(
            color: Color(0xFF16A56B),
            label: 'System status',
            value: 'Live',
          ),
        ],
      ),
    );
  }
}

class _QueueItem extends StatelessWidget {
  const _QueueItem({
    required this.color,
    required this.label,
    required this.value,
  });

  final Color color;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          height: 10,
          width: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(label, style: const TextStyle(color: Color(0xFF687086))),
        ),
        Text(
          value,
          style: const TextStyle(color: _navy, fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}

class _OrdersCard extends StatelessWidget {
  const _OrdersCard({
    required this.orders,
    required this.vendors,
    required this.riders,
    required this.onUpdate,
  });

  final List<Map<String, dynamic>> orders;
  final List<Map<String, dynamic>> vendors;
  final List<Map<String, dynamic>> riders;
  final _UpdateRecord onUpdate;

  @override
  Widget build(BuildContext context) {
    return _Panel(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(24, 22, 24, 18),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Active orders',
                        style: TextStyle(
                          color: _navy,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Orders currently moving through your operation',
                        style: TextStyle(
                          color: Color(0xFF6B7280),
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  'LIVE',
                  style: TextStyle(
                    color: Color(0xFF16A56B),
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1,
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          if (orders.isEmpty)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Text(
                'No active orders right now.',
                style: TextStyle(color: Color(0xFF6B7280)),
              ),
            )
          else
            ...orders.map(
              (order) => _OrderRow(
                order: order,
                vendors: vendors,
                riders: riders,
                onUpdate: onUpdate,
              ),
            ),
        ],
      ),
    );
  }
}

class _OrderRow extends StatelessWidget {
  const _OrderRow({
    required this.order,
    required this.vendors,
    required this.riders,
    required this.onUpdate,
  });

  final Map<String, dynamic> order;
  final List<Map<String, dynamic>> vendors;
  final List<Map<String, dynamic>> riders;
  final _UpdateRecord onUpdate;

  @override
  Widget build(BuildContext context) {
    final status = order['status'] as String;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Color(0xFFF0F2F6))),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 650;
          final customer = _CustomerDetails(order: order);
          final details = _OrderDetails(order: order);
          final state = _StatusChip(status: status);
          final assignees = Column(
            children: [
              _AssigneePicker(
                order: order,
                accounts: vendors,
                role: 'vendor',
                nameField: 'businessName',
                emptyLabel: 'No vendor assigned',
                onUpdate: onUpdate,
              ),
              // Orders have a rider once the laundry has finished them.
              if (status == 'ready' || status == 'picked_up')
                _AssigneePicker(
                  order: order,
                  accounts: riders,
                  role: 'rider',
                  nameField: 'fullName',
                  emptyLabel: 'Waiting for a rider',
                  onUpdate: onUpdate,
                ),
            ],
          );
          if (compact) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                customer,
                const SizedBox(height: 12),
                details,
                const SizedBox(height: 14),
                state,
                const SizedBox(height: 8),
                assignees,
              ],
            );
          }
          return Row(
            children: [
              Expanded(flex: 3, child: customer),
              Expanded(flex: 3, child: details),
              Expanded(flex: 2, child: assignees),
              const SizedBox(width: 12),
              SizedBox(width: 118, child: state),
            ],
          );
        },
      ),
    );
  }
}

/// Chooses who handles an order: its vendor or its rider.
class _AssigneePicker extends StatelessWidget {
  const _AssigneePicker({
    required this.order,
    required this.accounts,
    required this.role,
    required this.nameField,
    required this.emptyLabel,
    required this.onUpdate,
  });

  final Map<String, dynamic> order;
  final List<Map<String, dynamic>> accounts;

  /// `vendor` or `rider`, as used in the order's fields and the API paths.
  final String role;
  final String nameField;

  /// Shown when nobody is assigned.
  final String emptyLabel;
  final _UpdateRecord onUpdate;

  @override
  Widget build(BuildContext context) {
    final assigned = order['${role}Id'] as int?;
    // Keep the assigned account listed even if it has been blocked since.
    final choices = accounts.where(
      (account) => account['status'] == 'approved' || account['id'] == assigned,
    );
    return DropdownButton<int?>(
      value: assigned,
      isExpanded: true,
      underline: const SizedBox.shrink(),
      style: const TextStyle(color: _navy, fontSize: 13),
      items: [
        DropdownMenuItem(child: Text(emptyLabel)),
        ...choices.map(
          (account) => DropdownMenuItem(
            value: account['id'] as int,
            child: Text(
              account[nameField] as String,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ],
      onChanged: (accountId) {
        if (accountId == assigned) return;
        final orderId = Uri.encodeComponent(order['id'] as String);
        onUpdate('/admin/orders/$orderId/$role', {'${role}Id': accountId});
      },
    );
  }
}

/// Lists vendor or rider accounts, with buttons to approve or block them.
class _AccountsCard extends StatelessWidget {
  const _AccountsCard({
    required this.title,
    required this.subtitle,
    required this.emptyText,
    required this.accounts,
    required this.nameField,
    required this.path,
    required this.onUpdate,
    this.header,
  });

  final String title;
  final String subtitle;
  final String emptyText;
  final List<Map<String, dynamic>> accounts;
  final String nameField;

  /// The API path of these accounts, such as `/admin/vendors`.
  final String path;
  final _UpdateRecord onUpdate;
  final Widget? header;

  @override
  Widget build(BuildContext context) {
    // Accounts waiting for a decision come first.
    final sorted = [
      ...accounts.where((account) => account['status'] == 'pending'),
      ...accounts.where((account) => account['status'] != 'pending'),
    ];
    return _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SectionLabel(title: title, subtitle: subtitle),
          const SizedBox(height: 12),
          ?header,
          if (sorted.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text(emptyText, style: const TextStyle(color: _muted)),
            )
          else
            ...sorted.map(
              (account) => _AccountRow(
                account: account,
                name: account[nameField] as String,
                path: '$path/${account['id']}/status',
                onUpdate: onUpdate,
              ),
            ),
        ],
      ),
    );
  }
}

class _AccountRow extends StatelessWidget {
  const _AccountRow({
    required this.account,
    required this.name,
    required this.path,
    required this.onUpdate,
  });

  final Map<String, dynamic> account;
  final String name;
  final String path;
  final _UpdateRecord onUpdate;

  @override
  Widget build(BuildContext context) {
    final status = account['status'] as String;
    final deliveries = account['deliveries'] as int?;
    void setStatus(String next) => onUpdate(path, {'status': next});
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Wrap(
        spacing: 12,
        runSpacing: 8,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name,
                style: const TextStyle(
                  color: _navy,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                '${account['email']} · $status',
                style: const TextStyle(color: _muted, fontSize: 13),
              ),
              if (deliveries != null && deliveries > 0)
                Text(
                  '$deliveries deliver${deliveries == 1 ? 'y' : 'ies'} · '
                  '${_formatNaira(account['earned'] as num)} earned',
                  style: const TextStyle(color: _muted, fontSize: 13),
                ),
            ],
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (status != 'blocked')
                TextButton(
                  onPressed: () => setStatus('blocked'),
                  child: Text(status == 'pending' ? 'Decline' : 'Block'),
                ),
              if (status != 'approved')
                FilledButton(
                  onPressed: () => setStatus('approved'),
                  child: const Text('Approve'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Shows what riders earn per delivery and lets the admin change it.
class _RiderFee extends StatelessWidget {
  const _RiderFee({required this.fee, required this.onUpdate});

  final num? fee;
  final _UpdateRecord onUpdate;

  Future<void> _edit(BuildContext context) async {
    final value = await showDialog<num>(
      context: context,
      builder: (_) => _RiderFeeDialog(fee: fee),
    );
    if (value != null) await onUpdate('/admin/settings', {'riderFee': value});
  }

  @override
  Widget build(BuildContext context) {
    final fee = this.fee;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: fee == null ? const Color(0xFFFFF4D8) : _canvas,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              fee == null
                  ? 'Set the delivery fee so riders can see what they earn.'
                  : 'Fee for each delivery: ${_formatNaira(fee)}',
              style: const TextStyle(color: _navy),
            ),
          ),
          TextButton(
            onPressed: () => _edit(context),
            child: Text(fee == null ? 'Set fee' : 'Change fee'),
          ),
        ],
      ),
    );
  }
}

class _RiderFeeDialog extends StatefulWidget {
  const _RiderFeeDialog({required this.fee});

  final num? fee;

  @override
  State<_RiderFeeDialog> createState() => _RiderFeeDialogState();
}

class _RiderFeeDialogState extends State<_RiderFeeDialog> {
  late final _controller = TextEditingController(
    text: widget.fee?.toString() ?? '',
  );
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    final value = num.tryParse(_controller.text.trim().replaceAll(',', ''));
    if (value == null || value < 0 || value > 1000000) {
      setState(() => _error = 'Enter an amount from 0 to 1,000,000.');
      return;
    }
    Navigator.pop(context, value);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Delivery fee'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        onSubmitted: (_) => _save(),
        decoration: InputDecoration(
          labelText: 'Amount in naira',
          prefixText: 'NGN ',
          helperText: 'Applies to deliveries accepted from now on.',
          errorText: _error,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}

class _CustomerDetails extends StatelessWidget {
  const _CustomerDetails({required this.order});

  final Map<String, dynamic> order;

  @override
  Widget build(BuildContext context) {
    final customer = order['customer'] as String;
    return Row(
      children: [
        CircleAvatar(
          radius: 20,
          backgroundColor: const Color(0xFFE7ECFA),
          child: Text(
            customer.substring(0, 1),
            style: const TextStyle(color: _blue, fontWeight: FontWeight.w700),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                customer,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: _navy,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                order['id'] as String,
                style: const TextStyle(color: Color(0xFF8A94A8), fontSize: 12),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _OrderDetails extends StatelessWidget {
  const _OrderDetails({required this.order});

  final Map<String, dynamic> order;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          order['service'] as String,
          style: const TextStyle(color: _navy, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 4),
        Text(
          '${order['pickupWindow']} · ${_formatNaira(order['total'] as num)}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: Color(0xFF6B7280), fontSize: 12),
        ),
      ],
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final colors = switch (status) {
      'ready' => (const Color(0xFFFFF4D8), const Color(0xFF9A6700)),
      'washing' => (const Color(0xFFE9E7FF), const Color(0xFF5A45BF)),
      'picked_up' => (const Color(0xFFE1F2FF), const Color(0xFF126B9B)),
      'confirmed' => (const Color(0xFFE7F7F0), const Color(0xFF117A51)),
      'new' => (const Color(0xFFE7ECFA), _blue),
      _ => (const Color(0xFFF0F2F6), const Color(0xFF5E687A)),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: colors.$1,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        status.replaceAll('_', ' '),
        textAlign: TextAlign.center,
        style: TextStyle(
          color: colors.$2,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child, this.padding = const EdgeInsets.all(24)});

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _border),
      ),
      child: child,
    );
  }
}

class _BrandMark extends StatelessWidget {
  const _BrandMark();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 36,
      width: 36,
      decoration: BoxDecoration(
        color: _blue,
        borderRadius: BorderRadius.circular(10),
      ),
      child: const Icon(Icons.local_laundry_service, color: Colors.white),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    this.selected = false,
  });

  final IconData icon;
  final String label;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final color = selected ? Colors.white : const Color(0xFFB2BED1);
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: selected ? const Color(0xFF2B3A57) : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 12),
          Text(
            label,
            style: TextStyle(color: color, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class _SidebarLabel extends StatelessWidget {
  const _SidebarLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 0, 10),
      child: Text(
        label,
        style: const TextStyle(
          color: Color(0xFF8190AA),
          fontSize: 10,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.15,
        ),
      ),
    );
  }
}

class _DashboardError extends StatelessWidget {
  const _DashboardError({required this.error, required this.onRetry});

  final Object error;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 420),
        margin: const EdgeInsets.all(24),
        padding: const EdgeInsets.all(28),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE8ECF3)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off_outlined,
              color: Color(0xFF6B7280),
              size: 42,
            ),
            const SizedBox(height: 16),
            const Text(
              'Dashboard unavailable',
              style: TextStyle(
                color: _navy,
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '$error',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Color(0xFF6B7280)),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }
}

String _formatNaira(num amount) {
  final fixed = amount.toStringAsFixed(2);
  final parts = fixed.split('.');
  final whole = parts.first;
  final buffer = StringBuffer();
  for (var index = 0; index < whole.length; index++) {
    if (index > 0 && (whole.length - index) % 3 == 0) {
      buffer.write(',');
    }
    buffer.write(whole[index]);
  }
  return 'NGN ${buffer.toString()}.${parts.last}';
}
