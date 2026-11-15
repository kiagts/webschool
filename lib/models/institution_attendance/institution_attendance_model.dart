import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:skulhub/models/student/student_point_model.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

/// Konfigurasi Poin Kehadiran Harian & Per Slot Mata Pelajaran (`AttendancePointConfig`).
/// Disimpan secara fleksibel di dalam `AttendanceRule` pada `InstitutionAttendanceModel`
/// (mendukung aturan default siswa maupun override jadwal per kelas/shift).
class AttendancePointConfig {
  final bool enablePoints;

  // --- POIN NEGATIF (PUNISHMENT / PELANGGARAN KEHADIRAN HARIAN) ---
  final double absentPerSlotPoint;
  final double latePerSlotPoint;
  final double absentFullDayFallbackPoint;
  final double lateCheckInPoint;
  final double earlyCheckOutPoint;
  final double permissionPoint;
  final double sickPoint;

  // --- POIN POSITIF (REWARD & STREAK KERAJINAN HARIAN YANG FLEKSIBEL) ---
  final bool enableRewardPoints;
  final double onTimeDailyRewardPoint;
  final bool enableStreakReward;
  final String streakPeriodMode; // 'monthly' | 'custom_days'
  final int streakTargetDays;
  final double streakRewardPoint;
  final bool allowExcusedInStreak;

  const AttendancePointConfig({
    this.enablePoints = true,
    this.absentPerSlotPoint = 1.5,
    this.latePerSlotPoint = 0.5,
    this.absentFullDayFallbackPoint = 10.0,
    this.lateCheckInPoint = 1.0,
    this.earlyCheckOutPoint = 2.0,
    this.permissionPoint = 0.0,
    this.sickPoint = 0.0,
    this.enableRewardPoints = true,
    this.onTimeDailyRewardPoint = 0.0,
    this.enableStreakReward = true,
    this.streakPeriodMode = 'monthly',
    this.streakTargetDays = 20,
    this.streakRewardPoint = 20.0,
    this.allowExcusedInStreak = false,
  });

  factory AttendancePointConfig.fromMap(Map<String, dynamic>? map) {
    if (map == null) return const AttendancePointConfig();
    double parseDouble(dynamic val, double fallback) {
      if (val is num) return val.toDouble();
      if (val != null) return double.tryParse(val.toString()) ?? fallback;
      return fallback;
    }

    int parseInt(dynamic val, int fallback) {
      if (val is int) return val;
      if (val is num) return val.toInt();
      if (val != null) return int.tryParse(val.toString()) ?? fallback;
      return fallback;
    }

    return AttendancePointConfig(
      enablePoints: map['enable_points'] ?? true,
      absentPerSlotPoint: parseDouble(map['absent_per_slot_point'], 1.5),
      latePerSlotPoint: parseDouble(map['late_per_slot_point'], 0.5),
      absentFullDayFallbackPoint: parseDouble(
        map['absent_full_day_fallback_point'],
        10.0,
      ),
      lateCheckInPoint: parseDouble(map['late_checkin_point'], 1.0),
      earlyCheckOutPoint: parseDouble(map['early_checkout_point'], 2.0),
      permissionPoint: parseDouble(map['permission_point'], 0.0),
      sickPoint: parseDouble(map['sick_point'], 0.0),
      enableRewardPoints: map['enable_reward_points'] ?? true,
      onTimeDailyRewardPoint: parseDouble(
        map['on_time_daily_reward_point'],
        0.0,
      ),
      enableStreakReward: map['enable_streak_reward'] ?? true,
      streakPeriodMode: map['streak_period_mode']?.toString() ?? 'monthly',
      streakTargetDays: parseInt(map['streak_target_days'], 20).clamp(1, 365),
      streakRewardPoint: parseDouble(map['streak_reward_point'], 20.0),
      allowExcusedInStreak: map['allow_excused_in_streak'] ?? false,
    );
  }

  Map<String, dynamic> toMap() => {
    'enable_points': enablePoints,
    'absent_per_slot_point': absentPerSlotPoint,
    'late_per_slot_point': latePerSlotPoint,
    'absent_full_day_fallback_point': absentFullDayFallbackPoint,
    'late_checkin_point': lateCheckInPoint,
    'early_checkout_point': earlyCheckOutPoint,
    'permission_point': permissionPoint,
    'sick_point': sickPoint,
    'enable_reward_points': enableRewardPoints,
    'on_time_daily_reward_point': onTimeDailyRewardPoint,
    'enable_streak_reward': enableStreakReward,
    'streak_period_mode': streakPeriodMode,
    'streak_target_days': streakTargetDays,
    'streak_reward_point': streakRewardPoint,
    'allow_excused_in_streak': allowExcusedInStreak,
  };

  AttendancePointConfig copyWith({
    bool? enablePoints,
    double? absentPerSlotPoint,
    double? latePerSlotPoint,
    double? absentFullDayFallbackPoint,
    double? lateCheckInPoint,
    double? earlyCheckOutPoint,
    double? permissionPoint,
    double? sickPoint,
    bool? enableRewardPoints,
    double? onTimeDailyRewardPoint,
    bool? enableStreakReward,
    String? streakPeriodMode,
    int? streakTargetDays,
    double? streakRewardPoint,
    bool? allowExcusedInStreak,
  }) {
    return AttendancePointConfig(
      enablePoints: enablePoints ?? this.enablePoints,
      absentPerSlotPoint: absentPerSlotPoint ?? this.absentPerSlotPoint,
      latePerSlotPoint: latePerSlotPoint ?? this.latePerSlotPoint,
      absentFullDayFallbackPoint: absentFullDayFallbackPoint ?? this.absentFullDayFallbackPoint,
      lateCheckInPoint: lateCheckInPoint ?? this.lateCheckInPoint,
      earlyCheckOutPoint: earlyCheckOutPoint ?? this.earlyCheckOutPoint,
      permissionPoint: permissionPoint ?? this.permissionPoint,
      sickPoint: sickPoint ?? this.sickPoint,
      enableRewardPoints: enableRewardPoints ?? this.enableRewardPoints,
      onTimeDailyRewardPoint: onTimeDailyRewardPoint ?? this.onTimeDailyRewardPoint,
      enableStreakReward: enableStreakReward ?? this.enableStreakReward,
      streakPeriodMode: streakPeriodMode ?? this.streakPeriodMode,
      streakTargetDays: streakTargetDays ?? this.streakTargetDays,
      streakRewardPoint: streakRewardPoint ?? this.streakRewardPoint,
      allowExcusedInStreak: allowExcusedInStreak ?? this.allowExcusedInStreak,
    );
  }

  /// Menghitung poin kehadiran harian siswa dan mengembalikan enum [StudentPointDirection] & [StudentPointSubType].
  ({
    double points,
    StudentPointDirection direction,
    StudentPointSubType subType,
    int effectiveAbsentSlots,
    String reasonSummary,
  })
  calculateDailyPoints({
    required String finalStatus,
    required Map<String, String> slotStatuses,
    required int totalScheduledSlots,
  }) {
    if (!enablePoints) {
      return (
        points: 0.0,
        direction: StudentPointDirection.negative,
        subType: StudentPointSubType.other,
        effectiveAbsentSlots: 0,
        reasonSummary: '',
      );
    }

    if (finalStatus == 'permission') {
      return (
        points: permissionPoint,
        direction: StudentPointDirection.negative,
        subType: StudentPointSubType.other,
        effectiveAbsentSlots: 0,
        reasonSummary: permissionPoint > 0 ? '${AppHelper.translate("permission")} (-${permissionPoint.toStringAsFixed(1)} ${AppHelper.translate("points_short")})' : AppHelper.translate('permission'),
      );
    }

    if (finalStatus == 'sick') {
      return (
        points: sickPoint,
        direction: StudentPointDirection.negative,
        subType: StudentPointSubType.other,
        effectiveAbsentSlots: 0,
        reasonSummary: sickPoint > 0 ? '${AppHelper.translate("sick")} (-${sickPoint.toStringAsFixed(1)} ${AppHelper.translate("points_short")})' : AppHelper.translate('sick'),
      );
    }

    int explicitAbsentSlots = 0;
    int explicitPresentOrExcusedSlots = 0;
    int explicitLateSlots = 0;

    slotStatuses.forEach((_, st) {
      final s = st.trim().toLowerCase();
      if (s == 'absent') {
        explicitAbsentSlots++;
      } else if (s == 'late') {
        explicitLateSlots++;
        explicitPresentOrExcusedSlots++;
      } else if (s == 'present' || s == 'permission' || s == 'sick') {
        explicitPresentOrExcusedSlots++;
      }
    });

    final bool isFullDayAbsent = finalStatus == 'absent' && explicitPresentOrExcusedSlots == 0;

    if (isFullDayAbsent) {
      if (totalScheduledSlots > 0) {
        final int effectiveSlots = explicitAbsentSlots > 0 ? explicitAbsentSlots : totalScheduledSlots;
        final double pts = effectiveSlots * absentPerSlotPoint;
        return (
          points: double.parse(pts.toStringAsFixed(2)),
          direction: StudentPointDirection.negative,
          subType: StudentPointSubType.dailyAbsent,
          effectiveAbsentSlots: effectiveSlots,
          reasonSummary: '${AppHelper.translate("absent_full_day_label")} ($effectiveSlots ${AppHelper.translate("slots_short")} × ${absentPerSlotPoint.toStringAsFixed(1)} = -${pts.toStringAsFixed(1)} ${AppHelper.translate("points_short")})',
        );
      } else {
        return (
          points: double.parse(absentFullDayFallbackPoint.toStringAsFixed(2)),
          direction: StudentPointDirection.negative,
          subType: StudentPointSubType.dailyAbsent,
          effectiveAbsentSlots: 0,
          reasonSummary: '${AppHelper.translate("absent_full_day_label")} (-${absentFullDayFallbackPoint.toStringAsFixed(1)} ${AppHelper.translate("points_short")})',
        );
      }
    }

    double totalNegativePts = 0.0;
    final List<String> reasons = [];

    if (explicitAbsentSlots > 0) {
      final double slotPts = explicitAbsentSlots * absentPerSlotPoint;
      totalNegativePts += slotPts;
      reasons.add(
        '${AppHelper.translate("skipped_slots_label")} $explicitAbsentSlots ${AppHelper.translate("slots_short")} × ${absentPerSlotPoint.toStringAsFixed(1)} (-${slotPts.toStringAsFixed(1)})',
      );
    }

    if (explicitLateSlots > 0 && latePerSlotPoint > 0) {
      final double lSlotPts = explicitLateSlots * latePerSlotPoint;
      totalNegativePts += lSlotPts;
      reasons.add(
        '${AppHelper.translate("late")} $explicitLateSlots ${AppHelper.translate("slots_short")} (-${lSlotPts.toStringAsFixed(1)})',
      );
    }

    if (finalStatus == 'late' || finalStatus == 'late_and_early') {
      if (lateCheckInPoint > 0) {
        totalNegativePts += lateCheckInPoint;
        reasons.add(
          '${AppHelper.translate("late_checkin_label")} (-${lateCheckInPoint.toStringAsFixed(1)})',
        );
      }
    }

    if (finalStatus == 'early' || finalStatus == 'late_and_early') {
      if (earlyCheckOutPoint > 0) {
        totalNegativePts += earlyCheckOutPoint;
        reasons.add(
          '${AppHelper.translate("early_checkout_label")} (-${earlyCheckOutPoint.toStringAsFixed(1)})',
        );
      }
    }

    if (totalNegativePts > 0 || explicitAbsentSlots > 0) {
      StudentPointSubType resolvedSubType = StudentPointSubType.dailyLate;
      if (explicitAbsentSlots > 0) {
        resolvedSubType = StudentPointSubType.dailySkippedSlot;
      } else if (finalStatus == 'early') {
        resolvedSubType = StudentPointSubType.dailyEarlyLeave;
      }

      return (
        points: double.parse(totalNegativePts.toStringAsFixed(2)),
        direction: StudentPointDirection.negative,
        subType: resolvedSubType,
        effectiveAbsentSlots: explicitAbsentSlots,
        reasonSummary: reasons.join(' + '),
      );
    }

    if (enableRewardPoints && onTimeDailyRewardPoint > 0 && finalStatus == 'present') {
      return (
        points: double.parse(onTimeDailyRewardPoint.toStringAsFixed(2)),
        direction: StudentPointDirection.positive,
        subType: StudentPointSubType.dailyOnTimeReward,
        effectiveAbsentSlots: 0,
        reasonSummary: '${AppHelper.translate("on_time_daily_reward_label")} (+${onTimeDailyRewardPoint.toStringAsFixed(1)} ${AppHelper.translate("points_short")})',
      );
    }

    return (
      points: 0.0,
      direction: StudentPointDirection.negative,
      subType: StudentPointSubType.other,
      effectiveAbsentSlots: 0,
      reasonSummary: '',
    );
  }
}

/// Defines attendance configuration for an institution, supporting:
/// 1. Global teacher schedule & tolerances (`teacherRule`)
/// 2. Default student schedule, tolerances & point configuration (`studentRule`)
/// 3. Per-class / shift student schedule & point overrides (`classScheduleOverrides`)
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

  ClassScheduleOverride? getClassOverrideForClasses(
    Iterable<String> classroomIds,
  ) {
    for (final id in classroomIds) {
      final found = getClassOverride(id);
      if (found != null) return found;
    }
    return null;
  }

  AttendanceRule getStudentRuleForClass(String? classroomId) {
    return getClassOverride(classroomId)?.rule ?? studentRule;
  }

  AttendancePointConfig getPointConfigForClass(String? classroomId) {
    return getStudentRuleForClass(classroomId).pointConfig;
  }

  AttendanceRule getStudentRuleForClasses(Iterable<String> classroomIds) {
    return getClassOverrideForClasses(classroomIds)?.rule ?? studentRule;
  }
}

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

class AttendanceRule {
  final Map<String, DailyTimeRule> dailyRules;
  final int checkInEarlyTolerance;
  final int checkInLateTolerance;
  final int checkOutEarlyTolerance;
  final int checkOutLateTolerance;
  final bool allowWeekendOverride;
  final AttendancePointConfig pointConfig;

  AttendanceRule({
    required this.dailyRules,
    this.checkInEarlyTolerance = 60,
    this.checkInLateTolerance = 15,
    this.checkOutEarlyTolerance = 30,
    this.checkOutLateTolerance = 60,
    this.allowWeekendOverride = false,
    this.pointConfig = const AttendancePointConfig(),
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

    final rawPointMap = data['point_config'] is Map ? Map<String, dynamic>.from(data['point_config'] as Map) : null;

    return AttendanceRule(
      dailyRules: parsedDaily,
      checkInEarlyTolerance: data['checkin_early_tolerance'] ?? 60,
      checkInLateTolerance: data['checkin_late_tolerance'] ?? 15,
      checkOutEarlyTolerance: data['checkout_early_tolerance'] ?? 30,
      checkOutLateTolerance: data['checkout_late_tolerance'] ?? 60,
      allowWeekendOverride: data['allow_weekend_override'] ?? false,
      pointConfig: AttendancePointConfig.fromMap(rawPointMap),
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
      'point_config': pointConfig.toMap(),
    };
  }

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
