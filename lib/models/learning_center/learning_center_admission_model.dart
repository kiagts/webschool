// learning_center_admission_model.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:skulhub/utils/helpers/enum_helper.dart';

enum LearningCenterAdmissionStatus { active, inactive, terminated }

class LearningCenterAdmissionModel {
  final String? id;
  String? userId;
  String? learningCenterId;
  String? admissionStatus;
  String? note;
  Timestamp? joinAt;

  LearningCenterAdmissionModel({
    this.id,
    this.userId,
    this.learningCenterId,
    this.admissionStatus,
    this.note,
    this.joinAt,
  });

  factory LearningCenterAdmissionModel.fromFirestore(DocumentSnapshot document) {
    Map<String, dynamic> data = document.exists ? document.data() as Map<String, dynamic> : {};
    return LearningCenterAdmissionModel(
      id: data['id'] as String? ?? '',
      userId: data['user_id'] as String? ?? '',
      learningCenterId: data['learning_center_id'] as String? ?? '',
      admissionStatus: data['admission_status'] as String? ?? learningCenterAdmissionStatusString(LearningCenterAdmissionStatus.active),
      note: data['note'] as String?,
      joinAt: data['join_at'] is Timestamp ? data['join_at'] as Timestamp : Timestamp.now(),
    );
  }

  Map<String, dynamic> toFirestore({bool exceptNull = false}) {
    final Map<String, dynamic> jsonMap = {
      'id': id,
      'user_id': userId,
      'learning_center_id': learningCenterId,
      'admission_status': admissionStatus,
      'note': note,
      'join_at': joinAt ?? FieldValue.serverTimestamp(),
    };
    if (exceptNull) {
      jsonMap.removeWhere((key, value) => value == null);
    }
    return jsonMap;
  }

  static LearningCenterAdmissionStatus? learningCenterAdmissionStatusEnum(String? value) {
    Map data = EnumHelper.mapStringKey(LearningCenterAdmissionStatus.values);
    return data[value];
  }

  static String? learningCenterAdmissionStatusString(LearningCenterAdmissionStatus? value) {
    Map data = EnumHelper.mapEnumKey(LearningCenterAdmissionStatus.values);
    return data[value];
  }
}
