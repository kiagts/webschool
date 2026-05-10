import 'package:cloud_firestore/cloud_firestore.dart';

class QuestionGroupModel {
  final String id;
  String? parentId; // NEW: Required to know which folder this folder is inside
  String? authorId;
  List<String?> authorisedUsers;
  String? title;
  String? description; // NEW: Optional, for folder details
  int? order; // NEW: Optional, if you want to allow manual sorting later
  Timestamp? createdAt;

  QuestionGroupModel({
    required this.id,
    this.parentId,
    this.authorId,
    required this.authorisedUsers,
    this.title,
    this.description,
    this.order,
    this.createdAt,
  });

  factory QuestionGroupModel.fromFirestore(DocumentSnapshot document) {
    Map<String, dynamic> data = document.exists ? document.data() as Map<String, dynamic> : {};
    return QuestionGroupModel(
      id: data['id'] as String? ?? document.id,
      parentId: data['parent_id'] as String?, // Null means it's in the Root directory
      authorId: data['author_id'] as String? ?? '',
      authorisedUsers: data['authorised_users'] is List ? List<String>.from(data['authorised_users'].map((e) => e as String? ?? '')) : [],
      title: data['title'] as String? ?? '',
      description: data['description'] as String?,
      order: data['order'] as int?,
      createdAt: data['created_at'] is Timestamp ? data['created_at'] as Timestamp : Timestamp.now(),
    );
  }

  Map<String, dynamic> toFirestore() {
    final Map<String, dynamic> jsonMap = {
      'id': id,
      'parent_id': parentId, // Akan dikirim sebagai null jika di Root
      'author_id': authorId,
      'authorised_users': authorisedUsers,
      'title': title,
      'description': description,
      'order': order,
      'created_at': createdAt ?? FieldValue.serverTimestamp(),
    };

    // Hapus field yang null, KECUALI 'parent_id'
    jsonMap.removeWhere((key, value) => value == null && key != 'parent_id');

    return jsonMap;
  }
}
