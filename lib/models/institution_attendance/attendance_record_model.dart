import 'package:cloud_firestore/cloud_firestore.dart';

class AttendanceRecordModel {
  final String id; // Student ID
  final String studentName; // Denormalized to avoid extra DB reads
  final String? barcode;
  final Timestamp? checkInTime;
  final Timestamp? checkOutTime;

  /// e.g., 'present', 'late', 'absent'
  /// (Determined by combining the checkInTime with your `InstitutionAttendanceModel` tolerances)
  final String status;
  final String? scannedBy; // Admin or device ID that performed the scan

  AttendanceRecordModel({
    required this.id,
    required this.studentName,
    this.barcode,
    this.checkInTime,
    this.checkOutTime,
    required this.status,
    this.scannedBy,
  });

  factory AttendanceRecordModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return AttendanceRecordModel(
      id: doc.id,
      studentName: data['student_name'] ?? 'Unknown',
      barcode: data['barcode'],
      checkInTime: data['check_in_time'],
      checkOutTime: data['check_out_time'],
      status: data['status'] ?? 'absent',
      scannedBy: data['scanned_by'],
    );
  }

  Map<String, dynamic> toFirestore({bool exceptNull = false}) {
    final map = {
      'student_name': studentName,
      'barcode': barcode,
      'check_in_time': checkInTime,
      'check_out_time': checkOutTime,
      'status': status,
      'scanned_by': scannedBy,
    };
    if (exceptNull) map.removeWhere((_, v) => v == null);
    return map;
  }
}
