import 'package:cloud_firestore/cloud_firestore.dart';

class CompetitionTeamModel {
  final String? id;
  final String? stageId;
  final String? name;
  final String? joinCode; // 🔹 PIN rahasia jika metodenya self-select

  final String? leaderId; // 🔹 ID peserta yang membuat/ketua tim
  final List<String>? memberIds; // 🔹 Daftar ID peserta di dalam regu ini

  final int? maxMembers;
  final double? accumulativeScore; // 🔹 Total skor yang sudah dijumlahkan/dirata-rata

  final Timestamp? createdAt;

  CompetitionTeamModel({
    this.id,
    this.stageId,
    this.name,
    this.joinCode,
    this.leaderId,
    this.memberIds = const [],
    this.maxMembers,
    this.accumulativeScore = 0.0,
    this.createdAt,
  });

  factory CompetitionTeamModel.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.exists ? doc.data() as Map<String, dynamic> : {};

    Timestamp? safeTimestamp(dynamic value) {
      if (value is Timestamp) return value;
      if (value is int) return Timestamp.fromMillisecondsSinceEpoch(value);
      return null;
    }

    return CompetitionTeamModel(
      id: doc.id,
      stageId: data['stage_id'] as String?,
      name: data['name'] as String?,
      joinCode: data['join_code'] as String?,
      leaderId: data['leader_id'] as String?,
      memberIds: (data['member_ids'] as List?)?.map((e) => e.toString()).toList() ?? [],
      maxMembers: data['max_members'] as int?,
      accumulativeScore: (data['accumulative_score'] as num?)?.toDouble() ?? 0.0,
      createdAt: safeTimestamp(data['created_at']),
    );
  }

  Map<String, dynamic> toFirestore() {
    final Map<String, dynamic> map = {
      'stage_id': stageId,
      'name': name,
      'join_code': joinCode,
      'leader_id': leaderId,
      'member_ids': memberIds,
      'max_members': maxMembers,
      'accumulative_score': accumulativeScore,
      'created_at': createdAt ?? FieldValue.serverTimestamp(),
    };
    map.removeWhere((key, value) => value == null);
    return map;
  }

  CompetitionTeamModel copyWith({
    String? id,
    String? stageId,
    String? name,
    String? joinCode,
    String? leaderId,
    List<String>? memberIds,
    int? maxMembers,
    double? accumulativeScore,
    Timestamp? createdAt,
  }) {
    return CompetitionTeamModel(
      id: id ?? this.id,
      stageId: stageId ?? this.stageId,
      name: name ?? this.name,
      joinCode: joinCode ?? this.joinCode,
      leaderId: leaderId ?? this.leaderId,
      memberIds: memberIds ?? this.memberIds,
      maxMembers: maxMembers ?? this.maxMembers,
      accumulativeScore: accumulativeScore ?? this.accumulativeScore,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
