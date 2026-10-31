import 'package:cloud_firestore/cloud_firestore.dart';

/// Defines attendance configuration for an institution, supporting:
/// 1. Global teacher schedule & tolerances (`teacherRule`)
/// 2. Default student schedule & tolerances (`studentRule`)
/// 3. Per-class / shift student schedule overrides (`classScheduleOverrides`)
class InstitutionAttendanceModel {
  final String id;
  final String institutionId;

  /// Separate configurations for teachers and default students.
  final AttendanceRule teacherRule;
  final AttendanceRule studentRule;

  /// Custom schedule rules for specific classes or shifts (e.g. Shift Siang, Kelas Praktik).
  /// Classes not listed in any override automatically use [studentRule].
  final List<ClassScheduleOverride> classScheduleOverrides;

  final Timestamp? createdAt;
  final Timestamp? updatedAt;

  const InstitutionAttendanceModel({
    required this.id,
    required this.institutionId,
    required this.teacherRule,
    required this.studentRule,
    this.classScheduleOverrides = const [],
    this.createdAt,
    this.updatedAt,
  });

  factory InstitutionAttendanceModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};

    final rawOverrides = data['class_schedule_overrides'];
    final List<ClassScheduleOverride> parsedOverrides = [];
    if (rawOverrides is List) {
      for (final item in rawOverrides) {
        if (item is Map<String, dynamic>) {
          parsedOverrides.add(ClassScheduleOverride.fromMap(item));
        } else if (item is Map) {
          parsedOverrides.add(
            ClassScheduleOverride.fromMap(Map<String, dynamic>.from(item)),
          );
        }
      }
    }

    return InstitutionAttendanceModel(
      id: doc.id,
      institutionId: data['institution_id'] ?? '',
      teacherRule: AttendanceRule.fromMap(data['teacher_rule'] ?? {}),
      studentRule: AttendanceRule.fromMap(data['student_rule'] ?? {}),
      classScheduleOverrides: parsedOverrides,
      createdAt: data['created_at'],
      updatedAt: data['updated_at'],
    );
  }

  Map<String, dynamic> toFirestore({bool exceptNull = false}) {
    final map = <String, dynamic>{
      'institution_id': institutionId,
      'teacher_rule': teacherRule.toMap(),
      'student_rule': studentRule.toMap(),
      'class_schedule_overrides': classScheduleOverrides.map((e) => e.toMap()).toList(),
      'created_at': createdAt,
      'updated_at': updatedAt,
    };
    if (exceptNull) map.removeWhere((_, v) => v == null);
    return map;
  }

  bool get hasCustomClassSchedules => classScheduleOverrides.any((o) => o.classroomIds.isNotEmpty);

  /// Finds the custom [ClassScheduleOverride] assigned to [classroomId], if any.
  ClassScheduleOverride? getClassOverride(String? classroomId) {
    if (classroomId == null || classroomId.trim().isEmpty) return null;
    final cleanId = classroomId.trim();
    for (final override in classScheduleOverrides) {
      if (override.classroomIds.contains(cleanId)) {
        return override;
      }
    }
    return null;
  }

  /// Finds the custom [ClassScheduleOverride] for any of the student's [classroomIds].
  ClassScheduleOverride? getClassOverrideForClasses(
    Iterable<String> classroomIds,
  ) {
    for (final id in classroomIds) {
      final found = getClassOverride(id);
      if (found != null) return found;
    }
    return null;
  }

  /// Returns the effective [AttendanceRule] for a specific [classroomId].
  /// Falls back to [studentRule] if the class has no custom override.
  AttendanceRule getStudentRuleForClass(String? classroomId) {
    return getClassOverride(classroomId)?.rule ?? studentRule;
  }

  /// Returns the effective [AttendanceRule] for a student with [classroomIds].
  /// Falls back to [studentRule] if none of the classes have a custom override.
  AttendanceRule getStudentRuleForClasses(Iterable<String> classroomIds) {
    return getClassOverrideForClasses(classroomIds)?.rule ?? studentRule;
  }
}

/// Represents a custom attendance schedule assigned to one or more classrooms.
class ClassScheduleOverride {
  final String id;
  final String name;
  final List<String> classroomIds;
  final AttendanceRule rule;

  const ClassScheduleOverride({
    required this.id,
    required this.name,
    required this.classroomIds,
    required this.rule,
  });

  factory ClassScheduleOverride.fromMap(Map<String, dynamic> data) {
    final rawClassIds = data['classroom_ids'];
    final List<String> classIds = rawClassIds is List ? rawClassIds.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toList() : <String>[];

    final rawRule = data['rule'];
    final Map<String, dynamic> ruleMap = rawRule is Map<String, dynamic> ? rawRule : (rawRule is Map ? Map<String, dynamic>.from(rawRule) : {});

    return ClassScheduleOverride(
      id: data['id']?.toString() ?? 'override_${DateTime.now().millisecondsSinceEpoch}',
      name: data['name']?.toString() ?? 'Jadwal Khusus Kelas',
      classroomIds: classIds,
      rule: AttendanceRule.fromMap(ruleMap),
    );
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'name': name,
    'classroom_ids': classroomIds,
    'rule': rule.toMap(),
  };
}

/// Pengaturan spesifik untuk satu hari
class DailyTimeRule {
  final bool isActive;
  final String startTime;
  final String endTime;

  DailyTimeRule({
    this.isActive = false,
    this.startTime = '07:00',
    this.endTime = '15:00',
  });

  factory DailyTimeRule.fromMap(Map<String, dynamic>? data) {
    if (data == null) return DailyTimeRule();
    return DailyTimeRule(
      isActive: data['is_active'] ?? false,
      startTime: data['start_time'] ?? '07:00',
      endTime: data['end_time'] ?? '15:00',
    );
  }

  Map<String, dynamic> toMap() => {
    'is_active': isActive,
    'start_time': startTime,
    'end_time': endTime,
  };
}

/// Attendance rule configuration for a user group (teacher, default student, or class override)
class AttendanceRule {
  /// Map of daily rules, key: "monday", "tuesday", etc.
  final Map<String, DailyTimeRule> dailyRules;

  // --- 4 PARAMETER TOLERANSI (DALAM MENIT) ---
  /// Berapa menit SEBELUM jam masuk mesin absen boleh menerima scan? (Mencegah absen subuh)
  final int checkInEarlyTolerance;

  /// Berapa menit SETELAH jam masuk siswa dianggap terlambat / batas tutup mesin?
  final int checkInLateTolerance;

  /// Berapa menit SEBELUM jam pulang siswa diizinkan scan untuk "Pulang Cepat"?
  final int checkOutEarlyTolerance;

  /// Berapa menit SETELAH jam pulang siswa masih dianggap "Pulang Tepat"?
  final int checkOutLateTolerance;

  final bool allowWeekendOverride;

  AttendanceRule({
    required this.dailyRules,
    this.checkInEarlyTolerance = 60,
    this.checkInLateTolerance = 15,
    this.checkOutEarlyTolerance = 30,
    this.checkOutLateTolerance = 60,
    this.allowWeekendOverride = false,
  });

  factory AttendanceRule.fromMap(Map<String, dynamic> data) {
    final Map<String, dynamic> rawDaily = data['daily_rules'] is Map ? Map<String, dynamic>.from(data['daily_rules'] as Map) : {};
    final parsedDaily = <String, DailyTimeRule>{};

    const days = [
      'monday',
      'tuesday',
      'wednesday',
      'thursday',
      'friday',
      'saturday',
      'sunday',
    ];
    for (var day in days) {
      if (!rawDaily.containsKey(day)) {
        parsedDaily[day] = DailyTimeRule(
          isActive: (day != 'saturday' && day != 'sunday'),
          startTime: '07:00',
          endTime: '15:00',
        );
      } else {
        final dayMap = rawDaily[day] is Map ? Map<String, dynamic>.from(rawDaily[day] as Map) : null;
        parsedDaily[day] = DailyTimeRule.fromMap(dayMap);
      }
    }

    return AttendanceRule(
      dailyRules: parsedDaily,
      checkInEarlyTolerance: data['checkin_early_tolerance'] ?? 60,
      checkInLateTolerance: data['checkin_late_tolerance'] ?? 15,
      checkOutEarlyTolerance: data['checkout_early_tolerance'] ?? 30,
      checkOutLateTolerance: data['checkout_late_tolerance'] ?? 60,
      allowWeekendOverride: data['allow_weekend_override'] ?? false,
    );
  }

  Map<String, dynamic> toMap() {
    final dailyRulesMap = <String, dynamic>{};
    dailyRules.forEach((key, value) => dailyRulesMap[key] = value.toMap());

    return {
      'daily_rules': dailyRulesMap,
      'checkin_early_tolerance': checkInEarlyTolerance,
      'checkin_late_tolerance': checkInLateTolerance,
      'checkout_early_tolerance': checkOutEarlyTolerance,
      'checkout_late_tolerance': checkOutLateTolerance,
      'allow_weekend_override': allowWeekendOverride,
    };
  }

  // ---------- Helper Methods ----------
  bool isWorkday(String dayName) {
    return dailyRules[dayName.toLowerCase()]?.isActive ?? false;
  }

  bool isWeekend(String dayName) => !isWorkday(dayName);

  bool canCheckInOn(DateTime date) {
    final weekdayName = _weekdayName(date.weekday);
    return isWorkday(weekdayName);
  }

  DailyTimeRule? getRuleForDate(DateTime date) {
    final weekdayName = _weekdayName(date.weekday);
    return dailyRules[weekdayName];
  }

  String _weekdayName(int weekday) {
    const days = [
      'monday',
      'tuesday',
      'wednesday',
      'thursday',
      'friday',
      'saturday',
      'sunday',
    ];
    return days[weekday - 1];
  }
}
