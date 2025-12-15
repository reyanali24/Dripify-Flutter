import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
// Note: We use standard Material Icons (Icons.close) instead of AntDesign
// For a closer match to AntDesign, you would need to add a package like font_awesome_flutter

// --- Data Model for Order ---
class OrderModel {
  final String id;
  final String title;
  final double price; // Unit price
  final int quantity;
  final String imageUrl;
  final String status;
  final String? productId;

  OrderModel.fromFirestore(DocumentSnapshot doc)
      : id = doc.id,
        title = doc['title'] ?? 'N/A',
        price = (doc['price'] is num) ? (doc['price'] as num).toDouble() : 0.0,
        quantity = (doc['quantity'] as num?)?.toInt() ?? 1,
        imageUrl = doc['imageUrl'] ?? 'https://via.placeholder.com/90',
        status = doc['status'] ?? 'unknown',
        productId = doc['productId'];

  double get totalPrice => price * quantity;
}

// --- Constants ---
final Color PRIMARY_GREEN = const Color(0xff00b05b);
final Color CANCEL_RED = const Color(0xFFD9534F);
final Color BLUE_COLOR = const Color(0xFF007AFF);

class BuyerOrderHistoryScreen extends StatefulWidget {
  const BuyerOrderHistoryScreen({super.key});

  @override
  State<BuyerOrderHistoryScreen> createState() => _BuyerOrderHistoryScreenState();
}

class _BuyerOrderHistoryScreenState extends State<BuyerOrderHistoryScreen> {
  // --- State Variables ---
  List<OrderModel> _orders = [];
  bool _isLoading = true;
  bool _isRefreshing = false;
  OrderModel? _confirmingCancel;
  // Use a map to track cancelling state per ID
  Set<String> _cancellingIds = {};

  StreamSubscription? _ordersSubscription;
  final String? _uid = FirebaseAuth.instance.currentUser?.uid;

  // --- Utility Functions ---

  Color _getStatusColor(String status) {
    switch (status) {
      case 'pending': return const Color(0xFFFFCC00);
      case 'confirmed': return const Color(0xFF007AFF);
      case 'dispatched': return PRIMARY_GREEN;
      case 'completed': return const Color(0xFF4CD964);
      case 'cancelled': return CANCEL_RED;
      default: return const Color(0xFFCCCCCC);
    }
  }

  // --- Firebase Methods ---

  void _fetchOrders({bool manualRefresh = false}) {
    if (_uid == null) return;
    setState(() => _isLoading = !manualRefresh);

    final q = FirebaseFirestore.instance.collection('orders').where('buyerId', isEqualTo: _uid).orderBy('createdAt', descending: true);

    _ordersSubscription?.cancel();
    _ordersSubscription = q.snapshots().listen(
          (snapshot) {
        final data = snapshot.docs.map((d) => OrderModel.fromFirestore(d)).toList();
        if (mounted) {
          setState(() {
            _orders = data;
            _isLoading = false;
            _isRefreshing = false;
          });
        }
      },
      onError: (err) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error loading orders: ${err.toString()}')),
          );
          setState(() {
            _isLoading = false;
            _isRefreshing = false;
          });
        }
      },
    );
  }

  Future<void> _onManualRefresh() async {
    setState(() => _isRefreshing = true);
    // Since onSnapshot is active, we just ensure the fetch is triggered,
    // but RefreshIndicator should wait for the stream update.
    return Future.delayed(const Duration(milliseconds: 500)); // Simulate minimum delay
  }

  void _initiateCancel(OrderModel order) {
    if (order.status != 'pending' && order.status != 'confirmed') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Only pending or confirmed orders can be cancelled.')),
      );
      return;
    }
    setState(() {
      _confirmingCancel = order;
    });
    // Show the dialog
    _showCancelConfirmationDialog();
  }

  Future<void> _confirmCancelOrder() async {
    if (_confirmingCancel == null) return;
    final orderId = _confirmingCancel!.id;

    setState(() {
      _cancellingIds.add(orderId);
      _confirmingCancel = null; // Close the modal immediately
    });

    try {
      await FirebaseFirestore.instance.collection('orders').doc(orderId).update({ 'status': 'cancelled' });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Cancel Failed: ${e.toString()}')),
        );
      }
    } finally {
      setState(() {
        _cancellingIds.remove(orderId);
      });
    }
  }

  // --- UI Components ---

  Widget _buildOrderCard(OrderModel order) {
    final isCancelling = _cancellingIds.contains(order.id);

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            offset: const Offset(0, 3),
            blurRadius: 10,
          ),
        ],
      ),
      child: Stack(
        children: [
          // Left Status Bar
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            child: Container(
              width: 6,
              decoration: BoxDecoration(
                color: _getStatusColor(order.status),
                borderRadius: const BorderRadius.horizontal(left: Radius.circular(14)),
              ),
            ),
          ),

          Padding(
            padding: const EdgeInsets.all(8.0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const SizedBox(width: 6), // Offset for status bar

                // Image
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.network(
                    order.imageUrl,
                    width: 90,
                    height: 90,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => Container(
                      width: 90,
                      height: 90,
                      color: const Color(0xFFF0F0F0),
                      child: const Center(child: Text('No Image', style: TextStyle(fontSize: 12))),
                    ),
                  ),
                ),
                const SizedBox(width: 12),

                // Info Section
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        order.title,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          'Qty: ${order.quantity} • \$${order.price.toStringAsFixed(2)}} each',
                          style: const TextStyle(fontSize: 12, color: Color(0xFF555555)),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          'Total: \$${order.totalPrice.toStringAsFixed(2)}',
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          'Status: ${order.status}',
                          style: const TextStyle(fontSize: 12, color: Color(0xFF777777)),
                        ),
                      ),
                    ],
                  ),
                ),

                // Cancel Button (if status allows)
                if (order.status == 'pending' || order.status == 'confirmed')
                  GestureDetector(
                    onTap: () => _initiateCancel(order),
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      margin: const EdgeInsets.only(right: 8),
                      decoration: BoxDecoration(
                        color: isCancelling ? Colors.grey : CANCEL_RED,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: isCancelling
                          ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                          : const Icon(Icons.close, size: 16, color: Colors.white),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showCancelConfirmationDialog() {
    if (_confirmingCancel == null) return;
    final currentOrder = _confirmingCancel!;

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          titlePadding: const EdgeInsets.all(20),
          contentPadding: const EdgeInsets.symmetric(horizontal: 20),
          title: const Text('Cancel Order', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          content: Text(
            'Are you sure you want to cancel "${currentOrder.title}"?',
            style: const TextStyle(fontSize: 14, color: Color(0xFF333333)),
          ),
          actions: [
            TextButton(
              onPressed: () {
                setState(() => _confirmingCancel = null);
                Navigator.of(context).pop();
              },
              child: const Text('No', style: TextStyle(color: Color(0xFF444444), fontWeight: FontWeight.w600)),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.of(context).pop(); // Close dialog first
                _confirmCancelOrder();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: CANCEL_RED,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              child: const Text('Yes, Cancel', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
            ),
          ],
        );
      },
    ).then((_) {
      // Clear confirming state if dialog dismissed externally
      setState(() => _confirmingCancel = null);
    });
  }

  // --- Main Build Method ---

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

  @override
  Widget build(BuildContext context) {
    if (_uid == null) {
      return const Scaffold(
        body: Center(child: Text('Please log in to view your orders.')),
      );
    }

    if (_isLoading && !_isRefreshing) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const CircularProgressIndicator(color: Color(0xFF007AFF)),
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text('Loading orders...', style: TextStyle(color: Colors.grey[700])),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        title: const Text('Order History', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: Colors.black)),
        // Assuming this is a tab screen, we prevent the default back button
        automaticallyImplyLeading: false,
        // 🚩 REMOVED: The 'actions' list is now empty, removing the refresh button.
        actions: const [],
      ),

      body: _orders.isEmpty
          ? const Center(child: Text('No orders found.'))
          : RefreshIndicator(
        onRefresh: _onManualRefresh,
        child: ListView.builder(
          padding: const EdgeInsets.only(left: 12, right: 12, bottom: 140),
          itemCount: _orders.length,
          itemBuilder: (context, index) {
            return _buildOrderCard(_orders[index]);
          },
        ),
      ),
    );
  }
}