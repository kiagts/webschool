import 'package:cloud_firestore/cloud_firestore.dart';

class ClassSlotMetadata {
  final String subjectName;
  final String teacherName;
  final String timeRange;

  /// Metadata tambahan dari Jurnal Kelas & Absensi Guru per jam pelajaran
  final String? subjectId;
  final String? teacherId;
  final String? teacherPresenceStatus; // 'present' | 'late' | 'substitute' | 'assignment_only' | 'absent_no_info' | 'not_recorded'
  final String? teacherArrivalTime;
  final String? substituteTeacherName;
  final String? lessonTopic;
  final String? effectiveSource; // 'teacher' | 'journal' | 'none'

  ClassSlotMetadata({
    required this.subjectName,
    required this.teacherName,
    required this.timeRange,
    this.subjectId,
    this.teacherId,
    this.teacherPresenceStatus,
    this.teacherArrivalTime,
    this.substituteTeacherName,
    this.lessonTopic,
    this.effectiveSource,
  });

  factory ClassSlotMetadata.fromMap(Map<String, dynamic> map) => ClassSlotMetadata(
    subjectName: map['subject_name'] ?? '-',
    teacherName: map['teacher_name'] ?? '-',
    timeRange: map['time_range'] ?? '-',
    subjectId: map['subject_id'],
    teacherId: map['teacher_id'],
    teacherPresenceStatus: map['teacher_presence_status'],
    teacherArrivalTime: map['teacher_arrival_time'],
    substituteTeacherName: map['substitute_teacher_name'],
    lessonTopic: map['lesson_topic'],
    effectiveSource: map['effective_source'],
  );

  Map<String, dynamic> toMap() {
    final map = <String, dynamic>{
      'subject_name': subjectName,
      'teacher_name': teacherName,
      'time_range': timeRange,
      'subject_id': subjectId,
      'teacher_id': teacherId,
      'teacher_presence_status': teacherPresenceStatus,
      'teacher_arrival_time': teacherArrivalTime,
      'substitute_teacher_name': substituteTeacherName,
      'lesson_topic': lessonTopic,
      'effective_source': effectiveSource,
    };
    map.removeWhere((_, value) => value == null);
    return map;
  }

  ClassSlotMetadata copyWith({
    String? subjectName,
    String? teacherName,
    String? timeRange,
    String? subjectId,
    String? teacherId,
    String? teacherPresenceStatus,
    String? teacherArrivalTime,
    String? substituteTeacherName,
    String? lessonTopic,
    String? effectiveSource,
  }) {
    return ClassSlotMetadata(
      subjectName: subjectName ?? this.subjectName,
      teacherName: teacherName ?? this.teacherName,
      timeRange: timeRange ?? this.timeRange,
      subjectId: subjectId ?? this.subjectId,
      teacherId: teacherId ?? this.teacherId,
      teacherPresenceStatus: teacherPresenceStatus ?? this.teacherPresenceStatus,
      teacherArrivalTime: teacherArrivalTime ?? this.teacherArrivalTime,
      substituteTeacherName: substituteTeacherName ?? this.substituteTeacherName,
      lessonTopic: lessonTopic ?? this.lessonTopic,
      effectiveSource: effectiveSource ?? this.effectiveSource,
    );
  }
}

class SlotAttendanceDetail {
  final int slotNumber;
  final String status;
  final Timestamp? time;
  final String? subjectId;
  final String? teacherId;
  final String? notes;
  final bool isManualOverride; // Penanda edit manual per-slot
  final String? editedById;
  final String? editedByName;

  /// Pembanding sumber data kehadiran per slot (Guru Mapel vs Jurnal Kelas Sekretaris)
  final String? source; // 'teacher' | 'journal' | 'permission' | 'manual' | 'none'
  final String? teacherStatus; // Status dari Guru Mapel ('present'|'sick'|'permission'|'absent'|'none')
  final String? journalStatus; // Status dari Jurnal Kelas ('present'|'sick'|'permission'|'absent'|'none')
  final String? journalNote;

  SlotAttendanceDetail({
    required this.slotNumber,
    required this.status,
    this.time,
    this.subjectId,
    this.teacherId,
    this.notes,
    this.isManualOverride = false,
    this.editedById,
    this.editedByName,
    this.source,
    this.teacherStatus,
    this.journalStatus,
    this.journalNote,
  });

  factory SlotAttendanceDetail.fromMap(Map<String, dynamic> map) => SlotAttendanceDetail(
    slotNumber: map['slot_number'] ?? 0,
    status: map['status'] ?? 'none',
    time: map['time'],
    subjectId: map['subject_id'],
    teacherId: map['teacher_id'],
    notes: map['notes'],
    isManualOverride: map['is_manual_override'] ?? false,
    editedById: map['edited_by_id'],
    editedByName: map['edited_by_name'],
    source: map['source'],
    teacherStatus: map['teacher_status'],
    journalStatus: map['journal_status'],
    journalNote: map['journal_note'],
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
      'source': source,
      'teacher_status': teacherStatus,
      'journal_status': journalStatus,
      'journal_note': journalNote,
    };
    map.removeWhere((key, value) => value == null);
    return map;
  }

  SlotAttendanceDetail copyWith({
    int? slotNumber,
    String? status,
    Timestamp? time,
    String? subjectId,
    String? teacherId,
    String? notes,
    bool? isManualOverride,
    String? editedById,
    String? editedByName,
    String? source,
    String? teacherStatus,
    String? journalStatus,
    String? journalNote,
  }) {
    return SlotAttendanceDetail(
      slotNumber: slotNumber ?? this.slotNumber,
      status: status ?? this.status,
      time: time ?? this.time,
      subjectId: subjectId ?? this.subjectId,
      teacherId: teacherId ?? this.teacherId,
      notes: notes ?? this.notes,
      isManualOverride: isManualOverride ?? this.isManualOverride,
      editedById: editedById ?? this.editedById,
      editedByName: editedByName ?? this.editedByName,
      source: source ?? this.source,
      teacherStatus: teacherStatus ?? this.teacherStatus,
      journalStatus: journalStatus ?? this.journalStatus,
      journalNote: journalNote ?? this.journalNote,
    );
  }
}

class CheckProcessDetail {
  final Timestamp? time;
  final String status;
  final bool scanned;

  CheckProcessDetail({this.time, required this.status, this.scanned = false});

  factory CheckProcessDetail.fromMap(Map<String, dynamic> map) => CheckProcessDetail(
    time: map['time'],
    status: map['status'] ?? 'none',
    scanned: map['scanned'] ?? false,
  );

  Map<String, dynamic> toMap() => {
    'time': time,
    'status': status,
    'scanned': scanned,
  };
}

class AttendanceStudentDetail {
  final String name;
  final String? nisn;
  final String className;
  final String classroomId;

  final CheckProcessDetail checkIn;
  final CheckProcessDetail checkOut;
  final String finalStatus;
  final String? notes;
  final Map<String, SlotAttendanceDetail> slots;

  final bool isManualOverride; // Penanda edit manual Global
  final String? editedById;
  final String? editedByName;

  AttendanceStudentDetail({
    required this.name,
    this.nisn,
    required this.className,
    required this.classroomId,
    required this.checkIn,
    required this.checkOut,
    required this.finalStatus,
    this.notes,
    this.slots = const {},
    this.isManualOverride = false,
    this.editedById,
    this.editedByName,
  });

  factory AttendanceStudentDetail.fromMap(Map<String, dynamic> map) {
    final slotsData = <String, SlotAttendanceDetail>{};
    if (map['slots'] != null) {
      (map['slots'] as Map<String, dynamic>).forEach((key, value) {
        if (value is Map) {
          slotsData[key] = SlotAttendanceDetail.fromMap(
            Map<String, dynamic>.from(value),
          );
        }
      });
    }

    return AttendanceStudentDetail(
      name: map['name'] ?? 'Unknown',
      nisn: map['nisn'],
      className: map['class'] ?? '-',
      classroomId: map['classroom_id'] ?? '',
      checkIn: CheckProcessDetail.fromMap(
        map['check_in'] is Map ? Map<String, dynamic>.from(map['check_in']) : {},
      ),
      checkOut: CheckProcessDetail.fromMap(
        map['check_out'] is Map ? Map<String, dynamic>.from(map['check_out']) : {},
      ),
      finalStatus: map['final_status'] ?? 'absent',
      notes: map['notes'],
      slots: slotsData,
      isManualOverride: map['is_manual_override'] ?? false,
      editedById: map['edited_by_id'],
      editedByName: map['edited_by_name'],
    );
  }

  Map<String, dynamic> toMap() {
    final slotsMap = <String, dynamic>{};
    slots.forEach((key, value) => slotsMap[key] = value.toMap());

    final map = <String, dynamic>{
      'name': name,
      'nisn': nisn,
      'class': className,
      'classroom_id': classroomId,
      'check_in': checkIn.toMap(),
      'check_out': checkOut.toMap(),
      'final_status': finalStatus,
      'notes': notes,
      'slots': slotsMap,
      'is_manual_override': isManualOverride,
      'edited_by_id': editedById,
      'edited_by_name': editedByName,
    };
    map.removeWhere((key, value) => value == null);
    return map;
  }

  AttendanceStudentDetail copyWith({
    String? name,
    String? nisn,
    String? className,
    String? classroomId,
    CheckProcessDetail? checkIn,
    CheckProcessDetail? checkOut,
    String? finalStatus,
    String? notes,
    Map<String, SlotAttendanceDetail>? slots,
    bool? isManualOverride,
    String? editedById,
    String? editedByName,
  }) {
    return AttendanceStudentDetail(
      name: name ?? this.name,
      nisn: nisn ?? this.nisn,
      className: className ?? this.className,
      classroomId: classroomId ?? this.classroomId,
      checkIn: checkIn ?? this.checkIn,
      checkOut: checkOut ?? this.checkOut,
      finalStatus: finalStatus ?? this.finalStatus,
      notes: notes ?? this.notes,
      slots: slots ?? this.slots,
      isManualOverride: isManualOverride ?? this.isManualOverride,
      editedById: editedById ?? this.editedById,
      editedByName: editedByName ?? this.editedByName,
    );
  }
}

class RecapLog {
  final String action;
  final String userId;
  final String userName;
  final Timestamp timestamp;

  RecapLog({
    required this.action,
    required this.userId,
    required this.userName,
    required this.timestamp,
  });

  factory RecapLog.fromMap(Map<String, dynamic> map) => RecapLog(
    action: map['action'] ?? '',
    userId: map['user_id'] ?? '',
    userName: map['user_name'] ?? '',
    timestamp: map['timestamp'] ?? Timestamp.now(),
  );

  Map<String, dynamic> toMap() => {
    'action': action,
    'user_id': userId,
    'user_name': userName,
    'timestamp': timestamp,
  };
}

class InstitutionAttendanceRecapModel {
  final String id;
  final String classroomId;
  final String className;
  final String title;
  final Timestamp date;
  final String attendanceType;
  final bool isFinalized;
  final int totalStudents;
  final int presentCount;
  final int lateCount;
  final int sickCount;
  final int permitCount;
  final int absentCount;
  final int earlyCount;
  final Map<String, ClassSlotMetadata> slotMetadata;
  final Map<String, AttendanceStudentDetail> attendanceData;
  final List<String> listStudentId;
  final List<RecapLog> recapLogs;

  InstitutionAttendanceRecapModel({
    required this.id,
    required this.classroomId,
    required this.className,
    required this.title,
    required this.date,
    required this.attendanceType,
    required this.isFinalized,
    required this.totalStudents,
    required this.presentCount,
    required this.lateCount,
    required this.sickCount,
    required this.permitCount,
    required this.absentCount,
    required this.earlyCount,
    required this.slotMetadata,
    required this.attendanceData,
    required this.listStudentId,
    required this.recapLogs,
  });

  factory InstitutionAttendanceRecapModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    final convertedData = <String, AttendanceStudentDetail>{};
    if (data['attendance_data'] != null) {
      (data['attendance_data'] as Map<String, dynamic>).forEach((key, value) {
        if (value is Map) {
          convertedData[key] = AttendanceStudentDetail.fromMap(
            Map<String, dynamic>.from(value),
          );
        }
      });
    }

    final convertedMetadata = <String, ClassSlotMetadata>{};
    if (data['slot_metadata'] != null) {
      (data['slot_metadata'] as Map<String, dynamic>).forEach((key, value) {
        if (value is Map) {
          convertedMetadata[key] = ClassSlotMetadata.fromMap(
            Map<String, dynamic>.from(value),
          );
        }
      });
    }

    return InstitutionAttendanceRecapModel(
      id: doc.id,
      classroomId: data['classroom_id'] ?? '',
      className: data['class_name'] ?? 'Unknown Class',
      title: data['title'] ?? '',
      date: data['date'] ?? Timestamp.now(),
      attendanceType: data['attendance_type'] ?? 'daily',
      isFinalized: data['is_finalized'] ?? false,
      totalStudents: data['total_students'] ?? 0,
      presentCount: data['present_count'] ?? 0,
      lateCount: data['late_count'] ?? 0,
      sickCount: data['sick_count'] ?? 0,
      permitCount: data['permit_count'] ?? 0,
      absentCount: data['absent_count'] ?? 0,
      earlyCount: data['early_count'] ?? 0,
      slotMetadata: convertedMetadata,
      attendanceData: convertedData,
      listStudentId: List<String>.from(data['list_student_id'] ?? []),
      recapLogs: (data['recap_logs'] as List? ?? []).whereType<Map>().map((e) => RecapLog.fromMap(Map<String, dynamic>.from(e))).toList(),
    );
  }

  Map<String, dynamic> toFirestore({bool exceptNull = false}) {
    final dataMap = <String, dynamic>{};
    attendanceData.forEach((key, value) => dataMap[key] = value.toMap());

    final metaMap = <String, dynamic>{};
    slotMetadata.forEach((key, value) => metaMap[key] = value.toMap());

    final map = <String, dynamic>{
      'classroom_id': classroomId,
      'class_name': className,
      'title': title,
      'date': date,
      'attendance_type': attendanceType,
      'is_finalized': isFinalized,
      'total_students': totalStudents,
      'present_count': presentCount,
      'late_count': lateCount,
      'sick_count': sickCount,
      'permit_count': permitCount,
      'absent_count': absentCount,
      'early_count': earlyCount,
      'slot_metadata': metaMap,
      'attendance_data': dataMap,
      'list_student_id': listStudentId,
      'recap_logs': recapLogs.map((e) => e.toMap()).toList(),
    };

    if (exceptNull) map.removeWhere((_, v) => v == null);
    return map;
  }

  InstitutionAttendanceRecapModel copyWith({
    String? id,
    String? classroomId,
    String? className,
    String? title,
    Timestamp? date,
    String? attendanceType,
    bool? isFinalized,
    int? totalStudents,
    int? presentCount,
    int? lateCount,
    int? sickCount,
    int? permitCount,
    int? absentCount,
    int? earlyCount,
    Map<String, ClassSlotMetadata>? slotMetadata,
    Map<String, AttendanceStudentDetail>? attendanceData,
    List<String>? listStudentId,
    List<RecapLog>? recapLogs,
  }) {
    return InstitutionAttendanceRecapModel(
      id: id ?? this.id,
      classroomId: classroomId ?? this.classroomId,
      className: className ?? this.className,
      title: title ?? this.title,
      date: date ?? this.date,
      attendanceType: attendanceType ?? this.attendanceType,
      isFinalized: isFinalized ?? this.isFinalized,
      totalStudents: totalStudents ?? this.totalStudents,
      presentCount: presentCount ?? this.presentCount,
      lateCount: lateCount ?? this.lateCount,
      sickCount: sickCount ?? this.sickCount,
      permitCount: permitCount ?? this.permitCount,
      absentCount: absentCount ?? this.absentCount,
      earlyCount: earlyCount ?? this.earlyCount,
      slotMetadata: slotMetadata ?? this.slotMetadata,
      attendanceData: attendanceData ?? this.attendanceData,
      listStudentId: listStudentId ?? this.listStudentId,
      recapLogs: recapLogs ?? this.recapLogs,
    );
  }
}
