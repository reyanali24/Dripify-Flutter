import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'FlashSaleBanner.dart'; // Ensure this file exists

// --- Data Model ---
class Product {
  final String id;
  final String title;
  final double price;
  final String imageUrl;
  final String? category;
  final String? subCategory;
  final String? sellerName;

  Product.fromMap(Map<String, dynamic> map, this.id)
      : title = map['title'] ?? 'N/A',
        price = (map['price'] is int)
            ? (map['price'] as int).toDouble()
            : map['price'] ?? 0.0,
        imageUrl = map['imageUrl'] ?? 'https://via.placeholder.com/150',
        category = map['category'],
        subCategory = map['subCategory'],
        sellerName = map['sellerName'];
}

// Data model for categories
const List<Map<String, dynamic>> categoryData = [
  {'name': 'Upper', 'icon': Icons.checkroom},
  {'name': 'Bottom', 'icon': Icons.straighten},
  {'name': 'Suits', 'icon': Icons.business_center},
  {'name': 'Shoes', 'icon': Icons.sports_basketball},
  {'name': 'Accessories', 'icon': Icons.watch},
];

class BuyerHomeScreen extends StatefulWidget {
  const BuyerHomeScreen({super.key});

  @override
  State<BuyerHomeScreen> createState() => _BuyerHomeScreenState();
}

class _BuyerHomeScreenState extends State<BuyerHomeScreen> {
  // State variables
  List<Product> _allProducts = [];
  List<Product> _featuredProducts = [];
  List<Product> _filteredProducts = [];
  bool _isLoading = true;
  bool _isRefreshing = false;
  String? _selectedCategory;
  bool _showAll = false;

  // 1. ADDED: Search Controller for local filtering
  final TextEditingController _searchController = TextEditingController();

  // Controllers for PageView
  final PageController _pageController = PageController(viewportFraction: 0.8, initialPage: 0);
  Timer? _carouselTimer;
  int _carouselIndex = 0;

  // Firestore Listeners
  StreamSubscription? _productsSubscription;
  StreamSubscription? _featuredProductsSubscription;

  @override
  void initState() {
    super.initState();
    _fetchProducts();
    _fetchFeaturedProducts();

    // 2. ADDED: Listen to search text changes
    _searchController.addListener(_filterProducts);
  }

  @override
  void dispose() {
    _productsSubscription?.cancel();
    _featuredProductsSubscription?.cancel();
    _carouselTimer?.cancel();
    _pageController.dispose();
    _searchController.dispose(); // Dispose controller
    super.dispose();
  }

  // --- Data Fetching, Filtering, UI Interactions ---

  void _filterProducts() {
    List<Product> data = List.from(_allProducts);

    // Filter by Category
    if (_selectedCategory != null) {
      data = data.where((p) => p.category?.toLowerCase() == _selectedCategory!.toLowerCase()).toList();
    }

    // 3. ADDED: Filter by Search Text (Local Search)
    String searchText = _searchController.text.toLowerCase();
    if (searchText.isNotEmpty) {
      data = data.where((p) {
        final title = p.title.toLowerCase();
        final cat = p.category?.toLowerCase() ?? '';
        final sub = p.subCategory?.toLowerCase() ?? '';
        final seller = p.sellerName?.toLowerCase() ?? '';

        return title.contains(searchText) ||
            cat.contains(searchText) ||
            sub.contains(searchText) ||
            seller.contains(searchText);
      }).toList();
    }

    if (mounted) {
      setState(() {
        _filteredProducts = data;
      });
    }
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
            _filterProducts(); // Apply filters immediately
          });
        }
      },
      onError: (err) {
        debugPrint('Failed to fetch products: $err');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Could not load products.')),
          );
          setState(() {
            _isLoading = false;
            _isRefreshing = false;
          });
        }
      },
    );
  }

  void _fetchFeaturedProducts() {
    final productsRef = FirebaseFirestore.instance.collection('products');
    final q = productsRef
        .where('isActive', isEqualTo: true)
        .where('isFeatured', isEqualTo: true)
        .orderBy('createdAt', descending: true);

    _featuredProductsSubscription?.cancel();
    _featuredProductsSubscription = q.snapshots().listen((snapshot) {
      final items = snapshot.docs.map((d) => Product.fromMap(d.data(), d.id)).toList();
      if (mounted) {
        setState(() {
          _featuredProducts = items;
          if (_featuredProducts.isNotEmpty) {
            _startCarouselTimer();
          } else {
            _carouselTimer?.cancel();
          }
        });
      }
    });
  }

  void _onRefresh() {
    setState(() {
      _isRefreshing = true;
      _productsSubscription?.cancel();
      _featuredProductsSubscription?.cancel();
    });
    _fetchProducts();
    _fetchFeaturedProducts();
  }

  void _handleCategoryPress(String categoryName) {
    if (_selectedCategory == categoryName) {
      _selectedCategory = null;
    } else {
      _selectedCategory = categoryName;
    }
    _showAll = false;
    _filterProducts();
  }

  void _startCarouselTimer() {
    _carouselTimer?.cancel();
    _carouselTimer = Timer.periodic(const Duration(seconds: 2), (timer) {
      if (_featuredProducts.isNotEmpty) {
        if (!mounted) return;

        final nextPage = (_carouselIndex + 1) % _featuredProducts.length;

        if (_pageController.hasClients) {
          _pageController.animateToPage(
            nextPage,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeIn,
          );
        }

        setState(() {
          _carouselIndex = nextPage;
        });
      }
    });
  }

  // --- Renderers ---

  Widget _renderCategory(Map<String, dynamic> item) {
    final isSelected = _selectedCategory == item['name'];
    return SizedBox(
      width: 90,
      child: GestureDetector(
        onTap: () {
          if (!mounted) return;
          setState(() {
            _handleCategoryPress(item['name']);
          });
        },
        child: Container(
          margin: const EdgeInsets.only(right: 12),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: const Color(0xfffdfeffff),
            borderRadius: BorderRadius.circular(10),
            border: isSelected ? Border.all(color: Colors.black, width: 1) : null,
            boxShadow: [
              BoxShadow(
                color: Colors.grey.withValues(alpha: 0.1),
                spreadRadius: 1,
                blurRadius: 2,
                offset: const Offset(0, 1),
              ),
            ],
          ),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xfff1f3f6),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(item['icon'] as IconData, size: 22),
              ),
              const SizedBox(height: 6),
              Text(
                item['name'] as String,
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _renderGridProduct(Product item) {
    return GestureDetector(
      onTap: () {
        Navigator.of(context).pushNamed('/productDetails', arguments: {'productId': item.id});
      },
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: const Color(0xfffdfeffff),
          borderRadius: BorderRadius.circular(8),
          boxShadow: [
            BoxShadow(
              color: Colors.grey.withValues(alpha: 0.1),
              spreadRadius: 1,
              blurRadius: 2,
              offset: const Offset(0, 1),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: Image.network(
                item.imageUrl,
                height: 100,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => Container(
                  height: 100,
                  color: Colors.grey[200],
                  child: const Center(child: Icon(Icons.broken_image)),
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              item.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 2),
            Text(
              '\$${item.price.toStringAsFixed(2)}',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Color(0xff222222),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --- Main Build Method ---

  @override
  Widget build(BuildContext context) {
    if (_isLoading && !_isRefreshing) {
      return const Scaffold(
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(),
              Padding(
                padding: EdgeInsets.only(top: 8.0),
                child: Text('Loading home...'),
              ),
            ],
          ),
        ),
      );
    }

    final displayProducts = _showAll ? _filteredProducts : _filteredProducts.take(9).toList();

    return Scaffold(
      backgroundColor: Colors.white,
      body: RefreshIndicator(
        onRefresh: () async {
          _onRefresh();
        },
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const SizedBox(height: 20),

            // Centered Heading & Message Icon
            Stack(
              clipBehavior: Clip.none,
              children: [
                const Center(
                  child: Column(
                    children: [
                      Text(
                        'Welcome to',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w500, color: Colors.black),
                      ),
                      Text(
                        'Dripify',
                        style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: Color(0xff00b05b)),
                      ),
                    ],
                  ),
                ),
                Positioned(
                  top: 0,
                  right: 0,
                  child: GestureDetector(
                    onTap: () => Navigator.of(context).pushNamed('/chatList'),
                    child: const Icon(
                      Icons.chat_bubble_outline,
                      color: Color(0xff00b05b),
                      size: 30,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // 4. UPDATED: Real-time Search Bar (Replaced GestureDetector)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: const Color(0xfff1f3f6),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  const Icon(Icons.search, size: 20, color: Colors.grey),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      decoration: const InputDecoration(
                        hintText: "Search products, categories, sellers...",
                        border: InputBorder.none,
                        hintStyle: TextStyle(color: Colors.grey, fontSize: 14),
                      ),
                    ),
                  ),
                  if (_searchController.text.isNotEmpty)
                    GestureDetector(
                      onTap: () {
                        _searchController.clear();
                        FocusScope.of(context).unfocus(); // Dismiss keyboard
                      },
                      child: const Icon(Icons.close, color: Colors.grey, size: 20),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Featured Carousel
            const Text('Featured', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            if (_featuredProducts.isNotEmpty)
              SizedBox(
                height: 160.0,
                child: PageView.builder(
                  controller: _pageController,
                  itemCount: _featuredProducts.length,
                  onPageChanged: (index) {
                    setState(() {
                      _carouselIndex = index;
                    });
                  },
                  itemBuilder: (BuildContext context, int index) {
                    final item = _featuredProducts[index];
                    return GestureDetector(
                      onTap: () => Navigator.of(context).pushNamed('/productDetails', arguments: {'productId': item.id}),
                      child: Container(
                        width: MediaQuery.of(context).size.width,
                        margin: const EdgeInsets.symmetric(horizontal: 5.0),
                        decoration: BoxDecoration(
                          color: Colors.grey[200],
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(14),
                              child: Image.network(item.imageUrl, fit: BoxFit.cover),
                            ),
                            Positioned(
                              bottom: 0,
                              left: 0,
                              right: 0,
                              child: Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.35),
                                  borderRadius: const BorderRadius.vertical(bottom: Radius.circular(14)),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(item.title, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600)),
                                    Text('\$${item.price.toStringAsFixed(2)}', style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w500)),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              )
            else
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 4.0),
                child: Text('No featured products.', style: TextStyle(color: Color(0xff666666))),
              ),

            const SizedBox(height: 24),
            const FlashSaleBanner(),
            const SizedBox(height: 24),

            // Categories
            const Text('Categories', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: categoryData.map((category) => _renderCategory(category)).toList(),
              ),
            ),

            // Products Grid Header
            Padding(
              padding: const EdgeInsets.only(top: 28.0, bottom: 8.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    _selectedCategory ?? 'All Products',
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
                  ),
                  // 'See All' now clears filters or navigates, but with local search it acts as a reset
                  GestureDetector(
                    onTap: () {
                      Navigator.of(context).pushNamed('/BuyerProductsScreen');
                    },
                    child: const Text('See All', style: TextStyle(color: Color(0xff00b05b))),
                  ),
                ],
              ),
            ),

            if (displayProducts.isEmpty)
              const Center(child: Padding(
                padding: EdgeInsets.all(20.0),
                child: Text("No products found."),
              )),

            // Products Grid
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: displayProducts.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                crossAxisSpacing: 8,
                mainAxisSpacing: 8,
                childAspectRatio: 0.7,
              ),
              itemBuilder: (context, index) {
                return _renderGridProduct(displayProducts[index]);
              },
            ),

            // View All / Show Less Button
            if (_filteredProducts.length > 9)
              Padding(
                padding: const EdgeInsets.only(top: 8.0),
                child: ElevatedButton(
                  onPressed: () {
                    setState(() {
                      _showAll = !_showAll;
                    });
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  child: Text(
                    _showAll ? 'Show Less' : 'View All',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 14),
                  ),
                ),
              ),

            const SizedBox(height: 100),
          ],
        ),
      ),
    );
  }
}