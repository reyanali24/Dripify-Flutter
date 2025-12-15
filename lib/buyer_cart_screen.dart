// buyer_cart_screen.dart
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'cart_models.dart';
import 'cart_item_card.dart';

// --- Global Constants (FIXED CONST ERRORS) ---
// FIX: Changed Map to final/non-const due to Promo class not being const
final Map<String, Promo> PROMOS = {
  'JINGULALA': Promo(code: 'JINGULALA', type: 'percent', amount: 40), // 40% off
};
const double DELIVERY_FEE = 5.0;
// FIX: Changed const Color to final Color to resolve const initialization error
final Color PRIMARY_COLOR = const Color(0xFF00B05B);

class BuyerCartScreen extends StatefulWidget {
  const BuyerCartScreen({super.key});

  @override
  State<BuyerCartScreen> createState() => _BuyerCartScreenState();
}

class _BuyerCartScreenState extends State<BuyerCartScreen> {
  // --- State Variables ---
  List<CartItemModel> _cartItems = [];
  bool _isLoading = true;
  bool _isRefreshing = false;
  String _promoInput = '';
  Promo? _appliedPromo;
  bool _isPlacingOrder = false;
  String? _userAddress;
  bool _isConfirmingCheckout = false;
  String? _errorMessage;
  final TextEditingController _promoController = TextEditingController();

  StreamSubscription? _cartSubscription;
  final String? _uid = FirebaseAuth.instance.currentUser?.uid;

  // --- Utility Functions ---

  double _computeSubtotal() {
    return _cartItems.fold(
        0.0,
            (sum, item) =>
        sum + (item.price * item.quantity));
  }

  void _applyPromoCode() {
    final code = _promoInput.trim().toUpperCase();
    if (code.isEmpty) return;

    if (PROMOS.containsKey(code)) {
      setState(() {
        _appliedPromo = PROMOS[code];
        _errorMessage = null;
      });
    } else {
      setState(() {
        _errorMessage = 'Invalid promo: That promo code is not recognized.';
      });
    }
  }

  void _clearPromo() {
    setState(() {
      _appliedPromo = null;
      _promoInput = '';
      _promoController.clear();
    });
  }

  // --- Firebase Methods ---

  void _listenToCart() {
    if (_uid == null) return;
    setState(() => _isLoading = true);

    final cartRef = FirebaseFirestore.instance.collection('users').doc(_uid).collection('cart');

    _cartSubscription?.cancel();
    _cartSubscription = cartRef.snapshots().listen(
          (snapshot) {
        final items = snapshot.docs.map((d) => CartItemModel.fromFirestore(d)).toList();
        if (mounted) {
          setState(() {
            _cartItems = items;
            _isLoading = false;
            _isRefreshing = false;
            _errorMessage = null;
          });
        }
      },
      onError: (err) {
        if (mounted) {
          setState(() {
            _errorMessage = 'Error syncing cart: ${err.toString()}';
            _isLoading = false;
            _isRefreshing = false;
          });
        }
      },
    );
  }

  Future<void> _onRefresh() async {
    if (_uid == null) return;
    setState(() => _isRefreshing = true);

    final cartRef = FirebaseFirestore.instance.collection('users').doc(_uid).collection('cart');
    try {
      final snap = await cartRef.get();
      final items = snap.docs.map((d) => CartItemModel.fromFirestore(d)).toList();
      if (mounted) {
        setState(() {
          _cartItems = items;
          _errorMessage = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Refresh failed: ${e.toString()}';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isRefreshing = false);
      }
    }
  }

  Future<void> _handleRemove(CartItemModel item) async {
    try {
      await FirebaseFirestore.instance.collection('users').doc(_uid).collection('cart').doc(item.id).delete();
    } catch (e) {
      if (mounted) {
        setState(() => _errorMessage = 'Remove failed: ${e.toString()}');
      }
    }
  }

  Future<void> _changeQuantity(CartItemModel item, int newQty) async {
    if (newQty < 1) return;
    try {
      await FirebaseFirestore.instance.collection('users').doc(_uid).collection('cart').doc(item.id).update({
        'quantity': newQty,
      });
    } catch (e) {
      if (mounted) {
        setState(() => _errorMessage = 'Update failed: ${e.toString()}');
      }
    }
  }

  Future<void> _fetchUserAddress() async {
    if (_uid == null) return;
    try {
      final userRef = FirebaseFirestore.instance.collection('users').doc(_uid);
      final snap = await userRef.get();
      if (snap.exists) {
        final data = snap.data();
        _userAddress = data?['address'] ?? 'No address found.';
      } else {
        _userAddress = 'No address found.';
      }
    } catch (e) {
      _errorMessage = 'Error: Could not load address.';
    }
  }

  Future<void> _handleCheckout() async {
    if (_uid == null || _cartItems.isEmpty) return;

    setState(() => _isPlacingOrder = true);
    try {
      final batch = FirebaseFirestore.instance.batch();
      final ordersCollection = FirebaseFirestore.instance.collection('orders');

      for (final ci in _cartItems) {
        final newOrderRef = ordersCollection.doc();
        batch.set(newOrderRef, {
          'buyerId': _uid,
          'sellerId': ci.sellerId,
          'productId': ci.productId,
          'price': ci.price,
          'title': ci.title,
          'imageUrl': ci.imageUrl,
          'createdAt': FieldValue.serverTimestamp(),
          'status': 'pending',
          'quantity': ci.quantity,
          // Add address details here if you want to store it with the order
          'shippingAddress': _userAddress,
        });

        final cartRef = FirebaseFirestore.instance.collection('users').doc(_uid).collection('cart').doc(ci.id);
        batch.delete(cartRef);
      }

      await batch.commit();
      if (mounted) {
        setState(() {
          _errorMessage = 'Success: Order placed!';
        });
        // Navigate away or show success dialogue
        // Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _errorMessage = 'Checkout failed: ${e.toString()}');
      }
    } finally {
      if (mounted) {
        setState(() => _isPlacingOrder = false);
      }
    }
  }

  // --- Lifecycle ---
  @override
  void initState() {
    super.initState();
    _listenToCart();
  }

  @override
  void dispose() {
    _cartSubscription?.cancel();
    _promoController.dispose();
    super.dispose();
  }

  // --- Build Methods ---

  @override
  Widget build(BuildContext context) {
    if (_uid == null) {
      return const Scaffold(
        body: Center(child: Text('Please log in to view your cart.')),
      );
    }

    if (_isLoading && !_isRefreshing) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(color: PRIMARY_COLOR),
              const Padding(padding: EdgeInsets.only(top: 8.0), child: Text('Loading cart...')),
            ],
          ),
        ),
      );
    }

    // --- Calculations ---
    final subtotal = _computeSubtotal();
    final discountAmount = _appliedPromo == null
        ? 0.0
        : _appliedPromo!.type == 'percent'
        ? (subtotal * _appliedPromo!.amount) / 100
        : _appliedPromo!.type == 'fixed'
        ? _appliedPromo!.amount
        : 0.0;
    final afterDiscount = subtotal - discountAmount;
    final finalTotal = afterDiscount + DELIVERY_FEE;
    final bool isCartEmpty = _cartItems.isEmpty;

    return Scaffold(
      backgroundColor: Colors.white,
      resizeToAvoidBottomInset: true,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        title: const Text('My Cart', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 20)),

        // 🚩 FIX: Removed the leading widget to remove the back button
        automaticallyImplyLeading: false,

        actions: [
          TextButton(
            onPressed: _isRefreshing ? null : _onRefresh,
            child: Text(
              _isRefreshing ? 'Refreshing...' : 'Refresh',
              style: TextStyle(color: PRIMARY_COLOR, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),

      body: Stack(
        children: [
          // Main Content (Cart List or Empty State)
          isCartEmpty
              ? _buildEmptyState(context)
              : ListView.builder(
            padding: const EdgeInsets.only(bottom: 250), // Reserve space for the checkout container
            itemCount: _cartItems.length,
            itemBuilder: (context, index) {
              return CartItemCard(
                item: _cartItems[index],
                onRemove: _handleRemove,
                onChangeQty: _changeQuantity,
              );
            },
          ),

          // Checkout Summary and Button (Fixed at the bottom)
          if (!isCartEmpty) _buildCheckoutContainer(finalTotal, subtotal, discountAmount),

          // Checkout Confirmation Modal
          if (_isConfirmingCheckout) _buildConfirmationModal(finalTotal),
        ],
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text('Your cart is empty.', style: TextStyle(fontSize: 16)), // Removed non-existent style property
          ElevatedButton(
            onPressed: () {
              // Assuming 'home' is the route for browsing products
              Navigator.of(context).pop();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: PRIMARY_COLOR,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: const Text('Browse Products', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }

  Widget _buildCheckoutContainer(double finalTotal, double subtotal, double discountAmount) {
    return Positioned(
      bottom: 0,
      left: 0,
      right: 0,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Color(0xFFECECEC), width: 1)),
        ),
        child: Column(
          children: [
            if (_errorMessage != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                // FIX: Used the 'textAlign' property directly on the Text widget
                child: Text(_errorMessage!, style: const TextStyle(color: Colors.red), textAlign: TextAlign.center),
              ),

            // Promo Code Section
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _promoController,
                    onChanged: (text) => _promoInput = text,
                    decoration: InputDecoration(
                      hintText: "Promo code",
                      hintStyle: const TextStyle(color: Colors.grey),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(color: Color(0xFFD1D1D6)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(color: Color(0xFFD1D1D6)),
                      ),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    ),
                    textCapitalization: TextCapitalization.characters,
                    readOnly: _appliedPromo != null,
                    style: const TextStyle(color: Colors.black, fontSize: 14),
                  ),
                ),
                const SizedBox(width: 8),

                _appliedPromo != null
                    ? Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE6F7EC),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      const Text(
                        'Promocode applied ✓',
                        style: TextStyle(color: Color(0xFF007A00), fontWeight: FontWeight.w600, fontSize: 12),
                      ),
                      GestureDetector(
                        onTap: _clearPromo,
                        // FIX: Use standard Icons.close
                        child: const Padding(
                          padding: EdgeInsets.only(left: 6),
                          child: Icon(Icons.close, size: 14, color: Colors.black),
                        ),
                      ),
                    ],
                  ),
                )
                    : ElevatedButton(
                  onPressed: _applyPromoCode,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: PRIMARY_COLOR,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    minimumSize: Size.zero, // Allow button to shrink
                  ),
                  child: const Text('Apply', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // Summary Box
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.03),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                children: [
                  _buildSummaryRow('Subtotal', formatMoney(subtotal)),
                  _buildSummaryRow('Delivery Fee', formatMoney(DELIVERY_FEE)),
                  if (_appliedPromo != null)
                    _buildSummaryRow(
                      'Discount (${_appliedPromo!.code})',
                      '-${formatMoney(discountAmount)}',
                      valueColor: const Color(0xFF007A00),
                    ),
                  Padding(
                    padding: const EdgeInsets.only(top: 6.0),
                    child: Container(height: 1, color: const Color(0xFFEEEEEE)),
                  ),
                  _buildSummaryRow('Checkout for', formatMoney(finalTotal), isTotal: true),
                ],
              ),
            ),
            const SizedBox(height: 4),

            // Checkout Button
            ElevatedButton(
              onPressed: _isPlacingOrder
                  ? null
                  : () async {
                await _fetchUserAddress();
                setState(() => _isConfirmingCheckout = true);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: PRIMARY_COLOR,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                minimumSize: const Size(double.infinity, 50),
              ),
              child: Text(
                _isPlacingOrder ? 'Processing...' : 'Checkout for ${formatMoney(finalTotal)}',
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryRow(String label, String value, {Color? valueColor, bool isTotal = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: isTotal ? 18 : 14,
              color: isTotal ? Colors.black : const Color(0xFF555555),
              fontWeight: isTotal ? FontWeight.w700 : FontWeight.normal,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: isTotal ? 18 : 14,
              fontWeight: isTotal ? FontWeight.w700 : FontWeight.w600,
              color: valueColor ?? Colors.black,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildConfirmationModal(double finalTotal) {
    return Material(
      // FIX: Replace deprecated withOpacity with a specific hex value
      color: const Color(0x66000000),
      child: Center(
        child: Container(
          width: MediaQuery.of(context).size.width * 0.85,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Confirm Address', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                  GestureDetector(
                    onTap: () => setState(() => _isConfirmingCheckout = false),
                    // FIX: Use standard Icons.close
                    child: const Icon(Icons.close, size: 20),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              // FIX: Removed non-existent named parameter marginBottom
              const Text('Shipping to:', style: TextStyle(fontSize: 14)),
              Text(
                _userAddress ?? 'No address found.',
                // FIX: Removed non-existent named parameter marginBottom
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Color(0xFF333333)),
              ),
              const SizedBox(height: 16), // Added replacement spacing
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => setState(() => _isConfirmingCheckout = false),
                    style: TextButton.styleFrom(
                      backgroundColor: const Color(0xFFCCCCCC),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    child: const Text('Cancel', style: TextStyle(fontWeight: FontWeight.w600, color: Colors.black)),
                  ),
                  const SizedBox(width: 10),
                  ElevatedButton(
                    onPressed: () async {
                      setState(() => _isConfirmingCheckout = false);
                      await _handleCheckout();
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: PRIMARY_COLOR,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    child: const Text('Confirm', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}