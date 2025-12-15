import 'package:flutter/material.dart';
import 'SellerProfileScreen.dart';        // Existing Profile
import 'SellerHomeScreen.dart';           // Existing Home
import 'SellerAddProductScreen.dart';     // Existing Add Product
import 'SellerMyProductsScreen.dart';     // Existing My Products
import 'SellerOrdersScreen.dart';         // 1. NEW IMPORT: The real Orders Screen

// -------------------------------------------------------------------

class SellerTabScreen extends StatefulWidget {
  const SellerTabScreen({super.key});

  @override
  State<SellerTabScreen> createState() => _SellerTabScreenState();
}

class _SellerTabScreenState extends State<SellerTabScreen> {
  int _selectedIndex = 0;

  // Define the list of screens for the tabs
  final List<Widget> _widgetOptions = <Widget>[
    const SellerHomeScreen(),    // Index 0: Home
    const MyProductsScreen(),    // Index 1: My Products
    const AddProductScreen(),    // Index 2: Sell
    const SellerOrdersScreen(),  // Index 3: Orders (Real Screen)
    const SellerProfileScreen(), // Index 4: Profile
  ];

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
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
          // MyProducts
          BottomNavigationBarItem(
            icon: Icon(Icons.sell_outlined),
            activeIcon: Icon(Icons.sell),
            label: 'My Products',
          ),
          // Sell
          BottomNavigationBarItem(
            icon: Icon(Icons.add_box_outlined),
            activeIcon: Icon(Icons.add_box),
            label: 'Sell',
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
        type: BottomNavigationBarType.fixed,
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