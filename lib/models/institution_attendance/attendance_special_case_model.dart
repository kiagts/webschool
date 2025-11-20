import 'package:cloud_firestore/cloud_firestore.dart';

/// Represents a special attendance-related case such as early dismissal,
/// late start, or other exceptions to the normal attendance schedule.
class AttendanceSpecialCaseModel {
  final String id;
  final String? title;
  final String? description;

  /// Type of special case:
  /// - "early_dismissal"
  /// - "late_start"
  /// - "special_hours"
  /// - "holiday"
  /// - "other"
  final String type;

  /// Participant scope:
  /// - "all"       → all teachers and students
  /// - "teacher"   → all teachers
  /// - "student"   → all students
  /// - "classroom" → specific classrooms or groups
  ///
  /// Rules:
  /// - If participantType == "teacher" and participantIds empty → applies to all teachers.
  /// - If participantType == "student" and participantIds empty → applies to all students.
  /// - If participantType == "classroom" and participantIds empty → applies to all classrooms.
  final String participantType;

  /// IDs of specific classrooms, teachers, or students involved.
  /// Can be null or empty to apply globally to the participant type.
  final List<String>? participantIds;

  /// Optional custom time window (for special hours or early dismissals).
  final Timestamp? startAt;
  final Timestamp? endAt;

  /// Optional date this special case applies to (for single-day overrides).
  final Timestamp? date;

  /// Optional metadata or note.
  final String? note;

  /// When the case was created or updated.
  final Timestamp? createdAt;
  final Timestamp? updatedAt;

  /// Whether normal daily attendance is still allowed.
  final bool allowDailyAttendance;

  /// Whether this special case supports event attendance (like an event day).
  final bool allowEventAttendance;

  const AttendanceSpecialCaseModel({
    required this.id,
    required this.type,
    required this.participantType,
    this.participantIds,
    this.title,
    this.description,
    this.startAt,
    this.endAt,
    this.date,
    this.note,
    this.createdAt,
    this.updatedAt,
    this.allowDailyAttendance = true,
    this.allowEventAttendance = false,
  });

  // ---------- Firestore Serialization ----------

  factory AttendanceSpecialCaseModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return AttendanceSpecialCaseModel(
      id: doc.id,
      title: data['title'],
      description: data['description'],
      type: data['type'] ?? 'other',
      participantType: data['participant_type'] ?? 'all',
      participantIds: (data['participant_ids'] as List?)?.map((e) => e.toString()).toList(),
      startAt: data['start_at'],
      endAt: data['end_at'],
      date: data['date'],
      note: data['note'],
      createdAt: data['created_at'],
      updatedAt: data['updated_at'],
      allowDailyAttendance: data['allow_daily_attendance'] ?? true,
      allowEventAttendance: data['allow_event_attendance'] ?? false,
    );
  }

  Map<String, dynamic> toFirestore({bool exceptNull = false}) {
    final map = {
      'title': title,
      'description': description,
      'type': type,
      'participant_type': participantType,
      'participant_ids': participantIds,
      'start_at': startAt,
      'end_at': endAt,
      'date': date,
      'note': note,
      'created_at': createdAt,
      'updated_at': updatedAt,
      'allow_daily_attendance': allowDailyAttendance,
      'allow_event_attendance': allowEventAttendance,
    };
    if (exceptNull) map.removeWhere((_, v) => v == null);
    return map;
  }

  // ---------- Helper Getters ----------

  bool get isEarlyDismissal => type == 'early_dismissal';
  bool get isLateStart => type == 'late_start';
  bool get isSpecialHours => type == 'special_hours';
  bool get isHoliday => type == 'holiday';
  bool get isOther => type == 'other';

  bool get isForAllTeachers => participantType == 'teacher' && (participantIds == null || participantIds!.isEmpty);
  bool get isForAllStudents => participantType == 'student' && (participantIds == null || participantIds!.isEmpty);
  bool get isForAllClassrooms => participantType == 'classroom' && (participantIds == null || participantIds!.isEmpty);

  bool get appliesGlobally => participantType == 'all';
}
