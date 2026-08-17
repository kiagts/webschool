import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:skulhub/utils/helpers/enum_helper.dart';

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

class ParticipantTeamModel {
  final String? stageId;
  final String? teamId;
  final String? teamName;
  final String? teamRegistrationCode; // 🔹 DITAMBAHKAN

  ParticipantTeamModel({this.stageId, this.teamId, this.teamName, this.teamRegistrationCode});

  factory ParticipantTeamModel.fromMap(Map<String, dynamic> data) {
    return ParticipantTeamModel(
      stageId: data['stage_id'] as String?,
      teamId: data['team_id'] as String?,
      teamName: data['team_name'] as String?,
      teamRegistrationCode: data['team_registration_code'] as String?, // 🔹 DITAMBAHKAN
    );
  }

  Map<String, dynamic> toMap() {
    final Map<String, dynamic> map = {
      'stage_id': stageId,
      'team_id': teamId,
      'team_name': teamName,
      'team_registration_code': teamRegistrationCode, // 🔹 DITAMBAHKAN
    };
    map.removeWhere((key, value) => value == null);
    return map;
  }
}

class ParticipantRoomModel {
  final String? stageId;
  final String? roomId;
  final String? roomName;
  final String? roomRegistrationCode; // 🔹 DITAMBAHKAN

  ParticipantRoomModel({this.stageId, this.roomId, this.roomName, this.roomRegistrationCode});

  factory ParticipantRoomModel.fromMap(Map<String, dynamic> data) {
    return ParticipantRoomModel(
      stageId: data['stage_id'] as String?,
      roomId: data['room_id'] as String?,
      roomName: data['room_name'] as String?,
      roomRegistrationCode: data['room_registration_code'] as String?, // 🔹 DITAMBAHKAN
    );
  }

  Map<String, dynamic> toMap() {
    final Map<String, dynamic> map = {
      'stage_id': stageId,
      'room_id': roomId,
      'room_name': roomName,
      'room_registration_code': roomRegistrationCode, // 🔹 DITAMBAHKAN
    };
    map.removeWhere((key, value) => value == null);
    return map;
  }
}

class ParticipantStageLogModel {
  final String? stageId;
  final int? stageOrder;
  final double? score;
  final int? completionTimeSeconds;
  final String? submissionUrl;
  final ParticipantStageStatus? status;
  final String? note;
  final Timestamp? completedAt;
  final String? examSessionId;

  ParticipantStageLogModel({
    this.stageId,
    this.stageOrder,
    this.score,
    this.completionTimeSeconds,
    this.submissionUrl,
    this.status = ParticipantStageStatus.pending,
    this.note,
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
      score: (data['score'] as num?)?.toDouble(),
      completionTimeSeconds: data['completion_time_seconds'] as int?,
      submissionUrl: data['submission_url'] as String?,
      status: participantStageStatusEnum(data['status'] as String?) ?? ParticipantStageStatus.pending,
      note: data['note'] as String?,
      completedAt: safeTimestamp(data['completed_at']),
      examSessionId: data['exam_session_id'] as String?,
    );
  }

  Map<String, dynamic> toMap() {
    final Map<String, dynamic> map = {
      'stage_id': stageId,
      'stage_order': stageOrder,
      'score': score,
      'completion_time_seconds': completionTimeSeconds,
      'submission_url': submissionUrl,
      'status': participantStageStatusString(status),
      'note': note,
      'completed_at': completedAt,
      'exam_session_id': examSessionId,
    };
    map.removeWhere((key, value) => value == null);
    return map;
  }

  ParticipantStageLogModel copyWith({
    String? stageId,
    int? stageOrder,
    double? score,
    int? completionTimeSeconds,
    String? submissionUrl,
    ParticipantStageStatus? status,
    String? note,
    Timestamp? completedAt,
    String? examSessionId,
  }) {
    return ParticipantStageLogModel(
      stageId: stageId ?? this.stageId,
      stageOrder: stageOrder ?? this.stageOrder,
      score: score ?? this.score,
      completionTimeSeconds: completionTimeSeconds ?? this.completionTimeSeconds,
      submissionUrl: submissionUrl ?? this.submissionUrl,
      status: status ?? this.status,
      note: note ?? this.note,
      completedAt: completedAt ?? this.completedAt,
      examSessionId: examSessionId ?? this.examSessionId,
    );
  }

  static ParticipantStageStatus? participantStageStatusEnum(String? value) => EnumHelper.mapStringKey(ParticipantStageStatus.values)[value];
  static String? participantStageStatusString(ParticipantStageStatus? value) => EnumHelper.mapEnumKey(ParticipantStageStatus.values)[value];
}

class CompetitionParticipantModel {
  final String? id;
  final String? userId;
  final String? participantNumber;
  final String? name;
  final String? email;
  final String? avatarUrl;
  final String? schoolId;
  final String? schoolName;

  final List<ParticipantTeamModel>? assignedTeams;
  final List<ParticipantRoomModel>? assignedRooms;

  final int? currentStage;
  final SurvivalStatus? survivalStatus;
  final String? statusNote;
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
    this.assignedRooms,
    this.currentStage = 1,
    this.survivalStatus = SurvivalStatus.alive,
    this.statusNote,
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

    List<ParticipantRoomModel> parsedRooms = [];
    if (data['assigned_rooms'] != null && data['assigned_rooms'] is List) {
      parsedRooms = (data['assigned_rooms'] as List).map((r) => ParticipantRoomModel.fromMap(r as Map<String, dynamic>)).toList();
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
      assignedRooms: parsedRooms,
      currentStage: data['current_stage'] as int? ?? 1,
      survivalStatus: survivalStatusEnum(data['survival_status'] as String?) ?? SurvivalStatus.alive,
      statusNote: data['status_note'] as String?,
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
      'assigned_rooms': assignedRooms?.map((r) => r.toMap()).toList(),
      'current_stage': currentStage,
      'survival_status': survivalStatusString(survivalStatus),
      'status_note': statusNote,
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
    List<ParticipantRoomModel>? assignedRooms,
    int? currentStage,
    SurvivalStatus? survivalStatus,
    String? statusNote,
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
      assignedRooms: assignedRooms ?? this.assignedRooms,
      currentStage: currentStage ?? this.currentStage,
      survivalStatus: survivalStatus ?? this.survivalStatus,
      statusNote: statusNote ?? this.statusNote,
      accumulativeScore: accumulativeScore ?? this.accumulativeScore,
      stageLogs: stageLogs ?? this.stageLogs,
      joinedAt: joinedAt ?? this.joinedAt,
      eliminatedAt: eliminatedAt ?? this.eliminatedAt,
    );
  }

  static SurvivalStatus? survivalStatusEnum(String? value) => EnumHelper.mapStringKey(SurvivalStatus.values)[value];
  static String? survivalStatusString(SurvivalStatus? value) => EnumHelper.mapEnumKey(SurvivalStatus.values)[value];
}
