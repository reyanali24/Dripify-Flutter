import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';

// Import Tab Screens
import 'BuyerTabScreen.dart';
import 'SellerTabScreen.dart';

// Import Auth Screens
import 'LoginScreen.dart';
import 'SignupScreen.dart';

// Import Product Flow Screens
import 'BuyerProductDetailsScreen.dart';
import 'SellerProductDetailsScreen.dart'; // <--- 1. ADD THIS IMPORT
import 'comments_screen.dart';
import 'chat_screen.dart';
import 'chat_list_screen.dart';
import 'BuyerBuyScreen.dart'; // Make sure this file exists or remove the import if unused

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      routes: {
        // --- Core Authentication Routes ---
        '/login': (context) => const LoginScreen(),
        '/signup': (context) => const SignupScreen(),

        // --- Main Tab Navigation Routes ---
        '/buyer': (context) => const BuyerTabScreen(),
        '/seller': (context) => const SellerTabScreen(),

        // --- Chat List ---
        '/chatList': (context) => const ChatListScreen(),

        // --- Buyer Specific Routes ---
        '/search_tab': (context) => const BuyerTabScreen(),
        '/BuyerProductsScreen': (context) => const BuyerProductsScreen(),

        '/productDetails': (context) {
          final args = ModalRoute.of(context)?.settings.arguments as Map<String, dynamic>?;
          final productId = args?['productId'] ?? '';

          if (productId.isEmpty) {
            return const Scaffold(body: Center(child: Text("Error: Product ID missing.")));
          }
          return ProductDetailsScreen(productId: productId);
        },

        // --- Seller Specific Routes ---
        // 2. UPDATE THIS ROUTE
        '/sellerProductDetails': (context) {
          final args = ModalRoute.of(context)?.settings.arguments as Map<String, dynamic>?;
          final productId = args?['productId'] ?? '';

          if (productId.isEmpty) {
            return const Scaffold(body: Center(child: Text("Error: Product ID missing.")));
          }
          // Return the actual screen now
          return SellerProductDetailsScreen(productId: productId);
        },

        // --- Shared Feature Routes ---
        '/Comments': (context) {
          final args = ModalRoute.of(context)?.settings.arguments as Map<String, dynamic>?;
          final productId = args?['productId'] ?? '';

          if (productId.isEmpty) {
            return const Scaffold(body: Center(child: Text("Error: Product ID missing for comments.")));
          }
          return CommentsScreen(productId: productId);
        },

        '/ChatScreen': (context) {
          final args = ModalRoute.of(context)?.settings.arguments as Map<String, dynamic>?;
          final senderId = args?['senderId'] as String?;
          final receiverId = args?['receiverId'] as String?;

          if (senderId == null || receiverId == null || senderId.isEmpty || receiverId.isEmpty) {
            return const Scaffold(body: Center(child: Text("Error: Sender or Receiver ID missing for chat.")));
          }
          return ChatScreen(senderId: senderId, receiverId: receiverId);
        },
      },
      initialRoute: '/login',
    );
  }
}