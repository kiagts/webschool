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
  final String userId; // Who performed the action (Parent/Student/Admin)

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

  // --- Factory ---
  factory TransactionModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return TransactionModel(
      id: doc.id,
      schoolId: data['school_id'] ?? '',
      invoicePaymentId: data['invoice_payment_id'] ?? '',
      invoiceId: data['invoice_id'],
      userId: data['user_id'] ?? '',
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
