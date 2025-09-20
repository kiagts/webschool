// department_model.dart
import 'package:cloud_firestore/cloud_firestore.dart';

class Department {
  final String? id;
  final String name;
  final List<String> adminIds;

  Department({
    this.id,
    required this.name,
    this.adminIds = const [],
  });

  factory Department.fromFirestore(DocumentSnapshot document) {
    Map<String, dynamic> data = document.exists ? document.data() as Map<String, dynamic> : {};
    return Department(
      id: document.id,
      name: data['name'] as String? ?? '',
      adminIds: data['admin_ids'] is List ? List<String>.from(data['admin_ids']) : [],
    );
  }

  Map<String, dynamic> toFirestore() {
    final Map<String, dynamic> jsonMap = {
      'name': name,
      'admin_ids': adminIds,
    };
    jsonMap.removeWhere((key, value) => value == null);
    return jsonMap;
  }
}
