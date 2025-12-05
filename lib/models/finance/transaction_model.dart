// models/transaction/transaction_model.dart
import 'package:cloud_firestore/cloud_firestore.dart';

enum TransactionType {
  income, // Money coming IN (student pays fee, top-up, etc.)
  expense, // Money going OUT (refund, payout, school expense)
}

enum TransactionStatus {
  pending, // Waiting for payment / confirmation
  processing, // Webhook received, being processed
  succeeded, // Payment successful
  failed, // Payment failed
  cancelled, // Manually cancelled
  refunded, // Full or partial refund
  disputed, // Chargeback / dispute opened
}

/// Categories for classifying financial transactions in the school system.
enum TransactionCategory {
  tuitionFee,
  registrationFee,
  bookFee,
  uniformFee,
  examFee,
  transportationFee,
  donation,
  refund,
  payout,
  other,
}

class TransactionModel {
  final String id;
  final String userId; // Student / Parent UID
  final String? studentId; // Linked student (if different from user)
  final double amount; // Always positive
  final String currency; // "IDR", "USD", etc.
  final TransactionType type; // income or expense
  final TransactionStatus status;
  final TransactionCategory category;

  final String gateway; // "paypal", "stripe", "xendit", "bank_transfer", "offline"
  final Map<String, dynamic> gatewayData; // Raw gateway-specific data

  final String? description;
  final String? referenceId; // Invoice ID, order ID, etc.
  final Timestamp createdAt;
  final Timestamp? updatedAt;
  final Timestamp? completedAt;

  final String? createdBy; // Admin UID who created (for offline)
  final String? notes; // Admin notes

  // 🌟 NEW FIELD: Links to the InvoicePaymentModel (The payment application record) 🌟
  final String? invoicePaymentId;

  TransactionModel({
    required this.id,
    required this.userId,
    this.studentId,
    required this.amount,
    required this.currency,
    required this.type,
    this.status = TransactionStatus.pending,
    this.category = TransactionCategory.other,
    required this.gateway,
    required this.gatewayData,
    this.description,
    this.referenceId,
    required this.createdAt,
    this.updatedAt,
    this.completedAt,
    this.createdBy,
    this.notes,
    // 🌟 NEW FIELD: Add to constructor 🌟
    this.invoicePaymentId,
  });

  // Factory from Firestore
  factory TransactionModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;

    return TransactionModel(
      id: doc.id,
      userId: data['user_id'] as String,
      studentId: data['student_id'] as String?,
      amount: (data['amount'] as num).toDouble(),
      currency: data['currency'] as String? ?? 'IDR',
      type: TransactionType.values.byName(data['type'] as String),
      status: TransactionStatus.values.byName(data['status'] as String? ?? 'pending'),
      category: TransactionCategory.values.byName(data['category'] as String? ?? 'other'),
      gateway: data['gateway'] as String,
      gatewayData: Map<String, dynamic>.from(data['gateway_data'] ?? {}),
      description: data['description'] as String?,
      referenceId: data['reference_id'] as String?,
      createdAt: data['created_at'] as Timestamp,
      updatedAt: data['updated_at'] as Timestamp?,
      completedAt: data['completed_at'] as Timestamp?,
      createdBy: data['created_by'] as String?,
      notes: data['notes'] as String?,
      // 🌟 NEW FIELD: Read from Firestore ('invoice_payment_id') 🌟
      invoicePaymentId: data['invoice_payment_id'] as String?,
    );
  }

  // To Firestore
  Map<String, dynamic> toFirestore() {
    return {
      'user_id': userId,
      'student_id': studentId,
      'amount': amount,
      'currency': currency,
      'type': type.name,
      'status': status.name,
      'category': category.name,
      'gateway': gateway,
      'gateway_data': gatewayData,
      'description': description,
      'reference_id': referenceId,
      'created_at': createdAt,
      'updated_at': FieldValue.serverTimestamp(),
      // 🌟 NEW FIELD: Write to Firestore ('invoice_payment_id') 🌟
      if (invoicePaymentId != null) 'invoice_payment_id': invoicePaymentId,
      if (completedAt != null) 'completed_at': completedAt,
      if (createdBy != null) 'created_by': createdBy,
      if (notes != null) 'notes': notes,
    };
  }

  // Helper: Is this transaction income for the school?
  bool get isIncome => type == TransactionType.income;

  // Helper: Is this transaction expense (refund/payout)?
  double get netAmount => isIncome ? amount : -amount;

  // Helper: Human readable status
  String get statusLabel => status.name[0].toUpperCase() + status.name.substring(1);

  // Copy with
  TransactionModel copyWith({
    TransactionStatus? status,
    Map<String, dynamic>? gatewayData,
    Timestamp? completedAt,
    String? notes,
    // 🌟 NEW FIELD: Add to copyWith 🌟
    String? invoicePaymentId,
  }) {
    return TransactionModel(
      id: id,
      userId: userId,
      studentId: studentId,
      amount: amount,
      currency: currency,
      type: type,
      status: status ?? this.status,
      category: category,
      gateway: gateway,
      gatewayData: gatewayData ?? this.gatewayData,
      description: description,
      referenceId: referenceId,
      createdAt: createdAt,
      updatedAt: Timestamp.now(),
      completedAt: completedAt ?? this.completedAt,
      createdBy: createdBy,
      notes: notes ?? this.notes,
      // 🌟 NEW FIELD: Copy the existing or new ID 🌟
      invoicePaymentId: invoicePaymentId ?? this.invoicePaymentId,
    );
  }
}
