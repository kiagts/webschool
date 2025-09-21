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
  String? departmentId;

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
