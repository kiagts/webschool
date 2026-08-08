import 'package:cloud_firestore/cloud_firestore.dart';

class VotingModel {
  final String? id;
  final String? pollingId;
  final String? userId;
  final String? selectedOptionId;
  final Timestamp? votedAt;
  final String? clientInfo;

  VotingModel({
    this.id,
    this.pollingId,
    this.userId,
    this.selectedOptionId,
    this.votedAt,
    this.clientInfo,
  });

  factory VotingModel.fromFirestore(DocumentSnapshot document) {
    final data = document.data() as Map<String, dynamic>? ?? {};

    return VotingModel(
      id: data['id'] as String? ?? document.id,
      pollingId: data['polling_id'] as String?,
      userId: data['user_id'] as String?,
      selectedOptionId: data['selected_option_id'] as String?,
      votedAt: data['voted_at'] is int ? Timestamp.fromMillisecondsSinceEpoch(data['voted_at']) : data['voted_at'] as Timestamp?,
      clientInfo: data['client_info'] as String?,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'id': id,
      'polling_id': pollingId,
      'user_id': userId,
      'selected_option_id': selectedOptionId,
      'voted_at': votedAt,
      'client_info': clientInfo,
    }..removeWhere((_, v) => v == null);
  }
}
