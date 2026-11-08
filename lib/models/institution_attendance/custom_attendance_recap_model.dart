import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:skulhub/models/institution_attendance/custom_attendance_permission_model.dart';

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

/// Metadata Jam Pelajaran Kelas pada Tanggal Pelaksanaan (selaras dengan InstitutionAttendanceRecapModel)
class CustomClassSlotMetadata {
  final String subjectName;
  final String teacherName;
  final String timeRange;

  CustomClassSlotMetadata({
    required this.subjectName,
    required this.teacherName,
    required this.timeRange,
  });

  factory CustomClassSlotMetadata.fromMap(Map<String, dynamic> map) => CustomClassSlotMetadata(
    subjectName: map['subject_name']?.toString() ?? '-',
    teacherName: map['teacher_name']?.toString() ?? '-',
    timeRange: map['time_range']?.toString() ?? '-',
  );

  Map<String, dynamic> toMap() => {
    'subject_name': subjectName,
    'teacher_name': teacherName,
    'time_range': timeRange,
  };
}

/// Detail Kehadiran & Perizinan Siswa per Jam Pelajaran (selaras dengan SlotAttendanceDetail pada InstitutionAttendanceRecapModel)
class CustomSlotAttendanceDetail {
  final int slotNumber;
  final String status;
  final Timestamp? time;
  final String? subjectId;
  final String? teacherId;
  final String? notes;
  final bool isManualOverride;
  final String? editedById;
  final String? editedByName;

  CustomSlotAttendanceDetail({
    required this.slotNumber,
    required this.status,
    this.time,
    this.subjectId,
    this.teacherId,
    this.notes,
    this.isManualOverride = false,
    this.editedById,
    this.editedByName,
  });

  factory CustomSlotAttendanceDetail.fromMap(Map<String, dynamic> map) => CustomSlotAttendanceDetail(
    slotNumber: map['slot_number'] is int ? map['slot_number'] as int : (int.tryParse(map['slot_number']?.toString() ?? '0') ?? 0),
    status: map['status']?.toString() ?? 'none',
    time: map['time'] is Timestamp ? map['time'] as Timestamp : null,
    subjectId: map['subject_id']?.toString(),
    teacherId: map['teacher_id']?.toString(),
    notes: map['notes']?.toString(),
    isManualOverride: map['is_manual_override'] ?? false,
    editedById: map['edited_by_id']?.toString(),
    editedByName: map['edited_by_name']?.toString(),
  );

  Map<String, dynamic> toMap() {
    final map = <String, dynamic>{
      'slot_number': slotNumber,
      'status': status,
      'time': time,
      'subject_id': subjectId,
      'teacher_id': teacherId,
      'notes': notes,
      'is_manual_override': isManualOverride,
      'edited_by_id': editedById,
      'edited_by_name': editedByName,
    };
    map.removeWhere((_, v) => v == null);
    return map;
  }
}

class CustomAttendanceStudentDetail {
  final String name;
  final String? nisn;
  final String className;
  final String classroomId;

  final CustomCheckProcessDetail checkIn;
  final CustomCheckProcessDetail checkOut;
  final String finalStatus;
  final String? notes;

  /// Data kehadiran & perizinan per jam pelajaran dari jadwal harian kelas pada tanggal tersebut
  /// (memungkinkan tampilan slot & perizinan siswa di CustomAttendanceRecapScreen layaknya InstitutionAttendanceRecapScreen)
  final Map<String, CustomSlotAttendanceDetail> slots;

  /// Metadata sumber & bentuk perizinan jika status siswa berasal dari perizinan:
  /// - [permissionSource]:
  ///   - 'custom': Perizinan khusus kegiatan dari subcollection `custom_attendances/{sessionId}/permissions`
  ///   - 'institution_full_day': Perizinan harian sekolah (`student_permissions` seharian)
  ///   - 'institution_slot': Perizinan jam pelajaran sekolah (`student_permissions` per jam)
  /// - [permissionType]:
  ///   - 'menstruation' (Izin Haid / Halangan)
  ///   - 'dispensation' (Dispensasi / Tugas Sekolah)
  ///   - 'permission' (Izin)
  ///   - 'sick' (Sakit)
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
    this.notes,
    this.slots = const {},
    this.permissionId,
    this.permissionSource,
    this.permissionType,
    this.permissionStartDate,
    this.permissionEndDate,
    this.isManualOverride = false,
    this.editedById,
    this.editedByName,
  });

  bool get isMenstruation => finalStatus == 'menstruation' || permissionType == 'menstruation';
  bool get isDispensation => finalStatus == 'dispensation' || permissionType == 'dispensation';
  bool get isPermittedOrExcused => finalStatus == 'menstruation' || finalStatus == 'dispensation' || finalStatus == 'permission' || finalStatus == 'sick';
  bool get hasCustomPermission => permissionSource == 'custom';
  bool get hasInstitutionPermission => permissionSource == 'institution_full_day' || permissionSource == 'institution_slot';

  /// Bentuk izin terstandarisasi untuk statistik bentuk izin:
  /// 'menstruation' | 'dispensation' | 'permission' | 'sick' | null
  String? get resolvedPermissionForm {
    if (finalStatus == 'menstruation' || permissionType == 'menstruation') {
      return 'menstruation';
    }
    if (finalStatus == 'dispensation' || permissionType == 'dispensation') {
      return 'dispensation';
    }
    if (finalStatus == 'sick' || permissionType == 'sick') {
      return 'sick';
    }
    if (finalStatus == 'permission' || permissionType == 'permission') {
      return 'permission';
    }
    return null;
  }

  factory CustomAttendanceStudentDetail.fromMap(Map<String, dynamic> map) {
    final parsedSlots = <String, CustomSlotAttendanceDetail>{};
    if (map['slots'] is Map) {
      (map['slots'] as Map).forEach((k, v) {
        if (v is Map) {
          parsedSlots[k.toString()] = CustomSlotAttendanceDetail.fromMap(
            Map<String, dynamic>.from(v),
          );
        }
      });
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
      finalStatus: map['final_status']?.toString() ?? 'absent',
      notes: map['notes']?.toString(),
      slots: parsedSlots,
      permissionId: map['permission_id']?.toString(),
      permissionSource: map['permission_source']?.toString(),
      permissionType: map['permission_type']?.toString(),
      permissionStartDate: map['permission_start_date'] is Timestamp ? map['permission_start_date'] as Timestamp : null,
      permissionEndDate: map['permission_end_date'] is Timestamp ? map['permission_end_date'] as Timestamp : null,
      isManualOverride: map['is_manual_override'] ?? false,
      editedById: map['edited_by_id']?.toString(),
      editedByName: map['edited_by_name']?.toString(),
    );
  }

  Map<String, dynamic> toMap() {
    final slotsMap = <String, dynamic>{};
    slots.forEach((k, v) => slotsMap[k] = v.toMap());

    final map = <String, dynamic>{
      'name': name,
      'nisn': nisn,
      'class': className,
      'classroom_id': classroomId,
      'check_in': checkIn.toMap(),
      'check_out': checkOut.toMap(),
      'final_status': finalStatus,
      'notes': notes,
      if (slotsMap.isNotEmpty) 'slots': slotsMap,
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
    String? notes,
    bool clearNotes = false,
    Map<String, CustomSlotAttendanceDetail>? slots,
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
    return CustomAttendanceStudentDetail(
      name: name ?? this.name,
      nisn: nisn ?? this.nisn,
      className: className ?? this.className,
      classroomId: classroomId ?? this.classroomId,
      checkIn: checkIn ?? this.checkIn,
      checkOut: checkOut ?? this.checkOut,
      finalStatus: finalStatus ?? this.finalStatus,
      notes: clearNotes ? null : (notes ?? this.notes),
      slots: slots ?? this.slots,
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
/// menyimpan statistik kehadiran sekaligus **Statistik Perizinan & Statistik Bentuk Izin**
/// (`menstruationCount`, `dispensationCount`, `permitCount`, `sickCount`,
/// `customPermissionCount`, `institutionPermissionCount`).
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
  final int earlyCount;
  final int lateAndEarlyCount;
  final Map<String, CustomClassSlotMetadata> slotMetadata;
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
    required this.earlyCount,
    this.lateAndEarlyCount = 0,
    this.slotMetadata = const {},
    required this.attendanceData,
    required this.listStudentId,
    required this.recapLogs,
  });

  /// Total seluruh siswa yang berstatus izin (Haid + Dispensasi + Izin + Sakit)
  int get totalAllPermissionsCount => menstruationCount + dispensationCount + permitCount + sickCount;

  /// Persentase siswa yang izin terhadap total siswa kelas
  double get permissionRatePercentage => totalStudents > 0 ? (totalAllPermissionsCount / totalStudents) * 100.0 : 0.0;

  /// Rincian jumlah per bentuk izin:
  /// - 'menstruation': Izin Haid
  /// - 'dispensation': Dispensasi
  /// - 'permission': Izin
  /// - 'sick': Sakit
  Map<String, int> get permissionTypeBreakdown => {
    'menstruation': menstruationCount,
    'dispensation': dispensationCount,
    'permission': permitCount,
    'sick': sickCount,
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

    final convertedSlotMeta = <String, CustomClassSlotMetadata>{};
    if (data['slot_metadata'] is Map) {
      (data['slot_metadata'] as Map).forEach((key, value) {
        if (value is Map) {
          convertedSlotMeta[key.toString()] = CustomClassSlotMetadata.fromMap(
            Map<String, dynamic>.from(value),
          );
        }
      });
    }

    final int computedLateAndEarly = data['late_and_early_count'] is int ? data['late_and_early_count'] as int : convertedData.values.where((d) => d.finalStatus == 'late_and_early').length;

    final int computedMenstruation = data['menstruation_count'] is int ? data['menstruation_count'] as int : convertedData.values.where((d) => d.isMenstruation).length;

    final int computedDispensation = data['dispensation_count'] is int ? data['dispensation_count'] as int : convertedData.values.where((d) => d.isDispensation).length;

    final int computedCustomPerm = data['custom_permission_count'] is int ? data['custom_permission_count'] as int : convertedData.values.where((d) => d.isPermittedOrExcused && d.hasCustomPermission).length;

    final int computedInstPerm = data['institution_permission_count'] is int ? data['institution_permission_count'] as int : convertedData.values.where((d) => d.isPermittedOrExcused && d.hasInstitutionPermission).length;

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
      sickCount: data['sick_count'] ?? 0,
      permitCount: data['permit_count'] ?? 0,
      menstruationCount: computedMenstruation,
      dispensationCount: computedDispensation,
      customPermissionCount: computedCustomPerm,
      institutionPermissionCount: computedInstPerm,
      absentCount: data['absent_count'] ?? 0,
      earlyCount: data['early_count'] ?? 0,
      lateAndEarlyCount: computedLateAndEarly,
      slotMetadata: convertedSlotMeta,
      attendanceData: convertedData,
      listStudentId: List<String>.from(data['list_student_id'] ?? const []),
      recapLogs: (data['recap_logs'] as List? ?? const []).whereType<Map>().map((e) => CustomRecapLog.fromMap(Map<String, dynamic>.from(e))).toList(),
    );
  }

  Map<String, dynamic> toFirestore({bool exceptNull = false}) {
    final dataMap = <String, dynamic>{};
    attendanceData.forEach((key, value) => dataMap[key] = value.toMap());

    final slotMetaMap = <String, dynamic>{};
    slotMetadata.forEach((key, value) => slotMetaMap[key] = value.toMap());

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
      'early_count': earlyCount,
      'late_and_early_count': lateAndEarlyCount,
      'slot_metadata': slotMetaMap,
      'attendance_data': dataMap,
      'list_student_id': listStudentId,
      'recap_logs': recapLogs.map((e) => e.toMap()).toList(),
    };

    if (exceptNull) map.removeWhere((_, v) => v == null);
    return map;
  }

  CustomAttendanceRecapModel copyWith({
    bool? isFinalized,
    Map<String, CustomClassSlotMetadata>? slotMetadata,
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
      earlyCount: earlyCount ?? this.earlyCount,
      lateAndEarlyCount: lateAndEarlyCount ?? this.lateAndEarlyCount,
      slotMetadata: slotMetadata ?? this.slotMetadata,
      attendanceData: attendanceData ?? this.attendanceData,
      listStudentId: listStudentId,
      recapLogs: recapLogs ?? this.recapLogs,
    );
  }
}
