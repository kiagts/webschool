import 'package:cloud_firestore/cloud_firestore.dart';

class DepartmentModel {
  final String? id;
  final String name;
  final String? facultyId; // Links to FacultyModel, optional for schools
  final List<String> adminIds; // Admins overseeing this department

  DepartmentModel({
    this.id,
    required this.name,
    this.facultyId,
    this.adminIds = const [],
  });

  factory DepartmentModel.fromFirestore(DocumentSnapshot document) {
    Map<String, dynamic> data = document.exists ? document.data() as Map<String, dynamic> : {};
    return DepartmentModel(
      id: data['id'] ?? document.id,
      name: data['name'] as String? ?? '',
      facultyId: data['faculty_id'] as String?,
      adminIds: data['admin_ids'] is List ? List<String>.from(data['admin_ids']) : [],
    );
  }

  Map<String, dynamic> toFirestore() {
    final Map<String, dynamic> jsonMap = {
      'id': id,
      'name': name,
      'faculty_id': facultyId,
      'admin_ids': adminIds,
    };

    return jsonMap;
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) || (other is DepartmentModel && other.id == id);
  }

  @override
  int get hashCode => id.hashCode;
}
