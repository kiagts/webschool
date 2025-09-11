// student_admission_model.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:skulhub/utils/helpers/enum_helper.dart';

enum StudentAdmissionStatus { active, inactive, graduated, terminated }

class StudentAdmissionModel {
  final String? id;
  String? userId;
  String? classroomId;
  String? runningYear;
  String? admissionStatus;
  String? note;

  StudentAdmissionModel({
    this.id,
    this.userId,
    this.classroomId,
    this.runningYear,
    this.admissionStatus,
    this.note,
  });

  factory StudentAdmissionModel.fromFirestore(DocumentSnapshot document) {
    Map<String, dynamic> data = document.exists ? document.data() as Map<String, dynamic> : {};
    return StudentAdmissionModel(
      id: data['id'] as String? ?? '',
      userId: data['user_id'] as String? ?? '',
      classroomId: data['classroom_id'] as String? ?? '',
      runningYear: data['running_year'] as String? ?? '',
      admissionStatus: data['admission_status'] as String? ?? studentAdmissionStatusString(StudentAdmissionStatus.active),
      note: data['note'] as String?,
    );
  }

  Map<String, dynamic> toFirestore({bool exceptNull = false}) {
    final Map<String, dynamic> jsonMap = {
      'id': id,
      'user_id': userId,
      'classroom_id': classroomId,
      'running_year': runningYear,
      'admission_status': admissionStatus,
      'note': note,
    };
    if (exceptNull) {
      jsonMap.removeWhere((key, value) => value == null);
    }
    return jsonMap;
  }

  static StudentAdmissionStatus? studentAdmissionStatusEnum(String? value) {
    Map data = EnumHelper.mapStringKey(StudentAdmissionStatus.values);
    return data[value];
  }

  static String? studentAdmissionStatusString(StudentAdmissionStatus? value) {
    Map data = EnumHelper.mapEnumKey(StudentAdmissionStatus.values);
    return data[value];
  }
}
