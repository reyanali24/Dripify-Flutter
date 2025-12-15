import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class MyProductsScreen extends StatefulWidget {
  const MyProductsScreen({super.key});

  @override
  State<MyProductsScreen> createState() => _MyProductsScreenState();
}

class _MyProductsScreenState extends State<MyProductsScreen> {
  // State
  List<Map<String, dynamic>> _products = [];
  bool _isLoading = true;
  bool _isRefreshing = false;

  // Edit State
  Map<String, dynamic>? _editingItem;
  final TextEditingController _priceController = TextEditingController();
  final TextEditingController _stockController = TextEditingController();
  bool _isSaving = false;
  String _errorMessage = '';

  // Delete State
  Map<String, dynamic>? _deletingItem;
  bool _isDeleting = false;

  StreamSubscription? _productsSubscription;

  @override
  void initState() {
    super.initState();
    _fetchProducts();
  }

  @override
  void dispose() {
    _productsSubscription?.cancel();
    _priceController.dispose();
    _stockController.dispose();
    super.dispose();
  }

  // --- Data Logic ---

  void _fetchProducts() {
    final sellerId = FirebaseAuth.instance.currentUser?.uid;

    if (sellerId == null) {
      setState(() {
        _products = [];
        _isLoading = false;
      });
      return;
    }

    final productsRef = FirebaseFirestore.instance.collection('products');
    final q = productsRef
        .where('sellerId', isEqualTo: sellerId)
        .orderBy('createdAt', descending: true);

    _productsSubscription?.cancel();
    _productsSubscription = q.snapshots().listen(
          (snapshot) {
        final items = snapshot.docs.map((d) {
          final data = d.data();
          data['id'] = d.id;
          return data;
        }).toList();

        if (mounted) {
          setState(() {
            _products = items;
            _isLoading = false;
            _isRefreshing = false;
          });
        }
      },
      onError: (err) {
        debugPrint('Failed to fetch seller products: $err'); // Fixed: print -> debugPrint
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Could not load your products.')),
          );
          setState(() {
            _isLoading = false;
            _isRefreshing = false;
          });
        }
      },
    );
  }

  Future<void> _onRefresh() async {
    setState(() => _isRefreshing = true);
    _fetchProducts();
  }

  // --- Edit Logic ---

  void _startEdit(Map<String, dynamic> item) {
    setState(() {
      _editingItem = item;
      _priceController.text = item['price']?.toString() ?? '';
      _stockController.text = (item['stock'] ?? 0).toString();
      _errorMessage = '';
    });
  }

  void _cancelEdit() {
    setState(() {
      _editingItem = null;
      _priceController.clear();
      _stockController.clear();
      _errorMessage = '';
    });
  }

  Future<void> _saveEdit() async {
    if (_editingItem == null) return;

    final newPrice = double.tryParse(_priceController.text);
    final newStock = int.tryParse(_stockController.text);

    if (newPrice == null || newPrice <= 0) {
      setState(() => _errorMessage = 'Price must be a positive number.');
      return;
    }
    if (newStock == null || newStock < 0) {
      setState(() => _errorMessage = 'Stock must be zero or greater.');
      return;
    }

    setState(() => _isSaving = true);

    try {
      await FirebaseFirestore.instance.collection('products').doc(_editingItem!['id']).update({
        'price': newPrice,
        'stock': newStock,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Product updated successfully.')),
        );
        _cancelEdit();
      }
    } catch (e) {
      debugPrint('Update failed: $e'); // Fixed: print -> debugPrint
      if (mounted) {
        setState(() => _errorMessage = 'Could not update product.');
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  // --- Delete Logic ---

  void _confirmDelete(Map<String, dynamic> item) {
    setState(() {
      _deletingItem = item;
    });
  }

  void _cancelDelete() {
    setState(() {
      _deletingItem = null;
    });
  }

  Future<void> _handleDelete() async {
    if (_deletingItem == null) return;
    setState(() => _isDeleting = true);

    try {
      await FirebaseFirestore.instance.collection('products').doc(_deletingItem!['id']).delete();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Product has been deleted.')),
        );
        _cancelDelete();
      }
    } catch (e) {
      debugPrint('Delete failed: $e'); // Fixed: print -> debugPrint
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not delete product.')),
        );
      }
    } finally {
      if (mounted) setState(() => _isDeleting = false);
    }
  }

  // --- Renderers ---

  Widget _renderItem(Map<String, dynamic> item) {
    final price = item['price'] is int ? (item['price'] as int).toDouble() : (item['price'] ?? 0.0);
    final stock = item['stock'] ?? 0;
    final isActive = item['isActive'] ?? false;

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            // Fixed: withOpacity -> withValues for newer Flutter versions
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          // Left side: Clickable Product Info
          Expanded(
            child: GestureDetector(
              onTap: () {
                Navigator.of(context).pushNamed(
                    '/sellerProductDetails',
                    arguments: {'productId': item['id']}
                );
              },
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.network(
                      item['imageUrl'] ?? 'https://via.placeholder.com/90',
                      width: 90,
                      height: 90,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) => Container(
                        width: 90,
                        height: 90,
                        color: const Color(0xfff0f0f0),
                        child: const Icon(Icons.broken_image, color: Colors.grey),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item['title'] ?? 'No Title',
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          "${item['category'] ?? ''} / ${item['subCategory'] ?? ''}",
                          style: const TextStyle(fontSize: 12, color: Color(0xff555555)),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '\$${price.toStringAsFixed(2)}',
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          "${isActive ? 'Active' : 'Inactive'} • Stock: $stock",
                          style: const TextStyle(fontSize: 12, color: Color(0xff777777)),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Right side: Action Buttons
          Column(
            children: [
              GestureDetector(
                onTap: () => _startEdit(item),
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xff007aff),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.edit, size: 16, color: Colors.white),
                ),
              ),
              const SizedBox(height: 8),
              GestureDetector(
                onTap: () => _confirmDelete(item),
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xffd9534f),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.delete, size: 16, color: Colors.white),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading && !_isRefreshing) {
      return const Scaffold(
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 8),
              Text("Loading your products..."),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          SafeArea(
            child: Column(
              children: [
                // Header
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const SizedBox(width: 24),
                      const Text('My Products', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                      GestureDetector(
                        onTap: _onRefresh,
                        child: const Icon(Icons.refresh, color: Color(0xff007aff)),
                      ),
                    ],
                  ),
                ),

                // List
                Expanded(
                  child: _products.isEmpty
                      ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        // FIXED: Removed marginBottom from TextStyle and added Padding instead
                        const Padding(
                          padding: EdgeInsets.only(bottom: 12.0),
                          child: Text(
                            "You haven't listed any products yet.",
                            style: TextStyle(fontSize: 16),
                          ),
                        ),
                        ElevatedButton(
                          onPressed: () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Go to the "Sell" tab to add products.')),
                            );
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xff00b05b),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                          ),
                          child: const Text("Add New Product", style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                        ),
                      ],
                    ),
                  )
                      : RefreshIndicator(
                    onRefresh: _onRefresh,
                    child: ListView.builder(
                      padding: const EdgeInsets.all(12),
                      itemCount: _products.length,
                      itemBuilder: (context, index) => _renderItem(_products[index]),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // --- Edit Modal Overlay ---
          if (_editingItem != null)
            Container(
              color: Colors.black.withValues(alpha: 0.35), // Fixed: withValues
              child: Center(
                child: Container(
                  margin: const EdgeInsets.all(20),
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Edit "${_editingItem!['title']}"', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                          GestureDetector(
                            onTap: _cancelEdit,
                            child: const Icon(Icons.close, size: 24),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      const Text('Price', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _priceController,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: InputDecoration(
                          hintText: 'e.g., 49.99',
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                        ),
                      ),

                      const SizedBox(height: 12),
                      const Text('Stock', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _stockController,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          hintText: 'e.g., 10',
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                        ),
                      ),

                      if (_errorMessage.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 10.0),
                          child: Text(_errorMessage, style: const TextStyle(color: Colors.red, fontSize: 14)),
                        ),

                      const SizedBox(height: 20),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: _isSaving ? null : _cancelEdit,
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                              child: const Text('Cancel', style: TextStyle(color: Color(0xff444444), fontWeight: FontWeight.w600)),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: _isSaving ? null : _saveEdit,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xff00b05b),
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                              child: Text(_isSaving ? 'Saving...' : 'Save', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                            ),
                          ),
                        ],
                      )
                    ],
                  ),
                ),
              ),
            ),

          // --- Delete Confirmation Modal Overlay ---
          if (_deletingItem != null)
            Container(
              color: Colors.black.withValues(alpha: 0.35), // Fixed: withValues
              child: Center(
                child: Container(
                  margin: const EdgeInsets.all(20),
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(child: Text('Delete "${_deletingItem!['title']}"', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700), overflow: TextOverflow.ellipsis)),
                          GestureDetector(
                            onTap: _cancelDelete,
                            child: const Icon(Icons.close, size: 24),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        "Are you sure you want to delete this product? This action cannot be undone.",
                        style: TextStyle(fontSize: 14, color: Color(0xff444444)),
                      ),
                      const SizedBox(height: 20),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: _isDeleting ? null : _cancelDelete,
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                              child: const Text('Cancel', style: TextStyle(color: Color(0xff444444), fontWeight: FontWeight.w600)),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: _isDeleting ? null : _handleDelete,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xffd9534f),
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                              child: Text(_isDeleting ? 'Deleting...' : 'Delete', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                            ),
                          ),
                        ],
                      )
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}