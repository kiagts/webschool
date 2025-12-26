// models/finance/invoice_payment_model.dart
import 'package:cloud_firestore/cloud_firestore.dart';

enum InvoicePaymentStatus {
  pending, // Record created, waiting for transaction success
  applied, // Transaction succeeded, payment amount applied to invoice
  failed, // Transaction failed/expired, payment not applied
}

class InvoicePaymentModel {
  // Document ID of this payment record
  final String id;
  final String schoolId;

  // --- Foreign Keys ---
  final String invoiceId; // Links to InstitutionInvoiceModel
  // 🌟 NEW FIELD: Links to the successful TransactionModel 🌟
  final String? transactionId;

  // --- Payment Intent & Details (Initial Data) ---
  final String userId;
  final double amountDue;
  final String currency;

  // --- Status & Tracking ---
  final InvoicePaymentStatus status;
  final String paymentGateway;
  final Timestamp createdAt;
  final Timestamp? paidAt;
  final double amountApplied;

  final String? createdBy;
  final String? notes;

  InvoicePaymentModel({
    required this.id,
    required this.schoolId,
    required this.invoiceId,
    this.transactionId, // Add to constructor
    required this.userId,
    required this.amountDue,
    required this.currency,
    this.status = InvoicePaymentStatus.pending,
    required this.paymentGateway,
    required this.createdAt,
    this.paidAt,
    this.amountApplied = 0.0,
    this.createdBy,
    this.notes,
  });

  // Factory from Firestore
  factory InvoicePaymentModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;

    return InvoicePaymentModel(
      id: doc.id,
      schoolId: data['school_id'] as String,
      invoiceId: data['invoice_id'] as String,
      // 🌟 NEW FIELD: Read from Firestore 🌟
      transactionId: data['transaction_id'] as String?,
      userId: data['user_id'] as String,
      amountDue: (data['amount_due'] as num).toDouble(),
      currency: data['currency'] as String,
      status: InvoicePaymentStatus.values.byName(data['status'] as String? ?? 'pending'),
      paymentGateway: data['payment_gateway'] as String,
      createdAt: data['created_at'] as Timestamp,
      paidAt: data['paid_at'] as Timestamp?,
      amountApplied: (data['amount_applied'] as num?)?.toDouble() ?? 0.0,
      createdBy: data['created_by'] as String?,
      notes: data['notes'] as String?,
    );
  }

  // To Firestore
  Map<String, dynamic> toFirestore() {
    return {
      'id': id,
      'school_id': schoolId,
      'invoice_id': invoiceId,
      // 🌟 NEW FIELD: Write to Firestore 🌟
      if (transactionId != null) 'transaction_id': transactionId,
      'user_id': userId,
      'amount_due': amountDue,
      'currency': currency,
      'status': status.name,
      'payment_gateway': paymentGateway,
      'created_at': createdAt,
      'paid_at': paidAt,
      'amount_applied': amountApplied,
      if (createdBy != null) 'created_by': createdBy,
      if (notes != null) 'notes': notes,
    };
  }
}
