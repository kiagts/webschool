import 'package:cloud_firestore/cloud_firestore.dart';

class StudentPermissionModel {
  final String? id;
  final String studentId;
  final String studentName;
  final String classroomId;
  final String className;
  final String permissionType; // 'sick', 'permission', 'suspension', 'other'
  final String attendanceStatus; // 'present', 'sick', 'permission', 'absent'
  final String reason;
  final Timestamp startDate;
  final Timestamp endDate;
  final String issuerId;
  final String issuerName;
  final Timestamp createdAt;

  // 🔹 Field Baru: Attachment & Signature
  final String? attachment;
  final String? signature;

  StudentPermissionModel({
    this.id,
    required this.studentId,
    required this.studentName,
    required this.classroomId,
    required this.className,
    required this.permissionType,
    required this.attendanceStatus,
    required this.reason,
    required this.startDate,
    required this.endDate,
    required this.issuerId,
    required this.issuerName,
    required this.createdAt,
    this.attachment,
    this.signature,
  });

  factory StudentPermissionModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return StudentPermissionModel(
      id: doc.id,
      studentId: data['student_id'] ?? '',
      studentName: data['student_name'] ?? 'Unknown',
      classroomId: data['classroom_id'] ?? '',
      className: data['class_name'] ?? '-',
      permissionType: data['permission_type'] ?? 'permission',
      attendanceStatus: data['attendance_status'] ?? 'permission',
      reason: data['reason'] ?? '',
      startDate: data['start_date'] ?? Timestamp.now(),
      endDate: data['end_date'] ?? Timestamp.now(),
      issuerId: data['issuer_id'] ?? '',
      issuerName: data['issuer_name'] ?? '',
      createdAt: data['created_at'] ?? Timestamp.now(),
      attachment: data['attachment'],
      signature: data['signature'],
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'student_id': studentId,
      'student_name': studentName,
      'classroom_id': classroomId,
      'class_name': className,
      'permission_type': permissionType,
      'attendance_status': attendanceStatus,
      'reason': reason,
      'start_date': startDate,
      'end_date': endDate,
      'issuer_id': issuerId,
      'issuer_name': issuerName,
      'created_at': createdAt,
      'attachment': attachment,
      'signature': signature,
    };
  }
}
