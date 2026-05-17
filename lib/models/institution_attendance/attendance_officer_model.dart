import 'package:cloud_firestore/cloud_firestore.dart';

class AttendanceOfficerModel {
  final String id;
  final String institutionId;
  final String userId;

  // Data Denormalisasi (Wajib disimpan langsung)
  final String officerName;
  final String? officerImage;

  final String? assignedGate;
  final bool isActive;

  // Izin / Permissions (Scan)
  final bool canScanStudent;
  final bool canScanTeacher;
  final bool canScanStaff;

  // Izin / Permissions (Manajemen & Laporan)
  final bool canRecapAttendance;

  final Timestamp? createdAt;
  final Timestamp? updatedAt;

  AttendanceOfficerModel({
    required this.id,
    required this.institutionId,
    required this.userId,
    required this.officerName,
    this.officerImage,
    this.assignedGate,
    this.isActive = true,
    this.canScanStudent = true,
    this.canScanTeacher = false,
    this.canScanStaff = false,
    this.canRecapAttendance = false, // Default false demi keamanan
    this.createdAt,
    this.updatedAt,
  });

  factory AttendanceOfficerModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};

    return AttendanceOfficerModel(
      id: doc.id,
      institutionId: data['institution_id'] ?? '',
      userId: data['user_id'] ?? '',
      officerName: data['officer_name'] ?? 'Unknown Petugas',
      officerImage: data['officer_image'],
      assignedGate: data['assigned_gate'],
      isActive: data['is_active'] ?? true,
      canScanStudent: data['can_scan_student'] ?? true,
      canScanTeacher: data['can_scan_teacher'] ?? false,
      canScanStaff: data['can_scan_staff'] ?? false,
      canRecapAttendance: data['can_recap_attendance'] ?? false, // Parsing dari DB
      createdAt: data['created_at'],
      updatedAt: data['updated_at'],
    );
  }

  Map<String, dynamic> toFirestore({bool exceptNull = false}) {
    final map = {
      'institution_id': institutionId,
      'user_id': userId,
      'officer_name': officerName,
      'officer_image': officerImage,
      'assigned_gate': assignedGate,
      'is_active': isActive,
      'can_scan_student': canScanStudent,
      'can_scan_teacher': canScanTeacher,
      'can_scan_staff': canScanStaff,
      'can_recap_attendance': canRecapAttendance, // Simpan ke DB
      'created_at': createdAt,
      'updated_at': updatedAt,
    };
    if (exceptNull) map.removeWhere((_, value) => value == null);
    return map;
  }
}
