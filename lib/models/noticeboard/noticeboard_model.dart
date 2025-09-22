// noticeboard_model.dart
import 'package:cloud_firestore/cloud_firestore.dart';

class NoticeBoardModel {
  final String? id;
  String? title;
  String? description;
  String? image;
  Timestamp? createdAt;
  String? status;
  List<dynamic>? searchIndex;

  NoticeBoardModel({
    this.id,
    this.title,
    this.description,
    this.image,
    this.createdAt,
    this.status,
    this.searchIndex,
  });

  factory NoticeBoardModel.fromFirestore(DocumentSnapshot document) {
    Map<String, dynamic> data = document.exists ? document.data() as Map<String, dynamic> : {};
    return NoticeBoardModel(
      id: data['id'] as String? ?? '',
      title: data['title'] as String? ?? '',
      description: data['description'] as String?,
      image: data['image'] as String?,
      createdAt: data['created_at'] is Timestamp ? data['created_at'] as Timestamp : Timestamp.now(),
      status: data['status'] as String? ?? '',
      searchIndex: data['search_index'] is List ? List<dynamic>.from(data['search_index']) : [],
    );
  }

  Map<String, dynamic> toFirestore({bool exceptNull = false}) {
    final Map<String, dynamic> jsonMap = {
      'id': id,
      'title': title,
      'description': description,
      'image': image,
      'created_at': createdAt ?? FieldValue.serverTimestamp(),
      'status': status,
      'search_index': searchIndex,
    };
    if (exceptNull) {
      jsonMap.removeWhere((key, value) => value == null);
    }
    return jsonMap;
  }
}
