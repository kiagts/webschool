import 'package:cloud_firestore/cloud_firestore.dart';

class CompetitionStageModel {
  final String? id;
  final String? competitionId;
  final int? stageOrder;
  final String? title;
  final String? description;
  final String? imageUrl;
  final String? referenceId;
  final String? passingCriteriaType;
  final int? passingQuota;
  final double? minimumScore;
  final Timestamp? startDate;
  final Timestamp? endDate;

  // Entry Rules
  final bool? requirePreviousStage;
  final String? prerequisiteStageId;

  // Exam Settings
  final int? numberOfQuestion;
  final List<String>? questionIds;

  // Proctoring Security
  final bool? disableScreenshot;
  final bool? enableSuspiciousActivity;
  final int? suspiciousTolerance;
  final bool? enableAiObjectDetection;
  final int? aiObjectTolerance;

  // ==========================================
  // KONFIGURASI TIM / REGU
  // ==========================================
  final bool? isTeamBased;
  final int? teamSize;
  final String? teamScoringMethod; // 'sum', 'average', 'highest'
  final String? teamAssignmentMethod; // 🔹 BARU: 'auto', 'self_select', 'admin_assigned'

  // ==========================================
  // MATCHMAKING & ARENA TANDING (ROOM)
  // ==========================================
  final bool? isMultiplayer;
  final bool? isBattleRoyale;
  final int? roomCapacity;
  final int? numberOfRooms;
  final String? roomAssignmentMethod; // 'auto', 'self_select', 'admin_assigned'

  CompetitionStageModel({
    this.id,
    this.competitionId,
    this.stageOrder,
    this.title,
    this.description,
    this.imageUrl,
    this.referenceId,
    this.passingCriteriaType = 'global_score',
    this.passingQuota,
    this.minimumScore,
    this.startDate,
    this.endDate,
    this.requirePreviousStage = true,
    this.prerequisiteStageId,
    this.numberOfQuestion,
    this.questionIds,
    this.disableScreenshot = false,
    this.enableSuspiciousActivity = false,
    this.suspiciousTolerance,
    this.enableAiObjectDetection = false,
    this.aiObjectTolerance,
    this.isTeamBased = false,
    this.teamSize,
    this.teamScoringMethod,
    this.teamAssignmentMethod = 'auto', // 🔹 Default
    this.isMultiplayer = false,
    this.isBattleRoyale = false,
    this.roomCapacity,
    this.numberOfRooms,
    this.roomAssignmentMethod = 'auto',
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
      passingCriteriaType: data['passing_criteria_type'] as String? ?? 'global_score',
      passingQuota: data['passing_quota'] as int?,
      minimumScore: (data['minimum_score'] as num?)?.toDouble(),
      startDate: safeTimestamp(data['start_date']),
      endDate: safeTimestamp(data['end_date']),
      requirePreviousStage: data['require_previous_stage'] as bool? ?? true,
      prerequisiteStageId: data['prerequisite_stage_id'] as String?,
      numberOfQuestion: data['number_of_question'] as int?,
      questionIds: (data['question_ids'] as List?)?.map((e) => e.toString()).toList(),
      disableScreenshot: data['disable_screenshot'] as bool? ?? false,
      enableSuspiciousActivity: data['enable_suspicious_activity'] as bool? ?? false,
      suspiciousTolerance: data['suspicious_tolerance'] as int?,
      enableAiObjectDetection: data['enable_ai_object_detection'] as bool? ?? false,
      aiObjectTolerance: data['ai_object_tolerance'] as int?,
      isTeamBased: data['is_team_based'] as bool? ?? false,
      teamSize: data['team_size'] as int?,
      teamScoringMethod: data['team_scoring_method'] as String?,
      teamAssignmentMethod: data['team_assignment_method'] as String? ?? 'auto', // 🔹 Ambil dari DB
      isMultiplayer: data['is_multiplayer'] as bool? ?? false,
      isBattleRoyale: data['is_battle_royale'] as bool? ?? false,
      roomCapacity: data['room_capacity'] as int?,
      numberOfRooms: data['number_of_rooms'] as int?,
      roomAssignmentMethod: data['room_assignment_method'] as String? ?? 'auto',
    );
  }

  Map<String, dynamic> toFirestore({bool exceptNull = false}) {
    final Map<String, dynamic> map = {
      'competition_id': competitionId,
      'stage_order': stageOrder,
      'title': title,
      'description': description,
      'image_url': imageUrl,
      'reference_id': referenceId,
      'passing_criteria_type': passingCriteriaType,
      'passing_quota': passingQuota,
      'minimum_score': minimumScore,
      'start_date': startDate,
      'end_date': endDate,
      'require_previous_stage': requirePreviousStage,
      'prerequisite_stage_id': prerequisiteStageId,
      'number_of_question': numberOfQuestion,
      'question_ids': questionIds,
      'disable_screenshot': disableScreenshot,
      'enable_suspicious_activity': enableSuspiciousActivity,
      'suspicious_tolerance': suspiciousTolerance,
      'enable_ai_object_detection': enableAiObjectDetection,
      'ai_object_tolerance': aiObjectTolerance,
      'is_team_based': isTeamBased,
      'team_size': teamSize,
      'team_scoring_method': teamScoringMethod,
      'team_assignment_method': teamAssignmentMethod, // 🔹 Kirim ke DB
      'is_multiplayer': isMultiplayer,
      'is_battle_royale': isBattleRoyale,
      'room_capacity': roomCapacity,
      'number_of_rooms': numberOfRooms,
      'room_assignment_method': roomAssignmentMethod,
    };
    if (exceptNull) map.removeWhere((key, value) => value == null);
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
    String? passingCriteriaType,
    int? passingQuota,
    double? minimumScore,
    Timestamp? startDate,
    Timestamp? endDate,
    bool? requirePreviousStage,
    String? prerequisiteStageId,
    int? numberOfQuestion,
    List<String>? questionIds,
    bool? disableScreenshot,
    bool? enableSuspiciousActivity,
    int? suspiciousTolerance,
    bool? enableAiObjectDetection,
    int? aiObjectTolerance,
    bool? isTeamBased,
    int? teamSize,
    String? teamScoringMethod,
    String? teamAssignmentMethod,
    bool? isMultiplayer,
    bool? isBattleRoyale,
    int? roomCapacity,
    int? numberOfRooms,
    String? roomAssignmentMethod,
  }) {
    return CompetitionStageModel(
      id: id ?? this.id,
      competitionId: competitionId ?? this.competitionId,
      stageOrder: stageOrder ?? this.stageOrder,
      title: title ?? this.title,
      description: description ?? this.description,
      imageUrl: imageUrl ?? this.imageUrl,
      referenceId: referenceId ?? this.referenceId,
      passingCriteriaType: passingCriteriaType ?? this.passingCriteriaType,
      passingQuota: passingQuota ?? this.passingQuota,
      minimumScore: minimumScore ?? this.minimumScore,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      requirePreviousStage: requirePreviousStage ?? this.requirePreviousStage,
      prerequisiteStageId: prerequisiteStageId ?? this.prerequisiteStageId,
      numberOfQuestion: numberOfQuestion ?? this.numberOfQuestion,
      questionIds: questionIds ?? this.questionIds,
      disableScreenshot: disableScreenshot ?? this.disableScreenshot,
      enableSuspiciousActivity: enableSuspiciousActivity ?? this.enableSuspiciousActivity,
      suspiciousTolerance: suspiciousTolerance ?? this.suspiciousTolerance,
      enableAiObjectDetection: enableAiObjectDetection ?? this.enableAiObjectDetection,
      aiObjectTolerance: aiObjectTolerance ?? this.aiObjectTolerance,
      isTeamBased: isTeamBased ?? this.isTeamBased,
      teamSize: teamSize ?? this.teamSize,
      teamScoringMethod: teamScoringMethod ?? this.teamScoringMethod,
      teamAssignmentMethod: teamAssignmentMethod ?? this.teamAssignmentMethod, // 🔹 Update Object
      isMultiplayer: isMultiplayer ?? this.isMultiplayer,
      isBattleRoyale: isBattleRoyale ?? this.isBattleRoyale,
      roomCapacity: roomCapacity ?? this.roomCapacity,
      numberOfRooms: numberOfRooms ?? this.numberOfRooms,
      roomAssignmentMethod: roomAssignmentMethod ?? this.roomAssignmentMethod,
    );
  }
}
