import 'package:cloud_firestore/cloud_firestore.dart';

class DailyAttendanceModel {
  final String id; // Recommend formatting as YYYY-MM-DD
  final Timestamp date;
  final int totalExpected;
  final int presentCount;
  final int lateCount;
  final bool isClosed; // Admin can toggle this to stop accepting scans
  final Timestamp? createdAt;
  final Timestamp? updatedAt;

  DailyAttendanceModel({
    required this.id,
    required this.date,
    this.totalExpected = 0,
    this.presentCount = 0,
    this.lateCount = 0,
    this.isClosed = false,
    this.createdAt,
    this.updatedAt,
  });

  factory DailyAttendanceModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return DailyAttendanceModel(
      id: doc.id,
      date: data['date'] ?? Timestamp.now(),
      totalExpected: data['total_expected'] ?? 0,
      presentCount: data['present_count'] ?? 0,
      lateCount: data['late_count'] ?? 0,
      isClosed: data['is_closed'] ?? false,
      createdAt: data['created_at'],
      updatedAt: data['updated_at'],
    );
  }

  Map<String, dynamic> toFirestore({bool exceptNull = false}) {
    final map = {
      'date': date,
      'total_expected': totalExpected,
      'present_count': presentCount,
      'late_count': lateCount,
      'is_closed': isClosed,
      'created_at': createdAt,
      'updated_at': updatedAt,
    };
    if (exceptNull) map.removeWhere((_, v) => v == null);
    return map;
  }
}
