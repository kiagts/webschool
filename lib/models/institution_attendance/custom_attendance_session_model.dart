import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../student/student_point_model.dart';

/// Konfigurasi Poin Kehadiran Khusus Kegiatan / Custom Attendance (`CustomAttendancePointConfig`).
/// Disimpan di dalam `CustomAttendanceSessionModel`.
class CustomAttendancePointConfig {
  final bool enablePoints;

  // --- POIN NEGATIF (PUNISHMENT / PELANGGARAN KEGIATAN) ---
  final double absentPoint;
  final bool exemptIfAbsentFullDayInDaily;
  final double absentFullDayCustomPoint;
  final double latePoint;
  final double earlyLeavePoint;
  final double permissionPoint;
  final double sickPoint;

  // --- POIN POSITIF (REWARD & STREAK KEGIATAN YANG FLEKSIBEL) ---
  final bool enableRewardPoints;
  final double onTimePresentRewardPoint;
  final bool enableStreakReward;
  final String streakPeriodMode; // 'monthly' | 'custom_sessions'
  final int streakTargetSessions;
  final double streakRewardPoint;
  final bool freezeStreakOnMenstruationAndDispensation;

  const CustomAttendancePointConfig({
    this.enablePoints = true,
    this.absentPoint = 10.0,
    this.exemptIfAbsentFullDayInDaily = true,
    this.absentFullDayCustomPoint = 0.0,
    this.latePoint = 2.0,
    this.earlyLeavePoint = 3.0,
    this.permissionPoint = 0.0,
    this.sickPoint = 0.0,
    this.enableRewardPoints = true,
    this.onTimePresentRewardPoint = 0.0,
    this.enableStreakReward = true,
    this.streakPeriodMode = 'monthly',
    this.streakTargetSessions = 15,
    this.streakRewardPoint = 15.0,
    this.freezeStreakOnMenstruationAndDispensation = true,
  });

  factory CustomAttendancePointConfig.fromMap(Map<String, dynamic>? map) {
    if (map == null) return const CustomAttendancePointConfig();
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

    return CustomAttendancePointConfig(
      enablePoints: map['enable_points'] ?? true,
      absentPoint: parseDouble(map['absent_point'], 10.0),
      exemptIfAbsentFullDayInDaily: map['exempt_if_absent_full_day_in_daily'] ?? true,
      absentFullDayCustomPoint: parseDouble(
        map['absent_full_day_custom_point'],
        0.0,
      ),
      latePoint: parseDouble(map['late_point'], 2.0),
      earlyLeavePoint: parseDouble(map['early_leave_point'], 3.0),
      permissionPoint: parseDouble(map['permission_point'], 0.0),
      sickPoint: parseDouble(map['sick_point'], 0.0),
      enableRewardPoints: map['enable_reward_points'] ?? true,
      onTimePresentRewardPoint: parseDouble(
        map['on_time_present_reward_point'],
        0.0,
      ),
      enableStreakReward: map['enable_streak_reward'] ?? true,
      streakPeriodMode: map['streak_period_mode']?.toString() ?? 'monthly',
      streakTargetSessions: parseInt(
        map['streak_target_sessions'],
        15,
      ).clamp(1, 365),
      streakRewardPoint: parseDouble(map['streak_reward_point'], 15.0),
      freezeStreakOnMenstruationAndDispensation: map['freeze_streak_on_menstruation_and_dispensation'] ?? true,
    );
  }

  Map<String, dynamic> toMap() => {
    'enable_points': enablePoints,
    'absent_point': absentPoint,
    'exempt_if_absent_full_day_in_daily': exemptIfAbsentFullDayInDaily,
    'absent_full_day_custom_point': absentFullDayCustomPoint,
    'late_point': latePoint,
    'early_leave_point': earlyLeavePoint,
    'permission_point': permissionPoint,
    'sick_point': sickPoint,
    'enable_reward_points': enableRewardPoints,
    'on_time_present_reward_point': onTimePresentRewardPoint,
    'enable_streak_reward': enableStreakReward,
    'streak_period_mode': streakPeriodMode,
    'streak_target_sessions': streakTargetSessions,
    'streak_reward_point': streakRewardPoint,
    'freeze_streak_on_menstruation_and_dispensation': freezeStreakOnMenstruationAndDispensation,
  };

  CustomAttendancePointConfig copyWith({
    bool? enablePoints,
    double? absentPoint,
    bool? exemptIfAbsentFullDayInDaily,
    double? absentFullDayCustomPoint,
    double? latePoint,
    double? earlyLeavePoint,
    double? permissionPoint,
    double? sickPoint,
    bool? enableRewardPoints,
    double? onTimePresentRewardPoint,
    bool? enableStreakReward,
    String? streakPeriodMode,
    int? streakTargetSessions,
    double? streakRewardPoint,
    bool? freezeStreakOnMenstruationAndDispensation,
  }) {
    return CustomAttendancePointConfig(
      enablePoints: enablePoints ?? this.enablePoints,
      absentPoint: absentPoint ?? this.absentPoint,
      exemptIfAbsentFullDayInDaily: exemptIfAbsentFullDayInDaily ?? this.exemptIfAbsentFullDayInDaily,
      absentFullDayCustomPoint: absentFullDayCustomPoint ?? this.absentFullDayCustomPoint,
      latePoint: latePoint ?? this.latePoint,
      earlyLeavePoint: earlyLeavePoint ?? this.earlyLeavePoint,
      permissionPoint: permissionPoint ?? this.permissionPoint,
      sickPoint: sickPoint ?? this.sickPoint,
      enableRewardPoints: enableRewardPoints ?? this.enableRewardPoints,
      onTimePresentRewardPoint: onTimePresentRewardPoint ?? this.onTimePresentRewardPoint,
      enableStreakReward: enableStreakReward ?? this.enableStreakReward,
      streakPeriodMode: streakPeriodMode ?? this.streakPeriodMode,
      streakTargetSessions: streakTargetSessions ?? this.streakTargetSessions,
      streakRewardPoint: streakRewardPoint ?? this.streakRewardPoint,
      freezeStreakOnMenstruationAndDispensation: freezeStreakOnMenstruationAndDispensation ?? this.freezeStreakOnMenstruationAndDispensation,
    );
  }

  /// Menghitung poin kegiatan berdasarkan `finalStatus` di kegiatan dan `dailyPresenceState` di sekolah.
  ({
    double points,
    StudentPointDirection direction,
    StudentPointSubType subType,
    String behaviorType,
    String reasonSummary,
  })
  calculateCustomPoints({
    required String finalStatus,
    required String dailyPresenceState,
    required String sessionTitle,
  }) {
    String behaviorType = 'present';
    StudentPointSubType resolvedSubType = StudentPointSubType.other;

    if (finalStatus == 'skipping_activity') {
      behaviorType = 'skipping_activity';
      resolvedSubType = StudentPointSubType.activitySkipped;
    } else if (finalStatus == 'absent_from_school') {
      behaviorType = 'absent_from_school';
      resolvedSubType = StudentPointSubType.activityAbsentFromSchool;
    } else if (finalStatus == 'permission' || finalStatus == 'sick' || dailyPresenceState == 'excused_full_day') {
      behaviorType = 'excused';
      resolvedSubType = StudentPointSubType.other;
    } else if (finalStatus == 'absent') {
      if (dailyPresenceState == 'absent_full_day') {
        behaviorType = 'absent_from_school';
        resolvedSubType = StudentPointSubType.activityAbsentFromSchool;
      } else {
        behaviorType = 'skipping_activity';
        resolvedSubType = StudentPointSubType.activitySkipped;
      }
    } else if (finalStatus == 'late' || finalStatus == 'late_and_early') {
      behaviorType = finalStatus;
      resolvedSubType = StudentPointSubType.activityLate;
    } else if (finalStatus == 'early') {
      behaviorType = 'early';
      resolvedSubType = StudentPointSubType.activityEarlyLeave;
    }

    if (!enablePoints) {
      return (
        points: 0.0,
        direction: StudentPointDirection.negative,
        subType: resolvedSubType,
        behaviorType: behaviorType,
        reasonSummary: '',
      );
    }

    if (behaviorType == 'excused') {
      final double p = finalStatus == 'sick' ? sickPoint : permissionPoint;
      return (
        points: double.parse(p.toStringAsFixed(2)),
        direction: StudentPointDirection.negative,
        subType: StudentPointSubType.other,
        behaviorType: 'excused',
        reasonSummary: p > 0 ? '${AppHelper.translate(finalStatus)} ($sessionTitle: -${p.toStringAsFixed(1)} ${AppHelper.translate("points_short")})' : '',
      );
    }

    if (behaviorType == 'skipping_activity') {
      return (
        points: double.parse(absentPoint.toStringAsFixed(2)),
        direction: StudentPointDirection.negative,
        subType: StudentPointSubType.activitySkipped,
        behaviorType: 'skipping_activity',
        reasonSummary: '${AppHelper.translate("skipping_activity_while_at_school")} ($sessionTitle: -${absentPoint.toStringAsFixed(1)} ${AppHelper.translate("points_short")})',
      );
    }

    if (behaviorType == 'absent_from_school') {
      if (exemptIfAbsentFullDayInDaily) {
        return (
          points: 0.0,
          direction: StudentPointDirection.negative,
          subType: StudentPointSubType.activityAbsentFromSchool,
          behaviorType: 'absent_from_school',
          reasonSummary: AppHelper.translate(
            'exempted_event_point_due_to_full_day_absent',
          ),
        );
      } else {
        final double pts = absentFullDayCustomPoint > 0 ? absentFullDayCustomPoint : absentPoint;
        return (
          points: double.parse(pts.toStringAsFixed(2)),
          direction: StudentPointDirection.negative,
          subType: StudentPointSubType.activityAbsentFromSchool,
          behaviorType: 'absent_from_school',
          reasonSummary: '${AppHelper.translate("absent_from_school_and_activity")} ($sessionTitle: -${pts.toStringAsFixed(1)} ${AppHelper.translate("points_short")})',
        );
      }
    }

    if (finalStatus == 'late') {
      return (
        points: double.parse(latePoint.toStringAsFixed(2)),
        direction: StudentPointDirection.negative,
        subType: StudentPointSubType.activityLate,
        behaviorType: 'late',
        reasonSummary: latePoint > 0 ? '${AppHelper.translate("late")} $sessionTitle (-${latePoint.toStringAsFixed(1)} ${AppHelper.translate("points_short")})' : '',
      );
    }

    if (finalStatus == 'early') {
      return (
        points: double.parse(earlyLeavePoint.toStringAsFixed(2)),
        direction: StudentPointDirection.negative,
        subType: StudentPointSubType.activityEarlyLeave,
        behaviorType: 'early',
        reasonSummary: earlyLeavePoint > 0 ? '${AppHelper.translate("early")} $sessionTitle (-${earlyLeavePoint.toStringAsFixed(1)} ${AppHelper.translate("points_short")})' : '',
      );
    }

    if (finalStatus == 'late_and_early') {
      final double pts = latePoint + earlyLeavePoint;
      return (
        points: double.parse(pts.toStringAsFixed(2)),
        direction: StudentPointDirection.negative,
        subType: StudentPointSubType.activityLate,
        behaviorType: 'late_and_early',
        reasonSummary: pts > 0 ? '${AppHelper.translate("late_and_early")} $sessionTitle (-${pts.toStringAsFixed(1)} ${AppHelper.translate("points_short")})' : '',
      );
    }

    if (enableRewardPoints && onTimePresentRewardPoint > 0 && finalStatus == 'present') {
      return (
        points: double.parse(onTimePresentRewardPoint.toStringAsFixed(2)),
        direction: StudentPointDirection.positive,
        subType: StudentPointSubType.activityOnTimeReward,
        behaviorType: 'reward_on_time',
        reasonSummary: '${AppHelper.translate("on_time_activity_reward_label")} $sessionTitle (+${onTimePresentRewardPoint.toStringAsFixed(1)} ${AppHelper.translate("points_short")})',
      );
    }

    return (
      points: 0.0,
      direction: StudentPointDirection.negative,
      subType: StudentPointSubType.other,
      behaviorType: 'present',
      reasonSummary: '',
    );
  }
}

/// Representasi item petugas khusus kegiatan Custom Attendance
class CustomAttendanceOfficerModel {
  final String userId;
  final String name;
  final String role;
  final String level;
  final String? className;

  const CustomAttendanceOfficerModel({
    required this.userId,
    required this.name,
    this.role = 'teacher',
    this.level = CustomAttendanceSessionModel.officerLevelScanOnly,
    this.className,
  });

  bool get isStudent => role.trim().toLowerCase() == 'student' || role.trim().toLowerCase() == 'siswa';
  bool get canRecap => level.trim().toLowerCase() == CustomAttendanceSessionModel.officerLevelScanAndRecap;

  Map<String, dynamic> toMap() => {
    'user_id': userId,
    'name': name,
    'role': role,
    'level': level,
    if (className != null && className!.isNotEmpty) 'class_name': className,
  };

  factory CustomAttendanceOfficerModel.fromMap(Map<String, dynamic> map) {
    return CustomAttendanceOfficerModel(
      userId: map['user_id']?.toString().trim() ?? '',
      name: map['name']?.toString() ?? 'Unknown Officer',
      role: map['role']?.toString() ?? 'teacher',
      level: CustomAttendanceSessionModel.normalizeOfficerLevel(map['level']?.toString()),
      className: map['class_name']?.toString(),
    );
  }
}

class CustomAttendanceSessionModel {
  static const String officerLevelScanOnly = 'scan_only';
  static const String officerLevelScanAndRecap = 'scan_and_recap';

  final String id;
  final String title;
  final String description;
  final String category;
  final String scheduleType;
  final Timestamp date;
  final Timestamp? endDate;
  final String startTime;
  final String endTime;
  final bool isRecurring;
  final List<String> recurringDays;
  final String scanMethod;
  final bool requireCheckOut;
  final String targetParticipants;
  final List<String>? targetGroupIds;
  final List<String> assignedOfficerIds;
  final List<String> assignedOfficerNames;
  final Map<String, String> assignedOfficerLevels;
  final Map<String, String> assignedOfficerRoles;
  final Map<String, String> assignedOfficerClasses;
  final bool allowOfficerStatusOverride;
  final bool enableCustomPermission;
  final bool enableMenstruationPermit;
  final bool syncInstitutionPermission;
  final int defaultMenstruationDays;
  final CustomAttendancePointConfig pointConfig;
  final bool enableFacial;
  final List<String> facialEnabledClassIds;
  final int totalExpected;
  final int presentCount;
  final bool isClosed;
  final int? checkInEarlyTolerance;
  final int? checkInLateTolerance;
  final int? checkOutEarlyTolerance;
  final int? checkOutLateTolerance;
  final Timestamp? createdAt;
  final Timestamp? updatedAt;

  CustomAttendanceSessionModel({
    required this.id,
    required this.title,
    this.description = '',
    this.category = 'event',
    String? scheduleType,
    required this.date,
    this.endDate,
    required this.startTime,
    required this.endTime,
    this.isRecurring = false,
    this.recurringDays = const [
      'monday',
      'tuesday',
      'wednesday',
      'thursday',
      'friday',
    ],
    this.scanMethod = 'both',
    this.requireCheckOut = false,
    required this.targetParticipants,
    this.targetGroupIds,
    this.assignedOfficerIds = const [],
    this.assignedOfficerNames = const [],
    this.assignedOfficerLevels = const {},
    this.assignedOfficerRoles = const {},
    this.assignedOfficerClasses = const {},
    this.allowOfficerStatusOverride = true,
    this.enableCustomPermission = true,
    bool? enableMenstruationPermit,
    this.syncInstitutionPermission = true,
    this.defaultMenstruationDays = 7,
    this.pointConfig = const CustomAttendancePointConfig(),
    this.enableFacial = false,
    this.facialEnabledClassIds = const [],
    this.totalExpected = 0,
    this.presentCount = 0,
    this.isClosed = false,
    this.checkInEarlyTolerance,
    this.checkInLateTolerance,
    this.checkOutEarlyTolerance,
    this.checkOutLateTolerance,
    this.createdAt,
    this.updatedAt,
  }) : scheduleType = scheduleType ?? (isRecurring ? 'recurring' : (endDate != null ? 'date_range' : 'single')),
       enableMenstruationPermit = enableMenstruationPermit ?? (category == 'prayer');

  static String normalizeOfficerLevel(String? rawLevel, {bool fallbackCanRecap = true}) {
    final clean = (rawLevel ?? '').trim().toLowerCase();
    if (clean == officerLevelScanOnly || clean == 'scan' || clean == 'absen_only') {
      return officerLevelScanOnly;
    }
    if (clean == officerLevelScanAndRecap || clean == 'recap' || clean == 'all' || clean == 'full') {
      return officerLevelScanAndRecap;
    }
    return fallbackCanRecap ? officerLevelScanAndRecap : officerLevelScanOnly;
  }

  factory CustomAttendanceSessionModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};

    final rawRecurringDays = data['recurring_days'];
    final List<String> parsedRecurringDays = rawRecurringDays is List ? rawRecurringDays.map((e) => e.toString().toLowerCase()).toList() : const ['monday', 'tuesday', 'wednesday', 'thursday', 'friday'];

    final bool parsedIsRecurring = data['is_recurring'] ?? (data['schedule_type'] == 'recurring');
    final Timestamp? parsedEndDate = data['end_date'] is Timestamp ? data['end_date'] as Timestamp : null;
    final String parsedScheduleType = data['schedule_type']?.toString() ?? (parsedIsRecurring ? 'recurring' : (parsedEndDate != null ? 'date_range' : 'single'));
    final String parsedCategory = data['category']?.toString() ?? 'event';

    final int parsedMenstruationDays = data['default_menstruation_days'] is int ? data['default_menstruation_days'] as int : (int.tryParse(data['default_menstruation_days']?.toString() ?? '') ?? 7);

    final bool legacyAllowOverride = data['allow_officer_status_override'] ?? true;
    final List<String> parsedOfficerIds = (data['assigned_officer_ids'] as List?)?.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toList() ?? const [];
    final List<String> parsedOfficerNames = (data['assigned_officer_names'] as List?)?.map((e) => e.toString()).toList() ?? const [];

    final Map<String, String> parsedLevels = {};
    if (data['assigned_officer_levels'] is Map) {
      (data['assigned_officer_levels'] as Map).forEach((k, v) {
        final uid = k.toString().trim();
        if (uid.isNotEmpty) {
          parsedLevels[uid] = normalizeOfficerLevel(
            v?.toString(),
            fallbackCanRecap: legacyAllowOverride,
          );
        }
      });
    } else if (data['recap_officer_ids'] is List) {
      final recapSet = (data['recap_officer_ids'] as List).map((e) => e.toString().trim()).toSet();
      for (final uid in parsedOfficerIds) {
        parsedLevels[uid] = recapSet.contains(uid) ? officerLevelScanAndRecap : officerLevelScanOnly;
      }
    }

    for (final uid in parsedOfficerIds) {
      parsedLevels.putIfAbsent(
        uid,
        () => legacyAllowOverride ? officerLevelScanAndRecap : officerLevelScanOnly,
      );
    }

    final Map<String, String> parsedRoles = {};
    if (data['assigned_officer_roles'] is Map) {
      (data['assigned_officer_roles'] as Map).forEach((k, v) {
        final uid = k.toString().trim();
        if (uid.isNotEmpty && v != null) {
          parsedRoles[uid] = v.toString().trim().toLowerCase();
        }
      });
    }

    final Map<String, String> parsedClasses = {};
    if (data['assigned_officer_classes'] is Map) {
      (data['assigned_officer_classes'] as Map).forEach((k, v) {
        final uid = k.toString().trim();
        if (uid.isNotEmpty && v != null && v.toString().trim().isNotEmpty) {
          parsedClasses[uid] = v.toString().trim();
        }
      });
    }

    final rawPointMap = data['point_config'] is Map ? Map<String, dynamic>.from(data['point_config'] as Map) : null;

    return CustomAttendanceSessionModel(
      id: doc.id,
      title: data['title'] ?? 'Unknown Event',
      description: data['description'] ?? '',
      category: parsedCategory,
      scheduleType: parsedScheduleType,
      date: data['date'] ?? Timestamp.now(),
      endDate: parsedEndDate,
      startTime: data['start_time'] ?? '00:00',
      endTime: data['end_time'] ?? '23:59',
      isRecurring: parsedIsRecurring || parsedScheduleType == 'recurring',
      recurringDays: parsedRecurringDays,
      scanMethod: data['scan_method'] ?? 'both',
      requireCheckOut: data['require_check_out'] ?? false,
      targetParticipants: data['target_participants'] ?? 'all',
      targetGroupIds: (data['target_group_ids'] as List?)?.map((e) => e.toString()).toList(),
      assignedOfficerIds: parsedOfficerIds,
      assignedOfficerNames: parsedOfficerNames,
      assignedOfficerLevels: parsedLevels,
      assignedOfficerRoles: parsedRoles,
      assignedOfficerClasses: parsedClasses,
      allowOfficerStatusOverride: legacyAllowOverride,
      enableCustomPermission: data['enable_custom_permission'] ?? true,
      enableMenstruationPermit: data['enable_menstruation_permit'] ?? (parsedCategory == 'prayer'),
      syncInstitutionPermission: data['sync_institution_permission'] ?? true,
      defaultMenstruationDays: parsedMenstruationDays.clamp(1, 30),
      pointConfig: CustomAttendancePointConfig.fromMap(rawPointMap),
      enableFacial: data['enable_facial'] ?? false,
      facialEnabledClassIds: (data['facial_enabled_class_ids'] as List?)?.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toList() ?? const [],
      totalExpected: data['total_expected'] ?? 0,
      presentCount: data['present_count'] ?? 0,
      isClosed: data['is_closed'] ?? false,
      checkInEarlyTolerance: data['check_in_early_tolerance'],
      checkInLateTolerance: data['check_in_late_tolerance'],
      checkOutEarlyTolerance: data['check_out_early_tolerance'],
      checkOutLateTolerance: data['check_out_late_tolerance'],
      createdAt: data['created_at'],
      updatedAt: data['updated_at'],
    );
  }

  Map<String, dynamic> toFirestore({bool exceptNull = false}) {
    final cleanIds = normalizedAssignedOfficerIds;
    final cleanLevels = <String, String>{};
    final cleanRoles = <String, String>{};
    final cleanClasses = <String, String>{};
    final recapIds = <String>[];

    for (final uid in cleanIds) {
      final lvl = getOfficerLevel(uid);
      cleanLevels[uid] = lvl;
      if (lvl == officerLevelScanAndRecap) {
        recapIds.add(uid);
      }
      if (assignedOfficerRoles.containsKey(uid)) {
        cleanRoles[uid] = assignedOfficerRoles[uid]!;
      }
      if (assignedOfficerClasses.containsKey(uid) && assignedOfficerClasses[uid]!.isNotEmpty) {
        cleanClasses[uid] = assignedOfficerClasses[uid]!;
      }
    }

    final map = <String, dynamic>{
      'title': title,
      'description': description,
      'category': category,
      'schedule_type': normalizedScheduleType,
      'date': date,
      'end_date': isDateRange ? endDate : null,
      'start_time': startTime,
      'end_time': endTime,
      'is_recurring': isRecurring,
      'recurring_days': recurringDays,
      'scan_method': scanMethod,
      'require_check_out': requireCheckOut,
      'target_participants': targetParticipants,
      'target_group_ids': targetGroupIds,
      'assigned_officer_ids': cleanIds,
      'assigned_officer_names': assignedOfficerNames,
      'assigned_officer_levels': cleanLevels,
      'assigned_officer_roles': cleanRoles,
      'assigned_officer_classes': cleanClasses,
      'recap_officer_ids': recapIds,
      'allow_officer_status_override': allowOfficerStatusOverride,
      'enable_custom_permission': enableCustomPermission,
      'enable_menstruation_permit': enableMenstruationPermit,
      'sync_institution_permission': syncInstitutionPermission,
      'default_menstruation_days': defaultMenstruationDays,
      'point_config': pointConfig.toMap(),
      'enable_facial': enableFacial,
      'facial_enabled_class_ids': normalizedFacialEnabledClassIds,
      'total_expected': totalExpected,
      'present_count': presentCount,
      'is_closed': isClosed,
      'check_in_early_tolerance': checkInEarlyTolerance,
      'check_in_late_tolerance': checkInLateTolerance,
      'check_out_early_tolerance': checkOutEarlyTolerance,
      'check_out_late_tolerance': checkOutLateTolerance,
      'created_at': createdAt,
      'updated_at': updatedAt,
    };
    if (exceptNull) map.removeWhere((_, v) => v == null);
    return map;
  }

  String get normalizedScheduleType {
    if (isRecurring || scheduleType == 'recurring') return 'recurring';
    if (endDate != null && (scheduleType == 'date_range' || !isSameDay(date.toDate(), endDate!.toDate()))) {
      return 'date_range';
    }
    return 'single';
  }

  static bool isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  bool get isSingleDate => normalizedScheduleType == 'single';
  bool get isDateRange => normalizedScheduleType == 'date_range';
  bool get usesDateSubcollection => isRecurring || isDateRange;
  bool get allowsStudentScan => scanMethod == 'both' || scanMethod == 'student_scan';
  bool get allowsTeacherScan => scanMethod == 'both' || scanMethod == 'teacher_scan';

  List<String> get normalizedAssignedOfficerIds => assignedOfficerIds.map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
  List<String> get recapOfficerIds => normalizedAssignedOfficerIds.where((uid) => getOfficerLevel(uid) == officerLevelScanAndRecap).toList();
  List<String> get scanOnlyOfficerIds => normalizedAssignedOfficerIds.where((uid) => getOfficerLevel(uid) == officerLevelScanOnly).toList();

  List<CustomAttendanceOfficerModel> get officerItems {
    final ids = normalizedAssignedOfficerIds;
    final List<CustomAttendanceOfficerModel> items = [];
    for (int i = 0; i < ids.length; i++) {
      final uid = ids[i];
      final name = i < assignedOfficerNames.length ? assignedOfficerNames[i] : AppHelper.translate('officer');
      items.add(
        CustomAttendanceOfficerModel(
          userId: uid,
          name: name,
          role: getOfficerRole(uid),
          level: getOfficerLevel(uid),
          className: assignedOfficerClasses[uid],
        ),
      );
    }
    return items;
  }

  List<String> get normalizedFacialEnabledClassIds => facialEnabledClassIds.map((e) => e.trim()).where((e) => e.isNotEmpty).toList();

  bool requiresFacialForClass(String? classId) {
    if (!enableFacial) return false;
    final cleanIds = normalizedFacialEnabledClassIds;
    if (cleanIds.isEmpty) return true;
    if (classId == null || classId.trim().isEmpty) return false;
    return cleanIds.contains(classId.trim());
  }

  bool requiresFacialForClasses(Iterable<String> classIds) {
    if (!enableFacial) return false;
    final cleanIds = normalizedFacialEnabledClassIds;
    if (cleanIds.isEmpty) return true;
    return classIds.any((id) => cleanIds.contains(id.trim()));
  }

  static bool isAdminOrPrincipalRole(String? role) {
    final r = (role ?? '').trim().toLowerCase();
    return r == 'admin' || r == 'superadmin' || r == 'super_admin' || r == 'principal' || r == 'kepala_sekolah' || r == 'headmaster';
  }

  static bool isTeacherOrStaffRole(String? role) {
    final r = (role ?? '').trim().toLowerCase();
    return r == 'teacher' || r == 'guru' || r == 'staff' || r == 'staf' || r == 'employee' || r == 'pegawai' || r == 'operator';
  }

  bool isAssignedOfficer(String? userId) {
    if (userId == null || userId.trim().isEmpty) return false;
    return normalizedAssignedOfficerIds.contains(userId.trim());
  }

  String getOfficerLevel(String? userId) {
    if (userId == null || userId.trim().isEmpty) return officerLevelScanOnly;
    final uid = userId.trim();
    if (assignedOfficerLevels.containsKey(uid)) {
      return normalizeOfficerLevel(
        assignedOfficerLevels[uid],
        fallbackCanRecap: allowOfficerStatusOverride,
      );
    }
    return allowOfficerStatusOverride ? officerLevelScanAndRecap : officerLevelScanOnly;
  }

  String getOfficerRole(String? userId) {
    if (userId == null || userId.trim().isEmpty) return 'teacher';
    return assignedOfficerRoles[userId.trim()] ?? 'teacher';
  }

  bool canOfficerRecap(String? userId) {
    if (!isAssignedOfficer(userId)) return false;
    return getOfficerLevel(userId) == officerLevelScanAndRecap;
  }

  bool canUserActAsOfficer(String? userId, String? role) {
    if (isAdminOrPrincipalRole(role)) return true;
    return isAssignedOfficer(userId);
  }

  bool canUserOverrideOrRecap(String? userId, String? role) {
    if (isAdminOrPrincipalRole(role)) return true;
    return canOfficerRecap(userId);
  }

  bool isActiveOnDate(DateTime checkDate) {
    if (isClosed) return false;

    final checkOnly = DateTime(checkDate.year, checkDate.month, checkDate.day);

    if (isRecurring) {
      const weekdayNames = [
        'monday',
        'tuesday',
        'wednesday',
        'thursday',
        'friday',
        'saturday',
        'sunday',
      ];
      final dayName = weekdayNames[checkOnly.weekday - 1];
      return recurringDays.contains(dayName);
    } else if (isDateRange && endDate != null) {
      final d = date.toDate();
      final ed = endDate!.toDate();
      final startOnly = DateTime(d.year, d.month, d.day);
      final endOnly = DateTime(ed.year, ed.month, ed.day);
      return !checkOnly.isBefore(startOnly) && !checkOnly.isAfter(endOnly);
    } else {
      final d = date.toDate();
      return d.year == checkOnly.year && d.month == checkOnly.month && d.day == checkOnly.day;
    }
  }

  String get scheduleTypeBadgeLabel {
    switch (normalizedScheduleType) {
      case 'recurring':
        return AppHelper.translate('recurring_short');
      case 'date_range':
        return AppHelper.translate('date_range');
      default:
        return AppHelper.translate('one_time_date');
    }
  }

  String get formattedScheduleLabel {
    if (isRecurring) {
      return '${AppHelper.translate("recurring_schedule")} (${recurringDays.length} ${AppHelper.translate("days_label")})';
    }
    if (isDateRange && endDate != null) {
      final fmt = DateFormat('dd MMM yyyy');
      return '${fmt.format(date.toDate())} - ${fmt.format(endDate!.toDate())}';
    }
    return DateFormat('EEE, dd MMM yyyy').format(date.toDate());
  }

  CollectionReference getRecordsCollection(
    FirestoreReferences dbRefs,
    String dateStrDdMmYyyy,
  ) {
    if (usesDateSubcollection) {
      return dbRefs.customAttendancesRef.doc(id).collection('daily_records').doc(dateStrDdMmYyyy).collection('records');
    }
    return dbRefs.customAttendanceRecordsRef(sessionId: id);
  }

  CollectionReference getRecapsCollection(
    FirestoreReferences dbRefs,
    String dateStrDdMmYyyy,
  ) {
    return dbRefs.customAttendancesRef.doc(id).collection('daily_records').doc(dateStrDdMmYyyy).collection('recaps');
  }

  CollectionReference getPermissionsCollection(FirestoreReferences dbRefs) {
    return dbRefs.customAttendancePermissionsRef(sessionId: id);
  }
}
