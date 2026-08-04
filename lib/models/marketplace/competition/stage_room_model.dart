import 'package:cloud_firestore/cloud_firestore.dart';

// ==========================================
// Sub-Model: Snapshot Peserta di dalam Room (Denormalisasi)
// ==========================================
class RoomParticipantSnapshot {
  final String? participantId; // ID dokumen dari koleksi 'participants'
  final String? userId; // ID asli user

  // 🔹 Denormalisasi Data Profil (Untuk UI Lobby & Leaderboard)
  final String? name;
  final String? avatarUrl;
  final String? schoolName;

  // 🔹 Denormalisasi Data Live/Progres
  final double? score;
  final int? completionTimeSeconds;
  final String? status; // 'ready', 'playing', 'finished', 'eliminated'

  RoomParticipantSnapshot({
    this.participantId,
    this.userId,
    this.name,
    this.avatarUrl,
    this.schoolName,
    this.score = 0.0,
    this.completionTimeSeconds = 0,
    this.status = 'ready',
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
      status: data['status'] as String? ?? 'ready',
    );
  }

  Map<String, dynamic> toMap({bool exceptNull = false}) {
    final Map<String, dynamic> map = {
      'participant_id': participantId,
      'user_id': userId,
      'name': name,
      'avatar_url': avatarUrl,
      'school_name': schoolName,
      'score': score,
      'completion_time_seconds': completionTimeSeconds,
      'status': status,
    };
    if (exceptNull) map.removeWhere((key, value) => value == null);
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
    String? status,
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
}

// ==========================================
// Main Model: Stage Room
// ==========================================
class StageRoomModel {
  final String? id;
  final String? competitionId;
  final String? stageId;
  final String? roomName; // Contoh: "Room Alpha", "Arena 01"

  final int? roomCapacity; // Kapasitas maksimal ruangan ini

  // 🔹 REVISI: Mengganti List<String> menjadi List dari Object Ter-denormalisasi
  final List<RoomParticipantSnapshot>? participants;

  // Status Live Pertandingan
  final String? status; // 'waiting', 'playing', 'finished'

  final Timestamp? createdAt;
  final Timestamp? startedAt; // Waktu ketika pertandingan di room ini dimulai
  final Timestamp? endedAt;

  StageRoomModel({
    this.id,
    this.competitionId,
    this.stageId,
    this.roomName,
    this.roomCapacity,
    this.participants,
    this.status = 'waiting',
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

    // Parse list objek denormalisasi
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
      status: data['status'] as String? ?? 'waiting',
      createdAt: safeTimestamp(data['created_at']),
      startedAt: safeTimestamp(data['started_at']),
      endedAt: safeTimestamp(data['ended_at']),
    );
  }

  Map<String, dynamic> toFirestore({bool exceptNull = false}) {
    final Map<String, dynamic> map = {
      'competition_id': competitionId,
      'stage_id': stageId,
      'room_name': roomName,
      'room_capacity': roomCapacity,
      'participants': participants?.map((p) => p.toMap(exceptNull: exceptNull)).toList(),
      'status': status,
      'created_at': createdAt ?? FieldValue.serverTimestamp(),
      'started_at': startedAt,
      'ended_at': endedAt,
    };
    if (exceptNull) map.removeWhere((key, value) => value == null);
    return map;
  }

  StageRoomModel copyWith({
    String? id,
    String? competitionId,
    String? stageId,
    String? roomName,
    int? roomCapacity,
    List<RoomParticipantSnapshot>? participants,
    String? status,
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
      createdAt: createdAt ?? this.createdAt,
      startedAt: startedAt ?? this.startedAt,
      endedAt: endedAt ?? this.endedAt,
    );
  }
}
