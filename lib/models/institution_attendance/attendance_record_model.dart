import 'package:cloud_firestore/cloud_firestore.dart';

class AttendanceRecordModel {
  final String id; // Student ID
  final String studentName;
  final String? barcode;
  final Timestamp? checkInTime;
  final Timestamp? checkOutTime;
  final String status;
  final String? scannedBy;

  // --- FIELD UNTUK MENYIMPAN PAYLOAD QR (ENCRYPTED BASE64) ---
  final String? scannedPayload;

  AttendanceRecordModel({
    required this.id,
    required this.studentName,
    this.barcode,
    this.checkInTime,
    this.checkOutTime,
    required this.status,
    this.scannedBy,
    this.scannedPayload,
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
      scannedPayload: data['scanned_payload'], // Ambil dari Firestore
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
      'scanned_payload': scannedPayload, // Simpan ke Firestore
    };
    if (exceptNull) map.removeWhere((_, v) => v == null);
    return map;
  }
}
