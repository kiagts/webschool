import 'package:cloud_firestore/cloud_firestore.dart';

enum GlobalTransactionType {
  income, // Uang masuk (Top-up, Pembayaran)
  expense, // Uang keluar (Refund, Payout)
}

enum GlobalTransactionStatus {
  pending,
  succeeded,
  failed,
  refunded,
  cancelled,
}

// Kategori Transaksi untuk Global Scope
enum GlobalTransactionCategory {
  subscription,
  competition,
  game,
  schoolInvoice,
  topUp,
  ebook,
  other,
}

class GlobalTransactionModel {
  final String id;

  // --- Scopes ---
  final String schoolId; // Wajib diisi
  final String? agencyId; // Opsional

  // --- Transaction References ---
  final String? orderId; // Pengganti invoiceId
  final String? receiptId; // Pengganti invoicePaymentId

  // --- Identitas Subjek (Dengan Denormalisasi) ---
  final String userId;
  final String userName;

  final String senderId;
  final String senderName;

  // --- Detail Item (Dengan Denormalisasi) ---
  final GlobalTransactionCategory category;
  final String? itemId;
  final String itemName;
  final String? itemImage;

  // --- Financial Details ---
  final double amount;
  final String currency;
  final GlobalTransactionType type;
  final GlobalTransactionStatus status;

  // --- Payment Gateway Info ---
  final String gateway;
  final String? referenceId;
  final Map<String, dynamic> gatewayMetadata;

  // --- Audit ---
  final String? description;
  final Timestamp createdAt;
  final Timestamp? completedAt;

  GlobalTransactionModel({
    required this.id,
    required this.schoolId,
    this.agencyId,
    this.orderId,
    this.receiptId,
    required this.userId,
    required this.userName,
    required this.senderId,
    required this.senderName,
    required this.category,
    this.itemId,
    required this.itemName,
    this.itemImage,
    required this.amount,
    required this.currency,
    required this.type,
    required this.status,
    required this.gateway,
    this.referenceId,
    this.gatewayMetadata = const {},
    this.description,
    required this.createdAt,
    this.completedAt,
  });

  // --- Helpers ---
  bool get affectsBalance => status == GlobalTransactionStatus.succeeded;
  bool get isPayment => type == GlobalTransactionType.income;
  bool get isRefund => type == GlobalTransactionType.expense;

  // --- copyWith Method ---
  GlobalTransactionModel copyWith({
    String? id,
    String? schoolId,
    String? agencyId,
    String? orderId,
    String? receiptId,
    String? userId,
    String? userName,
    String? senderId,
    String? senderName,
    GlobalTransactionCategory? category,
    String? itemId,
    String? itemName,
    String? itemImage,
    double? amount,
    String? currency,
    GlobalTransactionType? type,
    GlobalTransactionStatus? status,
    String? gateway,
    String? referenceId,
    Map<String, dynamic>? gatewayMetadata,
    String? description,
    Timestamp? createdAt,
    Timestamp? completedAt,
  }) {
    return GlobalTransactionModel(
      id: id ?? this.id,
      schoolId: schoolId ?? this.schoolId,
      agencyId: agencyId ?? this.agencyId,
      orderId: orderId ?? this.orderId,
      receiptId: receiptId ?? this.receiptId,
      userId: userId ?? this.userId,
      userName: userName ?? this.userName,
      senderId: senderId ?? this.senderId,
      senderName: senderName ?? this.senderName,
      category: category ?? this.category,
      itemId: itemId ?? this.itemId,
      itemName: itemName ?? this.itemName,
      itemImage: itemImage ?? this.itemImage,
      amount: amount ?? this.amount,
      currency: currency ?? this.currency,
      type: type ?? this.type,
      status: status ?? this.status,
      gateway: gateway ?? this.gateway,
      referenceId: referenceId ?? this.referenceId,
      gatewayMetadata: gatewayMetadata ?? this.gatewayMetadata,
      description: description ?? this.description,
      createdAt: createdAt ?? this.createdAt,
      completedAt: completedAt ?? this.completedAt,
    );
  }

  // --- Factory ---
  factory GlobalTransactionModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};

    return GlobalTransactionModel(
      id: doc.id,
      schoolId: data['school_id'] ?? '',
      agencyId: data['agency_id'],
      orderId: data['order_id'],
      receiptId: data['receipt_id'],

      userId: data['user_id'] ?? '',
      userName: data['user_name'] ?? 'Unknown User',
      senderId: data['sender_id'] ?? '',
      senderName: data['sender_name'] ?? 'Unknown Sender',

      category: GlobalTransactionCategory.values.firstWhere((e) => e.name == data['category'], orElse: () => GlobalTransactionCategory.other),
      itemId: data['item_id'],
      itemName: data['item_name'] ?? 'Unknown Item',
      itemImage: data['item_image'],

      amount: (data['amount'] as num?)?.toDouble() ?? 0.0,
      currency: data['currency'] ?? 'IDR',
      type: GlobalTransactionType.values.firstWhere((e) => e.name == data['type'], orElse: () => GlobalTransactionType.income),
      status: GlobalTransactionStatus.values.firstWhere((e) => e.name == data['status'], orElse: () => GlobalTransactionStatus.pending),
      gateway: data['gateway'] ?? 'unknown',
      referenceId: data['reference_id'],
      gatewayMetadata: data['gateway_metadata'] is Map ? Map<String, dynamic>.from(data['gateway_metadata']) : {},
      description: data['description'],
      createdAt: data['created_at'] is Timestamp ? data['created_at'] : Timestamp.now(),
      completedAt: data['completed_at'] as Timestamp?,
    );
  }

  // --- To Firestore ---
  Map<String, dynamic> toFirestore() {
    return {
      'school_id': schoolId,
      'agency_id': agencyId,
      'order_id': orderId,
      'receipt_id': receiptId,

      'user_id': userId,
      'user_name': userName,
      'sender_id': senderId,
      'sender_name': senderName,

      'category': category.name,
      'item_id': itemId,
      'item_name': itemName,
      'item_image': itemImage,

      'amount': amount,
      'currency': currency,
      'type': type.name,
      'status': status.name,
      'gateway': gateway,
      'reference_id': referenceId,
      'gateway_metadata': gatewayMetadata,
      'description': description,
      'created_at': createdAt,
      'completed_at': completedAt,
    }..removeWhere((key, value) => value == null);
  }
}
