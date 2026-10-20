import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

void main() {
  runApp(const LaundryPalRiderApp());
}

const _blue = Color(0xFF1769FF);
const _navy = Color(0xFF14243A);
const _canvas = Color(0xFFF5F7FB);
const _apiUrl = String.fromEnvironment(
  'API_URL',
  defaultValue: 'http://localhost:3000',
);

class LaundryPalRiderApp extends StatelessWidget {
  const LaundryPalRiderApp({super.key});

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
      home: const RiderHome(),
    );
  }
}

enum DeliveryState { available, pickedUp, delivered }

extension DeliveryStateDetails on DeliveryState {
  String get label => switch (this) {
    DeliveryState.available => 'Ready for pickup',
    DeliveryState.pickedUp => 'Out for delivery',
    DeliveryState.delivered => 'Delivered',
  };

  String get action => switch (this) {
    DeliveryState.available => 'Accept pickup',
    DeliveryState.pickedUp => 'Mark delivered',
    DeliveryState.delivered => 'Completed',
  };

  Color get color => switch (this) {
    DeliveryState.available => const Color(0xFFB96A0A),
    DeliveryState.pickedUp => _blue,
    DeliveryState.delivered => const Color(0xFF16805B),
  };

  Color get background => switch (this) {
    DeliveryState.available => const Color(0xFFFFF3DE),
    DeliveryState.pickedUp => const Color(0xFFEAF0FF),
    DeliveryState.delivered => const Color(0xFFE7F7F0),
  };
}

class Delivery {
  Delivery({
    required this.id,
    required this.customer,
    required this.address,
    required this.time,
    required this.items,
    required this.fee,
    required this.state,
  });

  final String id;
  final String customer;
  final String address;
  final String time;
  final String items;
  final double fee;
  DeliveryState state;

  factory Delivery.fromApi(Map<String, dynamic> json) {
    return Delivery(
      id: json['id'] as String,
      customer: json['customer'] as String,
      address: json['address'] as String,
      time: json['pickupWindow'] as String,
      items: json['items'] as String,
      fee: (json['total'] as num).toDouble(),
      state: switch (json['status']) {
        'picked_up' => DeliveryState.pickedUp,
        'delivered' => DeliveryState.delivered,
        _ => DeliveryState.available,
      },
    );
  }
}

class RiderHome extends StatefulWidget {
  const RiderHome({super.key});

  @override
  State<RiderHome> createState() => _RiderHomeState();
}

class _RiderHomeState extends State<RiderHome> {
  int _selectedTab = 0;
  bool _isOnline = true;
  List<Delivery> _deliveries = [
    Delivery(
      id: 'LP-2048',
      customer: 'Olivia Martin',
      address: '148 Willow Street',
      time: 'Pickup by 2:30 PM',
      items: 'Wash & Fold · 4.2 kg',
      fee: 6.50,
      state: DeliveryState.available,
    ),
    Delivery(
      id: 'LP-2045',
      customer: 'Noah Williams',
      address: '72 Garden Avenue',
      time: 'Deliver by 1:00 PM',
      items: 'Wash & Fold · 3.1 kg',
      fee: 5.75,
      state: DeliveryState.pickedUp,
    ),
    Delivery(
      id: 'LP-2041',
      customer: 'Mia Thompson',
      address: '21 Park Lane',
      time: 'Delivered at 10:24 AM',
      items: 'Dry Cleaning · 2 garments',
      fee: 7.00,
      state: DeliveryState.delivered,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _loadDeliveries();
  }

  Future<void> _loadDeliveries() async {
    try {
      final response = await http.get(Uri.parse('$_apiUrl/orders?role=rider'));
      if (response.statusCode != 200) {
        throw FormatException(
          'Tasks are unavailable (${response.statusCode}).',
        );
      }
      final deliveries = (jsonDecode(response.body) as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .map(Delivery.fromApi)
          .toList();
      if (mounted) setState(() => _deliveries = deliveries);
    } on Exception catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not load tasks: $error')));
    }
  }

  List<Delivery> get _activeDeliveries => _deliveries
      .where((delivery) => delivery.state != DeliveryState.delivered)
      .toList();

  Future<void> _advanceDelivery(Delivery delivery) async {
    if (delivery.state == DeliveryState.delivered) {
      return;
    }
    final next = delivery.state == DeliveryState.available
        ? DeliveryState.pickedUp
        : DeliveryState.delivered;
    try {
      final response = await http.patch(
        Uri.parse('$_apiUrl/orders/${delivery.id}/status'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'status': next == DeliveryState.pickedUp ? 'picked_up' : 'delivered',
        }),
      );
      if (response.statusCode != 200) {
        throw FormatException('Task update failed (${response.statusCode}).');
      }
      if (!mounted) return;
      setState(() => delivery.state = next);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${delivery.id} is now ${next.label.toLowerCase()}.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } on Exception catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not update ${delivery.id}: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      _dashboard(),
      _deliveriesPage(),
      _earningsPage(),
      _profilePage(),
    ];
    return Scaffold(
      body: SafeArea(child: pages[_selectedTab]),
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

  Widget _dashboard() {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Row(
          children: [
            const CircleAvatar(
              radius: 24,
              backgroundColor: _blue,
              child: Icon(Icons.local_shipping_outlined, color: Colors.white),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Good afternoon, Jordan',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: _navy,
                    ),
                  ),
                  Text(
                    'Ready for your next delivery?',
                    style: TextStyle(color: Colors.black54),
                  ),
                ],
              ),
            ),
            Switch(
              value: _isOnline,
              activeTrackColor: const Color(0xFFB9D1FF),
              activeThumbColor: _blue,
              onChanged: (value) => setState(() => _isOnline = value),
            ),
          ],
        ),
        const SizedBox(height: 24),
        _statusCard(),
        const SizedBox(height: 24),
        const Text(
          'Today at a glance',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: _navy,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _metricCard(
                '$_activeTaskCount',
                'Active tasks',
                Icons.assignment_outlined,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _metricCard(
                '\$19.25',
                'Earnings',
                Icons.payments_outlined,
              ),
            ),
          ],
        ),
        const SizedBox(height: 28),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Next task',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: _navy,
              ),
            ),
            TextButton(
              onPressed: () => setState(() => _selectedTab = 1),
              child: const Text('View all'),
            ),
          ],
        ),
        if (_activeDeliveries.isEmpty)
          const _EmptyTasks()
        else
          _deliveryCard(_activeDeliveries.first),
      ],
    );
  }

  int get _activeTaskCount => _activeDeliveries.length;

  Widget _statusCard() {
    final status = _isOnline ? 'You are online' : 'You are offline';
    final detail = _isOnline
        ? 'New pickup tasks will appear here.'
        : 'Turn on availability to receive tasks.';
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
          Text(
            value,
            style: const TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.bold,
              color: _navy,
            ),
          ),
          Text(label, style: const TextStyle(color: Colors.black54)),
        ],
      ),
    );
  }

  Widget _deliveriesPage() {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text(
          'Your tasks',
          style: TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.bold,
            color: _navy,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Manage pickups and deliveries for today.',
          style: TextStyle(color: Colors.black54),
        ),
        const SizedBox(height: 20),
        ..._deliveries.map(
          (delivery) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _deliveryCard(delivery),
          ),
        ),
      ],
    );
  }

  Widget _deliveryCard(Delivery delivery) {
    return Container(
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
          Text(
            delivery.customer,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: _navy,
            ),
          ),
          const SizedBox(height: 5),
          _detail(Icons.location_on_outlined, delivery.address),
          _detail(Icons.schedule_outlined, delivery.time),
          _detail(Icons.local_laundry_service_outlined, delivery.items),
          const SizedBox(height: 14),
          Row(
            children: [
              Text(
                '\$${delivery.fee.toStringAsFixed(2)}',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: _navy,
                ),
              ),
              const Spacer(),
              if (delivery.state != DeliveryState.delivered)
                FilledButton(
                  onPressed: _isOnline
                      ? () => _advanceDelivery(delivery)
                      : null,
                  child: Text(delivery.state.action),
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
        children: [
          Icon(icon, color: const Color(0xFF778397), size: 18),
          const SizedBox(width: 8),
          Text(text, style: const TextStyle(color: Colors.black54)),
        ],
      ),
    );
  }

  Widget _earningsPage() {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text(
          'Earnings',
          style: TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.bold,
            color: _navy,
          ),
        ),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: _navy,
            borderRadius: BorderRadius.circular(20),
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('This week', style: TextStyle(color: Colors.white70)),
              SizedBox(height: 6),
              Text(
                '\$184.50',
                style: TextStyle(
                  fontSize: 34,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              SizedBox(height: 8),
              Text(
                'Next payout: Friday, 18 Oct',
                style: TextStyle(color: Colors.white),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        const Text(
          'Today',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: _navy,
          ),
        ),
        const SizedBox(height: 12),
        _earningsRow('LP-2041', 'Delivered', '\$7.00'),
        _earningsRow('LP-2039', 'Delivered', '\$5.75'),
        _earningsRow('LP-2036', 'Delivered', '\$6.50'),
      ],
    );
  }

  Widget _earningsRow(String order, String status, String amount) {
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
                  order,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                Text(status, style: const TextStyle(color: Colors.black54)),
              ],
            ),
          ),
          Text(
            amount,
            style: const TextStyle(fontWeight: FontWeight.bold, color: _navy),
          ),
        ],
      ),
    );
  }

  Widget _profilePage() {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text(
          'Profile',
          style: TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.bold,
            color: _navy,
          ),
        ),
        const SizedBox(height: 24),
        const Center(
          child: CircleAvatar(
            radius: 42,
            backgroundColor: _blue,
            child: Icon(Icons.person, size: 48, color: Colors.white),
          ),
        ),
        const SizedBox(height: 12),
        const Center(
          child: Text(
            'Jordan Davis',
            style: TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.bold,
              color: _navy,
            ),
          ),
        ),
        const Center(
          child: Text(
            'Rider partner since 2025',
            style: TextStyle(color: Colors.black54),
          ),
        ),
        const SizedBox(height: 28),
        _profileOption(
          Icons.directions_bike_outlined,
          'Vehicle',
          'Bicycle · BK-3021',
        ),
        _profileOption(
          Icons.support_agent_outlined,
          'Help & support',
          'Get assistance with a task',
        ),
        _profileOption(
          Icons.settings_outlined,
          'Settings',
          'Notifications and preferences',
        ),
      ],
    );
  }

  Widget _profileOption(IconData icon, String title, String subtitle) {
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
        trailing: const Icon(Icons.chevron_right),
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
