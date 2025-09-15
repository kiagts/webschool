// question_group_model.dart
import 'package:cloud_firestore/cloud_firestore.dart';

class QuestionGroupModel {
  final String id;
  String? authorId;
  List<String?> authorisedUsers;
  String? title;
  Timestamp? createdAt;

  QuestionGroupModel({
    required this.id,
    this.authorId,
    required this.authorisedUsers,
    this.title,
    this.createdAt,
  });

  factory QuestionGroupModel.fromFirestore(DocumentSnapshot document) {
    Map<String, dynamic> data = document.exists ? document.data() as Map<String, dynamic> : {};
    return QuestionGroupModel(
      id: data['id'] as String? ?? document.id,
      authorId: data['author_id'] as String? ?? '',
      authorisedUsers: data['authorised_users'] is List ? List<String>.from(data['authorised_users'].map((e) => e as String? ?? '')) : [],
      title: data['title'] as String? ?? '',
      createdAt: data['created_at'] is Timestamp ? data['created_at'] as Timestamp : Timestamp.now(),
    );
  }

  Map<String, dynamic> toFirestore() {
    final Map<String, dynamic> jsonMap = {
      'id': id,
      'author_id': authorId,
      'authorised_users': authorisedUsers,
      'title': title,
      'created_at': createdAt ?? FieldValue.serverTimestamp(),
    };
    jsonMap.removeWhere((key, value) => value == null);
    return jsonMap;
  }
}
