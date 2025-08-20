// forum_topic_model.dart
import 'package:cloud_firestore/cloud_firestore.dart';

class ForumTopicModel {
  final String? id;
  final String name;
  final String description;
  final List<String> moderatorIds;
  final String coverImage;
  final Timestamp? createdAt;
  final String status;

  ForumTopicModel({
    this.id,
    required this.name,
    required this.description,
    required this.moderatorIds,
    required this.coverImage,
    required this.createdAt,
    required this.status,
  });

  factory ForumTopicModel.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.exists ? doc.data() as Map<String, dynamic> : {};
    return ForumTopicModel(
      id: doc.id,
      name: data['name'] as String? ?? '',
      description: data['description'] as String? ?? '',
      moderatorIds: data['moderator_ids'] is List ? List<String>.from(data['moderator_ids'].map((e) => e as String? ?? '')) : [],
      coverImage: data['cover_image'] as String? ?? '',
      createdAt: data['created_at'] is Timestamp ? data['created_at'] as Timestamp : Timestamp.now(),
      status: data['status'] as String? ?? 'active',
    );
  }

  Map<String, dynamic> toFirestore() {
    final Map<String, dynamic> jsonMap = {
      'name': name,
      'description': description,
      'moderator_ids': moderatorIds,
      'cover_image': coverImage,
      'created_at': createdAt ?? FieldValue.serverTimestamp(),
      'status': status,
    };
    jsonMap.removeWhere((key, value) => value == null);
    return jsonMap;
  }
}
