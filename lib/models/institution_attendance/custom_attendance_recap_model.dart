import 'package:cloud_firestore/cloud_firestore.dart';
export 'package:skulhub/models/institution_attendance/custom_attendance_permission_model.dart';

class CustomCheckProcessDetail {
  final Timestamp? time;
  final String status;
  final bool scanned;

  CustomCheckProcessDetail({
    this.time,
    required this.status,
    this.scanned = false,
  });

  factory CustomCheckProcessDetail.fromMap(Map<String, dynamic> map) => CustomCheckProcessDetail(
    time: map['time'] is Timestamp ? map['time'] as Timestamp : null,
    status: map['status']?.toString() ?? 'none',
    scanned: map['scanned'] ?? (map['time'] != null),
  );

  Map<String, dynamic> toMap() => {
    'time': time,
    'status': status,
    'scanned': scanned,
  };
}

class CustomAttendanceStudentDetail {
  final String name;
  final String? nisn;
  final String className;
  final String classroomId;

  final CustomCheckProcessDetail checkIn;
  final CustomCheckProcessDetail checkOut;

  /// Status kehadiran siswa pada rekap kegiatan:
  /// `'present'` | `'late'` | `'early'` | `'late_and_early'` | `'permission'` | `'sick'` |
  /// `'absent'` | `'skipping_activity'` (Hadir di Sekolah tapi Bolos Acara) |
  /// `'absent_from_school'` (Memang Tidak Masuk Sekolah di Hari Itu)
  final String finalStatus;

  /// Status kehadiran siswa di sekolah pada hari yang sama (hasil cross-check Daily Attendance & Slot Mapel):
  /// - `'present_in_school'`: Siswa tercatat masuk sekolah (tap masuk gerbang ATAU hadir di minimal 1 slot pelajaran)
  /// - `'absent_full_day'`: Siswa tidak masuk sekolah seharian penuh tanpa izin (tidak tap gerbang & tidak hadir di slot mana pun)
  /// - `'excused_full_day'`: Siswa izin / sakit seharian penuh di sekolah (`isFullDay == true`)
  final String dailyPresenceState;

  /// Klasifikasi perilaku kehadiran kegiatan:
  /// - `'skipping_activity'`: **Bolos Kegiatan** (Hadir di sekolah tetapi tidak ikut kegiatan)
  /// - `'absent_from_school'`: **Tidak Masuk Sekolah** (Alpa harian penuh dan otomatis tidak ikut kegiatan)
  /// - `'late'` | `'early'` | `'late_and_early'` | `'excused'` | `'present'` | `'reward_on_time'`
  final String behaviorType;

  /// Poin kehadiran kegiatan yang diperoleh siswa pada sesi ini
  final double earnedPoints;

  /// Keterangan perhitungan poin kegiatan (misal: "Bolos Kegiatan saat Hadir di Sekolah: -10.0 Poin")
  final String? pointReason;

  /// Alasan / catatan kehadiran atau perizinan (misal: "Izin Haid (Bebas Ibadah)", "Dispensasi Lomba", dll.)
  final String? notes;

  /// Metadata sumber & kategori alasan perizinan jika status siswa berasal dari perizinan:
  /// - [permissionSource]:
  ///   - 'custom': Perizinan khusus kegiatan dari subcollection `custom_attendances/{sessionId}/permissions`
  ///   - 'institution_full_day': Perizinan harian sekolah seharian penuh (`student_permissions` dengan `isFullDay == true`)
  /// - [permissionType] (Kategori Alasan):
  ///   - 'menstruation' | 'dispensation' | 'permission' | 'sick' | 'other'
  final String? permissionId;
  final String? permissionSource;
  final String? permissionType;
  final Timestamp? permissionStartDate;
  final Timestamp? permissionEndDate;

  final bool isManualOverride;
  final String? editedById;
  final String? editedByName;

  CustomAttendanceStudentDetail({
    required this.name,
    this.nisn,
    required this.className,
    required this.classroomId,
    required this.checkIn,
    required this.checkOut,
    required this.finalStatus,
    this.dailyPresenceState = 'present_in_school',
    String? behaviorType,
    this.earnedPoints = 0.0,
    this.pointReason,
    this.notes,
    this.permissionId,
    this.permissionSource,
    this.permissionType,
    this.permissionStartDate,
    this.permissionEndDate,
    this.isManualOverride = false,
    this.editedById,
    this.editedByName,
  }) : behaviorType = behaviorType ?? _resolveBehaviorType(finalStatus, dailyPresenceState);

  static String _resolveBehaviorType(
    String finalStatus,
    String dailyPresenceState,
  ) {
    if (finalStatus == 'skipping_activity') {
      return 'skipping_activity';
    }
    if (finalStatus == 'absent_from_school') {
      return 'absent_from_school';
    }
    if (finalStatus == 'permission' || finalStatus == 'sick' || dailyPresenceState == 'excused_full_day') {
      return 'excused';
    }
    if (finalStatus == 'absent') {
      return dailyPresenceState == 'absent_full_day' ? 'absent_from_school' : 'skipping_activity';
    }
    if (finalStatus == 'late' || finalStatus == 'early' || finalStatus == 'late_and_early') {
      return finalStatus;
    }
    return 'present';
  }

  /// Apakah siswa tergolong tidak hadir pada acara/kegiatan (baik bolos acara maupun tidak masuk sekolah)?
  bool get isAnyAbsent => finalStatus == 'absent' || finalStatus == 'skipping_activity' || finalStatus == 'absent_from_school';

  /// Apakah siswa **Hadir di Absensi Harian Sekolah** tetapi **Tidak Ikut / Bolos Acara**?
  bool get isSkippingActivity => finalStatus == 'skipping_activity' || behaviorType == 'skipping_activity' || (finalStatus == 'absent' && dailyPresenceState != 'absent_full_day');

  /// Apakah siswa **Memang Tidak Masuk Sekolah Seharian Penuh** di hari itu sehingga tidak ikut acara?
  bool get isAbsentFromSchool => finalStatus == 'absent_from_school' || behaviorType == 'absent_from_school' || (finalStatus == 'absent' && dailyPresenceState == 'absent_full_day');

  bool get isMenstruation => permissionType == 'menstruation' || finalStatus == 'menstruation' || (notes != null && (notes!.toLowerCase().contains('haid') || notes!.toLowerCase().contains('menstrua')));

  bool get isDispensation => permissionType == 'dispensation' || finalStatus == 'dispensation' || (notes != null && notes!.toLowerCase().contains('dispensasi'));

  bool get isPermittedOrExcused => finalStatus == 'permission' || finalStatus == 'sick' || finalStatus == 'menstruation' || finalStatus == 'dispensation';

  bool get hasCustomPermission => permissionSource == 'custom';
  bool get hasInstitutionPermission => permissionSource == 'institution_full_day' || permissionSource == 'institution';

  String? get resolvedPermissionForm {
    if (isMenstruation) return 'menstruation';
    if (isDispensation) return 'dispensation';
    if (finalStatus == 'sick' || permissionType == 'sick') return 'sick';
    if (finalStatus == 'permission' || permissionType == 'permission') {
      return 'permission';
    }
    return null;
  }

  factory CustomAttendanceStudentDetail.fromMap(Map<String, dynamic> map) {
    final String rawFinalStatus = map['final_status']?.toString() ?? 'absent';
    String? rawPermType = map['permission_type']?.toString();

    String normalizedFinalStatus = rawFinalStatus;
    if (rawFinalStatus == 'menstruation' || rawFinalStatus == 'dispensation') {
      normalizedFinalStatus = 'permission';
      rawPermType ??= rawFinalStatus;
    }

    String parsedDailyState = map['daily_presence_state']?.toString() ?? 'present_in_school';
    if (normalizedFinalStatus == 'skipping_activity') {
      parsedDailyState = 'present_in_school';
    } else if (normalizedFinalStatus == 'absent_from_school') {
      parsedDailyState = 'absent_full_day';
    }

    double parsedPts = 0.0;
    if (map['earned_points'] is num) {
      parsedPts = (map['earned_points'] as num).toDouble();
    } else if (map['earned_points'] != null) {
      parsedPts = double.tryParse(map['earned_points'].toString()) ?? 0.0;
    }

    return CustomAttendanceStudentDetail(
      name: map['name']?.toString() ?? 'Unknown',
      nisn: map['nisn']?.toString(),
      className: map['class']?.toString() ?? '-',
      classroomId: map['classroom_id']?.toString() ?? '',
      checkIn: CustomCheckProcessDetail.fromMap(
        map['check_in'] is Map ? Map<String, dynamic>.from(map['check_in'] as Map) : const {},
      ),
      checkOut: CustomCheckProcessDetail.fromMap(
        map['check_out'] is Map ? Map<String, dynamic>.from(map['check_out'] as Map) : const {},
      ),
      finalStatus: normalizedFinalStatus,
      dailyPresenceState: parsedDailyState,
      behaviorType: map['behavior_type']?.toString() ?? _resolveBehaviorType(normalizedFinalStatus, parsedDailyState),
      earnedPoints: parsedPts,
      pointReason: map['point_reason']?.toString(),
      notes: map['notes']?.toString(),
      permissionId: map['permission_id']?.toString(),
      permissionSource: map['permission_source']?.toString(),
      permissionType: rawPermType,
      permissionStartDate: map['permission_start_date'] is Timestamp ? map['permission_start_date'] as Timestamp : null,
      permissionEndDate: map['permission_end_date'] is Timestamp ? map['permission_end_date'] as Timestamp : null,
      isManualOverride: map['is_manual_override'] ?? false,
      editedById: map['edited_by_id']?.toString(),
      editedByName: map['edited_by_name']?.toString(),
    );
  }

  Map<String, dynamic> toMap() {
    final map = <String, dynamic>{
      'name': name,
      'nisn': nisn,
      'class': className,
      'classroom_id': classroomId,
      'check_in': checkIn.toMap(),
      'check_out': checkOut.toMap(),
      'final_status': finalStatus,
      'daily_presence_state': dailyPresenceState,
      'behavior_type': behaviorType,
      'earned_points': earnedPoints,
      'point_reason': pointReason,
      'notes': notes,
      'permission_id': permissionId,
      'permission_source': permissionSource,
      'permission_type': permissionType,
      'permission_start_date': permissionStartDate,
      'permission_end_date': permissionEndDate,
      'is_manual_override': isManualOverride,
      'edited_by_id': editedById,
      'edited_by_name': editedByName,
    };
    map.removeWhere((key, value) => value == null);
    return map;
  }

  CustomAttendanceStudentDetail copyWith({
    String? name,
    String? nisn,
    String? className,
    String? classroomId,
    CustomCheckProcessDetail? checkIn,
    CustomCheckProcessDetail? checkOut,
    String? finalStatus,
    String? dailyPresenceState,
    String? behaviorType,
    double? earnedPoints,
    String? pointReason,
    bool clearPointReason = false,
    String? notes,
    bool clearNotes = false,
    String? permissionId,
    String? permissionSource,
    String? permissionType,
    Timestamp? permissionStartDate,
    Timestamp? permissionEndDate,
    bool clearPermissionMeta = false,
    bool? isManualOverride,
    String? editedById,
    String? editedByName,
    bool clearEditor = false,
  }) {
    final nextFinal = finalStatus ?? this.finalStatus;
    String nextDaily = dailyPresenceState ?? this.dailyPresenceState;
    if (nextFinal == 'skipping_activity' && dailyPresenceState == null) {
      nextDaily = 'present_in_school';
    } else if (nextFinal == 'absent_from_school' && dailyPresenceState == null) {
      nextDaily = 'absent_full_day';
    }
    return CustomAttendanceStudentDetail(
      name: name ?? this.name,
      nisn: nisn ?? this.nisn,
      className: className ?? this.className,
      classroomId: classroomId ?? this.classroomId,
      checkIn: checkIn ?? this.checkIn,
      checkOut: checkOut ?? this.checkOut,
      finalStatus: nextFinal,
      dailyPresenceState: nextDaily,
      behaviorType: behaviorType ?? _resolveBehaviorType(nextFinal, nextDaily),
      earnedPoints: earnedPoints ?? this.earnedPoints,
      pointReason: clearPointReason ? null : (pointReason ?? this.pointReason),
      notes: clearNotes ? null : (notes ?? this.notes),
      permissionId: clearPermissionMeta ? null : (permissionId ?? this.permissionId),
      permissionSource: clearPermissionMeta ? null : (permissionSource ?? this.permissionSource),
      permissionType: clearPermissionMeta ? null : (permissionType ?? this.permissionType),
      permissionStartDate: clearPermissionMeta ? null : (permissionStartDate ?? this.permissionStartDate),
      permissionEndDate: clearPermissionMeta ? null : (permissionEndDate ?? this.permissionEndDate),
      isManualOverride: isManualOverride ?? this.isManualOverride,
      editedById: clearEditor ? null : (editedById ?? this.editedById),
      editedByName: clearEditor ? null : (editedByName ?? this.editedByName),
    );
  }
}

class CustomRecapLog {
  final String action;
  final String userId;
  final String userName;
  final Timestamp timestamp;

  CustomRecapLog({
    required this.action,
    required this.userId,
    required this.userName,
    required this.timestamp,
  });

  factory CustomRecapLog.fromMap(Map<String, dynamic> map) => CustomRecapLog(
    action: map['action']?.toString() ?? '',
    userId: map['user_id']?.toString() ?? '',
    userName: map['user_name']?.toString() ?? '',
    timestamp: map['timestamp'] is Timestamp ? map['timestamp'] as Timestamp : Timestamp.now(),
  );

  Map<String, dynamic> toMap() => {
    'action': action,
    'user_id': userId,
    'user_name': userName,
    'timestamp': timestamp,
  };
}

/// Model Rekapitulasi Khusus Kegiatan (Custom Attendance Recap Model),
/// menyimpan statistik kehadiran (`presentCount`, `lateCount`, `earlyCount`, `lateAndEarlyCount`,
/// `permitCount`, `sickCount`, `absentCount`), pemisahan **Hadir Harian tapi Bolos Acara (`skippingActivityCount`)**
/// vs **Memang Tidak Masuk Sekolah (`absentFromSchoolCount`)**, serta total poin (`totalPointsAwarded`).
class CustomAttendanceRecapModel {
  final String id;
  final String sessionId;
  final String sessionTitle;
  final String category; // 'prayer' | 'routine' | 'extracurricular' | 'event'
  final String scheduleType; // 'recurring' | 'single' | 'date_range'
  final String dateKey; // 'dd-MM-yyyy'
  final String classroomId;
  final String className;
  final String title;
  final Timestamp date;
  final String attendanceType;
  final bool requireCheckOut;
  final bool isFinalized;
  final int totalStudents;
  final int presentCount;
  final int lateCount;
  final int sickCount;
  final int permitCount;
  final int menstruationCount;
  final int dispensationCount;
  final int customPermissionCount;
  final int institutionPermissionCount;
  final int absentCount;

  /// Jumlah siswa yang **Hadir di Absensi Harian Sekolah** tetapi **Tidak Ikut / Bolos Acara** (`isSkippingActivity`)
  final int skippingActivityCount;

  /// Jumlah siswa yang **Memang Tidak Masuk Sekolah Seharian Penuh** di hari itu (`isAbsentFromSchool`)
  final int absentFromSchoolCount;

  /// Total poin kegiatan pada kelas ini
  final double totalPointsAwarded;

  final int earlyCount;
  final int lateAndEarlyCount;
  final Map<String, CustomAttendanceStudentDetail> attendanceData;
  final List<String> listStudentId;
  final List<CustomRecapLog> recapLogs;

  CustomAttendanceRecapModel({
    required this.id,
    required this.sessionId,
    required this.sessionTitle,
    this.category = 'event',
    this.scheduleType = 'single',
    required this.dateKey,
    required this.classroomId,
    required this.className,
    required this.title,
    required this.date,
    this.attendanceType = 'custom',
    this.requireCheckOut = false,
    required this.isFinalized,
    required this.totalStudents,
    required this.presentCount,
    required this.lateCount,
    required this.sickCount,
    required this.permitCount,
    this.menstruationCount = 0,
    this.dispensationCount = 0,
    this.customPermissionCount = 0,
    this.institutionPermissionCount = 0,
    required this.absentCount,
    this.skippingActivityCount = 0,
    this.absentFromSchoolCount = 0,
    this.totalPointsAwarded = 0.0,
    required this.earlyCount,
    this.lateAndEarlyCount = 0,
    required this.attendanceData,
    required this.listStudentId,
    required this.recapLogs,
  });

  int get totalAllPermissionsCount => permitCount + sickCount;

  double get permissionRatePercentage => totalStudents > 0 ? (totalAllPermissionsCount / totalStudents) * 100.0 : 0.0;

  Map<String, int> get permissionTypeBreakdown => {
    'menstruation': menstruationCount,
    'dispensation': dispensationCount,
    'permission': permitCount,
    'sick': sickCount,
    'custom_source': customPermissionCount,
    'institution_source': institutionPermissionCount,
  };

  factory CustomAttendanceRecapModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    final convertedData = <String, CustomAttendanceStudentDetail>{};
    if (data['attendance_data'] is Map) {
      (data['attendance_data'] as Map).forEach((key, value) {
        if (value is Map) {
          convertedData[key.toString()] = CustomAttendanceStudentDetail.fromMap(
            Map<String, dynamic>.from(value),
          );
        }
      });
    }

    final int computedLateAndEarly = data['late_and_early_count'] is int ? data['late_and_early_count'] as int : convertedData.values.where((d) => d.finalStatus == 'late_and_early').length;

    final int computedMenstruation = convertedData.values.where((d) => d.isMenstruation).length;

    final int computedDispensation = convertedData.values.where((d) => d.isDispensation).length;

    final int computedPermit = convertedData.values.where((d) => d.finalStatus == 'permission').length;

    final int computedSick = convertedData.values.where((d) => d.finalStatus == 'sick').length;

    final int computedCustomPerm = convertedData.values.where((d) => d.hasCustomPermission).length;

    final int computedInstPerm = convertedData.values.where((d) => d.hasInstitutionPermission).length;

    final int computedSkipping = convertedData.values.where((d) => d.isSkippingActivity).length;

    final int computedAbsentSchool = convertedData.values.where((d) => d.isAbsentFromSchool).length;

    final int computedTotalAbsent = convertedData.values.where((d) => d.isAnyAbsent).length;

    double computedTotalPoints = 0.0;
    for (final d in convertedData.values) {
      computedTotalPoints += d.earnedPoints;
    }

    return CustomAttendanceRecapModel(
      id: doc.id,
      sessionId: data['session_id']?.toString() ?? '',
      sessionTitle: data['session_title']?.toString() ?? data['title']?.toString() ?? '',
      category: data['category']?.toString() ?? 'event',
      scheduleType: data['schedule_type']?.toString() ?? 'single',
      dateKey: data['date_key']?.toString() ?? '',
      classroomId: data['classroom_id']?.toString() ?? '',
      className: data['class_name']?.toString() ?? 'Unknown Class',
      title: data['title']?.toString() ?? data['session_title']?.toString() ?? '',
      date: data['date'] is Timestamp ? data['date'] as Timestamp : Timestamp.now(),
      attendanceType: data['attendance_type']?.toString() ?? 'custom',
      requireCheckOut: data['require_check_out'] ?? false,
      isFinalized: data['is_finalized'] ?? false,
      totalStudents: data['total_students'] ?? convertedData.length,
      presentCount: data['present_count'] ?? 0,
      lateCount: data['late_count'] ?? 0,
      sickCount: computedSick > 0 ? computedSick : (data['sick_count'] ?? 0),
      permitCount: computedPermit > 0 ? computedPermit : (data['permit_count'] ?? 0),
      menstruationCount: computedMenstruation,
      dispensationCount: computedDispensation,
      customPermissionCount: computedCustomPerm,
      institutionPermissionCount: computedInstPerm,
      absentCount: computedTotalAbsent > 0 ? computedTotalAbsent : (data['absent_count'] ?? 0),
      skippingActivityCount: computedSkipping,
      absentFromSchoolCount: computedAbsentSchool,
      totalPointsAwarded: double.parse(computedTotalPoints.toStringAsFixed(2)),
      earlyCount: data['early_count'] ?? 0,
      lateAndEarlyCount: computedLateAndEarly,
      attendanceData: convertedData,
      listStudentId: List<String>.from(data['list_student_id'] ?? const []),
      recapLogs: (data['recap_logs'] as List? ?? const []).whereType<Map>().map((e) => CustomRecapLog.fromMap(Map<String, dynamic>.from(e))).toList(),
    );
  }

  Map<String, dynamic> toFirestore({bool exceptNull = false}) {
    final dataMap = <String, dynamic>{};
    attendanceData.forEach((key, value) => dataMap[key] = value.toMap());

    final map = <String, dynamic>{
      'session_id': sessionId,
      'session_title': sessionTitle,
      'category': category,
      'schedule_type': scheduleType,
      'date_key': dateKey,
      'classroom_id': classroomId,
      'class_name': className,
      'title': title,
      'date': date,
      'attendance_type': attendanceType,
      'require_check_out': requireCheckOut,
      'is_finalized': isFinalized,
      'total_students': totalStudents,
      'present_count': presentCount,
      'late_count': lateCount,
      'sick_count': sickCount,
      'permit_count': permitCount,
      'menstruation_count': menstruationCount,
      'dispensation_count': dispensationCount,
      'custom_permission_count': customPermissionCount,
      'institution_permission_count': institutionPermissionCount,
      'absent_count': absentCount,
      'skipping_activity_count': skippingActivityCount,
      'absent_from_school_count': absentFromSchoolCount,
      'total_points_awarded': totalPointsAwarded,
      'early_count': earlyCount,
      'late_and_early_count': lateAndEarlyCount,
      'attendance_data': dataMap,
      'list_student_id': listStudentId,
      'recap_logs': recapLogs.map((e) => e.toMap()).toList(),
    };

    if (exceptNull) map.removeWhere((_, v) => v == null);
    return map;
  }

  CustomAttendanceRecapModel copyWith({
    bool? isFinalized,
    Map<String, CustomAttendanceStudentDetail>? attendanceData,
    int? presentCount,
    int? lateCount,
    int? sickCount,
    int? permitCount,
    int? menstruationCount,
    int? dispensationCount,
    int? customPermissionCount,
    int? institutionPermissionCount,
    int? absentCount,
    int? skippingActivityCount,
    int? absentFromSchoolCount,
    double? totalPointsAwarded,
    int? earlyCount,
    int? lateAndEarlyCount,
    List<CustomRecapLog>? recapLogs,
  }) {
    return CustomAttendanceRecapModel(
      id: id,
      sessionId: sessionId,
      sessionTitle: sessionTitle,
      category: category,
      scheduleType: scheduleType,
      dateKey: dateKey,
      classroomId: classroomId,
      className: className,
      title: title,
      date: date,
      attendanceType: attendanceType,
      requireCheckOut: requireCheckOut,
      isFinalized: isFinalized ?? this.isFinalized,
      totalStudents: totalStudents,
      presentCount: presentCount ?? this.presentCount,
      lateCount: lateCount ?? this.lateCount,
      sickCount: sickCount ?? this.sickCount,
      permitCount: permitCount ?? this.permitCount,
      menstruationCount: menstruationCount ?? this.menstruationCount,
      dispensationCount: dispensationCount ?? this.dispensationCount,
      customPermissionCount: customPermissionCount ?? this.customPermissionCount,
      institutionPermissionCount: institutionPermissionCount ?? this.institutionPermissionCount,
      absentCount: absentCount ?? this.absentCount,
      skippingActivityCount: skippingActivityCount ?? this.skippingActivityCount,
      absentFromSchoolCount: absentFromSchoolCount ?? this.absentFromSchoolCount,
      totalPointsAwarded: totalPointsAwarded ?? this.totalPointsAwarded,
      earlyCount: earlyCount ?? this.earlyCount,
      lateAndEarlyCount: lateAndEarlyCount ?? this.lateAndEarlyCount,
      attendanceData: attendanceData ?? this.attendanceData,
      listStudentId: listStudentId,
      recapLogs: recapLogs ?? this.recapLogs,
    );
  }
}
