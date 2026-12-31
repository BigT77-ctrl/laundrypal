import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../services/auth_service.dart';
import '../services/vendor_service.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  @override
  void initState() {
    super.initState();
    context.read<VendorService>().reset();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadData();
    });
  }

  Future<void> _loadData() async {
    final vendorService = context.read<VendorService>();
    await vendorService.fetchDashboardSummary();
    await vendorService.fetchOrders();
  }

  Future<void> _logout() async {
    final authService = context.read<AuthService>();
    await authService.logout();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Vendor Dashboard'),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: _logout,
            tooltip: 'Logout',
          ),
        ],
      ),
      body: Consumer<VendorService>(
        builder: (context, vendorService, _) {
          return RefreshIndicator(
            onRefresh: _loadData,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // Summary cards
                if (vendorService.summary != null) ...[
                  Row(
                    children: [
                      Expanded(
                        child: _SummaryCard(
                          title: 'Total Orders',
                          value: vendorService.summary!.totalOrders.toString(),
                          icon: Icons.shopping_cart,
                          color: Colors.blue,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _SummaryCard(
                          title: 'Revenue',
                          value: _formatNaira(vendorService.summary!.totalRevenue),
                          icon: Icons.payments,
                          color: Colors.green,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _SummaryCard(
                          title: 'Pending',
                          value: vendorService.summary!.pendingOrders.toString(),
                          icon: Icons.pending_actions,
                          color: Colors.orange,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _SummaryCard(
                          title: 'Completed Today',
                          value: vendorService.summary!.completedToday.toString(),
                          icon: Icons.check_circle,
                          color: Colors.purple,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                ],

                // Orders section
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Your Orders',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    if (vendorService.isLoading)
                      const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                if (vendorService.orders.isEmpty)
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        'No orders yet. They appear here once LaundryPal assigns them to you.',
                        style: Theme.of(context).textTheme.bodyLarge,
                      ),
                    ),
                  )
                else
                  ...vendorService.orders.map(
                    (order) => _OrderCard(key: ValueKey(order.id), order: order),
                  ),

                if (vendorService.error != null) ...[
                  const SizedBox(height: 16),
                  Card(
                    color: Colors.red[50],
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          Icon(Icons.error, color: Colors.red[700]),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              vendorService.error!,
                              style: TextStyle(color: Colors.red[700]),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _loadData,
        tooltip: 'Refresh',
        child: const Icon(Icons.refresh),
      ),
    );
  }
}

String _formatNaira(double amount) => 'NGN ${amount.toStringAsFixed(2)}';

/// Order statuses the backend accepts, with the labels shown to vendors.
const _statusLabels = {
  'new': 'New',
  'confirmed': 'Confirmed',
  'washing': 'Washing',
  'ready': 'Ready',
  'picked_up': 'Picked up',
  'delivered': 'Delivered',
};

class _SummaryCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;

  const _SummaryCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 32),
            const SizedBox(height: 8),
            Text(title, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 4),
            Text(value, style: Theme.of(context).textTheme.headlineSmall),
          ],
        ),
      ),
    );
  }
}

class _OrderCard extends StatefulWidget {
  final Order order;

  const _OrderCard({super.key, required this.order});

  @override
  State<_OrderCard> createState() => _OrderCardState();
}

class _OrderCardState extends State<_OrderCard> {
  Future<void> _updateStatus(String newStatus) async {
    final vendorService = context.read<VendorService>();
    final success = await vendorService.updateOrderStatus(widget.order.id, newStatus);
    
    if (!mounted) return;
    
    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Order updated')),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(vendorService.error ?? 'Update failed')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'Order #${widget.order.id}',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                _StatusBadge(status: widget.order.status),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '${widget.order.service} · ${_formatNaira(widget.order.totalAmount)}',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 4),
            Text(
              '${widget.order.customer} · ${widget.order.address}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            Text(
              widget.order.pickupWindow,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            if (widget.order.rider != null)
              Text(
                'Rider: ${widget.order.rider}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: _statusLabels.entries.map((entry) {
                final status = entry.key;
                return ChoiceChip(
                  label: Text(entry.value),
                  selected: widget.order.status == status,
                  // Once a rider has the order, they report its progress.
                  onSelected: widget.order.rider == null
                      ? (_) => _updateStatus(status)
                      : null,
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final String status;

  const _StatusBadge({required this.status});

  Color _getColor() {
    switch (status) {
      case 'new': return Colors.orange;
      case 'confirmed': return Colors.blue;
      case 'washing': return Colors.purple;
      case 'ready': return Colors.teal;
      case 'picked_up': return Colors.indigo;
      case 'delivered': return Colors.green;
      default: return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Chip(
      label: Text(_statusLabels[status] ?? status),
      backgroundColor: _getColor().withValues(alpha: 0.2),
      labelStyle: TextStyle(color: _getColor()),
    );
  }
}
