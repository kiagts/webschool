import 'package:cloud_firestore/cloud_firestore.dart';

/// Defines attendance configuration for an institution.
/// Supports different rules for teachers and students.
class InstitutionAttendanceModel {
  final String id;
  final String institutionId;

  /// Separate configurations for teachers and students.
  final AttendanceRule teacherRule;
  final AttendanceRule studentRule;

  /// When the record was created/updated.
  final Timestamp? createdAt;
  final Timestamp? updatedAt;

  const InstitutionAttendanceModel({
    required this.id,
    required this.institutionId,
    required this.teacherRule,
    required this.studentRule,
    this.createdAt,
    this.updatedAt,
  });

  // ---------- Firestore Serialization ----------

  factory InstitutionAttendanceModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};

    return InstitutionAttendanceModel(
      id: doc.id,
      institutionId: data['institution_id'] ?? '',
      teacherRule: AttendanceRule.fromMap(data['teacher_rule'] ?? {}),
      studentRule: AttendanceRule.fromMap(data['student_rule'] ?? {}),
      createdAt: data['created_at'],
      updatedAt: data['updated_at'],
    );
  }

  Map<String, dynamic> toFirestore({bool exceptNull = false}) {
    final map = {
      'institution_id': institutionId,
      'teacher_rule': teacherRule.toMap(),
      'student_rule': studentRule.toMap(),
      'created_at': createdAt,
      'updated_at': updatedAt,
    };
    if (exceptNull) map.removeWhere((_, v) => v == null);
    return map;
  }
}

/// Attendance rule configuration for a user group (teacher/student)
class AttendanceRule {
  /// List of workdays, e.g. ["monday", "tuesday", "wednesday", "thursday", "friday"]
  final List<String> workdays;

  /// Standard check-in/out times, format: "HH:mm"
  final String startTime;
  final String endTime;

  /// Tolerances in minutes.
  final int checkInEarlyTolerance;
  final int checkInLateTolerance;
  final int checkOutEarlyTolerance;
  final int checkOutLateTolerance;

  /// Whether weekend attendance can be allowed manually.
  final bool allowWeekendOverride;

  AttendanceRule({
    required this.workdays,
    required this.startTime,
    required this.endTime,
    this.checkInEarlyTolerance = 10,
    this.checkInLateTolerance = 10,
    this.checkOutEarlyTolerance = 10,
    this.checkOutLateTolerance = 10,
    this.allowWeekendOverride = false,
  });

  factory AttendanceRule.fromMap(Map<String, dynamic> data) {
    return AttendanceRule(
      workdays: (data['workdays'] as List?)?.map((e) => e.toString()).toList() ?? ['monday', 'tuesday', 'wednesday', 'thursday', 'friday'],
      startTime: data['start_time'] ?? '07:30',
      endTime: data['end_time'] ?? '15:00',
      checkInEarlyTolerance: data['checkin_early_tolerance'] ?? 10,
      checkInLateTolerance: data['checkin_late_tolerance'] ?? 10,
      checkOutEarlyTolerance: data['checkout_early_tolerance'] ?? 10,
      checkOutLateTolerance: data['checkout_late_tolerance'] ?? 10,
      allowWeekendOverride: data['allow_weekend_override'] ?? false,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'workdays': workdays,
      'start_time': startTime,
      'end_time': endTime,
      'checkin_early_tolerance': checkInEarlyTolerance,
      'checkin_late_tolerance': checkInLateTolerance,
      'checkout_early_tolerance': checkOutEarlyTolerance,
      'checkout_late_tolerance': checkOutLateTolerance,
      'allow_weekend_override': allowWeekendOverride,
    };
  }

  // ---------- Helper Methods ----------

  bool isWorkday(String dayName) => workdays.contains(dayName.toLowerCase());

  bool isWeekend(String dayName) => !isWorkday(dayName);

  bool canCheckInOn(DateTime date) {
    final weekdayName = _weekdayName(date.weekday);
    return isWorkday(weekdayName);
  }

  String _weekdayName(int weekday) {
    const days = ['monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday', 'sunday'];
    return days[weekday - 1];
  }
}
