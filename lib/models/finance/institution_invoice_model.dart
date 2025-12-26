// models/finance/tuition_invoice_model.dart
import 'package:cloud_firestore/cloud_firestore.dart';

/// --- Enums ---
enum InvoiceTargetType {
  allStudents,
  byClassroom,
  byStudent,
}

// NOTE: InvoiceStatus enum has been removed.

class InstitutionInvoiceModel {
  final String id;
  final String schoolId;
  final String? createdBy;

  final String title;
  final String description;
  final double amount; // RENAMED from originalAmount
  final String currency;

  // Academic year this invoice belongs to (e.g. "2024-2025")
  final String runningYear;

  // Query-optimized fields
  final List<String> targetStudentIds;
  final List<String> targetClassroomIds;
  final bool isGlobal;
  final InvoiceTargetType targetType;

  final Timestamp issuedAt;
  final Timestamp? dueDate;

  // Document Status
  final bool isPublished;

  // Payment tracking fields (All explicit payment status fields like status, transactionId, paidAt, and amountPaid have been removed)
  final Timestamp updatedAt;

  InstitutionInvoiceModel({
    required this.id,
    required this.schoolId,
    this.createdBy,
    required this.title,
    this.description = '',
    required this.amount, // RENAMED argument
    this.currency = 'IDR',
    this.runningYear = '2024-2025',
    required this.targetStudentIds,
    this.targetClassroomIds = const [],
    this.isGlobal = false,
    required this.targetType,
    required this.issuedAt,
    this.dueDate,
    this.isPublished = false, // Default to unpublished (draft)
    // REMOVED: this.amountPaid
    required this.updatedAt,
  });

  // ---------- Factory from Firestore ----------
  factory InstitutionInvoiceModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;

    List<String> parseStringList(dynamic value) => List<String>.from(value ?? []);

    InvoiceTargetType parseTargetType(String? value) {
      try {
        return InvoiceTargetType.values.byName(value ?? 'byStudent');
      } catch (_) {
        return InvoiceTargetType.byStudent;
      }
    }

    return InstitutionInvoiceModel(
      id: doc.id,
      schoolId: data['school_id'] as String,
      createdBy: data['created_by'] as String?,
      title: data['title'] as String,
      description: data['description'] as String? ?? '',
      amount: (data['amount'] as num).toDouble(), // UPDATED: Reads 'amount' from Firestore
      currency: data['currency'] as String? ?? 'IDR',

      runningYear: data['running_year'] as String? ?? '2024-2025',

      // Query fields
      targetStudentIds: parseStringList(data['target_student_ids']),
      targetClassroomIds: parseStringList(data['target_classroom_ids']),
      isGlobal: data['is_global'] as bool? ?? false,
      targetType: parseTargetType(data['target_type'] as String?),

      issuedAt: data['issued_at'] as Timestamp,
      dueDate: data['due_date'] as Timestamp?,

      // Document Status
      isPublished: data['is_published'] as bool? ?? false,

      // REMOVED: amountPaid parsing
      updatedAt: data['updated_at'] as Timestamp,
    );
  }

  // ---------- To Firestore ----------
  Map<String, dynamic> toFirestore() {
    return {
      'id': id,
      'school_id': schoolId,
      'created_by': createdBy,
      'title': title,
      'description': description,
      'amount': amount, // UPDATED: Writes to 'amount' field
      'currency': currency,

      'running_year': runningYear,

      // Query fields
      'target_student_ids': targetStudentIds,
      'target_classroom_ids': targetClassroomIds,
      'is_global': isGlobal,
      'target_type': targetType.name,

      'issued_at': issuedAt,
      'due_date': dueDate,

      // Document Status
      'is_published': isPublished,

      // REMOVED: amount_paid storage
      'updated_at': FieldValue.serverTimestamp(),
    };
  }
}
