import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart'; // Add intl to pubspec.yaml if not present

class SellerOrdersScreen extends StatefulWidget {
  const SellerOrdersScreen({super.key});

  @override
  State<SellerOrdersScreen> createState() => _SellerOrdersScreenState();
}

class _SellerOrdersScreenState extends State<SellerOrdersScreen> {
  // State
  List<Map<String, dynamic>> _activeOrders = [];
  List<Map<String, dynamic>> _completedOrders = [];
  bool _isLoading = true;
  bool _isRefreshing = false;

  // Track updating IDs to show spinners on buttons
  final Set<String> _updatingIds = {};

  StreamSubscription? _ordersSubscription;

  @override
  void initState() {
    super.initState();
    _fetchOrders();
  }

  @override
  void dispose() {
    _ordersSubscription?.cancel();
    super.dispose();
  }

  // --- Logic ---

  void _partitionOrders(List<Map<String, dynamic>> all) {
    final active = all.where((o) => o['status'] != 'completed' && o['status'] != 'cancelled').toList();
    final completed = all.where((o) => o['status'] == 'completed' || o['status'] == 'cancelled').toList();

    if (mounted) {
      setState(() {
        _activeOrders = active;
        _completedOrders = completed;
      });
    }
  }

  void _fetchOrders() {
    final sellerId = FirebaseAuth.instance.currentUser?.uid;
    if (sellerId == null) {
      setState(() => _isLoading = false);
      return;
    }

    setState(() => _isLoading = true);
    final q = FirebaseFirestore.instance
        .collection('orders')
        .where('sellerId', isEqualTo: sellerId)
        .orderBy('createdAt', descending: true);

    _ordersSubscription?.cancel();
    _ordersSubscription = q.snapshots().listen(
          (snapshot) {
        final allOrders = snapshot.docs.map((d) {
          final data = d.data();
          data['id'] = d.id;
          return data;
        }).toList();

        _partitionOrders(allOrders);
        if (mounted) {
          setState(() {
            _isLoading = false;
            _isRefreshing = false;
          });
        }
      },
      onError: (err) {
        debugPrint('Sync error: $err');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $err')));
          setState(() {
            _isLoading = false;
            _isRefreshing = false;
          });
        }
      },
    );
  }

  Future<void> _updateStatus(String orderId, String newStatus) async {
    setState(() => _updatingIds.add(orderId));
    try {
      await FirebaseFirestore.instance.collection('orders').doc(orderId).update({'status': newStatus});
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed to update: $e')));
      }
    } finally {
      if (mounted) {
        setState(() => _updatingIds.remove(orderId));
      }
    }
  }

  Future<void> _onRefresh() async {
    setState(() => _isRefreshing = true);
    // Re-subscribing acts as a refresh for streams
    _fetchOrders();
  }

  // --- Helper Widgets ---

  String _formatDate(Timestamp? ts) {
    if (ts == null) return '';
    final dt = ts.toDate();
    return DateFormat('MMM d, h:mm a').format(dt);
  }

  Widget _buildStatusBadge(String status) {
    Color bg;
    Color text;
    String label;

    switch (status) {
      case 'pending':
        label = 'Pending';
        bg = const Color(0xfffff4e5);
        text = const Color(0xffa66300);
        break;
      case 'confirmed':
        label = 'Dispatched';
        bg = const Color(0xffd1ecf1);
        text = const Color(0xff0c5460);
        break;
      case 'completed':
        label = 'Completed';
        bg = const Color(0xffd4edda);
        text = const Color(0xff155724);
        break;
      case 'cancelled':
        label = 'Cancelled';
        bg = const Color(0xfff8d7da);
        text = const Color(0xff721c24);
        break;
      default:
        label = status;
        bg = const Color(0xffeeeeee);
        text = const Color(0xff444444);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        label,
        style: TextStyle(color: text, fontSize: 12, fontWeight: FontWeight.w600),
      ),
    );
  }

  // --- Main Order Card Component ---
  Widget _buildOrderCard(Map<String, dynamic> order) {
    final quantity = order['quantity'] ?? 1;
    final price = (order['price'] is int) ? (order['price'] as int).toDouble() : (order['price'] ?? 0.0);
    final total = price * quantity;
    final isUpdating = _updatingIds.contains(order['id']);

    return _OrderCardInternal(
      order: order,
      quantity: quantity,
      total: total,
      isUpdating: isUpdating,
      formatDate: _formatDate,
      statusBadge: _buildStatusBadge,
      onUpdate: _updateStatus,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading && !_isRefreshing) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (_activeOrders.isEmpty && _completedOrders.isEmpty) {
      return Scaffold(
        backgroundColor: Colors.white,
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text("You have no orders yet.", style: TextStyle(fontSize: 16)),
              const SizedBox(height: 10),
              ElevatedButton(
                onPressed: _onRefresh,
                child: const Text("Refresh"),
              )
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('Order Management', style: TextStyle(color: Colors.black, fontWeight: FontWeight.w700)),
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Color(0xff007aff)),
            onPressed: _isRefreshing ? null : _onRefresh,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _onRefresh,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 32),
          children: [
            // Active Section
            if (_activeOrders.isNotEmpty) ...[
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: Text('📦 Active Orders', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
              ),
              ..._activeOrders.map((o) => _buildOrderCard(o)),
            ] else
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('📦 Active Orders', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                    Text('No active orders.', style: TextStyle(color: Colors.grey, fontSize: 14)),
                  ],
                ),
              ),

            const SizedBox(height: 16),

            // Completed Section
            if (_completedOrders.isNotEmpty) ...[
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: Text('✅ Completed / Cancelled', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
              ),
              ..._completedOrders.map((o) => _buildOrderCard(o)),
            ] else
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('✅ Completed / Cancelled', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                    Text('No past orders.', style: TextStyle(color: Colors.grey, fontSize: 14)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// --- Internal Widget to Handle Address Fetching ---
class _OrderCardInternal extends StatefulWidget {
  final Map<String, dynamic> order;
  final int quantity;
  final double total;
  final bool isUpdating;
  final String Function(Timestamp?) formatDate;
  final Widget Function(String) statusBadge;
  final Function(String, String) onUpdate;

  const _OrderCardInternal({
    required this.order,
    required this.quantity,
    required this.total,
    required this.isUpdating,
    required this.formatDate,
    required this.statusBadge,
    required this.onUpdate,
  });

  @override
  State<_OrderCardInternal> createState() => _OrderCardInternalState();
}

class _OrderCardInternalState extends State<_OrderCardInternal> {
  String? _buyerAddress;

  @override
  void initState() {
    super.initState();
    _fetchBuyerAddress();
  }

  Future<void> _fetchBuyerAddress() async {
    final buyerId = widget.order['buyerId'];
    if (buyerId == null) {
      if (mounted) setState(() => _buyerAddress = 'No buyer info.');
      return;
    }

    try {
      final snap = await FirebaseFirestore.instance.collection('users').doc(buyerId).get();
      if (mounted) {
        if (snap.exists) {
          final data = snap.data();
          setState(() => _buyerAddress = data?['address'] ?? 'No address found.');
        } else {
          setState(() => _buyerAddress = 'No address found.');
        }
      }
    } catch (e) {
      if (mounted) setState(() => _buyerAddress = 'Error fetching address.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final order = widget.order;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Image
              Container(
                width: 70,
                height: 70,
                decoration: BoxDecoration(
                  color: const Color(0xfff0f3f9),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: order['imageUrl'] != null
                      ? Image.network(
                    order['imageUrl'],
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => const Icon(Icons.image, color: Colors.grey),
                  )
                      : const Icon(Icons.image, color: Colors.grey),
                ),
              ),
              const SizedBox(width: 12),

              // Body
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Text(
                            order['title'] ?? 'Product',
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Text(
                          widget.formatDate(order['createdAt']),
                          style: const TextStyle(fontSize: 12, color: Color(0xff666666)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Text('Qty: ${widget.quantity}', style: const TextStyle(fontSize: 13, color: Color(0xff444444))),
                        const SizedBox(width: 12),
                        Text('Total: \$${widget.total.toStringAsFixed(2)}', style: const TextStyle(fontSize: 13, color: Color(0xff444444))),
                      ],
                    ),

                    const SizedBox(height: 8),
                    // Address Loading / Display
                    if (_buyerAddress == null)
                      const SizedBox(
                        height: 15, width: 15,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    else
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Shipping to:', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xff444444))),
                          Text(_buyerAddress!, style: const TextStyle(fontSize: 13, color: Color(0xff333333))),
                        ],
                      ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // Status & ID
          Row(
            children: [
              widget.statusBadge(order['status'] ?? 'unknown'),
              const SizedBox(width: 8),
              Text(
                'ID: ${(order['id'] as String).substring(0, 6)}',
                style: const TextStyle(fontSize: 11, color: Color(0xff666666)),
              ),
            ],
          ),

          // Actions
          if (order['status'] == 'pending') ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: widget.isUpdating ? null : () => widget.onUpdate(order['id'], 'confirmed'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xff00b05b),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                child: Text(
                  widget.isUpdating ? 'Updating...' : 'Mark as Dispatched',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ] else if (order['status'] == 'confirmed') ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: widget.isUpdating ? null : () => widget.onUpdate(order['id'], 'completed'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xff00b05b),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                child: Text(
                  widget.isUpdating ? 'Updating...' : 'Mark as Completed',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}