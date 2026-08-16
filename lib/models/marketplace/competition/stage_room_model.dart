import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:skulhub/utils/helpers/enum_helper.dart';

enum RoomParticipantStatus { ready, playing, finished, eliminated }

enum RoomStatus { waiting, playing, finished }

// 🔹 [UPDATE] Tambahkan Approved
enum RoomRegistrationStatus { open, locked, approved }

class RoomParticipantSnapshot {
  final String? participantId;
  final String? userId;
  final String? name;
  final String? avatarUrl;
  final String? schoolName;
  final double? score;
  final int? completionTimeSeconds;
  final RoomParticipantStatus? status;

  RoomParticipantSnapshot({
    this.participantId,
    this.userId,
    this.name,
    this.avatarUrl,
    this.schoolName,
    this.score = 0.0,
    this.completionTimeSeconds = 0,
    this.status = RoomParticipantStatus.ready,
  });

  factory RoomParticipantSnapshot.fromMap(Map<String, dynamic> data) {
    return RoomParticipantSnapshot(
      participantId: data['participant_id'] as String?,
      userId: data['user_id'] as String?,
      name: data['name'] as String?,
      avatarUrl: data['avatar_url'] as String?,
      schoolName: data['school_name'] as String?,
      score: (data['score'] as num?)?.toDouble() ?? 0.0,
      completionTimeSeconds: data['completion_time_seconds'] as int? ?? 0,
      status: roomParticipantStatusEnum(data['status'] as String?) ?? RoomParticipantStatus.ready,
    );
  }

  Map<String, dynamic> toMap() {
    final Map<String, dynamic> map = {
      'participant_id': participantId,
      'user_id': userId,
      'name': name,
      'avatar_url': avatarUrl,
      'school_name': schoolName,
      'score': score,
      'completion_time_seconds': completionTimeSeconds,
      'status': roomParticipantStatusString(status),
    };
    map.removeWhere((key, value) => value == null);
    return map;
  }

  RoomParticipantSnapshot copyWith({
    String? participantId,
    String? userId,
    String? name,
    String? avatarUrl,
    String? schoolName,
    double? score,
    int? completionTimeSeconds,
    RoomParticipantStatus? status,
  }) {
    return RoomParticipantSnapshot(
      participantId: participantId ?? this.participantId,
      userId: userId ?? this.userId,
      name: name ?? this.name,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      schoolName: schoolName ?? this.schoolName,
      score: score ?? this.score,
      completionTimeSeconds: completionTimeSeconds ?? this.completionTimeSeconds,
      status: status ?? this.status,
    );
  }

  static RoomParticipantStatus? roomParticipantStatusEnum(String? value) => EnumHelper.mapStringKey(RoomParticipantStatus.values)[value];
  static String? roomParticipantStatusString(RoomParticipantStatus? value) => EnumHelper.mapEnumKey(RoomParticipantStatus.values)[value];
}

class StageRoomModel {
  final String? id;
  final String? competitionId;
  final String? stageId;
  final String? roomName;

  final int? roomCapacity;
  final List<RoomParticipantSnapshot>? participants;

  final RoomStatus? status;
  final RoomRegistrationStatus? registrationStatus;

  final Timestamp? createdAt;
  final Timestamp? startedAt;
  final Timestamp? endedAt;

  StageRoomModel({
    this.id,
    this.competitionId,
    this.stageId,
    this.roomName,
    this.roomCapacity,
    this.participants,
    this.status = RoomStatus.waiting,
    this.registrationStatus = RoomRegistrationStatus.open,
    this.createdAt,
    this.startedAt,
    this.endedAt,
  });

  factory StageRoomModel.fromFirestore(DocumentSnapshot document) {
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

    List<RoomParticipantSnapshot> parsedParticipants = [];
    if (data['participants'] != null && data['participants'] is List) {
      parsedParticipants = (data['participants'] as List).map((item) => RoomParticipantSnapshot.fromMap(item as Map<String, dynamic>)).toList();
    }

    return StageRoomModel(
      id: document.id,
      competitionId: data['competition_id'] as String?,
      stageId: data['stage_id'] as String?,
      roomName: data['room_name'] as String?,
      roomCapacity: data['room_capacity'] as int?,
      participants: parsedParticipants,
      status: roomStatusEnum(data['status'] as String?) ?? RoomStatus.waiting,
      registrationStatus: roomRegistrationStatusEnum(data['registration_status'] as String?) ?? RoomRegistrationStatus.open,
      createdAt: safeTimestamp(data['created_at']),
      startedAt: safeTimestamp(data['started_at']),
      endedAt: safeTimestamp(data['ended_at']),
    );
  }

  Map<String, dynamic> toFirestore() {
    final Map<String, dynamic> map = {
      'competition_id': competitionId,
      'stage_id': stageId,
      'room_name': roomName,
      'room_capacity': roomCapacity,
      'participants': participants?.map((p) => p.toMap()).toList(),
      'status': roomStatusString(status),
      'registration_status': roomRegistrationStatusString(registrationStatus),
      'created_at': createdAt ?? FieldValue.serverTimestamp(),
      'started_at': startedAt,
      'ended_at': endedAt,
    };
    map.removeWhere((key, value) => value == null);
    return map;
  }

  StageRoomModel copyWith({
    String? id,
    String? competitionId,
    String? stageId,
    String? roomName,
    int? roomCapacity,
    List<RoomParticipantSnapshot>? participants,
    RoomStatus? status,
    RoomRegistrationStatus? registrationStatus,
    Timestamp? createdAt,
    Timestamp? startedAt,
    Timestamp? endedAt,
  }) {
    return StageRoomModel(
      id: id ?? this.id,
      competitionId: competitionId ?? this.competitionId,
      stageId: stageId ?? this.stageId,
      roomName: roomName ?? this.roomName,
      roomCapacity: roomCapacity ?? this.roomCapacity,
      participants: participants ?? this.participants,
      status: status ?? this.status,
      registrationStatus: registrationStatus ?? this.registrationStatus,
      createdAt: createdAt ?? this.createdAt,
      startedAt: startedAt ?? this.startedAt,
      endedAt: endedAt ?? this.endedAt,
    );
  }

  static RoomStatus? roomStatusEnum(String? value) => EnumHelper.mapStringKey(RoomStatus.values)[value];
  static String? roomStatusString(RoomStatus? value) => EnumHelper.mapEnumKey(RoomStatus.values)[value];

  static RoomRegistrationStatus? roomRegistrationStatusEnum(String? value) => EnumHelper.mapStringKey(RoomRegistrationStatus.values)[value];
  static String? roomRegistrationStatusString(RoomRegistrationStatus? value) => EnumHelper.mapEnumKey(RoomRegistrationStatus.values)[value];
}
