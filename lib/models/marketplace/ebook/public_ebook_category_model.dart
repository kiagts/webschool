import 'package:cloud_firestore/cloud_firestore.dart';

class PublicEbookCategoryModel {
  final String id;
  final String name;

  PublicEbookCategoryModel({
    required this.id,
    required this.name,
  });

  factory PublicEbookCategoryModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return PublicEbookCategoryModel(
      id: doc.id,
      name: data['name'] as String? ?? 'Unknown Category',
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'name': name,
      'updated_at': FieldValue.serverTimestamp(),
    };
  }
}
