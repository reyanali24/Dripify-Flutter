// product_details_screen.dart
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

// Assuming you have defined the following named routes in your MaterialApp:
// '/Comments' maps to CommentsScreen
// '/ChatScreen' maps to ChatScreen
// '/Cart' maps to BuyerCartScreen

class ProductDetailsScreen extends StatefulWidget {
  final String productId;

  const ProductDetailsScreen({Key? key, required this.productId})
      : super(key: key);

  @override
  State<ProductDetailsScreen> createState() => _ProductDetailsScreenState();
}

class _ProductDetailsScreenState extends State<ProductDetailsScreen> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  Map<String, dynamic>? product;
  Map<String, dynamic>? seller;
  Map<String, dynamic>? latestComment;
  Map<String, dynamic>? activeOrder;

  bool loading = true;
  bool placingOrder = false;
  bool addingToCart = false;
  bool cancellingOrder = false;

  int quantity = 1;
  String? userAddress;
  String? errorMessage;

  StreamSubscription<QuerySnapshot>? commentsSub;

  @override
  void initState() {
    super.initState();
    _initAll();
  }

  @override
  void dispose() {
    commentsSub?.cancel();
    super.dispose();
  }

  Future<void> _initAll() async {
    await _fetchProductAndSeller();
    await _fetchUserAddress();
    await _fetchActiveOrder();
    _subscribeLatestComment();
    if (mounted) setState(() => loading = false);
  }

  String formatMoney(num? n) {
    final v = (n ?? 0).toDouble();
    return '\$${v.toStringAsFixed(2)}';
  }

  Future<void> _fetchProductAndSeller() async {
    try {
      final prodRef = _firestore.collection('products').doc(widget.productId);
      final prodSnap = await prodRef.get();
      if (!prodSnap.exists) {
        setState(() => product = null);
        return;
      }
      final data = prodSnap.data()!;
      product = {'id': prodSnap.id, ...data};

      final sellerId = data['sellerId'] as String?;
      if (sellerId != null && sellerId.isNotEmpty) {
        final sellerRef = _firestore.collection('users').doc(sellerId);
        final sellerSnap = await sellerRef.get();
        if (sellerSnap.exists) {
          seller = {'id': sellerSnap.id, ...?sellerSnap.data()};
        }
      }
    } catch (e, st) {
      debugPrint('Error fetching product/seller: $e\n$st');
      if (mounted) setState(() => errorMessage = 'Error: ${e.toString()}');
    }
  }

  Future<void> _fetchUserAddress() async {
    final user = _auth.currentUser;
    if (user == null) return;
    try {
      final userSnap = await _firestore.collection('users').doc(user.uid).get();
      if (userSnap.exists) {
        final data = userSnap.data();
        if (mounted) setState(() => userAddress = (data?['address'] ?? 'No address saved').toString());
      }
    } catch (e) {
      debugPrint('Failed to fetch user address: $e');
    }
  }

  Future<void> _fetchActiveOrder() async {
    final user = _auth.currentUser;
    if (user == null || widget.productId.isEmpty) return;

    try {
      // where IN: statuses pending or confirmed
      final q = _firestore
          .collection('orders')
          .where('buyerId', isEqualTo: user.uid)
          .where('productId', isEqualTo: widget.productId)
          .where('status', whereIn: ['pending', 'confirmed']).limit(1);

      final snap = await q.get();
      if (snap.docs.isNotEmpty) {
        final d = snap.docs.first;
        if (mounted) setState(() => activeOrder = {'id': d.id, ...d.data()});
      } else {
        if (mounted) setState(() => activeOrder = null);
      }
    } catch (e) {
      debugPrint('Failed to fetch active order: $e');
    }
  }

  void _subscribeLatestComment() {
    final commentsRef = _firestore.collection('products').doc(widget.productId).collection('comments');
    final q = commentsRef.orderBy('createdAt', descending: true).limit(1);
    commentsSub = q.snapshots().listen((snap) {
      if (snap.docs.isNotEmpty) {
        final doc = snap.docs.first.data();
        if (mounted) setState(() => latestComment = doc);
      } else {
        if (mounted) setState(() => latestComment = null);
      }
    }, onError: (e) {
      debugPrint('Comments subscription error: $e');
    });
  }

  void adjustQuantity(int delta) {
    setState(() => quantity = (quantity + delta) < 1 ? 1 : quantity + delta);
  }

  Future<void> handlePlaceOrder() async {
    final user = _auth.currentUser;
    if (user == null || product == null) return;

    final productStock = (product!['stock'] ?? 0) as int;
    final productPrice = product!['price'] ?? 0;

    if (quantity <= 0) {
      setState(() => errorMessage = 'Invalid Quantity: Quantity must be at least 1.');
      return;
    }
    if (productStock < quantity) {
      setState(() => errorMessage = 'Insufficient Stock: Only $productStock available.');
      return;
    }

    setState(() {
      placingOrder = true;
      errorMessage = null;
    });

    try {
      // Check cancelled orders to revive
      final cancelledQuery = await _firestore
          .collection('orders')
          .where('buyerId', isEqualTo: user.uid)
          .where('productId', isEqualTo: product!['id'])
          .where('status', isEqualTo: 'cancelled')
          .limit(1)
          .get();

      if (cancelledQuery.docs.isNotEmpty) {
        final docId = cancelledQuery.docs.first.id;
        await _firestore.collection('orders').doc(docId).update({
          'status': 'pending',
          'createdAt': FieldValue.serverTimestamp(),
          'quantity': quantity,
          'price': productPrice,
          'title': product!['title'],
          'imageUrl': product!['imageUrl'],
        });
      } else {
        final order = {
          'buyerId': user.uid,
          'sellerId': product!['sellerId'],
          'productId': product!['id'],
          'price': productPrice,
          'title': product!['title'],
          'imageUrl': product!['imageUrl'],
          'createdAt': FieldValue.serverTimestamp(),
          'status': 'pending',
          'quantity': quantity,
        };
        await _firestore.collection('orders').add(order);
      }

      await _fetchActiveOrder();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Order placed (or revived) successfully')),
        );
      }
    } catch (e) {
      debugPrint('Place order error: $e');
      if (mounted) {
        showDialog(
          context: context,
          builder: (_) => AlertDialog(title: const Text('Error'), content: Text(e.toString())),
        );
      }
    } finally {
      if (mounted) setState(() => placingOrder = false);
    }
  }

  Future<void> handleCancelOrder() async {
    if (activeOrder == null) return;
    setState(() => cancellingOrder = true);
    try {
      await _firestore.collection('orders').doc(activeOrder!['id']).update({
        'status': 'cancelled',
        'updatedAt': FieldValue.serverTimestamp(),
      });
      if (mounted) setState(() => activeOrder = null);
      if (mounted) Navigator.of(context).pop(); // close dialog if open
    } catch (e) {
      debugPrint('Cancel order error: $e');
      if (mounted) setState(() => errorMessage = 'Failed to cancel order.');
    } finally {
      if (mounted) setState(() => cancellingOrder = false);
    }
  }

  Future<void> handleAddToCart() async {
    final user = _auth.currentUser;
    if (user == null || product == null) return;

    final productStock = (product!['stock'] ?? 0) as int;

    if (quantity <= 0) {
      setState(() => errorMessage = 'Invalid Quantity: Quantity must be at least 1.');
      return;
    }
    if (productStock < quantity) {
      setState(() => errorMessage = 'Insufficient Stock: Only $productStock available.');
      return;
    }

    setState(() {
      addingToCart = true;
      errorMessage = null;
    });

    try {
      final cartRef = _firestore.collection('users').doc(user.uid).collection('cart');
      final existing = await cartRef.where('productId', isEqualTo: product!['id']).limit(1).get();
      if (existing.docs.isNotEmpty) {
        final docSnap = existing.docs.first;
        final existingData = docSnap.data();
        final existingQty = (existingData['quantity'] ?? 0) as int;
        final newQty = existingQty + quantity;
        if (productStock < newQty) {
          setState(() => errorMessage = 'Insufficient Stock: Cannot add more than $productStock total.');
        } else {
          await cartRef.doc(docSnap.id).update({
            'quantity': newQty,
            'updatedAt': FieldValue.serverTimestamp(),
          });
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Cart updated: quantity increased')),
          );
        }
      } else {
        final cartItem = {
          'productId': product!['id'],
          'title': product!['title'],
          'imageUrl': product!['imageUrl'],
          'price': product!['price'],
          'sellerId': product!['sellerId'],
          'quantity': quantity,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        };
        await cartRef.add(cartItem);
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Added to Cart successfully')),
        );
      }
    } catch (e) {
      debugPrint('Add to cart error: $e');
      if (mounted) setState(() => errorMessage = 'Error: ${e.toString()}');
    } finally {
      if (mounted) setState(() => addingToCart = false);
    }
  }

  void handleContactSeller() {
    final user = _auth.currentUser;
    // Check if both user is logged in AND seller ID exists before navigating
    if (user != null && product != null && product!['sellerId'] != null) {
      // Navigate to chat screen
      Navigator.of(context).pushNamed(
        '/ChatScreen', // Use the defined named route
        arguments: {
          'senderId': user.uid,
          'receiverId': product!['sellerId'],
        },
      );
    } else {
      setState(() => errorMessage = 'Cannot start chat. Missing user ID or seller ID.');
    }
  }

  Future<void> _showCancelConfirm() async {
    if (activeOrder == null) return;
    await showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Cancel Order'),
        content: Text('Are you sure you want to cancel "${activeOrder!['title']}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('No'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: cancellingOrder ? null : () async {
              await handleCancelOrder();
              if (mounted) Navigator.of(context).pop();
            },
            child: Text(cancellingOrder ? 'Cancelling...' : 'Yes, Cancel'),
          ),
        ],
      ),
    );
  }

  Future<void> _showPurchaseConfirm() async {
    await _fetchUserAddress(); // refresh before showing
    await showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Confirm Purchase'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Confirm your shipping address:'),
            const SizedBox(height: 8),
            Text(userAddress ?? 'No address found.', style: const TextStyle(fontWeight: FontWeight.w600)),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF00B05B)),
            onPressed: placingOrder ? null : () async {
              Navigator.of(context).pop();
              await handlePlaceOrder();
            },
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
  }

  // 🚩 Comment Navigation Helper
  void _navigateToComments() {
    Navigator.of(context).pushNamed(
        '/Comments', // Use the defined named route
        arguments: {
          'productId': widget.productId
        }
    );
  }


  @override
  Widget build(BuildContext context) {
    final inStock = product != null && (product!['isActive'] == true) && ((product!['stock'] ?? 0) as int) > 0;
    final hasActiveOrder = activeOrder != null;

    return Scaffold(
      backgroundColor: const Color(0xFFF9F9F9),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.black,
        automaticallyImplyLeading: true,
      ),
      body: loading
          ? const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [CircularProgressIndicator(), SizedBox(height: 8), Text('Loading product...')],
        ),
      )
          : product == null
          ? const Center(child: Text('Product not found.'))
          : SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 120),
          child: Column(
            // Aligning all children to the center of the screen
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Image
              Container(
                margin: const EdgeInsets.only(top: 12, bottom: 16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 10)],
                ),
                clipBehavior: Clip.antiAlias,
                child: Image.network(
                  product!['imageUrl'] ?? '',
                  height: 260,
                  width: double.infinity, // Keep width wide
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    height: 260,
                    color: Colors.grey.shade200,
                    alignment: Alignment.center,
                    child: const Icon(Icons.image_not_supported, size: 48),
                  ),
                ),
              ),

              // Wrap Title and Category in an alignment widget to respect center alignment
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Text(product!['title'] ?? '', textAlign: TextAlign.center, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text('${product!['category'] ?? ''} / ${product!['subCategory'] ?? ''}', textAlign: TextAlign.center, style: const TextStyle(color: Colors.grey)),
                  ],
                ),
              ),

              const SizedBox(height: 12),
              // Price and Stock row needs to be centered
              SizedBox(
                width: double.infinity, // Allow Row to take full width
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center, // Center the contents of the Row
                  children: [
                    Text(formatMoney(product!['price']), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                    const SizedBox(width: 16), // Separator
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: inStock ? const Color(0xFFE6F7EC) : const Color(0xFFFFE9E9),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(inStock ? 'In Stock' : 'Out of Stock', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: Color(0xFF007A00))),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Text('${(product!['stock'] ?? 0).toString()} available', style: const TextStyle(color: Colors.grey)),

              const SizedBox(height: 12),
              // Description card - must still stretch/align content left for readability
              _buildCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Description', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  Text(product!['description'] ?? 'No description provided.', style: const TextStyle(fontSize: 14, height: 1.4)),
                ]),
              ),

              // Seller card - must still stretch/align content left for readability
              _buildCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Seller', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  InkWell(
                    onTap: () {
                      showDialog(
                        context: context,
                        builder: (_) => AlertDialog(title: const Text('Seller'), content: Text(seller?['name']?.toString() ?? product!['sellerName']?.toString() ?? 'Unknown'), actions: [
                          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('OK'))
                        ]),
                      );
                    },
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 22,
                          backgroundColor: Colors.blue,
                          child: Text(
                            (seller != null && (seller!['name'] ?? '').toString().isNotEmpty)
                                ? seller!['name'][0].toString().toUpperCase()
                                : '?',
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(seller?['name'] ?? product!['sellerName'] ?? 'Unknown', style: const TextStyle(fontWeight: FontWeight.w600)),
                            const SizedBox(height: 2),
                            const Text('Seller', style: TextStyle(fontSize: 12, color: Colors.grey)),
                          ]),
                        ),
                        TextButton(onPressed: handleContactSeller, child: const Text('Contact'))
                      ],
                    ),
                  ),
                ]),
              ),

              // Latest comment - must still stretch/align content left for readability
              _buildCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Latest Comment', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  if (latestComment != null) ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: Colors.grey.shade200, borderRadius: BorderRadius.circular(10)),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(latestComment!['userName'] ?? '', style: const TextStyle(fontWeight: FontWeight.w700)),
                        const SizedBox(height: 6),
                        Text(latestComment!['text'] ?? '', maxLines: 2, overflow: TextOverflow.ellipsis),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: _navigateToComments,
                            child: const Text('View all / Add comment'),
                          ),
                        ),
                      ]),
                    ),
                  ] else ...[
                    const Text('No comments yet.'),
                    TextButton(onPressed: _navigateToComments, child: const Text('Be the first to comment')),
                  ]
                ]),
              ),

              // Quantity selector
              _buildCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Quantity', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      ElevatedButton(
                        onPressed: quantity <= 1 ? null : () => adjustQuantity(-1),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8), side: const BorderSide(color: Color(0xFFD1D1D6))),
                          padding: const EdgeInsets.all(8),
                        ),
                        child: const Icon(Icons.remove, color: Colors.black),
                      ),
                      Text(quantity.toString(), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                      ElevatedButton(
                        onPressed: () => adjustQuantity(1),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8), side: const BorderSide(color: Color(0xFFD1D1D6))),
                          padding: const EdgeInsets.all(8),
                        ),
                        child: const Icon(Icons.add, color: Colors.black),
                      ),
                      Text('Subtotal: ${formatMoney((product!['price'] ?? 0) * quantity)}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                    ],
                  ),
                ]),
              ),

              // Actions - need to be wrapped to align to center
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 8),
                    if (hasActiveOrder) ...[
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(backgroundColor: Colors.red, padding: const EdgeInsets.symmetric(vertical: 16), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                        onPressed: _showCancelConfirm,
                        child: Text('Cancel Order', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                      ),
                    ] else ...[
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF00B05B), padding: const EdgeInsets.symmetric(vertical: 16), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                        onPressed: (!inStock || placingOrder) ? null : () async {
                          await _fetchUserAddress();
                          await _showPurchaseConfirm();
                        },
                        child: Text(
                            placingOrder ? 'Placing Order...' : 'Buy Now for ${formatMoney((product!['price'] ?? 0) * quantity)}',
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                      ),
                    ],

                    if (errorMessage != null) ...[
                      const SizedBox(height: 8),
                      Text(errorMessage!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.red)),
                    ],

                    const SizedBox(height: 8),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: (!inStock || addingToCart) ? null : handleAddToCart,
                      child: Text(addingToCart ? 'Adding...' : 'Add to Cart', style: const TextStyle(fontWeight: FontWeight.w600, color: Color(0xFF007AFF))),
                    ),

                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center, // Center the bottom buttons
                      children: [
                        // 🚩 REMOVED: Go to Cart Button
                        // OutlinedButton(
                        //   onPressed: () => Navigator.of(context).pushNamed('/Cart'), // Navigates to Cart
                        //   style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                        //   child: const Text('Go to Cart', style: TextStyle(color: Colors.black)),
                        // ),
                        // const SizedBox(width: 12),
                        OutlinedButton(
                          onPressed: handleContactSeller, // CHAT ROUTE 2 (Contact Seller Button)
                          style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                          child: const Text('Contact Seller', style: TextStyle(color: Colors.black)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCard({required Widget child}) {
    // Keep internal card content aligned left for readability, but use Center for alignment
    return Center(
      child: Container(
        width: double.infinity, // Allows the card to stretch within the parent alignment
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 8)]),
        child: child,
      ),
    );
  }
}