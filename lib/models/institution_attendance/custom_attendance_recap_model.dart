import 'package:cloud_firestore/cloud_firestore.dart';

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
  final String finalStatus;
  final String? notes;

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
    this.isManualOverride = false,
    this.editedById,
    this.editedByName,
  });

  factory CustomAttendanceStudentDetail.fromMap(Map<String, dynamic> map) {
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
      'notes': notes,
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
/// terpisah dari `InstitutionAttendanceRecapModel` (Absensi Harian).
///
/// Menyimpan informasi kegiatan (`sessionId`, `sessionTitle`, `category`, `scheduleType`,
/// `dateKey`, `requireCheckOut`) beserta rekap kehadiran siswa per kelas pada tanggal pelaksanaan.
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
  final int absentCount;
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
    required this.absentCount,
    required this.earlyCount,
    this.lateAndEarlyCount = 0,
    required this.attendanceData,
    required this.listStudentId,
    required this.recapLogs,
  });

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

    int computedLateAndEarly = data['late_and_early_count'] is int ? data['late_and_early_count'] as int : convertedData.values.where((d) => d.finalStatus == 'late_and_early').length;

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
      absentCount: data['absent_count'] ?? 0,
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
      'absent_count': absentCount,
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
      absentCount: absentCount ?? this.absentCount,
      earlyCount: earlyCount ?? this.earlyCount,
      lateAndEarlyCount: lateAndEarlyCount ?? this.lateAndEarlyCount,
      attendanceData: attendanceData ?? this.attendanceData,
      listStudentId: listStudentId,
      recapLogs: recapLogs ?? this.recapLogs,
    );
  }
}
