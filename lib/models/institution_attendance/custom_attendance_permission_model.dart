import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

/// Model Perizinan Khusus Custom Attendance (`CustomAttendancePermissionModel`),
/// disimpan di dalam subcollection sesi kegiatan (1 dokumen per `studentId` per pengajuan izin):
/// `school/{schoolId}/custom_attendances/{sessionId}/permissions/{permissionId}`
///
/// Memisahkan antara:
/// 1. **Status Kehadiran (`attendanceStatus`)**:
///    Hanya 4 status utama: `'present'` (Hadir), `'permission'` (Izin), `'sick'` (Sakit), `'absent'` (Absen/Alpa).
/// 2. **Kategori Alasan (`permissionType`) & Teks Alasan (`reason`)**:
///    - `'menstruation'` (Alasan: Izin Haid / Halangan Ibadah — status default: `'permission'`)
///    - `'dispensation'` (Alasan: Dispensasi / Tugas Sekolah — status default: `'permission'` atau `'present'`)
///    - `'permission'` (Alasan: Izin Kegiatan / Keperluan — status default: `'permission'`)
///    - `'sick'` (Alasan: Sakit — status default: `'sick'`)
///    - `'other'` (Alasan Lainnya)
class CustomAttendancePermissionModel {
  static const List<String> validStatuses = [
    'permission',
    'sick',
    'present',
    'absent',
  ];

  static const List<String> validReasonCategories = [
    'menstruation',
    'dispensation',
    'permission',
    'sick',
    'other',
  ];

  final String id;
  final String sessionId;
  final String sessionTitle;
  final String category; // 'prayer' | 'routine' | 'extracurricular' | 'event'

  final String studentId;
  final String studentName;
  final String? nisn;
  final String classroomId;
  final String className;

  /// Kategori alasan perizinan:
  /// - 'menstruation' (Izin Haid / Halangan Ibadah)
  /// - 'dispensation' (Dispensasi / Tugas Sekolah)
  /// - 'permission' (Izin Kegiatan)
  /// - 'sick' (Sakit)
  /// - 'other' (Lainnya)
  final String permissionType;

  /// Status kehadiran pada rekap (`'present'` | `'permission'` | `'sick'` | `'absent'`)
  final String attendanceStatus;

  /// Alasan / keterangan lengkap perizinan (misal: "Izin Haid (Bebas Ibadah)", "Dispensasi Lomba", dll.)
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
  }) : attendanceStatus = normalizeAttendanceStatus(
         attendanceStatus,
         fallbackReasonCategory: permissionType,
       ),
       createdAt = createdAt ?? Timestamp.now();

  /// Menormalkan status kehadiran agar selalu salah satu dari:
  /// `'present'`, `'permission'`, `'sick'`, atau `'absent'`.
  static String normalizeAttendanceStatus(
    String? rawStatus, {
    String? fallbackReasonCategory,
  }) {
    final s = (rawStatus ?? '').trim().toLowerCase();
    if (s == 'present' || s == 'hadir') return 'present';
    if (s == 'sick' || s == 'sakit') return 'sick';
    if (s == 'absent' || s == 'alpa' || s == 'alpha') return 'absent';
    if (s == 'permission' || s == 'permit' || s == 'izin' || s == 'excused' || s == 'menstruation' || s == 'dispensation') {
      return 'permission';
    }
    return mapPermissionTypeToStatus(fallbackReasonCategory ?? 'permission');
  }

  /// Menentukan status kehadiran default berdasarkan kategori alasan:
  /// - `'sick'` -> `'sick'`
  /// - `'present'` -> `'present'`
  /// - `'absent'` -> `'absent'`
  /// - `'menstruation'`, `'dispensation'`, `'permission'`, `'other'` -> `'permission'`
  static String mapPermissionTypeToStatus(String type) {
    switch (type.trim().toLowerCase()) {
      case 'sick':
      case 'sakit':
        return 'sick';
      case 'present':
      case 'hadir':
        return 'present';
      case 'absent':
      case 'alpa':
        return 'absent';
      case 'menstruation':
      case 'haid':
      case 'dispensation':
      case 'dispensasi':
      case 'permission':
      case 'other':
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
    final String rawType = (data['permission_type'] ?? data['reason_category'] ?? 'permission').toString();
    final String rawStatus = data['attendance_status']?.toString() ?? '';
    final Timestamp sDate = data['start_date'] is Timestamp ? data['start_date'] as Timestamp : Timestamp.now();
    final Timestamp eDate = data['end_date'] is Timestamp ? data['end_date'] as Timestamp : sDate;

    // Jika data lama menyimpan 'menstruation' atau 'dispensation' di attendance_status,
    // pastikan permissionType tetap mencatat kategorinya dan attendanceStatus dinormalkan ke 'permission'.
    String resolvedType = rawType;
    if ((rawStatus == 'menstruation' || rawStatus == 'dispensation') && resolvedType == 'permission') {
      resolvedType = rawStatus;
    }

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
      permissionType: resolvedType,
      attendanceStatus: normalizeAttendanceStatus(
        rawStatus,
        fallbackReasonCategory: resolvedType,
      ),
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
      attendanceStatus: attendanceStatus ?? this.attendanceStatus,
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

  bool get isMenstruation => permissionType == 'menstruation' || reason.toLowerCase().contains('haid') || reason.toLowerCase().contains('menstrua');
  bool get isDispensation => permissionType == 'dispensation' || reason.toLowerCase().contains('dispensasi');
  bool get isSick => attendanceStatus == 'sick' || permissionType == 'sick';

  /// Label Status Kehadiran (`Hadir`, `Izin`, `Sakit`, `Absen`)
  String get attendanceStatusLabel {
    switch (attendanceStatus) {
      case 'present':
        return AppHelper.translate('present');
      case 'sick':
        return AppHelper.translate('sick');
      case 'absent':
        return AppHelper.translate('absent');
      case 'permission':
      default:
        return AppHelper.translate('permission');
    }
  }

  /// Label Kategori Alasan (`Izin Haid`, `Dispensasi`, `Sakit`, `Izin Kegiatan`, `Lainnya`)
  String get permissionTypeLabel {
    switch (permissionType) {
      case 'menstruation':
        return AppHelper.translate('menstruation_leave');
      case 'dispensation':
        return AppHelper.translate('dispensation');
      case 'sick':
        return AppHelper.translate('sick');
      case 'other':
        return AppHelper.translate('others_label');
      case 'permission':
      default:
        return AppHelper.translate('activity_permission');
    }
  }

  /// Ringkasan tampilan Alasan (menggabungkan kategori alasan & teks alasan tanpa pengulangan)
  String get displayReasonSummary {
    final cleanReason = reason.trim();
    if (cleanReason.isEmpty) return permissionTypeLabel;
    final lowerReason = cleanReason.toLowerCase();
    final lowerLabel = permissionTypeLabel.toLowerCase();
    if (lowerReason.contains(lowerLabel)) return cleanReason;
    if (permissionType == 'menstruation' || permissionType == 'dispensation') {
      return '$permissionTypeLabel • $cleanReason';
    }
    return cleanReason;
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

  /// Mengecek apakah rentang tanggal izin ini beririsan (overlap) dengan [rangeStart] s/d [rangeEnd].
  /// Digunakan untuk mencegah input data izin ganda (double) pada rentang tanggal yang beririsan.
  bool overlapsWithRange(DateTime rangeStart, DateTime rangeEnd) {
    if (!isActive) return false;
    final rStart = DateTime(rangeStart.year, rangeStart.month, rangeStart.day);
    final rEnd = DateTime(rangeEnd.year, rangeEnd.month, rangeEnd.day);
    final s = startDate.toDate();
    final e = endDate.toDate();
    final permStart = DateTime(s.year, s.month, s.day);
    final permEnd = DateTime(e.year, e.month, e.day);
    return !rEnd.isBefore(permStart) && !rStart.isAfter(permEnd);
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
