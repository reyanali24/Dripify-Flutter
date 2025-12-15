// cart_models.dart

import 'package:cloud_firestore/cloud_firestore.dart';

class CartItemModel {
  final String id;
  final String title;
  final double price;
  final int quantity;
  final String imageUrl;
  final String? variant;
  final String? sellerId;
  final String? productId; // Needed for order creation

  CartItemModel({
    required this.id,
    required this.title,
    required this.price,
    required this.quantity,
    required this.imageUrl,
    this.variant,
    this.sellerId,
    this.productId,
  });

  factory CartItemModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;

    // Safety checks for type casting
    double itemPrice = 0.0;
    if (data['price'] is int) {
      itemPrice = (data['price'] as int).toDouble();
    } else if (data['price'] is double) {
      itemPrice = data['price'] as double;
    }

    int itemQuantity = (data['quantity'] as num?)?.toInt() ?? 1;

    return CartItemModel(
      id: doc.id,
      title: data['title'] ?? 'N/A',
      price: itemPrice,
      quantity: itemQuantity,
      imageUrl: data['imageUrl'] ?? 'https://via.placeholder.com/150',
      variant: data['variant'],
      sellerId: data['sellerId'],
      productId: data['productId'],
    );
  }
}

class Promo {
  final String code;
  final String type; // 'percent' or 'fixed'
  final double amount;

  Promo({required this.code, required this.type, required this.amount});
}