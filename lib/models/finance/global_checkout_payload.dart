import 'package:skulhub/models/finance/global_transaction_model.dart';

class GlobalCheckoutPayload {
  // --- Kategori Utama Penentu Alur ---
  final GlobalTransactionCategory category;

  // --- Identitas Item ---
  final String? itemId;
  final String itemName;
  final String description;
  final String? itemImage;

  // --- Finansial ---
  final double price;
  final double discountPrice;
  final int quantity;

  // --- Fleksibilitas Data ---
  final Map<String, dynamic> metadata;

  GlobalCheckoutPayload({
    required this.category,
    this.itemId,
    required this.itemName,
    required this.description,
    this.itemImage,
    required this.price,
    this.discountPrice = 0.0,
    this.quantity = 1,
    this.metadata = const {},
  });

  // --- Helpers ---
  double get finalPrice => (discountPrice > 0 && discountPrice < price) ? discountPrice : price;
  double get totalAmount => finalPrice * quantity;
}
