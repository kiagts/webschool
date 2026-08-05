import 'package:cloud_firestore/cloud_firestore.dart';

class PublicQuestionGroupModel {
  final String id;
  String? parentId;
  String? authorId;
  String? authorName; // 🔹 BARU: Denormalisasi nama author
  List<String?> authorisedUsers;
  String? title;
  String? description;
  int? order;
  Timestamp? createdAt;

  PublicQuestionGroupModel({
    required this.id,
    this.parentId,
    this.authorId,
    this.authorName, // 🔹 BARU
    required this.authorisedUsers,
    this.title,
    this.description,
    this.order,
    this.createdAt,
  });

  factory PublicQuestionGroupModel.fromFirestore(DocumentSnapshot document) {
    Map<String, dynamic> data = document.exists ? document.data() as Map<String, dynamic> : {};
    return PublicQuestionGroupModel(
      id: data['id'] as String? ?? document.id,
      parentId: data['parent_id'] as String?,
      authorId: data['author_id'] as String? ?? '',
      authorName: data['author_name'] as String?, // 🔹 BARU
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
      'parent_id': parentId,
      'author_id': authorId,
      'author_name': authorName, // 🔹 BARU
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
