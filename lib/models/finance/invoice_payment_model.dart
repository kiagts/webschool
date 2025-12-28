import 'package:cloud_firestore/cloud_firestore.dart';

enum InvoicePaymentStatus {
  unpaid, // Amount Collected = 0
  partial, // 0 < Amount Collected < Total
  paid, // Amount Collected >= Total
  overpaid, // Amount Collected > Total (Possible via manual entry or refund logic error)
}

class InvoicePaymentModel {
  final String id;
  final String schoolId;

  // --- Links ---
  final String invoiceId; // Points to InstitutionInvoiceModel
  final String studentId; // Points to the Student (User)

  // --- Financial Summary ---
  final double totalAmountDue; // Snapshot of the invoice amount
  final double amountCollected; // The sum of all 'succeeded' income transactions minus refunds
  final String currency;

  // --- Status & Meta ---
  final InvoicePaymentStatus status;
  final Timestamp createdAt;
  final Timestamp updatedAt;

  // --- Helpers ---
  double get remainingBalance {
    final balance = totalAmountDue - amountCollected;
    return balance < 0 ? 0 : balance; // Never show negative balance in UI
  }

  bool get isFullyPaid => amountCollected >= (totalAmountDue - 1); // 1.0 buffer for float errors

  InvoicePaymentModel({
    required this.id,
    required this.schoolId,
    required this.invoiceId,
    required this.studentId,
    required this.totalAmountDue,
    this.amountCollected = 0.0,
    required this.currency,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
  });

  // --- Factory ---
  factory InvoicePaymentModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;

    return InvoicePaymentModel(
      id: doc.id,
      schoolId: data['school_id'] ?? '',
      invoiceId: data['invoice_id'] ?? '',
      studentId: data['student_id'] ?? '',
      totalAmountDue: (data['total_amount_due'] as num?)?.toDouble() ?? 0.0,
      amountCollected: (data['amount_collected'] as num?)?.toDouble() ?? 0.0,
      currency: data['currency'] ?? 'IDR',
      status: InvoicePaymentStatus.values.firstWhere(
        (e) => e.name == data['status'],
        orElse: () => InvoicePaymentStatus.unpaid,
      ),
      createdAt: data['created_at'] as Timestamp? ?? Timestamp.now(),
      updatedAt: data['updated_at'] as Timestamp? ?? Timestamp.now(),
    );
  }

  // --- To Firestore ---
  Map<String, dynamic> toFirestore() {
    return {
      'school_id': schoolId,
      'invoice_id': invoiceId,
      'student_id': studentId,
      'total_amount_due': totalAmountDue,
      'amount_collected': amountCollected,
      'currency': currency,
      'status': status.name, // Stored as string for easy Admin filtering
      'created_at': createdAt,
      'updated_at': updatedAt, // Usually updated via ServerTimestamp
    };
  }

  // --- Copy With (For Optimistic Updates) ---
  InvoicePaymentModel copyWith({
    double? amountCollected,
    InvoicePaymentStatus? status,
    Timestamp? updatedAt,
  }) {
    return InvoicePaymentModel(
      id: id,
      schoolId: schoolId,
      invoiceId: invoiceId,
      studentId: studentId,
      totalAmountDue: totalAmountDue,
      amountCollected: amountCollected ?? this.amountCollected,
      currency: currency,
      status: status ?? this.status,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
