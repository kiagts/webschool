// student_parent_model.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:skulhub/utils/helpers/enum_helper.dart';

enum ParentType { father, mother, guardian }

class StudentParentModel {
  final String? id;
  String? studentId;
  String? parentId;
  String? relationType;

  StudentParentModel({
    this.id,
    this.studentId,
    this.parentId,
    this.relationType,
  });

  factory StudentParentModel.fromFirestore(DocumentSnapshot document) {
    Map<String, dynamic> data = document.exists ? document.data() as Map<String, dynamic> : {};
    return StudentParentModel(
      id: data['id'] as String? ?? '',
      studentId: data['student_id'] as String? ?? '',
      parentId: data['parent_id'] as String? ?? '',
      relationType: data['relation_type'] as String? ?? '',
    );
  }

  Map<String, dynamic> toFirestore({bool exceptNull = false}) {
    final Map<String, dynamic> jsonMap = {
      'id': id,
      'student_id': studentId,
      'parent_id': parentId,
      'relation_type': relationType,
      'created_at': FieldValue.serverTimestamp(),
    };
    if (exceptNull) {
      jsonMap.removeWhere((key, value) => value == null);
    }
    return jsonMap;
  }

  static ParentType? parentTypeEnum(String? value) {
    Map data = EnumHelper.mapStringKey(ParentType.values);
    return data[value];
  }

  static String? parentTypeString(ParentType? value) {
    Map data = EnumHelper.mapEnumKey(ParentType.values);
    return data[value];
  }
}
