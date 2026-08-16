import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:skulhub/utils/helpers/enum_helper.dart';

// ==========================================
// 🔹 Definisi Enum
// ==========================================
enum ParticipantStageStatus {
  pending,
  ready,
  in_progress,
  waiting,
  passed,
  failed,
  eliminated,
  not_found,
}

enum SurvivalStatus {
  alive,
  eliminated,
  winner,
}

// ==========================================
// Sub-Model: Referensi Tim Peserta (Per Stage)
// Bertindak sebagai "Foreign Key" ke collection 'teams'
// ==========================================
class ParticipantTeamModel {
  final String? stageId;
  final String? teamId; // 🔹 Merujuk langsung ke Document ID di collection 'teams'
  final String? teamName; // 🔹 Denormalisasi ringan agar UI tidak perlu fetch data tim terus-menerus

  ParticipantTeamModel({
    this.stageId,
    this.teamId,
    this.teamName,
  });

  factory ParticipantTeamModel.fromMap(Map<String, dynamic> data) {
    return ParticipantTeamModel(
      stageId: data['stage_id'] as String?,
      teamId: data['team_id'] as String?,
      teamName: data['team_name'] as String?,
    );
  }

  Map<String, dynamic> toMap() {
    final Map<String, dynamic> map = {
      'stage_id': stageId,
      'team_id': teamId,
      'team_name': teamName,
    };
    map.removeWhere((key, value) => value == null);
    return map;
  }
}

// ==========================================
// Sub-Model: Log Historis Peserta (Per Stage)
// ==========================================
class ParticipantStageLogModel {
  final String? stageId;
  final int? stageOrder;
  final String? roomId;
  final double? score;
  final int? completionTimeSeconds;
  final String? submissionUrl;
  final ParticipantStageStatus? status;
  final Timestamp? completedAt;
  final String? examSessionId;

  ParticipantStageLogModel({
    this.stageId,
    this.stageOrder,
    this.roomId,
    this.score,
    this.completionTimeSeconds,
    this.submissionUrl,
    this.status = ParticipantStageStatus.pending,
    this.completedAt,
    this.examSessionId,
  });

  factory ParticipantStageLogModel.fromMap(Map<String, dynamic> data) {
    Timestamp? safeTimestamp(dynamic value) {
      if (value is Timestamp) return value;
      if (value is int) return Timestamp.fromMillisecondsSinceEpoch(value);
      if (value is String) {
        final parsed = int.tryParse(value);
        if (parsed != null) return Timestamp.fromMillisecondsSinceEpoch(parsed);
      }
      return null;
    }

    return ParticipantStageLogModel(
      stageId: data['stage_id'] as String?,
      stageOrder: data['stage_order'] as int?,
      roomId: data['room_id'] as String?,
      score: (data['score'] as num?)?.toDouble(),
      completionTimeSeconds: data['completion_time_seconds'] as int?,
      submissionUrl: data['submission_url'] as String?,
      status: participantStageStatusEnum(data['status'] as String?) ?? ParticipantStageStatus.pending,
      completedAt: safeTimestamp(data['completed_at']),
      examSessionId: data['exam_session_id'] as String?,
    );
  }

  Map<String, dynamic> toMap() {
    final Map<String, dynamic> map = {
      'stage_id': stageId,
      'stage_order': stageOrder,
      'room_id': roomId,
      'score': score,
      'completion_time_seconds': completionTimeSeconds,
      'submission_url': submissionUrl,
      'status': participantStageStatusString(status),
      'completed_at': completedAt,
      'exam_session_id': examSessionId,
    };
    map.removeWhere((key, value) => value == null);
    return map;
  }

  ParticipantStageLogModel copyWith({
    String? stageId,
    int? stageOrder,
    String? roomId,
    double? score,
    int? completionTimeSeconds,
    String? submissionUrl,
    ParticipantStageStatus? status,
    Timestamp? completedAt,
    String? examSessionId,
  }) {
    return ParticipantStageLogModel(
      stageId: stageId ?? this.stageId,
      stageOrder: stageOrder ?? this.stageOrder,
      roomId: roomId ?? this.roomId,
      score: score ?? this.score,
      completionTimeSeconds: completionTimeSeconds ?? this.completionTimeSeconds,
      submissionUrl: submissionUrl ?? this.submissionUrl,
      status: status ?? this.status,
      completedAt: completedAt ?? this.completedAt,
      examSessionId: examSessionId ?? this.examSessionId,
    );
  }

  static ParticipantStageStatus? participantStageStatusEnum(String? value) => EnumHelper.mapStringKey(ParticipantStageStatus.values)[value];
  static String? participantStageStatusString(ParticipantStageStatus? value) => EnumHelper.mapEnumKey(ParticipantStageStatus.values)[value];
}

// ==========================================
// Main Model: Peserta Lomba
// ==========================================
class CompetitionParticipantModel {
  final String? id;
  final String? userId;

  final String? participantNumber;
  final String? name;
  final String? email;
  final String? avatarUrl;
  final String? schoolId;
  final String? schoolName;

  // 🔹 PENGELOMPOKAN TIM PER STAGE (Menyimpan daftar tim yang pernah diikuti di berbagai stage)
  final List<ParticipantTeamModel>? assignedTeams;

  final int? currentStage;
  final SurvivalStatus? survivalStatus;
  final double? accumulativeScore;
  final List<ParticipantStageLogModel>? stageLogs;

  final Timestamp? joinedAt;
  final Timestamp? eliminatedAt;

  CompetitionParticipantModel({
    this.id,
    this.userId,
    this.participantNumber,
    this.name,
    this.email,
    this.avatarUrl,
    this.schoolId,
    this.schoolName,
    this.assignedTeams,
    this.currentStage = 1,
    this.survivalStatus = SurvivalStatus.alive,
    this.accumulativeScore = 0.0,
    this.stageLogs,
    this.joinedAt,
    this.eliminatedAt,
  });

  factory CompetitionParticipantModel.fromFirestore(DocumentSnapshot document) {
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

    List<ParticipantStageLogModel> parsedLogs = [];
    if (data['stage_logs'] != null && data['stage_logs'] is List) {
      parsedLogs = (data['stage_logs'] as List).map((log) => ParticipantStageLogModel.fromMap(log as Map<String, dynamic>)).toList();
    }

    List<ParticipantTeamModel> parsedTeams = [];
    if (data['assigned_teams'] != null && data['assigned_teams'] is List) {
      parsedTeams = (data['assigned_teams'] as List).map((t) => ParticipantTeamModel.fromMap(t as Map<String, dynamic>)).toList();
    }

    return CompetitionParticipantModel(
      id: document.id,
      userId: data['user_id'] as String?,
      participantNumber: data['participant_number'] as String?,
      name: data['name'] as String?,
      email: data['email'] as String?,
      avatarUrl: data['avatar_url'] as String?,
      schoolId: data['school_id'] as String?,
      schoolName: data['school_name'] as String?,
      assignedTeams: parsedTeams,
      currentStage: data['current_stage'] as int? ?? 1,
      survivalStatus: survivalStatusEnum(data['survival_status'] as String?) ?? SurvivalStatus.alive,
      accumulativeScore: (data['accumulative_score'] as num?)?.toDouble() ?? 0.0,
      stageLogs: parsedLogs,
      joinedAt: safeTimestamp(data['joined_at']),
      eliminatedAt: safeTimestamp(data['eliminated_at']),
    );
  }

  Map<String, dynamic> toFirestore() {
    final Map<String, dynamic> jsonMap = {
      'user_id': userId,
      'participant_number': participantNumber,
      'name': name,
      'email': email,
      'avatar_url': avatarUrl,
      'school_id': schoolId,
      'school_name': schoolName,
      'assigned_teams': assignedTeams?.map((t) => t.toMap()).toList(),
      'current_stage': currentStage,
      'survival_status': survivalStatusString(survivalStatus),
      'accumulative_score': accumulativeScore,
      'stage_logs': stageLogs?.map((log) => log.toMap()).toList(),
      'joined_at': joinedAt ?? FieldValue.serverTimestamp(),
      'eliminated_at': eliminatedAt,
    };
    jsonMap.removeWhere((key, value) => value == null);
    return jsonMap;
  }

  CompetitionParticipantModel copyWith({
    String? id,
    String? userId,
    String? participantNumber,
    String? name,
    String? email,
    String? avatarUrl,
    String? schoolId,
    String? schoolName,
    List<ParticipantTeamModel>? assignedTeams,
    int? currentStage,
    SurvivalStatus? survivalStatus,
    double? accumulativeScore,
    List<ParticipantStageLogModel>? stageLogs,
    Timestamp? joinedAt,
    Timestamp? eliminatedAt,
  }) {
    return CompetitionParticipantModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      participantNumber: participantNumber ?? this.participantNumber,
      name: name ?? this.name,
      email: email ?? this.email,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      schoolId: schoolId ?? this.schoolId,
      schoolName: schoolName ?? this.schoolName,
      assignedTeams: assignedTeams ?? this.assignedTeams,
      currentStage: currentStage ?? this.currentStage,
      survivalStatus: survivalStatus ?? this.survivalStatus,
      accumulativeScore: accumulativeScore ?? this.accumulativeScore,
      stageLogs: stageLogs ?? this.stageLogs,
      joinedAt: joinedAt ?? this.joinedAt,
      eliminatedAt: eliminatedAt ?? this.eliminatedAt,
    );
  }

  static SurvivalStatus? survivalStatusEnum(String? value) => EnumHelper.mapStringKey(SurvivalStatus.values)[value];
  static String? survivalStatusString(SurvivalStatus? value) => EnumHelper.mapEnumKey(SurvivalStatus.values)[value];
}
