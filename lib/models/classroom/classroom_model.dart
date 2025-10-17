import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:skulhub/utils/helpers/enum_helper.dart';

enum ClassroomStatus { active, inactive }

class ClassroomModel {
  String? id;
  String? name;
  String? code;
  String? image;
  String? runningYear;
  String? status;
  String? note;
  List<dynamic>? searchIndex;
  String? departmentId; // Links to DepartmentModel, nullable
  String? facultyId; // Links to FacultyModel, nullable
  String? trackMajorId; // Links to TrackMajorModel, nullable
  String? sectionId; // Links to SectionModel, nullable
  String? studyYearId; // Links to StudyYearModel, nullable

  ClassroomModel({
    this.id,
    this.name,
    this.code,
    this.image,
    this.runningYear,
    this.status,
    this.note,
    this.searchIndex,
    this.departmentId,
    this.facultyId,
    this.trackMajorId,
    this.sectionId,
    this.studyYearId,
  });

  factory ClassroomModel.fromFirestore(DocumentSnapshot document) {
    Map<String, dynamic> data = document.exists ? document.data() as Map<String, dynamic> : {};
    return ClassroomModel(
      id: data['id'] as String? ?? '',
      name: data['name'] as String? ?? '',
      code: data['code'] as String? ?? '',
      image: data['image'] as String?,
      runningYear: data['running_year'] as String? ?? '2024-2025',
      status: data['status'] as String? ?? classroomStatusString(ClassroomStatus.active),
      note: data['note'] as String?,
      searchIndex: data['search_index'] is List ? List<dynamic>.from(data['search_index']) : [],
      departmentId: data['department_id'] as String?,
      facultyId: data['faculty_id'] as String?,
      trackMajorId: data['track_major_id'] as String?,
      sectionId: data['section_id'] as String?,
      studyYearId: data['study_year_id'] as String?,
    );
  }

  Map<String, dynamic> toFirestore({bool exceptNull = false}) {
    final Map<String, dynamic> jsonMap = {
      'id': id,
      'name': name,
      'code': code,
      'image': image,
      'running_year': runningYear,
      'status': status,
      'note': note,
      'search_index': searchIndex,
      'department_id': departmentId,
      'faculty_id': facultyId,
      'track_major_id': trackMajorId,
      'section_id': sectionId,
      'study_year_id': studyYearId,
    };
    if (exceptNull) {
      jsonMap.removeWhere((key, value) => value == null);
    }
    return jsonMap;
  }

  static ClassroomStatus? classroomStatusEnum(value) {
    Map data = EnumHelper.mapStringKey(ClassroomStatus.values);
    return data[value];
  }

  static String? classroomStatusString(value) {
    Map data = EnumHelper.mapEnumKey(ClassroomStatus.values);
    return data[value];
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) || (other is ClassroomModel && other.id == id);
  }

  @override
  int get hashCode => id.hashCode;
}
