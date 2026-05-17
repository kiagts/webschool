import 'package:cloud_firestore/cloud_firestore.dart';

/// Defines attendance configuration for an institution.
class InstitutionAttendanceModel {
  final String id;
  final String institutionId;

  /// Separate configurations for teachers and students.
  final AttendanceRule teacherRule;
  final AttendanceRule studentRule;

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

/// Attendance rule configuration for a user group (teacher/student)
class AttendanceRule {
  /// Map of daily rules, key: "monday", "tuesday", etc.
  final Map<String, DailyTimeRule> dailyRules;

  // --- 4 PARAMETER TOLERANSI (DALAM MENIT) ---
  /// Berapa menit SEBELUM jam masuk mesin absen boleh menerima scan? (Mencegah absen subuh)
  final int checkInEarlyTolerance;

  /// Berapa menit SETELAH jam masuk siswa dianggap terlambat?
  final int checkInLateTolerance;

  /// Berapa menit SEBELUM jam pulang siswa diizinkan scan untuk "Pulang Cepat"?
  final int checkOutEarlyTolerance;

  /// Berapa menit SETELAH jam pulang siswa masih dianggap "Pulang Tepat"?
  final int checkOutLateTolerance;

  final bool allowWeekendOverride;

  AttendanceRule({
    required this.dailyRules,
    this.checkInEarlyTolerance = 60, // Mesin baru buka 60 mnt sebelum jam masuk
    this.checkInLateTolerance = 15, // Telat setelah 15 mnt
    this.checkOutEarlyTolerance = 30, // Boleh pulang cepat maks 30 mnt sebelum bel
    this.checkOutLateTolerance = 60, // Lewat 60 mnt setelah bel = status lain/lembur
    this.allowWeekendOverride = false,
  });

  factory AttendanceRule.fromMap(Map<String, dynamic> data) {
    final Map<String, dynamic> rawDaily = data['daily_rules'] ?? {};
    final parsedDaily = <String, DailyTimeRule>{};

    final days = ['monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday', 'sunday'];
    for (var day in days) {
      // Default Senin - Jumat aktif, Sabtu Minggu libur jika data kosong
      if (!rawDaily.containsKey(day)) {
        parsedDaily[day] = DailyTimeRule(isActive: (day != 'saturday' && day != 'sunday'), startTime: '07:00', endTime: '15:00');
      } else {
        parsedDaily[day] = DailyTimeRule.fromMap(rawDaily[day]);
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
    const days = ['monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday', 'sunday'];
    return days[weekday - 1];
  }
}
