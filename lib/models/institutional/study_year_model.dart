import 'package:cloud_firestore/cloud_firestore.dart';

class StudyYearModel {
  final String? id;
  final String name; // e.g., "Grade 11" for schools, "Year 1" for universities
  final List<String> adminIds; // Admins overseeing this study year

  StudyYearModel({
    this.id,
    required this.name,
    this.adminIds = const [],
  });

  factory StudyYearModel.fromFirestore(DocumentSnapshot document) {
    Map<String, dynamic> data = document.exists ? document.data() as Map<String, dynamic> : {};
    return StudyYearModel(
      id: data['id'] ?? document.id,
      name: data['name'] as String? ?? '',
      adminIds: data['admin_ids'] is List ? List<String>.from(data['admin_ids']) : [],
    );
  }

  Map<String, dynamic> toFirestore({bool exceptNull = false}) {
    final Map<String, dynamic> jsonMap = {
      'id': id,
      'name': name,
      'admin_ids': adminIds,
    };
    if (exceptNull) {
      jsonMap.removeWhere((key, value) => value == null);
    }
    return jsonMap;
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) || (other is StudyYearModel && other.id == id);
  }

  @override
  int get hashCode => id.hashCode;
}
