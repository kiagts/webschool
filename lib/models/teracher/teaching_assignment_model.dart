// teaching_assignment_model.dart
import 'package:cloud_firestore/cloud_firestore.dart';

class TeachingAssignmentModel {
  final String? id;
  String? teacherId;
  String? classroomId;
  String? subjectId;
  String? runningYear;
  int? weeklyMeetings;

  TeachingAssignmentModel({
    this.id,
    this.teacherId,
    this.classroomId,
    this.subjectId,
    this.runningYear,
    this.weeklyMeetings,
  });

  factory TeachingAssignmentModel.fromFirestore(DocumentSnapshot document) {
    Map<String, dynamic> data = document.exists ? document.data() as Map<String, dynamic> : {};
    return TeachingAssignmentModel(
      id: data['id'] as String? ?? '',
      teacherId: data['teacher_id'] as String? ?? '',
      classroomId: data['classroom_id'] as String? ?? '',
      subjectId: data['subject_id'] as String? ?? '',
      runningYear: data['running_year'] as String? ?? '',
      weeklyMeetings: int.tryParse('${data['weekly_meetings']}'),
    );
  }

  Map<String, dynamic> toFirestore({bool exceptNull = false}) {
    final Map<String, dynamic> jsonMap = {
      'id': id,
      'teacher_id': teacherId,
      'classroom_id': classroomId,
      'subject_id': subjectId,
      'running_year': runningYear,
      'weekly_meetings': weeklyMeetings,
    };
    if (exceptNull) {
      jsonMap.removeWhere((key, value) => value == null);
    }
    return jsonMap;
  }
}
