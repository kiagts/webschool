import 'package:cloud_firestore/cloud_firestore.dart';

class QuestionShareSessionModel {
  final String code;
  final String senderId;
  final String senderName;
  final String? receiverId;
  final String? receiverName;
  final String shareType; // 'questions' | 'folder'
  final String? sourceFolderId;
  final String? sourceFolderTitle;
  final List<String> questionIds;
  final int questionCount;
  final String? samplePreview;
  final String status; // 'waiting' | 'previewing' | 'accepted' | 'completed' | 'rejected' | 'cancelled' | 'expired'
  final Timestamp createdAt;
  final Timestamp expiresAt;

  QuestionShareSessionModel({
    required this.code,
    required this.senderId,
    required this.senderName,
    this.receiverId,
    this.receiverName,
    required this.shareType,
    this.sourceFolderId,
    this.sourceFolderTitle,
    required this.questionIds,
    required this.questionCount,
    this.samplePreview,
    required this.status,
    required this.createdAt,
    required this.expiresAt,
  });

  bool get isExpired => DateTime.now().isAfter(expiresAt.toDate());

  bool get isTerminal => status == 'completed' || status == 'rejected' || status == 'cancelled' || status == 'expired';

  factory QuestionShareSessionModel.fromFirestore(DocumentSnapshot doc) {
    final Map<String, dynamic> data = doc.exists ? (doc.data() as Map<String, dynamic>? ?? {}) : {};
    return QuestionShareSessionModel(
      code: data['code'] as String? ?? doc.id,
      senderId: data['sender_id'] as String? ?? '',
      senderName: data['sender_name'] as String? ?? 'Guru',
      receiverId: data['receiver_id'] as String?,
      receiverName: data['receiver_name'] as String?,
      shareType: data['share_type'] as String? ?? 'questions',
      sourceFolderId: data['source_folder_id'] as String?,
      sourceFolderTitle: data['source_folder_title'] as String?,
      questionIds: data['question_ids'] is List ? List<String>.from((data['question_ids'] as List).map((e) => e.toString())) : <String>[],
      questionCount: (data['question_count'] is int) ? data['question_count'] as int : int.tryParse('${data['question_count']}') ?? 0,
      samplePreview: data['sample_preview'] as String?,
      status: data['status'] as String? ?? 'waiting',
      createdAt: data['created_at'] is Timestamp ? data['created_at'] as Timestamp : Timestamp.now(),
      expiresAt: data['expires_at'] is Timestamp ? data['expires_at'] as Timestamp : Timestamp.fromDate(DateTime.now().add(const Duration(minutes: 5))),
    );
  }

  Map<String, dynamic> toFirestore() {
    final Map<String, dynamic> map = {
      'code': code,
      'sender_id': senderId,
      'sender_name': senderName,
      'receiver_id': receiverId,
      'receiver_name': receiverName,
      'share_type': shareType,
      'source_folder_id': sourceFolderId,
      'source_folder_title': sourceFolderTitle,
      'question_ids': questionIds,
      'question_count': questionCount,
      'sample_preview': samplePreview,
      'status': status,
      'created_at': createdAt,
      'expires_at': expiresAt,
    };
    map.removeWhere((key, value) => value == null);
    return map;
  }
}
