import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:skulhub/utils/helpers/enum_helper.dart';

enum StageStatus {
  pending,
  active,
  finished,
}

enum PassingCriteriaType {
  global_score,
  global_quota,
  global_quota_time_sorted,
  room_winner,
  room_quota,
  final_winner,
}

enum TeamScoringMethod {
  average,
  sum,
  highest,
}

enum TeamAssignmentMethod {
  auto,
  self_select,
  admin_assigned,
}

enum RoomAssignmentMethod {
  auto,
  self_select,
  admin_assigned,
}

class CompetitionStageModel {
  final String? id;
  final String? competitionId;
  final int? stageOrder;
  final String? title;
  final String? description;
  final String? imageUrl;
  final String? referenceId;

  final StageStatus? status;
  final PassingCriteriaType? passingCriteriaType;
  final int? passingQuota;
  final double? minimumScore;
  final Timestamp? startDate;
  final Timestamp? endDate;

  // Entry Rules
  final bool? requirePreviousStage;
  final String? prerequisiteStageId;

  // Token Ujian
  final String? startToken;
  final String? endToken;

  // Exam Settings
  final int? numberOfQuestion;
  final List<String>? questionIds;
  final int? durationMinutes;

  // Proctoring Security
  final bool? disableScreenshot;
  final bool? enableSuspiciousActivity;
  final int? suspiciousTolerance;
  final bool? enableAiObjectDetection;
  final int? aiObjectTolerance;

  // Verifikasi Wajah Awal
  final bool? needsFaceVerification;

  // 🔹 TAMBAHAN BARU: Allowed Platform
  final List<String>? supportedPlatforms;

  // ==========================================
  // KONFIGURASI TIM / REGU
  // ==========================================
  final bool? isTeamBased;
  final int? teamSize;

  final TeamScoringMethod? teamScoringMethod;
  final TeamAssignmentMethod? teamAssignmentMethod;

  // ==========================================
  // MATCHMAKING & ARENA TANDING (ROOM)
  // ==========================================
  final bool? isMultiplayer;
  final bool? isBattleRoyale;
  final int? roomCapacity;
  final int? numberOfRooms;

  final RoomAssignmentMethod? roomAssignmentMethod;

  CompetitionStageModel({
    this.id,
    this.competitionId,
    this.stageOrder,
    this.title,
    this.description,
    this.imageUrl,
    this.referenceId,
    this.status = StageStatus.pending,
    this.passingCriteriaType = PassingCriteriaType.global_score,
    this.passingQuota,
    this.minimumScore,
    this.startDate,
    this.endDate,
    this.requirePreviousStage = true,
    this.prerequisiteStageId,
    this.startToken,
    this.endToken,
    this.numberOfQuestion,
    this.questionIds,
    this.durationMinutes,
    this.disableScreenshot = false,
    this.enableSuspiciousActivity = false,
    this.suspiciousTolerance,
    this.enableAiObjectDetection = false,
    this.aiObjectTolerance,
    this.needsFaceVerification = false,
    this.supportedPlatforms = const ['web', 'android', 'ios', 'windows'], // Bawaan default
    this.isTeamBased = false,
    this.teamSize,
    this.teamScoringMethod,
    this.teamAssignmentMethod = TeamAssignmentMethod.auto,
    this.isMultiplayer = false,
    this.isBattleRoyale = false,
    this.roomCapacity,
    this.numberOfRooms,
    this.roomAssignmentMethod = RoomAssignmentMethod.auto,
  });

  factory CompetitionStageModel.fromFirestore(DocumentSnapshot document) {
    Map<String, dynamic> data = document.exists ? document.data() as Map<String, dynamic> : {};

    Timestamp? safeTimestamp(dynamic value) {
      if (value is Timestamp) return value;
      if (value is int) return Timestamp.fromMillisecondsSinceEpoch(value);
      if (value is String) {
        final parsed = int.tryParse(value);
        if (parsed != null) return Timestamp.fromMillisecondsSinceEpoch(parsed);
      }
      return null;
    }

    return CompetitionStageModel(
      id: document.id,
      competitionId: data['competition_id'] as String?,
      stageOrder: data['stage_order'] as int?,
      title: data['title'] as String?,
      description: data['description'] as String?,
      imageUrl: data['image_url'] as String?,
      referenceId: data['reference_id'] as String?,

      status: stageStatusEnum(data['status'] as String?) ?? StageStatus.pending,
      passingCriteriaType: passingCriteriaTypeEnum(data['passing_criteria_type'] as String?) ?? PassingCriteriaType.global_score,

      passingQuota: data['passing_quota'] as int?,
      minimumScore: (data['minimum_score'] as num?)?.toDouble(),
      startDate: safeTimestamp(data['start_date']),
      endDate: safeTimestamp(data['end_date']),
      requirePreviousStage: data['require_previous_stage'] as bool? ?? true,
      prerequisiteStageId: data['prerequisite_stage_id'] as String?,
      startToken: data['start_token'] as String?,
      endToken: data['end_token'] as String?,

      numberOfQuestion: data['number_of_question'] as int?,
      questionIds: (data['question_ids'] as List?)?.map((e) => e.toString()).toList(),
      durationMinutes: data['duration_minutes'] as int?,

      disableScreenshot: data['disable_screenshot'] as bool? ?? false,
      enableSuspiciousActivity: data['enable_suspicious_activity'] as bool? ?? false,
      suspiciousTolerance: data['suspicious_tolerance'] as int?,
      enableAiObjectDetection: data['enable_ai_object_detection'] as bool? ?? false,
      aiObjectTolerance: data['ai_object_tolerance'] as int?,
      needsFaceVerification: data['needs_face_verification'] as bool? ?? false,

      // 🔹 Menerapkan parsing List Platform dari Firestore
      supportedPlatforms: List<String>.from(data['supported_platforms'] ?? ['web', 'android', 'ios', 'windows']).map((e) => e.toLowerCase()).toList(),

      isTeamBased: data['is_team_based'] as bool? ?? false,
      teamSize: data['team_size'] as int?,

      teamScoringMethod: teamScoringMethodEnum(data['team_scoring_method'] as String?),
      teamAssignmentMethod: teamAssignmentMethodEnum(data['team_assignment_method'] as String?) ?? TeamAssignmentMethod.auto,

      isMultiplayer: data['is_multiplayer'] as bool? ?? false,
      isBattleRoyale: data['is_battle_royale'] as bool? ?? false,
      roomCapacity: data['room_capacity'] as int?,
      numberOfRooms: data['number_of_rooms'] as int?,

      roomAssignmentMethod: roomAssignmentMethodEnum(data['room_assignment_method'] as String?) ?? RoomAssignmentMethod.auto,
    );
  }

  Map<String, dynamic> toFirestore() {
    final Map<String, dynamic> map = {
      'competition_id': competitionId,
      'stage_order': stageOrder,
      'title': title,
      'description': description,
      'image_url': imageUrl,
      'reference_id': referenceId,

      'status': stageStatusString(status),
      'passing_criteria_type': passingCriteriaTypeString(passingCriteriaType),

      'passing_quota': passingQuota,
      'minimum_score': minimumScore,
      'start_date': startDate,
      'end_date': endDate,
      'require_previous_stage': requirePreviousStage,
      'prerequisite_stage_id': prerequisiteStageId,
      'start_token': startToken,
      'end_token': endToken,
      'number_of_question': numberOfQuestion,
      'question_ids': questionIds,
      'duration_minutes': durationMinutes,

      'disable_screenshot': disableScreenshot,
      'enable_suspicious_activity': enableSuspiciousActivity,
      'suspicious_tolerance': suspiciousTolerance,
      'enable_ai_object_detection': enableAiObjectDetection,
      'ai_object_tolerance': aiObjectTolerance,
      'needs_face_verification': needsFaceVerification,
      'supported_platforms': supportedPlatforms, // 🔹 Push ke Firestore

      'is_team_based': isTeamBased,
      'team_size': teamSize,

      'team_scoring_method': teamScoringMethodString(teamScoringMethod),
      'team_assignment_method': teamAssignmentMethodString(teamAssignmentMethod),

      'is_multiplayer': isMultiplayer,
      'is_battle_royale': isBattleRoyale,
      'room_capacity': roomCapacity,
      'number_of_rooms': numberOfRooms,

      'room_assignment_method': roomAssignmentMethodString(roomAssignmentMethod),
    };
    map.removeWhere((key, value) => value == null);
    return map;
  }

  CompetitionStageModel copyWith({
    String? id,
    String? competitionId,
    int? stageOrder,
    String? title,
    String? description,
    String? imageUrl,
    String? referenceId,
    StageStatus? status,
    PassingCriteriaType? passingCriteriaType,
    int? passingQuota,
    double? minimumScore,
    Timestamp? startDate,
    Timestamp? endDate,
    bool? requirePreviousStage,
    String? prerequisiteStageId,
    String? startToken,
    String? endToken,
    int? numberOfQuestion,
    List<String>? questionIds,
    int? durationMinutes,
    bool? disableScreenshot,
    bool? enableSuspiciousActivity,
    int? suspiciousTolerance,
    bool? enableAiObjectDetection,
    int? aiObjectTolerance,
    bool? needsFaceVerification,
    List<String>? supportedPlatforms, // 🔹 Tambahan parameter CopyWith
    bool? isTeamBased,
    int? teamSize,
    TeamScoringMethod? teamScoringMethod,
    TeamAssignmentMethod? teamAssignmentMethod,
    bool? isMultiplayer,
    bool? isBattleRoyale,
    int? roomCapacity,
    int? numberOfRooms,
    RoomAssignmentMethod? roomAssignmentMethod,
  }) {
    return CompetitionStageModel(
      id: id ?? this.id,
      competitionId: competitionId ?? this.competitionId,
      stageOrder: stageOrder ?? this.stageOrder,
      title: title ?? this.title,
      description: description ?? this.description,
      imageUrl: imageUrl ?? this.imageUrl,
      referenceId: referenceId ?? this.referenceId,
      status: status ?? this.status,
      passingCriteriaType: passingCriteriaType ?? this.passingCriteriaType,
      passingQuota: passingQuota ?? this.passingQuota,
      minimumScore: minimumScore ?? this.minimumScore,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      requirePreviousStage: requirePreviousStage ?? this.requirePreviousStage,
      prerequisiteStageId: prerequisiteStageId ?? this.prerequisiteStageId,
      startToken: startToken ?? this.startToken,
      endToken: endToken ?? this.endToken,
      numberOfQuestion: numberOfQuestion ?? this.numberOfQuestion,
      questionIds: questionIds ?? this.questionIds,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      disableScreenshot: disableScreenshot ?? this.disableScreenshot,
      enableSuspiciousActivity: enableSuspiciousActivity ?? this.enableSuspiciousActivity,
      suspiciousTolerance: suspiciousTolerance ?? this.suspiciousTolerance,
      enableAiObjectDetection: enableAiObjectDetection ?? this.enableAiObjectDetection,
      aiObjectTolerance: aiObjectTolerance ?? this.aiObjectTolerance,
      needsFaceVerification: needsFaceVerification ?? this.needsFaceVerification,
      supportedPlatforms: supportedPlatforms ?? this.supportedPlatforms, // 🔹 Set state copyWith
      isTeamBased: isTeamBased ?? this.isTeamBased,
      teamSize: teamSize ?? this.teamSize,
      teamScoringMethod: teamScoringMethod ?? this.teamScoringMethod,
      teamAssignmentMethod: teamAssignmentMethod ?? this.teamAssignmentMethod,
      isMultiplayer: isMultiplayer ?? this.isMultiplayer,
      isBattleRoyale: isBattleRoyale ?? this.isBattleRoyale,
      roomCapacity: roomCapacity ?? this.roomCapacity,
      numberOfRooms: numberOfRooms ?? this.numberOfRooms,
      roomAssignmentMethod: roomAssignmentMethod ?? this.roomAssignmentMethod,
    );
  }

  static StageStatus? stageStatusEnum(String? value) => EnumHelper.mapStringKey(StageStatus.values)[value];
  static String? stageStatusString(StageStatus? value) => EnumHelper.mapEnumKey(StageStatus.values)[value];

  static PassingCriteriaType? passingCriteriaTypeEnum(String? value) {
    if (value == 'score') return PassingCriteriaType.global_score;
    if (value == 'quota') return PassingCriteriaType.global_quota;
    return EnumHelper.mapStringKey(PassingCriteriaType.values)[value];
  }

  static String? passingCriteriaTypeString(PassingCriteriaType? value) => EnumHelper.mapEnumKey(PassingCriteriaType.values)[value];
  static TeamScoringMethod? teamScoringMethodEnum(String? value) => EnumHelper.mapStringKey(TeamScoringMethod.values)[value];
  static String? teamScoringMethodString(TeamScoringMethod? value) => EnumHelper.mapEnumKey(TeamScoringMethod.values)[value];
  static TeamAssignmentMethod? teamAssignmentMethodEnum(String? value) => EnumHelper.mapStringKey(TeamAssignmentMethod.values)[value];
  static String? teamAssignmentMethodString(TeamAssignmentMethod? value) => EnumHelper.mapEnumKey(TeamAssignmentMethod.values)[value];
  static RoomAssignmentMethod? roomAssignmentMethodEnum(String? value) => EnumHelper.mapStringKey(RoomAssignmentMethod.values)[value];
  static String? roomAssignmentMethodString(RoomAssignmentMethod? value) => EnumHelper.mapEnumKey(RoomAssignmentMethod.values)[value];
}
