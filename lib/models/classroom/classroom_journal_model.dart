import 'package:cloud_firestore/cloud_firestore.dart';

/// Rincian perubahan per siswa atau atribut jurnal pada Log Audit Anti-Sabotase
class ClassroomJournalAuditChangeItem {
  final String changeType; // 'student_status' | 'teacher_presence' | 'topic_note' | 'slots' | 'delete_journal'
  final String studentId;
  final String studentName;
  final String fromValue;
  final String toValue;
  final String fromNote;
  final String toNote;
  final String gateStatus; // 'tapped_in' | 'no_tap' | 'gate_sick' | 'gate_permission' | 'not_set'
  final bool isSuspicious;
  final String suspiciousReason;

  const ClassroomJournalAuditChangeItem({
    this.changeType = 'student_status',
    this.studentId = '',
    this.studentName = '',
    required this.fromValue,
    required this.toValue,
    this.fromNote = '',
    this.toNote = '',
    this.gateStatus = 'not_set',
    this.isSuspicious = false,
    this.suspiciousReason = '',
  });

  factory ClassroomJournalAuditChangeItem.fromMap(Map<String, dynamic> map) {
    return ClassroomJournalAuditChangeItem(
      changeType: (map['change_type'] as String? ?? 'student_status').trim(),
      studentId: (map['student_id'] as String? ?? '').trim(),
      studentName: (map['student_name'] as String? ?? '').trim(),
      fromValue: (map['from_value'] as String? ?? '').trim(),
      toValue: (map['to_value'] as String? ?? '').trim(),
      fromNote: (map['from_note'] as String? ?? '').trim(),
      toNote: (map['to_note'] as String? ?? '').trim(),
      gateStatus: (map['gate_status'] as String? ?? 'not_set').trim(),
      isSuspicious: map['is_suspicious'] == true,
      suspiciousReason: (map['suspicious_reason'] as String? ?? '').trim(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'change_type': changeType,
      if (studentId.isNotEmpty) 'student_id': studentId,
      if (studentName.isNotEmpty) 'student_name': studentName,
      'from_value': fromValue,
      'to_value': toValue,
      if (fromNote.isNotEmpty) 'from_note': fromNote,
      if (toNote.isNotEmpty) 'to_note': toNote,
      if (gateStatus.isNotEmpty) 'gate_status': gateStatus,
      'is_suspicious': isSuspicious,
      if (suspiciousReason.isNotEmpty) 'suspicious_reason': suspiciousReason,
    };
  }
}

/// Entri Log Audit Anti-Sabotase pada Jurnal Kelas
class ClassroomJournalAuditLogEntry {
  final String id;
  final int timestampMs;
  final String actorId;
  final String actorName;
  final String actorRole; // 'student' | 'teacher' | 'admin' | 'principal'
  final String actorClassRole; // contoh: 'Ketua Kelas', 'Sekretaris 1', 'Petugas Jurnal', 'Wali Kelas'
  final String actionType; // 'create' | 'update' | 'delete'
  final String summary;
  final String teacherPresenceStatus;
  final bool hasSuspiciousActivity;
  final List<ClassroomJournalAuditChangeItem> changes;

  const ClassroomJournalAuditLogEntry({
    required this.id,
    required this.timestampMs,
    required this.actorId,
    required this.actorName,
    required this.actorRole,
    required this.actorClassRole,
    required this.actionType,
    required this.summary,
    this.teacherPresenceStatus = 'present',
    this.hasSuspiciousActivity = false,
    this.changes = const [],
  });

  factory ClassroomJournalAuditLogEntry.fromMap(Map<String, dynamic> map) {
    final List<ClassroomJournalAuditChangeItem> parsedChanges = [];
    if (map['changes'] is List) {
      for (final c in (map['changes'] as List)) {
        if (c is Map) {
          parsedChanges.add(
            ClassroomJournalAuditChangeItem.fromMap(
              Map<String, dynamic>.from(c),
            ),
          );
        }
      }
    }
    return ClassroomJournalAuditLogEntry(
      id: (map['id'] as String? ?? 'log_${DateTime.now().millisecondsSinceEpoch}').trim(),
      timestampMs: map['timestamp_ms'] is int ? map['timestamp_ms'] as int : int.tryParse('${map['timestamp_ms'] ?? 0}') ?? 0,
      actorId: (map['actor_id'] as String? ?? '').trim(),
      actorName: (map['actor_name'] as String? ?? '').trim(),
      actorRole: (map['actor_role'] as String? ?? 'student').trim(),
      actorClassRole: (map['actor_class_role'] as String? ?? '').trim(),
      actionType: (map['action_type'] as String? ?? 'update').trim(),
      summary: (map['summary'] as String? ?? '').trim(),
      teacherPresenceStatus: (map['teacher_presence_status'] as String? ?? 'present').trim(),
      hasSuspiciousActivity: map['has_suspicious_activity'] == true || parsedChanges.any((c) => c.isSuspicious),
      changes: parsedChanges,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'timestamp_ms': timestampMs,
      'actor_id': actorId,
      'actor_name': actorName,
      'actor_role': actorRole,
      'actor_class_role': actorClassRole,
      'action_type': actionType,
      'summary': summary,
      'teacher_presence_status': teacherPresenceStatus,
      'has_suspicious_activity': hasSuspiciousActivity,
      'changes': changes.map((c) => c.toMap()).toList(),
    };
  }
}

/// Model Jurnal Kelas & Absensi Per Jam Mata Pelajaran oleh Petugas Kelas / Guru
/// Disimpan pada koleksi: `school/{schoolId}/classroom_journals/{journalId}`
class ClassroomJournalModel {
  final String id;
  final String classroomId;
  final String classroomName;
  final String runningYear;
  final String dateStr; // Format 'dd-MM-yyyy'
  final Timestamp dateTime;
  final String subjectId;
  final String subjectName;
  final String teacherId;
  final String teacherName;
  final List<int> slotNumbers;

  /// Status kehadiran guru:
  /// - `'present'`: Guru Hadir Mengajar
  /// - `'late'`: Guru Hadir Terlambat
  /// - `'substitute'`: Guru Pengganti / Piket
  /// - `'assignment_only'`: Tidak Hadir - Memberi Tugas Mandiri
  /// - `'absent_no_info'`: Tidak Hadir Tanpa Keterangan
  final String teacherPresenceStatus;
  final String teacherArrivalTime;
  final String substituteTeacherName;
  final String lessonTopic;
  final String teacherJournalNote;

  /// Map kehadiran siswa per jam pelajaran:
  /// `{ studentId: { 'status': 'present'|'sick'|'permission'|'absent', 'note': '...', 'gate_status': '...' } }`
  final Map<String, Map<String, String>> attendanceData;

  final int presentCount;
  final int sickCount;
  final int permissionCount;
  final int absentCount;
  final int noTapCount;

  final String createdById;
  final String createdByName;
  final String createdByClassRole;
  final String lastEditedById;
  final String lastEditedByName;
  final String lastEditedByClassRole;
  final int createdAtMs;
  final int updatedAtMs;
  final bool hasSuspiciousAudit;
  final List<ClassroomJournalAuditLogEntry> auditLogs;

  /// Status soft-delete agar penghapusan jurnal tetap tercatat permanen di Log Audit Anti-Sabotase
  final bool isDeleted;
  final int? deletedAtMs;
  final String? deletedById;
  final String? deletedByName;
  final String? deletedByClassRole;

  const ClassroomJournalModel({
    required this.id,
    required this.classroomId,
    required this.classroomName,
    required this.runningYear,
    required this.dateStr,
    required this.dateTime,
    required this.subjectId,
    required this.subjectName,
    required this.teacherId,
    required this.teacherName,
    required this.slotNumbers,
    this.teacherPresenceStatus = 'present',
    this.teacherArrivalTime = '',
    this.substituteTeacherName = '',
    this.lessonTopic = '',
    this.teacherJournalNote = '',
    this.attendanceData = const {},
    this.presentCount = 0,
    this.sickCount = 0,
    this.permissionCount = 0,
    this.absentCount = 0,
    this.noTapCount = 0,
    this.createdById = '',
    this.createdByName = '',
    this.createdByClassRole = '',
    this.lastEditedById = '',
    this.lastEditedByName = '',
    this.lastEditedByClassRole = '',
    required this.createdAtMs,
    required this.updatedAtMs,
    this.hasSuspiciousAudit = false,
    this.auditLogs = const [],
    this.isDeleted = false,
    this.deletedAtMs,
    this.deletedById,
    this.deletedByName,
    this.deletedByClassRole,
  });

  factory ClassroomJournalModel.fromFirestore(DocumentSnapshot doc) {
    final Map<String, dynamic> data = doc.exists ? (doc.data() as Map<String, dynamic>? ?? {}) : {};

    final Set<int> parsedSlotsSet = {};
    if (data['slot_numbers'] is List) {
      for (final s in (data['slot_numbers'] as List)) {
        final v = s is int ? s : int.tryParse('$s');
        if (v != null && v > 0) parsedSlotsSet.add(v);
      }
    }
    final List<int> parsedSlots = parsedSlotsSet.toList()..sort();

    final Map<String, Map<String, String>> parsedAtt = {};
    if (data['attendance_data'] is Map) {
      (data['attendance_data'] as Map).forEach((k, v) {
        final sid = k.toString();
        if (v is Map) {
          parsedAtt[sid] = {
            'status': (v['status'] ?? v['s'] ?? 'present').toString(),
            'note': (v['note'] ?? v['n'] ?? '').toString(),
            'gate_status': (v['gate_status'] ?? v['g'] ?? 'not_set').toString(),
          };
        } else if (v is String) {
          parsedAtt[sid] = {
            'status': v,
            'note': '',
            'gate_status': 'not_set',
          };
        }
      });
    }

    final List<ClassroomJournalAuditLogEntry> parsedLogs = [];
    if (data['audit_logs'] is List) {
      for (final item in (data['audit_logs'] as List)) {
        if (item is Map) {
          parsedLogs.add(
            ClassroomJournalAuditLogEntry.fromMap(
              Map<String, dynamic>.from(item),
            ),
          );
        }
      }
      parsedLogs.sort((a, b) => a.timestampMs.compareTo(b.timestampMs));
    }

    final int nowMs = DateTime.now().millisecondsSinceEpoch;
    return ClassroomJournalModel(
      id: (data['id'] as String?)?.isNotEmpty == true ? data['id'] as String : doc.id,
      classroomId: data['classroom_id'] as String? ?? '',
      classroomName: data['classroom_name'] as String? ?? '',
      runningYear: data['running_year'] as String? ?? '',
      dateStr: data['date_str'] as String? ?? '',
      dateTime: data['date_time'] is Timestamp ? data['date_time'] as Timestamp : Timestamp.now(),
      subjectId: data['subject_id'] as String? ?? '',
      subjectName: data['subject_name'] as String? ?? '',
      teacherId: data['teacher_id'] as String? ?? '',
      teacherName: data['teacher_name'] as String? ?? '',
      slotNumbers: parsedSlots,
      teacherPresenceStatus: data['teacher_presence_status'] as String? ?? 'present',
      teacherArrivalTime: data['teacher_arrival_time'] as String? ?? '',
      substituteTeacherName: data['substitute_teacher_name'] as String? ?? '',
      lessonTopic: data['lesson_topic'] as String? ?? '',
      teacherJournalNote: data['teacher_journal_note'] as String? ?? '',
      attendanceData: parsedAtt,
      presentCount: data['present_count'] is int ? data['present_count'] as int : 0,
      sickCount: data['sick_count'] is int ? data['sick_count'] as int : 0,
      permissionCount: data['permission_count'] is int ? data['permission_count'] as int : 0,
      absentCount: data['absent_count'] is int ? data['absent_count'] as int : 0,
      noTapCount: data['no_tap_count'] is int ? data['no_tap_count'] as int : 0,
      createdById: data['created_by_id'] as String? ?? '',
      createdByName: data['created_by_name'] as String? ?? '',
      createdByClassRole: data['created_by_class_role'] as String? ?? '',
      lastEditedById: data['last_edited_by_id'] as String? ?? '',
      lastEditedByName: data['last_edited_by_name'] as String? ?? '',
      lastEditedByClassRole: data['last_edited_by_class_role'] as String? ?? '',
      createdAtMs: data['created_at_ms'] is int ? data['created_at_ms'] as int : nowMs,
      updatedAtMs: data['updated_at_ms'] is int ? data['updated_at_ms'] as int : nowMs,
      hasSuspiciousAudit: data['has_suspicious_audit'] == true || parsedLogs.any((l) => l.hasSuspiciousActivity),
      auditLogs: parsedLogs,
      isDeleted: data['is_deleted'] == true,
      deletedAtMs: data['deleted_at_ms'] is int ? data['deleted_at_ms'] as int : int.tryParse('${data['deleted_at_ms'] ?? ''}'),
      deletedById: data['deleted_by_id'] as String?,
      deletedByName: data['deleted_by_name'] as String?,
      deletedByClassRole: data['deleted_by_class_role'] as String?,
    );
  }

  Map<String, dynamic> toFirestore() {
    final cleanSlots = slotNumbers.toSet().toList()..sort();
    return {
      'id': id,
      'classroom_id': classroomId,
      'classroom_name': classroomName,
      'running_year': runningYear,
      'date_str': dateStr,
      'date_time': dateTime,
      'subject_id': subjectId,
      'subject_name': subjectName,
      'teacher_id': teacherId,
      'teacher_name': teacherName,
      'slot_numbers': cleanSlots,
      'teacher_presence_status': teacherPresenceStatus,
      'teacher_arrival_time': teacherArrivalTime,
      'substitute_teacher_name': substituteTeacherName,
      'lesson_topic': lessonTopic,
      'teacher_journal_note': teacherJournalNote,
      'attendance_data': attendanceData,
      'present_count': presentCount,
      'sick_count': sickCount,
      'permission_count': permissionCount,
      'absent_count': absentCount,
      'no_tap_count': noTapCount,
      'created_by_id': createdById,
      'created_by_name': createdByName,
      'created_by_class_role': createdByClassRole,
      'last_edited_by_id': lastEditedById,
      'last_edited_by_name': lastEditedByName,
      'last_edited_by_class_role': lastEditedByClassRole,
      'created_at_ms': createdAtMs,
      'updated_at_ms': updatedAtMs,
      'has_suspicious_audit': hasSuspiciousAudit,
      'audit_logs': auditLogs.map((l) => l.toMap()).toList(),
      'is_deleted': isDeleted,
      if (deletedAtMs != null) 'deleted_at_ms': deletedAtMs,
      if (deletedById != null) 'deleted_by_id': deletedById,
      if (deletedByName != null) 'deleted_by_name': deletedByName,
      if (deletedByClassRole != null) 'deleted_by_class_role': deletedByClassRole,
    };
  }

  ClassroomJournalModel copyWith({
    String? id,
    String? classroomId,
    String? classroomName,
    String? runningYear,
    String? dateStr,
    Timestamp? dateTime,
    String? subjectId,
    String? subjectName,
    String? teacherId,
    String? teacherName,
    List<int>? slotNumbers,
    String? teacherPresenceStatus,
    String? teacherArrivalTime,
    String? substituteTeacherName,
    String? lessonTopic,
    String? teacherJournalNote,
    Map<String, Map<String, String>>? attendanceData,
    int? presentCount,
    int? sickCount,
    int? permissionCount,
    int? absentCount,
    int? noTapCount,
    String? createdById,
    String? createdByName,
    String? createdByClassRole,
    String? lastEditedById,
    String? lastEditedByName,
    String? lastEditedByClassRole,
    int? createdAtMs,
    int? updatedAtMs,
    bool? hasSuspiciousAudit,
    List<ClassroomJournalAuditLogEntry>? auditLogs,
    bool? isDeleted,
    int? deletedAtMs,
    String? deletedById,
    String? deletedByName,
    String? deletedByClassRole,
  }) {
    return ClassroomJournalModel(
      id: id ?? this.id,
      classroomId: classroomId ?? this.classroomId,
      classroomName: classroomName ?? this.classroomName,
      runningYear: runningYear ?? this.runningYear,
      dateStr: dateStr ?? this.dateStr,
      dateTime: dateTime ?? this.dateTime,
      subjectId: subjectId ?? this.subjectId,
      subjectName: subjectName ?? this.subjectName,
      teacherId: teacherId ?? this.teacherId,
      teacherName: teacherName ?? this.teacherName,
      slotNumbers: slotNumbers ?? List<int>.from(this.slotNumbers),
      teacherPresenceStatus: teacherPresenceStatus ?? this.teacherPresenceStatus,
      teacherArrivalTime: teacherArrivalTime ?? this.teacherArrivalTime,
      substituteTeacherName: substituteTeacherName ?? this.substituteTeacherName,
      lessonTopic: lessonTopic ?? this.lessonTopic,
      teacherJournalNote: teacherJournalNote ?? this.teacherJournalNote,
      attendanceData:
          attendanceData ??
          {
            for (final entry in this.attendanceData.entries) entry.key: Map<String, String>.from(entry.value),
          },
      presentCount: presentCount ?? this.presentCount,
      sickCount: sickCount ?? this.sickCount,
      permissionCount: permissionCount ?? this.permissionCount,
      absentCount: absentCount ?? this.absentCount,
      noTapCount: noTapCount ?? this.noTapCount,
      createdById: createdById ?? this.createdById,
      createdByName: createdByName ?? this.createdByName,
      createdByClassRole: createdByClassRole ?? this.createdByClassRole,
      lastEditedById: lastEditedById ?? this.lastEditedById,
      lastEditedByName: lastEditedByName ?? this.lastEditedByName,
      lastEditedByClassRole: lastEditedByClassRole ?? this.lastEditedByClassRole,
      createdAtMs: createdAtMs ?? this.createdAtMs,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
      hasSuspiciousAudit: hasSuspiciousAudit ?? this.hasSuspiciousAudit,
      auditLogs: auditLogs ?? List<ClassroomJournalAuditLogEntry>.from(this.auditLogs),
      isDeleted: isDeleted ?? this.isDeleted,
      deletedAtMs: deletedAtMs ?? this.deletedAtMs,
      deletedById: deletedById ?? this.deletedById,
      deletedByName: deletedByName ?? this.deletedByName,
      deletedByClassRole: deletedByClassRole ?? this.deletedByClassRole,
    );
  }
}
