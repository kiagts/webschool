import 'package:cloud_firestore/cloud_firestore.dart';

enum TransactionType {
  income, // Student paying money
  expense, // Refund or Payout
}

enum TransactionStatus {
  pending, // Created, waiting for gateway callback
  succeeded, // Money confirmed received
  failed, // Card declined, etc.
  refunded, // This specific transaction was reversed
  cancelled,
}

class TransactionModel {
  final String id;
  final String schoolId;

  // --- Links ---
  final String invoicePaymentId; // REQUIRED: The parent ledger this belongs to
  final String? invoiceId; // Optional: For direct querying/analytics

  /// The ID of the Student (Beneficiary).
  final String userId;

  /// The ID of the User who performed the action (Parent, Admin, etc.).
  final String senderId;

  // --- Financial Details ---
  final double amount; // Always positive. Type determines + or -
  final String currency;
  final TransactionType type;
  final TransactionStatus status;

  // --- Payment Gateway Info ---
  final String gateway; // e.g., 'xendit', 'stripe', 'cash_manual'
  final String? referenceId; // External ID (e.g., Xendit Payment ID)
  final Map<String, dynamic> gatewayMetadata; // Raw JSON from gateway

  // --- Audit ---
  final String? description;
  final Timestamp createdAt;
  final Timestamp? completedAt;

  TransactionModel({
    required this.id,
    required this.schoolId,
    required this.invoicePaymentId,
    this.invoiceId,
    required this.userId,
    required this.senderId, // New required field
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
  bool get affectsBalance => status == TransactionStatus.succeeded;

  // Is this a payment adding to the school's wallet?
  bool get isPayment => type == TransactionType.income;

  // Is this money leaving the school?
  bool get isRefund => type == TransactionType.expense;

  // --- copyWith Method ---
  TransactionModel copyWith({
    String? id,
    String? schoolId,
    String? invoicePaymentId,
    String? invoiceId,
    String? userId,
    String? senderId, // Added to copyWith
    double? amount,
    String? currency,
    TransactionType? type,
    TransactionStatus? status,
    String? gateway,
    String? referenceId,
    Map<String, dynamic>? gatewayMetadata,
    String? description,
    Timestamp? createdAt,
    Timestamp? completedAt,
  }) {
    return TransactionModel(
      id: id ?? this.id,
      schoolId: schoolId ?? this.schoolId,
      invoicePaymentId: invoicePaymentId ?? this.invoicePaymentId,
      invoiceId: invoiceId ?? this.invoiceId,
      userId: userId ?? this.userId,
      senderId: senderId ?? this.senderId, // Added here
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
  factory TransactionModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return TransactionModel(
      id: doc.id,
      schoolId: data['school_id'] ?? '',
      invoicePaymentId: data['invoice_payment_id'] ?? '',
      invoiceId: data['invoice_id'],
      userId: data['user_id'] ?? '',
      senderId: data['sender_id'] ?? '', // Added mapping
      amount: (data['amount'] as num?)?.toDouble() ?? 0.0,
      currency: data['currency'] ?? 'IDR',
      type: TransactionType.values.firstWhere((e) => e.name == data['type'], orElse: () => TransactionType.income),
      status: TransactionStatus.values.firstWhere((e) => e.name == data['status'], orElse: () => TransactionStatus.pending),
      gateway: data['gateway'] ?? 'unknown',
      referenceId: data['reference_id'],
      gatewayMetadata: data['gateway_metadata'] is Map ? Map<String, dynamic>.from(data['gateway_metadata']) : {},
      description: data['description'],
      createdAt: data['created_at'] as Timestamp? ?? Timestamp.now(),
      completedAt: data['completed_at'] as Timestamp?,
    );
  }

  // --- To Firestore ---
  Map<String, dynamic> toFirestore() {
    return {
      'id': id,
      'school_id': schoolId,
      'invoice_payment_id': invoicePaymentId,
      'invoice_id': invoiceId,
      'user_id': userId,
      'sender_id': senderId, // Added to map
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
    };
  }
}
