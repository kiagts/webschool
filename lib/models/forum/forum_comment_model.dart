// forum_comment_model.dart
import 'package:cloud_firestore/cloud_firestore.dart';

class ForumCommentModel {
  final String? id;
  String schoolId; // <-- NEW: Untuk analitik global
  String answerId;
  String authorId;
  String authorName;
  String? authorAvatar;
  String body;
  Timestamp createdAt;
  Timestamp? updatedAt;

  ForumCommentModel({
    this.id,
    this.schoolId = '',
    required this.answerId,
    required this.authorId,
    this.authorName = '',
    this.authorAvatar,
    required this.body,
    required this.createdAt,
    this.updatedAt,
  });

  factory ForumCommentModel.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.exists ? doc.data() as Map<String, dynamic> : {};
    return ForumCommentModel(
      id: doc.id,
      schoolId: data['school_id'] as String? ?? '',
      answerId: data['answer_id'] as String? ?? '',
      authorId: data['author_id'] as String? ?? '',
      authorName: data['author_name'] as String? ?? '',
      authorAvatar: data['author_avatar'] as String?,
      body: data['body'] as String? ?? '',
      createdAt: data['created_at'] is Timestamp ? data['created_at'] as Timestamp : Timestamp.now(),
      updatedAt: data['updated_at'] is Timestamp ? data['updated_at'] as Timestamp : null,
    );
  }

  Map<String, dynamic> toFirestore() {
    final Map<String, dynamic> jsonMap = {
      'school_id': schoolId,
      'answer_id': answerId,
      'author_id': authorId,
      'author_name': authorName,
      'author_avatar': authorAvatar,
      'body': body,
      'created_at': createdAt,
      'updated_at': updatedAt,
    };
    jsonMap.removeWhere((key, value) => value == null);
    return jsonMap;
  }

  ForumCommentModel copyWith({
    String? id,
    String? schoolId,
    String? answerId,
    String? authorId,
    String? authorName,
    String? authorAvatar,
    String? body,
    Timestamp? createdAt,
    Timestamp? updatedAt,
  }) {
    return ForumCommentModel(
      id: id ?? this.id,
      schoolId: schoolId ?? this.schoolId,
      answerId: answerId ?? this.answerId,
      authorId: authorId ?? this.authorId,
      authorName: authorName ?? this.authorName,
      authorAvatar: authorAvatar ?? this.authorAvatar,
      body: body ?? this.body,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
