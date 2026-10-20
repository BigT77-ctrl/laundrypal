import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

void main() {
  runApp(const LaundryPalVendorApp());
}

const _navy = Color(0xFF14243A);
const _blue = Color(0xFF2864F0);
const _canvas = Color(0xFFF5F7FB);
const _muted = Color(0xFF778397);
const _line = Color(0xFFE8ECF3);
const _apiUrl = String.fromEnvironment(
  'API_URL',
  defaultValue: 'http://localhost:3000',
);

class LaundryPalVendorApp extends StatelessWidget {
  const LaundryPalVendorApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'LaundryPal Vendor',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: _canvas,
        colorScheme: ColorScheme.fromSeed(
          seedColor: _blue,
          surface: Colors.white,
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
      home: const VendorHome(),
    );
  }
}

enum VendorSection { overview, orders, services, earnings, profile }

enum OrderStatus { newOrder, confirmed, washing, ready, inDelivery, completed }

extension OrderStatusText on OrderStatus {
  String get apiValue => switch (this) {
    OrderStatus.newOrder => 'new',
    OrderStatus.confirmed => 'confirmed',
    OrderStatus.washing => 'washing',
    OrderStatus.ready => 'ready',
    OrderStatus.inDelivery => 'picked_up',
    OrderStatus.completed => 'delivered',
  };
  String get label => switch (this) {
    OrderStatus.newOrder => 'New',
    OrderStatus.confirmed => 'Confirmed',
    OrderStatus.washing => 'In progress',
    OrderStatus.ready => 'Ready for pickup',
    OrderStatus.inDelivery => 'With rider',
    OrderStatus.completed => 'Completed',
  };

  Color get color => switch (this) {
    OrderStatus.newOrder => const Color(0xFFB96A0A),
    OrderStatus.confirmed => const Color(0xFF3365C8),
    OrderStatus.washing => const Color(0xFF7752B5),
    OrderStatus.ready => const Color(0xFF12805C),
    OrderStatus.inDelivery => _blue,
    OrderStatus.completed => const Color(0xFF647184),
  };

  Color get tint => switch (this) {
    OrderStatus.newOrder => const Color(0xFFFFF3DE),
    OrderStatus.confirmed => const Color(0xFFEBF1FF),
    OrderStatus.washing => const Color(0xFFF3EDFF),
    OrderStatus.ready => const Color(0xFFE7F7F0),
    OrderStatus.inDelivery => const Color(0xFFEAF0FF),
    OrderStatus.completed => const Color(0xFFF0F2F5),
  };

  OrderStatus? get next => switch (this) {
    OrderStatus.newOrder => OrderStatus.confirmed,
    OrderStatus.confirmed => OrderStatus.washing,
    OrderStatus.washing => OrderStatus.ready,
    OrderStatus.ready => null,
    OrderStatus.inDelivery => null,
    OrderStatus.completed => null,
  };

  String get action => switch (this) {
    OrderStatus.newOrder => 'Accept order',
    OrderStatus.confirmed => 'Start washing',
    OrderStatus.washing => 'Mark ready',
    OrderStatus.ready => 'Awaiting rider',
    OrderStatus.inDelivery => 'Out for delivery',
    OrderStatus.completed => 'Completed',
  };
}

class VendorOrder {
  VendorOrder({
    required this.id,
    required this.customer,
    required this.service,
    required this.items,
    required this.total,
    required this.time,
    required this.status,
    required this.pickup,
  });

  final String id;
  final String customer;
  final String service;
  final String items;
  final double total;
  final String time;
  final String pickup;
  OrderStatus status;

  factory VendorOrder.fromApi(Map<String, dynamic> json) {
    return VendorOrder(
      id: json['id'] as String,
      customer: json['customer'] as String,
      service: json['service'] as String,
      items: json['items'] as String,
      total: (json['total'] as num).toDouble(),
      time: 'Updated just now',
      pickup: json['pickupWindow'] as String,
      status: switch (json['status']) {
        'new' => OrderStatus.newOrder,
        'confirmed' => OrderStatus.confirmed,
        'washing' => OrderStatus.washing,
        'ready' => OrderStatus.ready,
        'picked_up' => OrderStatus.inDelivery,
        _ => OrderStatus.completed,
      },
    );
  }
}

class VendorService {
  VendorService({
    required this.name,
    required this.description,
    required this.price,
    required this.icon,
    this.available = true,
  });

  final String name;
  final String description;
  final double price;
  final IconData icon;
  bool available;
}

class VendorHome extends StatefulWidget {
  const VendorHome({super.key});

  @override
  State<VendorHome> createState() => _VendorHomeState();
}

class _VendorHomeState extends State<VendorHome> {
  VendorSection _section = VendorSection.overview;
  bool _acceptingOrders = true;
  OrderStatus? _orderFilter;
  List<VendorOrder> _orders = [
    VendorOrder(
      id: 'LP-2048',
      customer: 'Olivia Martin',
      service: 'Wash & Fold',
      items: '8 items · 4.2 kg',
      total: 24.50,
      time: '10:42 AM',
      status: OrderStatus.newOrder,
      pickup: 'Today, 2:00–3:00 PM',
    ),
    VendorOrder(
      id: 'LP-2047',
      customer: 'Ethan Wilson',
      service: 'Wash & Iron',
      items: '5 items · 2.8 kg',
      total: 32.00,
      time: '10:18 AM',
      status: OrderStatus.confirmed,
      pickup: 'Today, 1:00–2:00 PM',
    ),
    VendorOrder(
      id: 'LP-2046',
      customer: 'Sophia Chen',
      service: 'Dry Cleaning',
      items: '3 garments',
      total: 42.00,
      time: '9:56 AM',
      status: OrderStatus.washing,
      pickup: 'Today, 4:00–5:00 PM',
    ),
    VendorOrder(
      id: 'LP-2045',
      customer: 'Noah Williams',
      service: 'Wash & Fold',
      items: '6 items · 3.1 kg',
      total: 18.75,
      time: '9:21 AM',
      status: OrderStatus.ready,
      pickup: 'Today, 12:00–1:00 PM',
    ),
    VendorOrder(
      id: 'LP-2044',
      customer: 'Ava Johnson',
      service: 'Wash & Fold',
      items: '10 items · 5.6 kg',
      total: 29.00,
      time: 'Yesterday',
      status: OrderStatus.completed,
      pickup: 'Picked up yesterday',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _loadOrders();
  }

  Future<void> _loadOrders() async {
    try {
      final response = await http.get(Uri.parse('$_apiUrl/orders?role=vendor'));
      if (response.statusCode != 200) {
        throw FormatException(
          'Orders are unavailable (${response.statusCode}).',
        );
      }
      final orders = (jsonDecode(response.body) as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .map(VendorOrder.fromApi)
          .toList();
      if (mounted) setState(() => _orders = orders);
    } on Exception catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not load orders: $error')));
    }
  }

  final List<VendorService> _services = [
    VendorService(
      name: 'Wash & Fold',
      description: 'Everyday laundry, washed and neatly folded.',
      price: 2.50,
      icon: Icons.local_laundry_service_outlined,
    ),
    VendorService(
      name: 'Wash & Iron',
      description: 'Freshly washed clothes, pressed and ready to wear.',
      price: 4.25,
      icon: Icons.iron_outlined,
    ),
    VendorService(
      name: 'Dry Cleaning',
      description: 'Special care for delicate and tailored garments.',
      price: 14.00,
      icon: Icons.dry_cleaning_outlined,
    ),
    VendorService(
      name: 'Express Service',
      description: 'Priority turnaround for your laundry.',
      price: 8.00,
      icon: Icons.bolt_outlined,
      available: false,
    ),
  ];

  int get _activeOrderCount =>
      _orders.where((order) => order.status != OrderStatus.completed).length;

  int get _newOrderCount =>
      _orders.where((order) => order.status == OrderStatus.newOrder).length;

  List<VendorOrder> get _visibleOrders => _orders.where((order) {
    return _orderFilter == null || order.status == _orderFilter;
  }).toList();

  Future<void> _changeOrderStatus(VendorOrder order) async {
    final next = order.status.next;
    if (next == null) return;
    try {
      final response = await http.patch(
        Uri.parse('$_apiUrl/orders/${order.id}/status'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'status': next.apiValue}),
      );
      if (response.statusCode != 200) {
        throw FormatException('Order update failed (${response.statusCode}).');
      }
      if (!mounted) return;
      setState(() => order.status = next);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${order.id} moved to ${next.label.toLowerCase()}.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } on Exception catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not update ${order.id}: $error')),
      );
    }
  }

  void _showOrderDetails(VendorOrder order) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 4, 24, 28),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Order ${order.id}',
                    style: const TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                      color: _navy,
                    ),
                  ),
                  StatusBadge(status: order.status),
                ],
              ),
              const SizedBox(height: 22),
              _DetailLine(
                icon: Icons.person_outline,
                title: 'Customer',
                value: order.customer,
              ),
              _DetailLine(
                icon: Icons.local_laundry_service_outlined,
                title: 'Service',
                value: '${order.service} · ${order.items}',
              ),
              _DetailLine(
                icon: Icons.schedule_outlined,
                title: 'Pickup window',
                value: order.pickup,
              ),
              _DetailLine(
                icon: Icons.payments_outlined,
                title: 'Order total',
                value: '\$${order.total.toStringAsFixed(2)}',
              ),
              if (order.status.next != null) ...[
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () {
                      Navigator.pop(context);
                      _changeOrderStatus(order);
                    },
                    child: Text(order.status.action),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    return Scaffold(
      appBar: _buildAppBar(wide),
      body: Row(
        children: [
          if (wide) _buildSidebar(),
          Expanded(
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1220),
                child: _buildSection(),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: wide ? null : _buildBottomNavigation(),
    );
  }

  PreferredSizeWidget _buildAppBar(bool wide) {
    return AppBar(
      automaticallyImplyLeading: false,
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      elevation: 0,
      titleSpacing: wide ? 28 : 18,
      title: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: _blue,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.local_laundry_service_rounded,
              color: Colors.white,
              size: 22,
            ),
          ),
          const SizedBox(width: 10),
          const Text(
            'LaundryPal',
            style: TextStyle(
              color: _navy,
              fontWeight: FontWeight.w800,
              fontSize: 19,
            ),
          ),
          if (wide) ...[
            const SizedBox(width: 8),
            const Text(
              'PARTNER',
              style: TextStyle(
                color: _muted,
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.1,
              ),
            ),
          ],
        ],
      ),
      actions: [
        if (wide)
          const Center(
            child: Text(
              'BrightWash Laundry',
              style: TextStyle(
                color: _navy,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        IconButton(
          tooltip: 'Notifications',
          onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('You are all caught up on notifications.'),
              behavior: SnackBarBehavior.floating,
            ),
          ),
          icon: Badge(
            isLabelVisible: _newOrderCount > 0,
            label: Text('$_newOrderCount'),
            child: const Icon(Icons.notifications_none_rounded),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(left: 4, right: 18),
          child: CircleAvatar(
            radius: 17,
            backgroundColor: const Color(0xFFE8EEFF),
            child: const Text(
              'B',
              style: TextStyle(color: _blue, fontWeight: FontWeight.w800),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSidebar() {
    return Container(
      width: 224,
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(right: BorderSide(color: _line)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 24),
          for (final section in VendorSection.values)
            _SidebarItem(
              section: section,
              selected: section == _section,
              badge: section == VendorSection.orders ? _newOrderCount : null,
              onTap: () => setState(() => _section = section),
            ),
          const Spacer(),
          Container(
            margin: const EdgeInsets.all(16),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFF4F7FF),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.support_agent_outlined, color: _blue),
                SizedBox(height: 8),
                Text(
                  'Need a hand?',
                  style: TextStyle(color: _navy, fontWeight: FontWeight.w700),
                ),
                SizedBox(height: 4),
                Text(
                  'Our partner team is here for you.',
                  style: TextStyle(color: _muted, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomNavigation() {
    return NavigationBar(
      selectedIndex: _section.index,
      onDestinationSelected: (index) =>
          setState(() => _section = VendorSection.values[index]),
      destinations: const [
        NavigationDestination(
          icon: Icon(Icons.grid_view_outlined),
          selectedIcon: Icon(Icons.grid_view_rounded),
          label: 'Home',
        ),
        NavigationDestination(
          icon: Icon(Icons.receipt_long_outlined),
          selectedIcon: Icon(Icons.receipt_long_rounded),
          label: 'Orders',
        ),
        NavigationDestination(
          icon: Icon(Icons.local_laundry_service_outlined),
          selectedIcon: Icon(Icons.local_laundry_service_rounded),
          label: 'Services',
        ),
        NavigationDestination(
          icon: Icon(Icons.account_balance_wallet_outlined),
          selectedIcon: Icon(Icons.account_balance_wallet_rounded),
          label: 'Earnings',
        ),
        NavigationDestination(
          icon: Icon(Icons.person_outline_rounded),
          selectedIcon: Icon(Icons.person_rounded),
          label: 'Profile',
        ),
      ],
    );
  }

  Widget _buildSection() {
    return switch (_section) {
      VendorSection.overview => _buildOverview(),
      VendorSection.orders => _buildOrders(),
      VendorSection.services => _buildServices(),
      VendorSection.earnings => _buildEarnings(),
      VendorSection.profile => _buildProfile(),
    };
  }

  Widget _buildOverview() {
    final completed = _orders
        .where((order) => order.status == OrderStatus.completed)
        .length;
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        _PageHeading(
          eyebrow: 'WEDNESDAY, OCTOBER 15',
          title: 'Good morning, BrightWash',
          subtitle: 'Here’s what’s happening at your store today.',
          trailing: _AvailabilityToggle(
            value: _acceptingOrders,
            onChanged: (value) => setState(() => _acceptingOrders = value),
          ),
        ),
        const SizedBox(height: 24),
        LayoutBuilder(
          builder: (context, constraints) {
            final count = constraints.maxWidth > 900
                ? 4
                : constraints.maxWidth > 540
                ? 2
                : 1;
            return GridView.count(
              crossAxisCount: count,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 14,
              mainAxisSpacing: 14,
              childAspectRatio: count == 1 ? 2.7 : 1.65,
              children: [
                _MetricCard(
                  label: 'Today’s revenue',
                  value: '\$486.50',
                  footnote: '+12.8% vs. yesterday',
                  icon: Icons.trending_up_rounded,
                  iconTint: const Color(0xFFE8F7F0),
                  iconColor: const Color(0xFF16845D),
                ),
                _MetricCard(
                  label: 'Active orders',
                  value: '$_activeOrderCount',
                  footnote: 'Across all services',
                  icon: Icons.inventory_2_outlined,
                  iconTint: const Color(0xFFEAF0FF),
                  iconColor: _blue,
                ),
                _MetricCard(
                  label: 'New requests',
                  value: '$_newOrderCount',
                  footnote: 'Needs your attention',
                  icon: Icons.notifications_active_outlined,
                  iconTint: const Color(0xFFFFF2DC),
                  iconColor: const Color(0xFFB96A0A),
                ),
                _MetricCard(
                  label: 'Completed',
                  value: '${12 + completed}',
                  footnote: 'Orders finished today',
                  icon: Icons.task_alt_rounded,
                  iconTint: const Color(0xFFE8F7F0),
                  iconColor: const Color(0xFF16845D),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 26),
        LayoutBuilder(
          builder: (context, constraints) {
            final stacked = constraints.maxWidth < 780;
            final orders = _orders
                .where((order) => order.status != OrderStatus.completed)
                .take(3)
                .toList();
            final orderPanel = _Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _PanelHeading(
                    title: 'Orders to take care of',
                    trailing: TextButton(
                      onPressed: () =>
                          setState(() => _section = VendorSection.orders),
                      child: const Text('View all'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  for (final order in orders) ...[
                    _OrderTile(
                      order: order,
                      compact: true,
                      onTap: () => _showOrderDetails(order),
                      onAction: () => _changeOrderStatus(order),
                    ),
                    if (order != orders.last) const Divider(height: 1),
                  ],
                ],
              ),
            );
            final progressPanel = _Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const _PanelHeading(title: 'Today at a glance'),
                  const SizedBox(height: 20),
                  _ProgressLine(
                    label: 'New requests',
                    count: _newOrderCount,
                    total: 8,
                    color: const Color(0xFFEAA944),
                  ),
                  const SizedBox(height: 18),
                  _ProgressLine(
                    label: 'In progress',
                    count: _orders
                        .where(
                          (order) =>
                              order.status == OrderStatus.washing ||
                              order.status == OrderStatus.confirmed,
                        )
                        .length,
                    total: 8,
                    color: _blue,
                  ),
                  const SizedBox(height: 18),
                  _ProgressLine(
                    label: 'Ready for pickup',
                    count: _orders
                        .where((order) => order.status == OrderStatus.ready)
                        .length,
                    total: 8,
                    color: const Color(0xFF22A475),
                  ),
                ],
              ),
            );
            if (stacked) {
              return Column(
                children: [
                  orderPanel,
                  const SizedBox(height: 16),
                  progressPanel,
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 3, child: orderPanel),
                const SizedBox(width: 16),
                Expanded(flex: 2, child: progressPanel),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildOrders() {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        _PageHeading(
          eyebrow: 'ORDER MANAGEMENT',
          title: 'Your orders',
          subtitle: 'Review requests and keep every order moving.',
          trailing: _AvailabilityToggle(
            value: _acceptingOrders,
            onChanged: (value) => setState(() => _acceptingOrders = value),
          ),
        ),
        const SizedBox(height: 22),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _FilterChip(
                label: 'All orders',
                count: _orders.length,
                selected: _orderFilter == null,
                onTap: () => setState(() => _orderFilter = null),
              ),
              for (final status in OrderStatus.values)
                _FilterChip(
                  label: status.label,
                  count: _orders
                      .where((order) => order.status == status)
                      .length,
                  selected: _orderFilter == status,
                  onTap: () => setState(() => _orderFilter = status),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (_visibleOrders.isEmpty)
          const _Panel(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 28),
              child: Center(
                child: Text(
                  'No orders in this category.',
                  style: TextStyle(color: _muted),
                ),
              ),
            ),
          )
        else
          _Panel(
            child: Column(
              children: [
                for (var i = 0; i < _visibleOrders.length; i++) ...[
                  _OrderTile(
                    order: _visibleOrders[i],
                    onTap: () => _showOrderDetails(_visibleOrders[i]),
                    onAction: () => _changeOrderStatus(_visibleOrders[i]),
                  ),
                  if (i < _visibleOrders.length - 1) const Divider(height: 1),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildServices() {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        _PageHeading(
          eyebrow: 'YOUR BUSINESS',
          title: 'Services & pricing',
          subtitle: 'Choose which services customers can book.',
          trailing: FilledButton.icon(
            onPressed: _showAddService,
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Add service'),
          ),
        ),
        const SizedBox(height: 22),
        const _InfoBanner(
          icon: Icons.lightbulb_outline_rounded,
          text:
              'Changes to availability are reflected in your customer listing.',
        ),
        const SizedBox(height: 14),
        for (final service in _services) ...[
          _ServiceTile(
            service: service,
            onChanged: (value) => setState(() => service.available = value),
          ),
          const SizedBox(height: 12),
        ],
      ],
    );
  }

  void _showAddService() {
    final nameController = TextEditingController();
    final priceController = TextEditingController();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: (context) => Padding(
        padding: EdgeInsets.fromLTRB(
          24,
          4,
          24,
          MediaQuery.viewInsetsOf(context).bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Add a service',
              style: TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.w800,
                color: _navy,
              ),
            ),
            const SizedBox(height: 18),
            TextField(
              controller: nameController,
              decoration: const InputDecoration(
                labelText: 'Service name',
                border: OutlineInputBorder(),
              ),
              textCapitalization: TextCapitalization.words,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: priceController,
              decoration: const InputDecoration(
                labelText: 'Starting price',
                prefixText: '\$ ',
                border: OutlineInputBorder(),
              ),
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () {
                  final name = nameController.text.trim();
                  final price = double.tryParse(priceController.text.trim());
                  if (name.isEmpty || price == null || price <= 0) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Enter a service name and valid price.'),
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                    return;
                  }
                  setState(() {
                    _services.add(
                      VendorService(
                        name: name,
                        description: 'A new service offered by your store.',
                        price: price,
                        icon: Icons.local_laundry_service_outlined,
                      ),
                    );
                  });
                  Navigator.pop(context);
                },
                child: const Text('Save service'),
              ),
            ),
          ],
        ),
      ),
    ).whenComplete(() {
      nameController.dispose();
      priceController.dispose();
    });
  }

  Widget _buildEarnings() {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const _PageHeading(
          eyebrow: 'PAYOUTS',
          title: 'Earnings',
          subtitle: 'Track your store’s revenue and upcoming payouts.',
        ),
        const SizedBox(height: 22),
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF2864F0), Color(0xFF5485FF)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20),
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'AVAILABLE BALANCE',
                style: TextStyle(
                  color: Color(0xFFDCE7FF),
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1,
                ),
              ),
              SizedBox(height: 8),
              Text(
                '\$1,284.60',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 34,
                  fontWeight: FontWeight.w800,
                ),
              ),
              SizedBox(height: 18),
              Row(
                children: [
                  Icon(Icons.schedule_rounded, size: 17, color: Colors.white),
                  SizedBox(width: 7),
                  Text(
                    'Next payout: Friday, October 17',
                    style: TextStyle(color: Colors.white, fontSize: 13),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: const [
            Expanded(
              child: _MetricCard(
                label: 'This week',
                value: '\$1,842.25',
                footnote: '+8.4% from last week',
                icon: Icons.calendar_view_week_outlined,
                iconTint: Color(0xFFEAF0FF),
                iconColor: _blue,
              ),
            ),
            SizedBox(width: 14),
            Expanded(
              child: _MetricCard(
                label: 'This month',
                value: '\$6,920.80',
                footnote: 'Across 184 orders',
                icon: Icons.calendar_month_outlined,
                iconTint: Color(0xFFE8F7F0),
                iconColor: Color(0xFF16845D),
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        _Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _PanelHeading(title: 'Recent transactions'),
              const SizedBox(height: 8),
              const _TransactionTile(
                name: 'Order LP-2044',
                time: 'Today, 10:42 AM',
                amount: '+\$24.50',
              ),
              const Divider(height: 1),
              const _TransactionTile(
                name: 'Order LP-2041',
                time: 'Today, 9:15 AM',
                amount: '+\$38.00',
              ),
              const Divider(height: 1),
              const _TransactionTile(
                name: 'Weekly payout',
                time: 'Oct 10, 2026',
                amount: '+\$986.40',
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildProfile() {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const _PageHeading(
          eyebrow: 'STORE SETTINGS',
          title: 'Your business',
          subtitle: 'Manage your store details and account preferences.',
        ),
        const SizedBox(height: 22),
        _Panel(
          child: Row(
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF0FF),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: const Icon(
                  Icons.local_laundry_service_rounded,
                  color: _blue,
                  size: 32,
                ),
              ),
              const SizedBox(width: 16),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'BrightWash Laundry',
                      style: TextStyle(
                        color: _navy,
                        fontWeight: FontWeight.w800,
                        fontSize: 18,
                      ),
                    ),
                    SizedBox(height: 5),
                    Text(
                      'Laundry partner since 2024',
                      style: TextStyle(color: _muted, fontSize: 13),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: () => _showNotice('Store profile editing'),
                child: const Text('Edit'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _Panel(
          child: Column(
            children: [
              _SettingsRow(
                icon: Icons.location_on_outlined,
                title: 'Business address',
                subtitle: '248 Oak Street, San Francisco, CA',
                onTap: () => _showNotice('Business address'),
              ),
              const Divider(height: 1),
              _SettingsRow(
                icon: Icons.access_time_rounded,
                title: 'Business hours',
                subtitle: 'Mon–Sat, 8:00 AM – 7:00 PM',
                onTap: () => _showNotice('Business hours'),
              ),
              const Divider(height: 1),
              _SettingsRow(
                icon: Icons.account_balance_outlined,
                title: 'Payout method',
                subtitle: 'Bank account ending in 4821',
                onTap: () => _showNotice('Payout method'),
              ),
              const Divider(height: 1),
              _SettingsRow(
                icon: Icons.help_outline_rounded,
                title: 'Partner support',
                subtitle: 'Get help with your vendor account',
                onTap: () => _showNotice('Partner support'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        const _InfoBanner(
          icon: Icons.info_outline_rounded,
          text: 'This vendor app is a prototype. Store and account data is sample content.',
        ),
      ],
    );
  }

  void _showNotice(String feature) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '$feature will be available when account services are connected.',
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}

class _SidebarItem extends StatelessWidget {
  const _SidebarItem({
    required this.section,
    required this.selected,
    required this.onTap,
    this.badge,
  });

  final VendorSection section;
  final bool selected;
  final VoidCallback onTap;
  final int? badge;

  IconData get _icon => switch (section) {
    VendorSection.overview => Icons.grid_view_outlined,
    VendorSection.orders => Icons.receipt_long_outlined,
    VendorSection.services => Icons.local_laundry_service_outlined,
    VendorSection.earnings => Icons.account_balance_wallet_outlined,
    VendorSection.profile => Icons.storefront_outlined,
  };

  String get _label => switch (section) {
    VendorSection.overview => 'Overview',
    VendorSection.orders => 'Orders',
    VendorSection.services => 'Services',
    VendorSection.earnings => 'Earnings',
    VendorSection.profile => 'Business profile',
  };

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
      child: Material(
        color: selected ? const Color(0xFFEAF0FF) : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
            child: Row(
              children: [
                Icon(_icon, size: 20, color: selected ? _blue : _muted),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    _label,
                    style: TextStyle(
                      color: selected ? _blue : const Color(0xFF4A5668),
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      fontSize: 13,
                    ),
                  ),
                ),
                if (badge != null && badge! > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: _blue,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '$badge',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PageHeading extends StatelessWidget {
  const _PageHeading({
    required this.eyebrow,
    required this.title,
    required this.subtitle,
    this.trailing,
  });

  final String eyebrow;
  final String title;
  final String subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < 620;
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      runSpacing: 14,
      children: [
        SizedBox(
          width: narrow ? MediaQuery.sizeOf(context).width - 48 : null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                eyebrow,
                style: const TextStyle(
                  color: _muted,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 7),
              Text(
                title,
                style: const TextStyle(
                  color: _navy,
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                subtitle,
                style: const TextStyle(color: _muted, fontSize: 13),
              ),
            ],
          ),
        ),
        ?trailing,
      ],
    );
  }
}

class _AvailabilityToggle extends StatelessWidget {
  const _AvailabilityToggle({required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 7, 6, 7),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: _line),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: value ? const Color(0xFF22A475) : _muted,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            value ? 'Accepting orders' : 'Not accepting',
            style: const TextStyle(
              color: _navy,
              fontWeight: FontWeight.w600,
              fontSize: 12,
            ),
          ),
          const SizedBox(width: 3),
          Switch.adaptive(
            value: value,
            onChanged: onChanged,
            activeTrackColor: const Color(0xFF22A475),
          ),
        ],
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    required this.footnote,
    required this.icon,
    required this.iconTint,
    required this.iconColor,
  });

  final String label;
  final String value;
  final String footnote;
  final IconData icon;
  final Color iconTint;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return _Panel(
      padding: const EdgeInsets.all(17),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  label,
                  style: const TextStyle(
                    color: _muted,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: iconTint,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: iconColor, size: 19),
              ),
            ],
          ),
          Text(
            value,
            style: const TextStyle(
              color: _navy,
              fontSize: 25,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            footnote,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: _muted, fontSize: 10),
          ),
        ],
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child, this.padding = const EdgeInsets.all(20)});

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _line),
      ),
      child: child,
    );
  }
}

class _PanelHeading extends StatelessWidget {
  const _PanelHeading({required this.title, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: _navy,
            fontSize: 16,
            fontWeight: FontWeight.w800,
          ),
        ),
        ?trailing,
      ],
    );
  }
}

class _OrderTile extends StatelessWidget {
  const _OrderTile({
    required this.order,
    required this.onTap,
    required this.onAction,
    this.compact = false,
  });

  final VendorOrder order;
  final VoidCallback onTap;
  final VoidCallback onAction;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: compact ? 13 : 17),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: const Color(0xFFF0F4FF),
                borderRadius: BorderRadius.circular(13),
              ),
              child: const Icon(
                Icons.local_laundry_service_outlined,
                color: _blue,
                size: 21,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    order.customer,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: _navy,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${order.id} · ${order.service}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: _muted, fontSize: 11),
                  ),
                  if (!compact) ...[
                    const SizedBox(height: 4),
                    Text(
                      '${order.items} · ${order.time}',
                      style: const TextStyle(color: _muted, fontSize: 10),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '\$${order.total.toStringAsFixed(2)}',
                  style: const TextStyle(
                    color: _navy,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                StatusBadge(status: order.status),
              ],
            ),
            if (!compact && order.status.next != null) ...[
              const SizedBox(width: 10),
              OutlinedButton(
                onPressed: onAction,
                style: OutlinedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 11),
                ),
                child: Text(order.status.action),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class StatusBadge extends StatelessWidget {
  const StatusBadge({super.key, required this.status});

  final OrderStatus status;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: status.tint,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        status.label,
        style: TextStyle(
          color: status.color,
          fontSize: 9,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text('$label  $count'),
        selected: selected,
        onSelected: (_) => onTap(),
        showCheckmark: false,
        labelStyle: TextStyle(
          color: selected ? Colors.white : const Color(0xFF4A5668),
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
        backgroundColor: Colors.white,
        selectedColor: _blue,
        side: BorderSide(color: selected ? _blue : _line),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      ),
    );
  }
}

class _ProgressLine extends StatelessWidget {
  const _ProgressLine({
    required this.label,
    required this.count,
    required this.total,
    required this.color,
  });

  final String label;
  final int count;
  final int total;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  color: Color(0xFF4A5668),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Text(
              '$count',
              style: const TextStyle(
                color: _navy,
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        const SizedBox(height: 9),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
            value: count / total,
            minHeight: 7,
            backgroundColor: const Color(0xFFF0F2F6),
            color: color,
          ),
        ),
      ],
    );
  }
}

class _InfoBanner extends StatelessWidget {
  const _InfoBanner({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFEDF3FF),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Row(
        children: [
          Icon(icon, color: _blue, size: 19),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(color: Color(0xFF3D5F9C), fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}

class _ServiceTile extends StatelessWidget {
  const _ServiceTile({required this.service, required this.onChanged});

  final VendorService service;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return _Panel(
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: const Color(0xFFEAF0FF),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(service.icon, color: _blue),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  service.name,
                  style: const TextStyle(
                    color: _navy,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  service.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: _muted, fontSize: 11),
                ),
                const SizedBox(height: 6),
                Text(
                  'From \$${service.price.toStringAsFixed(2)}',
                  style: const TextStyle(
                    color: _blue,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            children: [
              Switch.adaptive(value: service.available, onChanged: onChanged),
              Text(
                service.available ? 'Available' : 'Paused',
                style: TextStyle(
                  color: service.available ? const Color(0xFF16845D) : _muted,
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TransactionTile extends StatelessWidget {
  const _TransactionTile({
    required this.name,
    required this.time,
    required this.amount,
  });

  final String name;
  final String time;
  final String amount;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: const Color(0xFFE8F7F0),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.south_west_rounded,
              color: Color(0xFF16845D),
              size: 18,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: const TextStyle(
                    color: _navy,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 4),
                Text(time, style: const TextStyle(color: _muted, fontSize: 10)),
              ],
            ),
          ),
          Text(
            amount,
            style: const TextStyle(
              color: Color(0xFF16845D),
              fontWeight: FontWeight.w800,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsRow extends StatelessWidget {
  const _SettingsRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(vertical: 3),
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: const Color(0xFFF1F4FA),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, size: 20, color: _blue),
      ),
      title: Text(
        title,
        style: const TextStyle(
          color: _navy,
          fontWeight: FontWeight.w700,
          fontSize: 13,
        ),
      ),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Text(
          subtitle,
          style: const TextStyle(color: _muted, fontSize: 11),
        ),
      ),
      trailing: const Icon(Icons.chevron_right_rounded, color: _muted),
      onTap: onTap,
    );
  }
}

class _DetailLine extends StatelessWidget {
  const _DetailLine({
    required this.icon,
    required this.title,
    required this.value,
  });

  final IconData icon;
  final String title;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: _muted, size: 19),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(color: _muted, fontSize: 11),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: const TextStyle(
                    color: _navy,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
