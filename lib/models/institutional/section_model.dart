import 'package:cloud_firestore/cloud_firestore.dart';

class SectionModel {
  final String? id;
  final String name; // e.g., "Section A"
  //final String studyYearId; // Links to StudyYearModel
  final int? studyDuration; // Duration in years (e.g., 3 for Science, 4 for Medicine)
  final List<String> adminIds; // Admins overseeing this section
  final String? facultyId; // Links to FacultyModel
  final String? departmentId; // Links to DepartmentModel
  final String? trackMajorId; // Links to TrackMajorModel

  SectionModel({
    this.id,
    required this.name,
    //required this.studyYearId,
    this.studyDuration,
    this.adminIds = const [],
    this.facultyId,
    this.departmentId,
    this.trackMajorId,
  });

  factory SectionModel.fromFirestore(DocumentSnapshot document) {
    Map<String, dynamic> data = document.exists ? document.data() as Map<String, dynamic> : {};
    return SectionModel(
      id: document.id,
      name: data['name'] as String? ?? '',
      //studyYearId: data['study_year_id'] as String? ?? '',
      studyDuration: data['study_duration'] as int?,
      adminIds: data['admin_ids'] is List ? List<String>.from(data['admin_ids']) : [],
      facultyId: data['faculty_id'] as String?,
      departmentId: data['department_id'] as String?,
      trackMajorId: data['track_major_id'] as String?,
    );
  }

  Map<String, dynamic> toFirestore({bool exceptNull = false}) {
    final Map<String, dynamic> jsonMap = {
      'id': id,
      'name': name,
      //'study_year_id': studyYearId,
      'study_duration': studyDuration,
      'admin_ids': adminIds,
      'faculty_id': facultyId,
      'department_id': departmentId,
      'track_major_id': trackMajorId,
    };
    if (exceptNull) {
      jsonMap.removeWhere((key, value) => value == null);
    }
    return jsonMap;
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) || (other is SectionModel && other.id == id);
  }

  @override
  int get hashCode => id.hashCode;
}
