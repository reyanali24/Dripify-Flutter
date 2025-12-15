// cart_item_card.dart
import 'package:flutter/material.dart';
// import 'package:flutter_icons/flutter_icons.dart'; // <<< REMOVED: Replaced by built-in Icons class
import 'cart_models.dart'; // Import the model

// Helper function to format currency
String formatMoney(double n) => '\$${n.toStringAsFixed(2)}';

// Lightweight Image component with fallback
class ImageFallback extends StatelessWidget {
  final String uri;
  const ImageFallback({super.key, required this.uri});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(8.0),
      child: Image.network(
        uri,
        width: 64,
        height: 64,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) {
          return Container(
            width: 64,
            height: 64,
            color: Colors.grey[200],
            child: const Center(
              child: Text('No Image', style: TextStyle(fontSize: 12, color: Color(0xFF666666))),
            ),
          );
        },
      ),
    );
  }
}

class CartItemCard extends StatelessWidget {
  final CartItemModel item;
  final Function(CartItemModel) onRemove;
  final Function(CartItemModel, int) onChangeQty;

  const CartItemCard({
    super.key,
    required this.item,
    required this.onRemove,
    required this.onChangeQty,
  });

  @override
  Widget build(BuildContext context) {
    final quantity = item.quantity;
    final price = item.price;
    final subtotal = price * quantity;

    final inc = () => onChangeQty(item, quantity + 1);
    final dec = () => {
      if (quantity > 1) onChangeQty(item, quantity - 1)
    };

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            offset: const Offset(0, 3),
            blurRadius: 10,
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Image Wrapper
          ImageFallback(uri: item.imageUrl),
          const SizedBox(width: 12),

          // Info
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (item.variant != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      item.variant!,
                      style: const TextStyle(fontSize: 12, color: Color(0xFF555555)),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    formatMoney(price),
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                ),
                const SizedBox(height: 6),

                // Qty Control and Subtotal
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Qty Controls
                    Container(
                      decoration: BoxDecoration(
                        border: Border.all(color: const Color(0xFFD1D1D6)),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Row(
                        children: [
                          // FIX: Use standard Icons.remove
                          _buildQtyButton(Icons.remove, dec),
                          Container(
                            constraints: const BoxConstraints(minWidth: 24),
                            child: Text(
                              '$quantity',
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ),
                          // FIX: Use standard Icons.add
                          _buildQtyButton(Icons.add, inc),
                        ],
                      ),
                    ),

                    // Subtotal
                    Text(
                      formatMoney(subtotal),
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Remove Button
          GestureDetector(
            onTap: () => onRemove(item),
            child: const Padding(
              padding: EdgeInsets.only(left: 4, top: 2),
              // FIX: Use standard Icons.close
              child: Icon(Icons.close, size: 20, color: Color(0xFF444444)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQtyButton(IconData icon, VoidCallback onPressed) {
    return GestureDetector(
      onTap: onPressed,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Icon(icon, size: 14),
      ),
    );
  }
}