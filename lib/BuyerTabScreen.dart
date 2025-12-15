// BuyerTabScreen.dart (Full corrected file)

import 'package:flutter/material.dart';
import 'BuyerProfileScreen.dart';
import 'BuyerHomeScreen.dart';
import 'buyer_cart_screen.dart';
import 'BuyerBuyScreen.dart';

// 🚩 NEW IMPORT: Import the functional Order History Screen
import 'buyer_order_history_screen.dart';

// 🚩 REMOVED: Placeholder definition for BuyerOrderHistoryScreen is removed.

class BuyerTabScreen extends StatefulWidget {
  const BuyerTabScreen({super.key});

  @override
  State<BuyerTabScreen> createState() => _BuyerTabScreenState();
}

class _BuyerTabScreenState extends State<BuyerTabScreen> {
  int _selectedIndex = 0;

  // Define the target index for the Search/Buy tab
  static const int _searchTabIndex = 2; // Corresponds to the 'Buy' tab

  // 1. Define the list of screens/widgets for the tabs
  final List<Widget> _widgetOptions = <Widget>[
    const BuyerHomeScreen(),        // SLOT 0 (Home)
    const BuyerCartScreen(),        // SLOT 1 (Cart)
    const BuyerProductsScreen(),    // SLOT 2 (Buy/Search) - Functional Browsing Screen
    const BuyerOrderHistoryScreen(),// SLOT 3 (Orders) now uses the functional screen
    const BuyerProfileScreen(),     // SLOT 4 (Profile)
  ];

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  // Override didChangeDependencies to handle named route navigation from BuyerHomeScreen
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    final route = ModalRoute.of(context);

    // 🚩 FIX: Check for the 'target_tab' argument passed from the Home Screen
    final args = route?.settings.arguments as Map<String, dynamic>?;
    final targetTabName = args?['target_tab'] as String?;

    if (targetTabName == '/search_tab') {
      // Intent detected: Switch to the search tab
      if (_selectedIndex != _searchTabIndex) {
        // Use microtask to ensure setState is called after the build phase finishes
        Future.microtask(() {
          setState(() {
            _selectedIndex = _searchTabIndex;
          });
        });
      }

      // 🚩 CRITICAL: Remove the arguments from the navigation stack immediately
      // This prevents the tab from automatically resetting if the user navigates back later.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (ModalRoute.of(context)?.settings.arguments != null) {
          // We can use replaceRouteSettings to clear the arguments,
          // or rely on removeRoute if the push was explicitly to '/search_tab'

          // Since we pushed to '/buyer' with arguments, we can simply pop the current route,
          // which is the most robust way in a tab structure.
          Navigator.of(context).pop();
        }
      });
    }
  }


  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // The current screen is determined by the selected index
      body: Center(
        child: _widgetOptions.elementAt(_selectedIndex),
      ),

      bottomNavigationBar: BottomNavigationBar(
        items: const <BottomNavigationBarItem>[
          // Home
          BottomNavigationBarItem(
            icon: Icon(Icons.home_outlined),
            activeIcon: Icon(Icons.home),
            label: 'Home',
          ),
          // Cart
          BottomNavigationBarItem(
            icon: Icon(Icons.shopping_cart_outlined),
            activeIcon: Icon(Icons.shopping_cart),
            label: 'Cart',
          ),
          // Buy (Search)
          BottomNavigationBarItem(
            icon: Icon(Icons.search_outlined),
            activeIcon: Icon(Icons.search),
            label: 'Buy',
          ),
          // Orders
          BottomNavigationBarItem(
            icon: Icon(Icons.access_time),
            activeIcon: Icon(Icons.access_time_filled),
            label: 'Orders',
          ),
          // Profile
          BottomNavigationBarItem(
            icon: Icon(Icons.person_outline),
            activeIcon: Icon(Icons.person),
            label: 'Profile',
          ),
        ],
        currentIndex: _selectedIndex,
        type: BottomNavigationBarType.fixed, // To show 5 items clearly
        backgroundColor: Colors.white,
        selectedItemColor: const Color(0xff00b05b),
        unselectedItemColor: Colors.grey,
        selectedFontSize: 12,
        unselectedFontSize: 12,
        iconSize: 24,
        onTap: _onItemTapped,
      ),
    );
  }
}