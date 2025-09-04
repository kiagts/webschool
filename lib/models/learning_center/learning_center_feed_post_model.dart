// learning_center_feed_post_model.dart
import 'package:cloud_firestore/cloud_firestore.dart';

import 'learning_center_content_model.dart';

class LearningCenterFeedPost {
  final String? id;
  final String type;
  final List<Map<String, dynamic>>? content;
  final LearningCenterContent? contentData;
  final String senderId;
  final String? senderName;
  final Timestamp timestamp;
  final String? parentId;

  LearningCenterFeedPost({
    this.id,
    required this.type,
    this.content,
    this.contentData,
    required this.senderId,
    this.senderName,
    required this.timestamp,
    this.parentId,
  });

  factory LearningCenterFeedPost.fromFirestore(DocumentSnapshot doc) {
    final Map<String, dynamic> data = doc.exists ? doc.data() as Map<String, dynamic> : {};
    return LearningCenterFeedPost(
      id: doc.id,
      type: data['type'] as String? ?? 'message',
      content: (data['type'] == 'message' || data['type'] == 'comment') && data['content'] is List ? List<Map<String, dynamic>>.from(data['content'].map((e) => Map<String, dynamic>.from(e as Map))) : null,
      contentData: (data['type'] == 'quiz' || data['type'] == 'material') && data['content'] is Map ? LearningCenterContent.fromJson(data['content'] as Map<String, dynamic>) : null,
      senderId: data['sender_id'] as String? ?? '',
      senderName: data['sender_name'] as String? ?? '',
      timestamp: data['timestamp'] is Timestamp ? data['timestamp'] as Timestamp : Timestamp.now(),
      parentId: data['parent_id'] as String?,
    );
  }

  Map<String, dynamic> toFirestore() {
    final Map<String, dynamic> jsonMap = {
      'id': id,
      'type': type,
      'content': type == 'message' || type == 'comment' ? content : contentData?.toJson(),
      'sender_id': senderId,
      'sender_name': senderName,
      'timestamp': timestamp,
      'parent_id': parentId,
    };
    jsonMap.removeWhere((key, value) => value == null);
    return jsonMap;
  }
}
