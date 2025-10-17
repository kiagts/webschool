import 'package:cloud_firestore/cloud_firestore.dart';

class FacultyModel {
  final String? id;
  final String name;
  final List<String> adminIds; // Admins overseeing this faculty

  FacultyModel({
    this.id,
    required this.name,
    this.adminIds = const [],
  });

  factory FacultyModel.fromFirestore(DocumentSnapshot document) {
    Map<String, dynamic> data = document.exists ? document.data() as Map<String, dynamic> : {};
    return FacultyModel(
      id: data['id'] ?? document.id,
      name: data['name'] as String? ?? '',
      adminIds: data['admin_ids'] is List ? List<String>.from(data['admin_ids']) : [],
    );
  }

  Map<String, dynamic> toFirestore() {
    final Map<String, dynamic> jsonMap = {
      'id': id,
      'name': name,
      'admin_ids': adminIds,
    };

    return jsonMap;
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) || (other is FacultyModel && other.id == id);
  }

  @override
  int get hashCode => id.hashCode;
}
