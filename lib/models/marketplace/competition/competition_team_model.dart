import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:skulhub/utils/helpers/enum_helper.dart';

// 🔹 [TAMBAHAN] Status Registrasi Regu/Tim
enum TeamRegistrationStatus { open, locked, approved }

class CompetitionTeamModel {
  final String? id;
  final String? stageId;
  final String? name;
  final String? joinCode;

  final String? leaderId;
  final List<String>? memberIds;

  final int? maxMembers;
  final double? accumulativeScore;

  // 🔹 Properti Baru
  final TeamRegistrationStatus? registrationStatus;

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
    this.registrationStatus = TeamRegistrationStatus.open, // 🔹 Default Open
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
      // 🔹 Parsing Enum
      registrationStatus: teamRegistrationStatusEnum(data['registration_status'] as String?) ?? TeamRegistrationStatus.open,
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
      // 🔹 Simpan Enum
      'registration_status': teamRegistrationStatusString(registrationStatus),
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
    TeamRegistrationStatus? registrationStatus,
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
      registrationStatus: registrationStatus ?? this.registrationStatus,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  static TeamRegistrationStatus? teamRegistrationStatusEnum(String? value) => EnumHelper.mapStringKey(TeamRegistrationStatus.values)[value];
  static String? teamRegistrationStatusString(TeamRegistrationStatus? value) => EnumHelper.mapEnumKey(TeamRegistrationStatus.values)[value];
}
