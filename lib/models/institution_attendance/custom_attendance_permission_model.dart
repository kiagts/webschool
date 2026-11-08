import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

/// Model Perizinan Khusus Custom Attendance (`CustomAttendancePermissionModel`),
/// disimpan di dalam subcollection sesi kegiatan:
/// `school/{schoolId}/custom_attendances/{sessionId}/permissions/{permissionId}`
///
/// Digunakan untuk menangani:
/// 1. **Izin Haid / Halangan Ibadah (`menstruation`)**:
///    Khusus siswi putri pada kegiatan rutin ibadah (seperti Sholat Dzuhur, Sholat Dhuha, Jumat)
///    baik untuk 1 hari maupun rentang beberapa hari sekaligus, tanpa mengubah status kehadiran
///    harian/jam pelajaran sekolah menjadi Alpa atau Izin sekolah.
/// 2. **Izin Kegiatan (`permission`)**:
///    Izin khusus tidak mengikuti kegiatan custom attendance tertentu.
/// 3. **Dispensasi / Tugas Sekolah (`dispensation`)**:
///    Siswa mengikuti lomba, tugas OSIS, piket, atau dispensasi resmi saat kegiatan berlangsung.
/// 4. **Sakit Khusus Kegiatan (`sick`)**:
///    Siswa sakit saat waktu kegiatan berlangsung.
class CustomAttendancePermissionModel {
  final String id;
  final String sessionId;
  final String sessionTitle;
  final String category; // 'prayer' | 'routine' | 'extracurricular' | 'event'

  final String studentId;
  final String studentName;
  final String? nisn;
  final String classroomId;
  final String className;

  /// Tipe bentuk perizinan:
  /// - 'menstruation' (Izin Haid / Halangan Ibadah)
  /// - 'dispensation' (Dispensasi / Tugas Sekolah)
  /// - 'permission' (Izin Kegiatan)
  /// - 'sick' (Sakit)
  final String permissionType;

  /// Status rekap yang dihasilkan pada `CustomAttendanceRecapModel`:
  /// - 'menstruation' (untuk tipe 'menstruation')
  /// - 'dispensation' (untuk tipe 'dispensation')
  /// - 'sick' (untuk tipe 'sick')
  /// - 'permission' (untuk tipe 'permission')
  final String attendanceStatus;

  final String reason;
  final Timestamp startDate;
  final Timestamp endDate;

  final String? issuerId;
  final String? issuerName;
  final bool isActive;
  final Timestamp? endedEarlyAt;
  final Timestamp createdAt;
  final Timestamp? updatedAt;

  CustomAttendancePermissionModel({
    required this.id,
    required this.sessionId,
    required this.sessionTitle,
    this.category = 'prayer',
    required this.studentId,
    required this.studentName,
    this.nisn,
    required this.classroomId,
    required this.className,
    required this.permissionType,
    String? attendanceStatus,
    required this.reason,
    required this.startDate,
    required this.endDate,
    this.issuerId,
    this.issuerName,
    this.isActive = true,
    this.endedEarlyAt,
    Timestamp? createdAt,
    this.updatedAt,
  }) : attendanceStatus = attendanceStatus ?? mapPermissionTypeToStatus(permissionType),
       createdAt = createdAt ?? Timestamp.now();

  static String mapPermissionTypeToStatus(String type) {
    switch (type.trim().toLowerCase()) {
      case 'menstruation':
      case 'haid':
        return 'menstruation';
      case 'dispensation':
      case 'dispensasi':
        return 'dispensation';
      case 'sick':
      case 'sakit':
        return 'sick';
      case 'permission':
      default:
        return 'permission';
    }
  }

  static String defaultReasonForType(String type) {
    switch (type.trim().toLowerCase()) {
      case 'menstruation':
        return AppHelper.translate('default_reason_menstruation');
      case 'dispensation':
        return AppHelper.translate('default_reason_dispensation');
      case 'sick':
        return AppHelper.translate('default_reason_sick');
      case 'permission':
      default:
        return AppHelper.translate('default_reason_activity_permission');
    }
  }

  factory CustomAttendancePermissionModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    final String pType = data['permission_type']?.toString() ?? 'permission';
    final Timestamp sDate = data['start_date'] is Timestamp ? data['start_date'] as Timestamp : Timestamp.now();
    final Timestamp eDate = data['end_date'] is Timestamp ? data['end_date'] as Timestamp : sDate;

    return CustomAttendancePermissionModel(
      id: doc.id,
      sessionId: data['session_id']?.toString() ?? '',
      sessionTitle: data['session_title']?.toString() ?? '',
      category: data['category']?.toString() ?? 'event',
      studentId: data['student_id']?.toString() ?? '',
      studentName: data['student_name']?.toString() ?? 'Unknown',
      nisn: data['nisn']?.toString(),
      classroomId: data['classroom_id']?.toString() ?? '',
      className: data['class_name']?.toString() ?? '-',
      permissionType: pType,
      attendanceStatus: data['attendance_status']?.toString() ?? mapPermissionTypeToStatus(pType),
      reason: data['reason']?.toString() ?? '',
      startDate: sDate,
      endDate: eDate,
      issuerId: data['issuer_id']?.toString(),
      issuerName: data['issuer_name']?.toString(),
      isActive: data['is_active'] ?? true,
      endedEarlyAt: data['ended_early_at'] is Timestamp ? data['ended_early_at'] as Timestamp : null,
      createdAt: data['created_at'] is Timestamp ? data['created_at'] as Timestamp : sDate,
      updatedAt: data['updated_at'] is Timestamp ? data['updated_at'] as Timestamp : null,
    );
  }

  Map<String, dynamic> toFirestore({bool exceptNull = false}) {
    final map = <String, dynamic>{
      'session_id': sessionId,
      'session_title': sessionTitle,
      'category': category,
      'student_id': studentId,
      'student_name': studentName,
      'nisn': nisn,
      'classroom_id': classroomId,
      'class_name': className,
      'permission_type': permissionType,
      'attendance_status': attendanceStatus,
      'reason': reason,
      'start_date': startDate,
      'end_date': endDate,
      'issuer_id': issuerId,
      'issuer_name': issuerName,
      'is_active': isActive,
      'ended_early_at': endedEarlyAt,
      'created_at': createdAt,
      'updated_at': updatedAt ?? Timestamp.now(),
    };
    if (exceptNull) map.removeWhere((_, v) => v == null);
    return map;
  }

  CustomAttendancePermissionModel copyWith({
    String? id,
    String? sessionId,
    String? sessionTitle,
    String? category,
    String? studentId,
    String? studentName,
    String? nisn,
    String? classroomId,
    String? className,
    String? permissionType,
    String? attendanceStatus,
    String? reason,
    Timestamp? startDate,
    Timestamp? endDate,
    String? issuerId,
    String? issuerName,
    bool? isActive,
    Timestamp? endedEarlyAt,
    Timestamp? createdAt,
    Timestamp? updatedAt,
  }) {
    final nextType = permissionType ?? this.permissionType;
    return CustomAttendancePermissionModel(
      id: id ?? this.id,
      sessionId: sessionId ?? this.sessionId,
      sessionTitle: sessionTitle ?? this.sessionTitle,
      category: category ?? this.category,
      studentId: studentId ?? this.studentId,
      studentName: studentName ?? this.studentName,
      nisn: nisn ?? this.nisn,
      classroomId: classroomId ?? this.classroomId,
      className: className ?? this.className,
      permissionType: nextType,
      attendanceStatus: attendanceStatus ?? (permissionType != null ? mapPermissionTypeToStatus(nextType) : this.attendanceStatus),
      reason: reason ?? this.reason,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      issuerId: issuerId ?? this.issuerId,
      issuerName: issuerName ?? this.issuerName,
      isActive: isActive ?? this.isActive,
      endedEarlyAt: endedEarlyAt ?? this.endedEarlyAt,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  bool get isMenstruation => permissionType == 'menstruation';
  bool get isDispensation => permissionType == 'dispensation';
  bool get isSick => permissionType == 'sick';

  String get permissionTypeLabel {
    switch (permissionType) {
      case 'menstruation':
        return AppHelper.translate('menstruation_leave');
      case 'dispensation':
        return AppHelper.translate('dispensation');
      case 'sick':
        return AppHelper.translate('sick');
      case 'permission':
      default:
        return AppHelper.translate('activity_permission');
    }
  }

  /// Mengecek apakah izin ini aktif pada tanggal [checkDate].
  bool appliesToDate(DateTime checkDate) {
    if (!isActive) return false;
    final target = DateTime(checkDate.year, checkDate.month, checkDate.day);
    final s = startDate.toDate();
    final e = endDate.toDate();
    final startOnly = DateTime(s.year, s.month, s.day);
    final endOnly = DateTime(e.year, e.month, e.day);
    return !target.isBefore(startOnly) && !target.isAfter(endOnly);
  }

  int get totalDurationDays {
    final s = startDate.toDate();
    final e = endDate.toDate();
    final startOnly = DateTime(s.year, s.month, s.day);
    final endOnly = DateTime(e.year, e.month, e.day);
    final diff = endOnly.difference(startOnly).inDays + 1;
    return diff < 1 ? 1 : diff;
  }

  bool get isSingleDay => totalDurationDays == 1;

  int dayNumberOn(DateTime checkDate) {
    final s = startDate.toDate();
    final startOnly = DateTime(s.year, s.month, s.day);
    final target = DateTime(checkDate.year, checkDate.month, checkDate.day);
    final idx = target.difference(startOnly).inDays + 1;
    return idx.clamp(1, totalDurationDays);
  }

  int remainingDaysFrom(DateTime checkDate) {
    final e = endDate.toDate();
    final endOnly = DateTime(e.year, e.month, e.day);
    final target = DateTime(checkDate.year, checkDate.month, checkDate.day);
    final rem = endOnly.difference(target).inDays + 1;
    return rem < 0 ? 0 : rem;
  }

  String get formattedDateRange {
    final fmt = DateFormat('dd MMM yyyy');
    if (isSingleDay) {
      return fmt.format(startDate.toDate());
    }
    return '${DateFormat('dd MMM').format(startDate.toDate())} - ${fmt.format(endDate.toDate())} ($totalDurationDays ${AppHelper.translate("days_label")})';
  }
}
