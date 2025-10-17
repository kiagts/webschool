import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:skulhub/utils/helpers/enum_helper.dart';

class TrackMajorModel {
  final String? id;
  final String name;
  final String? departmentId; // Links to DepartmentModel
  final String? facultyId; // Optional, links to FacultyModel for universities
  final String learningMode; // String representation of LearningMode (e.g., "inPerson")
  final List<String> adminIds; // Admins overseeing this track/major

  TrackMajorModel({
    this.id,
    required this.name,
    this.departmentId,
    this.facultyId,
    required this.learningMode,
    this.adminIds = const [],
  });

  factory TrackMajorModel.fromFirestore(DocumentSnapshot document) {
    Map<String, dynamic> data = document.exists ? document.data() as Map<String, dynamic> : {};
    return TrackMajorModel(
      id: data['id'] ?? document.id,
      name: data['name'] as String? ?? '',
      departmentId: data['department_id'] as String?,
      facultyId: data['faculty_id'] as String?,
      learningMode: data['learning_mode'] as String? ?? 'inPerson',
      adminIds: data['admin_ids'] is List ? List<String>.from(data['admin_ids']) : [],
    );
  }

  Map<String, dynamic> toFirestore() {
    final Map<String, dynamic> jsonMap = {
      'id': id,
      'name': name,
      'department_id': departmentId,
      'faculty_id': facultyId,
      'learning_mode': learningMode,
      'admin_ids': adminIds,
    };

    return jsonMap;
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) || (other is TrackMajorModel && other.id == id);
  }

  @override
  int get hashCode => id.hashCode;
}
