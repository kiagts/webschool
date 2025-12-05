// models/finance/tuition_invoice_model.dart
import 'package:cloud_firestore/cloud_firestore.dart';

// --- Enums ---

// We keep this enum for clarity on the Admin side, but the database query will ignore it.
enum InvoiceTargetType {
  allStudents,
  byClassroom,
  byStudent,
}

/// Defines the payment status of the entire invoice.
enum InvoiceStatus {
  unpaid,
  partial, // Useful for installments or over/under payment checks
  paid,
  cancelled,
}

// --- The Model ---

class TuitionInvoiceModel {
  final String id;
  final String schoolId;
  final String? createdBy;

  final String title;
  final String description;
  final double originalAmount;
  final String currency;

  // 🌟 QUERY-OPTIMIZED FIELDS 🌟
  // 1. Array containing the ID of *every student* this invoice applies to.
  // This enables efficient querying using db.where('target_student_ids', 'arrayContains', studentId).
  final List<String> targetStudentIds;

  // 2. An array of classroom IDs (for admin filtering and reference only).
  final List<String> targetClassroomIds;

  // 3. Simple boolean flag for global fees (useful for initial filtering on Admin side)
  final bool isGlobal;

  // 4. Reference for clarity (optional, can be inferred from other fields)
  final InvoiceTargetType targetType;

  final Timestamp issuedAt;
  final Timestamp? dueDate;

  // Payment Tracking Fields
  final InvoiceStatus status;
  final double amountPaid;
  final String? transactionId;
  final Timestamp? paidAt;
  final Timestamp updatedAt;

  TuitionInvoiceModel({
    required this.id,
    required this.schoolId,
    this.createdBy,
    required this.title,
    this.description = '',
    required this.originalAmount,
    this.currency = 'IDR',
    // Query fields
    required this.targetStudentIds,
    this.targetClassroomIds = const [],
    this.isGlobal = false,
    required this.targetType,
    // Date/Status fields
    required this.issuedAt,
    this.dueDate,
    this.status = InvoiceStatus.unpaid,
    this.amountPaid = 0.0,
    this.transactionId,
    this.paidAt,
    required this.updatedAt,
  });

  // Factory from Firestore
  factory TuitionInvoiceModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;

    // Helper to safely parse Lists and Enums
    List<String> parseStringList(dynamic value) => List<String>.from(value ?? []);
    InvoiceTargetType parseTargetType(String? value) {
      try {
        return InvoiceTargetType.values.byName(value ?? 'byStudent');
      } catch (_) {
        return InvoiceTargetType.byStudent; // Default fallback
      }
    }

    return TuitionInvoiceModel(
      id: doc.id,
      schoolId: data['school_id'] as String,
      createdBy: data['created_by'] as String?,
      title: data['title'] as String,
      description: data['description'] as String? ?? '',
      originalAmount: (data['original_amount'] as num).toDouble(),
      currency: data['currency'] as String? ?? 'IDR',

      // 🌟 QUERY FIELDS PARSING 🌟
      targetStudentIds: parseStringList(data['target_student_ids']),
      targetClassroomIds: parseStringList(data['target_classroom_ids']),
      isGlobal: data['is_global'] as bool? ?? false,
      targetType: parseTargetType(data['target_type'] as String?),

      issuedAt: data['issued_at'] as Timestamp,
      dueDate: data['due_date'] as Timestamp?,

      // Tracking
      status: InvoiceStatus.values.byName(data['status'] as String? ?? 'unpaid'),
      amountPaid: (data['amount_paid'] as num?)?.toDouble() ?? 0.0,
      transactionId: data['transaction_id'] as String?,
      paidAt: data['paid_at'] as Timestamp?,
      updatedAt: data['updated_at'] as Timestamp,
    );
  }

  // To Firestore
  Map<String, dynamic> toFirestore() {
    return {
      'id': id,
      'school_id': schoolId,
      'created_by': createdBy,
      'title': title,
      'description': description,
      'original_amount': originalAmount,
      'currency': currency,

      // 🌟 QUERY FIELDS STORAGE 🌟
      'target_student_ids': targetStudentIds,
      'target_classroom_ids': targetClassroomIds,
      'is_global': isGlobal,
      'target_type': targetType.name,

      'issued_at': issuedAt,
      'due_date': dueDate,
      'status': status.name,
      'amount_paid': amountPaid,
      'transaction_id': transactionId,
      'paid_at': paidAt,
      'updated_at': FieldValue.serverTimestamp(),
    };
  }
}
