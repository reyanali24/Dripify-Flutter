import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

// --- Data Models (Assuming this structure is correct) ---

class Product {
  final String id;
  final String title;
  final double price;
  final String imageUrl;
  final String? category;
  final String? subCategory;
  final Timestamp? createdAt;

  Product.fromMap(Map<String, dynamic> map, this.id)
      : title = map['title'] ?? 'N/A',
        price = (map['price'] is int)
            ? (map['price'] as int).toDouble()
            : map['price'] ?? 0.0,
        imageUrl = map['imageUrl'] ?? 'https://via.placeholder.com/150',
        category = map['category'],
        subCategory = map['subCategory'],
        createdAt = map['createdAt'];
}

// --- Global Constants ---

double _getCardWidth(BuildContext context) {
  const horizontalPadding = 24.0;
  const spacing = 12.0;
  final screenWidth = MediaQuery.of(context).size.width;
  return (screenWidth - horizontalPadding - spacing) / 2;
}

const List<Map<String, dynamic>> CATEGORY_STRUCTURE = [
  {'name': 'bottom', 'subcategories': ['Jeans', 'Shorts', 'Dress Pants', 'Trousers']},
  {'name': 'upper', 'subcategories': ['Polo', 'T-Shirt', 'Dress Shirt']},
  {'name': 'suits', 'subcategories': ['Mens', 'Womans']},
  {'name': 'shoes', 'subcategories': ['Slippers', 'Casual Shoes', 'Dress Shoes', 'Joggers']},
  {'name': 'accessories', 'subcategories': ['Hats', 'Rings', 'Watches']},
];

const Color PRIMARY_COLOR = Color(0xff00b05b);

class BuyerProductsScreen extends StatefulWidget {
  const BuyerProductsScreen({super.key});

  @override
  State<BuyerProductsScreen> createState() => _BuyerProductsScreenState();
}

class _BuyerProductsScreenState extends State<BuyerProductsScreen> {
  // --- State Variables ---
  List<Product> _allProducts = [];
  List<Product> _filteredProducts = [];
  bool _isLoading = true;
  bool _isRefreshing = false;
  String _searchText = '';
  String? _selectedCategory;
  String? _selectedSubCategory;

  // --- Controllers ---
  final TextEditingController _searchController = TextEditingController();
  StreamSubscription? _productsSubscription;

  // --- Lifecycle & Data Fetching ---

  @override
  void initState() {
    super.initState();
    _fetchProducts();
    _searchController.addListener(_updateSearchText);
  }

  @override
  void dispose() {
    _productsSubscription?.cancel();
    _searchController.removeListener(_updateSearchText);
    _searchController.dispose();
    super.dispose();
  }

  void _updateSearchText() {
    setState(() {
      _searchText = _searchController.text;
      _filterProducts();
    });
  }

  Future<void> _onRefresh() async {
    setState(() {
      _isRefreshing = true;
      _productsSubscription?.cancel();
    });
    _fetchProducts();
  }

  void _fetchProducts() {
    setState(() => _isLoading = true);
    final productsRef = FirebaseFirestore.instance.collection('products');
    final q = productsRef
        .where('isActive', isEqualTo: true)
        .orderBy('createdAt', descending: true);

    _productsSubscription?.cancel();
    _productsSubscription = q.snapshots().listen(
          (snapshot) {
        final items = snapshot.docs.map((d) => Product.fromMap(d.data(), d.id)).toList();
        if (mounted) {
          setState(() {
            _allProducts = items;
            _isLoading = false;
            _isRefreshing = false;
            _filterProducts();
          });
        }
      },
      onError: (err) {
        if (mounted) {
          setState(() {
            _isLoading = false;
            _isRefreshing = false;
          });
        }
      },
    );
  }

  void _filterProducts() {
    List<Product> data = List.from(_allProducts);
    final lowerSearch = _searchText.toLowerCase().trim();

    if (lowerSearch.isNotEmpty) {
      data = data.where((item) =>
      item.title.toLowerCase().contains(lowerSearch) ||
          item.category?.toLowerCase().contains(lowerSearch) == true ||
          item.subCategory?.toLowerCase().contains(lowerSearch) == true
      ).toList();
    }

    if (_selectedCategory != null) {
      data = data.where((item) => item.category?.toLowerCase() == _selectedCategory!.toLowerCase()).toList();
    }

    if (_selectedSubCategory != null) {
      data = data.where((item) => item.subCategory?.toLowerCase() == _selectedSubCategory!.toLowerCase()).toList();
    }

    setState(() {
      _filteredProducts = data;
    });
  }

  double _getCardWidth() {
    const horizontalPadding = 24.0;
    const spacing = 12.0;
    final screenWidth = MediaQuery.of(context).size.width;
    return (screenWidth - horizontalPadding - spacing) / 2;
  }

  Widget _buildProductCard(Product item) {
    final cardWidth = _getCardWidth();
    final createdAtDate = item.createdAt?.toDate();

    final dateString = createdAtDate != null
        ? DateFormat.yMMMd().format(createdAtDate)
        : 'Unknown Date';

    return GestureDetector(
      onTap: () {
        Navigator.of(context).pushNamed('/productDetails', arguments: {'productId': item.id});
      },
      child: Container(
        width: cardWidth,
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: const Color(0x1A000000),
              offset: const Offset(0, 2),
              blurRadius: 6,
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.network(
                item.imageUrl,
                width: double.infinity,
                height: 110,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => Container(
                  height: 110,
                  color: Colors.grey[200],
                  child: const Center(child: Icon(Icons.broken_image)),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              dateString,
              style: const TextStyle(fontSize: 12, color: Color(0xFF888888)),
            ),
            const SizedBox(height: 4),
            Text(
              item.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Color(0xFF111111)),
            ),
            const SizedBox(height: 4),
            Text(
              '\$${item.price.toStringAsFixed(2)}',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Text(
              '#${item.id.substring(0, 10)}',
              style: const TextStyle(fontSize: 12, color: Color(0xFF666666)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCategoryChip(String name, bool isSelected, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(right: 8, bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? PRIMARY_COLOR : const Color(0xFFE2E8F0),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          name,
          style: TextStyle(
            fontSize: 14,
            color: isSelected ? Colors.white : const Color(0xFF333333),
          ),
        ),
      ),
    );
  }

  // --- FINAL BUILD USING CUSTOMSCROLLVIEW ---

  @override
  Widget build(BuildContext context) {
    if (_isLoading && !_isRefreshing) {
      return const Center(
        child: CircularProgressIndicator(color: PRIMARY_COLOR),
      );
    }

    final currentCategory = CATEGORY_STRUCTURE.firstWhere(
          (cat) => cat['name'] == _selectedCategory,
      orElse: () => {'subcategories': []},
    );

    return Scaffold(
      backgroundColor: Colors.white,
      body: RefreshIndicator(
        onRefresh: () async => _onRefresh(),
        child: CustomScrollView(
          slivers: [
            // 1. Header (replaces ListHeaderComponent)
            SliverList(
              delegate: SliverChildListDelegate(
                [
                  const Padding(
                    padding: EdgeInsets.only(top: 20, bottom: 12),
                    child: Center(
                      child: Text(
                        'Browse Products',
                        style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),

                  // Search Input
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: TextField(
                      controller: _searchController,
                      decoration: InputDecoration(
                        hintText: "Search...",
                        hintStyle: const TextStyle(color: Colors.grey),
                        fillColor: const Color(0xFFF3F4F6),
                        filled: true,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide.none,
                        ),
                        prefixIcon: const Icon(Icons.search, color: Colors.grey),
                        suffixIcon: _searchText.isNotEmpty
                            ? IconButton(
                          icon: const Icon(Icons.clear, color: Colors.grey),
                          onPressed: () => _searchController.clear(),
                        )
                            : null,
                      ),
                      style: const TextStyle(fontSize: 16, color: Colors.black),
                      textInputAction: TextInputAction.search,
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Category Chips (Horizontal Scroll Fix)
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12.0),
                      child: Wrap(
                        spacing: 8.0,
                        runSpacing: 8.0,
                        children: CATEGORY_STRUCTURE.map((cat) {
                          final catName = cat['name'] as String;
                          return _buildCategoryChip(
                            catName,
                            _selectedCategory == catName,
                                () {
                              setState(() {
                                final newCat = _selectedCategory == catName ? null : catName;
                                _selectedCategory = newCat;
                                _selectedSubCategory = null; // Reset subcategory when category changes
                                _filterProducts();
                              });
                            },
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Subcategory Chips (Horizontal Scroll Fix)
                  if (_selectedCategory != null)
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12.0),
                        child: Wrap(
                          spacing: 8.0,
                          runSpacing: 8.0,
                          children: (currentCategory['subcategories'] as List<String>).map((sub) {
                            return _buildCategoryChip(
                              sub,
                              _selectedSubCategory == sub,
                                  () {
                                setState(() {
                                  _selectedSubCategory = _selectedSubCategory == sub ? null : sub;
                                  _filterProducts();
                                });
                              },
                            );
                          }).toList(),
                        ),
                      ),
                    ),
                  if (_selectedCategory != null)
                    const SizedBox(height: 16),

                  // Empty State Check for List (Must be outside the SliverGrid)
                  if (_filteredProducts.isEmpty && !_isLoading && !_isRefreshing)
                    const Padding(
                      padding: EdgeInsets.only(top: 40),
                      child: Center(child: Text('No products found.')),
                    ),
                ],
              ),
            ),

            // 2. Products Grid
            if (_filteredProducts.isNotEmpty)
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                sliver: SliverGrid(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 0,
                    // 🚩 FIX: Increased height from 240 to 252 (240 + 12)
                    childAspectRatio: _getCardWidth() / 252,
                  ),
                  delegate: SliverChildBuilderDelegate(
                        (context, index) {
                      return _buildProductCard(_filteredProducts[index]);
                    },
                    childCount: _filteredProducts.length,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}