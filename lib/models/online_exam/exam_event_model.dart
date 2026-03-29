import 'package:cloud_firestore/cloud_firestore.dart';

class ExamEventModel {
  final String id;
  final String title; // Contoh: "Ujian Akhir Semester Ganjil"
  final String? description;
  final String academicYear; // Contoh: "2023/2024"
  final String semester; // Contoh: "Ganjil" atau "1"

  // Jenis Event: "UAS", "UTS", "TRY_OUT", "REMEDIAL"
  final String type;

  // Periode Global Event (Rentang waktu seluruh ujian berlangsung)
  final DateTime startDate;
  final DateTime endDate;

  // Status: "DRAFT", "PUBLISHED", "ARCHIVED"
  final String status;

  // Daftar SEMUA kelas yang berpartisipasi dalam event ini
  final List<String> targetClassIds;

  // [TAMBAHAN] Menyimpan konfigurasi dinamis template cetak kartu ujian
  final Map<String, dynamic>? cardTemplate;

  final DateTime createdAt;
  final DateTime updatedAt;

  ExamEventModel({
    required this.id,
    required this.title,
    this.description,
    required this.academicYear,
    required this.semester,
    required this.type,
    required this.startDate,
    required this.endDate,
    required this.status,
    required this.targetClassIds,
    this.cardTemplate,
    required this.createdAt,
    required this.updatedAt,
  });

  /// Helper untuk mengecek apakah Event sedang berlangsung secara global
  bool get isOngoing {
    final now = DateTime.now();
    return status == 'PUBLISHED' && now.isAfter(startDate) && now.isBefore(endDate);
  }

  ExamEventModel copyWith({
    String? id,
    String? title,
    String? description,
    String? academicYear,
    String? semester,
    String? type,
    DateTime? startDate,
    DateTime? endDate,
    String? status,
    List<String>? targetClassIds,
    Map<String, dynamic>? cardTemplate,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return ExamEventModel(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      academicYear: academicYear ?? this.academicYear,
      semester: semester ?? this.semester,
      type: type ?? this.type,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      status: status ?? this.status,
      targetClassIds: targetClassIds ?? this.targetClassIds,
      cardTemplate: cardTemplate ?? this.cardTemplate,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'academicYear': academicYear,
      'semester': semester,
      'type': type,
      'startDate': Timestamp.fromDate(startDate),
      'endDate': Timestamp.fromDate(endDate),
      'status': status,
      'targetClassIds': targetClassIds,
      'cardTemplate': cardTemplate,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }

  factory ExamEventModel.fromMap(Map<String, dynamic> map, String docId) {
    return ExamEventModel(
      id: docId,
      title: map['title'] ?? '',
      description: map['description'],
      academicYear: map['academicYear'] ?? '',
      semester: map['semester'] ?? '',
      type: map['type'] ?? 'UAS',
      startDate: (map['startDate'] as Timestamp).toDate(),
      endDate: (map['endDate'] as Timestamp).toDate(),
      status: map['status'] ?? 'DRAFT',
      targetClassIds: List<String>.from(map['targetClassIds'] ?? []),
      cardTemplate: map['cardTemplate'] as Map<String, dynamic>?,
      createdAt: (map['createdAt'] as Timestamp).toDate(),
      updatedAt: (map['updatedAt'] as Timestamp).toDate(),
    );
  }

  // Factory from Firestore DocumentSnapshot
  factory ExamEventModel.fromSnapshot(DocumentSnapshot doc) {
    return ExamEventModel.fromMap(doc.data() as Map<String, dynamic>, doc.id);
  }
}
