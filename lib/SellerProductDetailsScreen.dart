import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart'; // Add intl to pubspec.yaml for easy currency formatting, or use the helper below

class SellerProductDetailsScreen extends StatefulWidget {
  final String productId;

  const SellerProductDetailsScreen({super.key, required this.productId});

  @override
  State<SellerProductDetailsScreen> createState() => _SellerProductDetailsScreenState();
}

class _SellerProductDetailsScreenState extends State<SellerProductDetailsScreen> {
  // State variables
  Map<String, dynamic>? _productData;
  Map<String, dynamic>? _sellerData;
  Map<String, dynamic>? _latestComment;
  bool _isLoading = true;
  StreamSubscription? _commentSubscription;

  @override
  void initState() {
    super.initState();
    _fetchProductAndSeller();
    _setupCommentListener();
  }

  @override
  void dispose() {
    _commentSubscription?.cancel();
    super.dispose();
  }

  // --- Helpers ---
  String _formatPrice(dynamic price) {
    double value = 0.0;
    if (price is int) value = price.toDouble();
    if (price is double) value = price;
    return '\$${value.toStringAsFixed(2)}';
  }

  // --- Data Fetching ---
  Future<void> _fetchProductAndSeller() async {
    try {
      final prodRef = FirebaseFirestore.instance.collection('products').doc(widget.productId);
      final prodSnap = await prodRef.get();

      if (!prodSnap.exists) {
        throw Exception("Product not found");
      }

      final prodData = prodSnap.data()!;

      Map<String, dynamic>? sellerInfo;

      // Fetch Seller if ID exists
      if (prodData['sellerId'] != null) {
        final sellerRef = FirebaseFirestore.instance.collection('users').doc(prodData['sellerId']);
        final sellerSnap = await sellerRef.get();
        if (sellerSnap.exists) {
          sellerInfo = sellerSnap.data();
        }
      }

      if (mounted) {
        setState(() {
          _productData = prodData;
          _sellerData = sellerInfo;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
        setState(() => _isLoading = false);
      }
    }
  }

  void _setupCommentListener() {
    final commentsRef = FirebaseFirestore.instance
        .collection('products')
        .doc(widget.productId)
        .collection('comments');

    final q = commentsRef.orderBy('createdAt', descending: true).limit(1);

    _commentSubscription = q.snapshots().listen((snapshot) {
      if (mounted) {
        if (snapshot.docs.isNotEmpty) {
          setState(() {
            _latestComment = snapshot.docs.first.data();
          });
        } else {
          setState(() {
            _latestComment = null;
          });
        }
      }
    });
  }

  // --- UI Components ---

  Widget _buildCard({required String title, required Widget content}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          content,
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 8),
              Text('Loading details...'),
            ],
          ),
        ),
      );
    }

    if (_productData == null) {
      return const Scaffold(
        body: Center(child: Text("Product not found.")),
      );
    }

    final stock = _productData?['stock'] ?? 0;
    final isActive = _productData?['isActive'] ?? false;
    final inStock = isActive && (stock > 0);

    return Scaffold(
      backgroundColor: const Color(0xfff9f9f9),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header (Back Arrow)
              Padding(
                padding: const EdgeInsets.only(top: 10, bottom: 12),
                child: GestureDetector(
                  onTap: () => Navigator.of(context).pop(),
                  child: const Icon(Icons.arrow_back, size: 28),
                ),
              ),

              // Image
              Container(
                width: double.infinity,
                height: 260,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.04),
                      blurRadius: 10,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Image.network(
                    _productData?['imageUrl'] ?? 'https://via.placeholder.com/300',
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => Container(
                      color: Colors.grey[200],
                      child: const Center(child: Icon(Icons.broken_image, size: 50, color: Colors.grey)),
                    ),
                  ),
                ),
              ),

              // Title & Category
              Text(
                _productData?['title'] ?? 'No Title',
                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                "${_productData?['category'] ?? 'N/A'} / ${_productData?['subCategory'] ?? 'N/A'}",
                style: const TextStyle(fontSize: 14, color: Color(0xff666666)),
              ),
              const SizedBox(height: 12),

              // Price & Stock Badge
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    _formatPrice(_productData?['price']),
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: Color(0xff222222)),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: inStock ? const Color(0xffe6f7ec) : const Color(0xffffe9e9),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      inStock ? 'In Stock' : 'Out of Stock',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: inStock ? const Color(0xff007a00) : Colors.red,
                      ),
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(top: 4, bottom: 12),
                child: Text('$stock available', style: const TextStyle(fontSize: 13, color: Color(0xff555555))),
              ),

              // Description Card
              _buildCard(
                title: 'Description',
                content: Text(
                  _productData?['description'] ?? 'No description provided.',
                  style: const TextStyle(fontSize: 14, height: 1.5, color: Color(0xff333333)),
                ),
              ),

              // Seller Card
              _buildCard(
                title: 'Seller',
                content: Row(
                  children: [
                    CircleAvatar(
                      radius: 22,
                      backgroundColor: const Color(0xff007aff),
                      child: Text(
                        (_sellerData?['name'] != null && _sellerData!['name'].toString().isNotEmpty)
                            ? _sellerData!['name'][0].toUpperCase()
                            : (_productData?['sellerName'] != null && _productData!['sellerName'].toString().isNotEmpty)
                            ? _productData!['sellerName'][0].toUpperCase()
                            : '?',
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _sellerData?['name'] ?? _productData?['sellerName'] ?? 'Unknown',
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 2),
                          const Text('Seller', style: TextStyle(fontSize: 12, color: Color(0xff666666))),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // Latest Comment Card
              _buildCard(
                title: 'Latest Comment',
                content: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_latestComment != null) ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xfff3f3f3),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _latestComment?['userName'] ?? 'Anonymous',
                              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _latestComment?['text'] ?? '',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 14, color: Color(0xff333333)),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      GestureDetector(
                        onTap: () {
                          Navigator.of(context).pushNamed('/Comments', arguments: {'productId': widget.productId});
                        },
                        child: const Text(
                          'View all / Add comment',
                          style: TextStyle(color: Color(0xff007aff), fontWeight: FontWeight.w600),
                        ),
                      ),
                    ] else ...[
                      const Text('No comments yet.', style: TextStyle(color: Color(0xff333333))),
                      const SizedBox(height: 6),
                      GestureDetector(
                        onTap: () {
                          Navigator.of(context).pushNamed('/Comments', arguments: {'productId': widget.productId});
                        },
                        child: const Text(
                          'Be the first to comment',
                          style: TextStyle(color: Color(0xff007aff), fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              const SizedBox(height: 80), // Bottom padding
            ],
          ),
        ),
      ),
    );
  }
}