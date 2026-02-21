import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:skulhub/utils/helpers/enum_helper.dart'; // Ensure this path is correct

// 1. Define the Enum for Mark Types
enum MarkType {
  activeness,
  morale,
  presentation,
  popQuiz,
  assignment,
  project,
  midtermExam,
  finalExam,
  activityQuiz, // Linked to an Activity
  activityTask, // Linked to an Activity
  other,
}

class StudentMarksModel {
  final String? id;
  final String? title;
  final String? description;
  final String? subjectAttendanceId;
  final String? activityId;

  final String? teacherId;
  final String? subjectId;
  final String? classroomId;

  final MarkType? markType; // Changed to nullable to match your EnumHelper pattern
  final double weight;
  final double maxScore;

  final Map<String, dynamic>? marksData;

  final String runningYear;
  final Timestamp? dateTime;
  final Timestamp? createdAt;
  final Timestamp? updatedAt;

  StudentMarksModel({
    this.id,
    this.title,
    this.description,
    this.subjectAttendanceId,
    this.activityId,
    this.teacherId,
    this.subjectId,
    this.classroomId,
    this.markType,
    this.weight = 1.0,
    this.maxScore = 100.0,
    this.marksData,
    required this.runningYear,
    this.dateTime,
    this.createdAt,
    this.updatedAt,
  });

  factory StudentMarksModel.fromFirestore(DocumentSnapshot document) {
    Map<String, dynamic> data = document.exists ? document.data() as Map<String, dynamic> : {};

    return StudentMarksModel(
      id: data['id'] as String? ?? document.id,
      title: data['title'] as String? ?? '',
      description: data['description'] as String? ?? '',
      subjectAttendanceId: data['subject_attendance_id'] as String?,
      activityId: data['activity_id'] as String?,
      teacherId: data['teacher_id'] as String? ?? '',
      subjectId: data['subject_id'] as String? ?? '',
      classroomId: data['classroom_id'] as String? ?? '',

      // ✅ Using your EnumHelper exactly like activity.dart
      markType: markTypeEnum(data['mark_type']) ?? MarkType.other,

      weight: (data['weight'] ?? 1.0).toDouble(),
      maxScore: (data['max_score'] ?? 100.0).toDouble(),
      marksData: data['marks_data'] is Map ? Map<String, dynamic>.from(data['marks_data']) : {},
      runningYear: data['running_year'] as String? ?? '',
      dateTime: data['date_time'] is Timestamp ? data['date_time'] as Timestamp : null,
      createdAt: data['created_at'] is Timestamp ? data['created_at'] as Timestamp : null,
      updatedAt: data['updated_at'] is Timestamp ? data['updated_at'] as Timestamp : null,
    );
  }

  Map<String, dynamic> toFirestore() {
    final Map<String, dynamic> jsonMap = {
      'id': id,
      'title': title,
      'description': description,
      'subject_attendance_id': subjectAttendanceId,
      'activity_id': activityId,
      'teacher_id': teacherId,
      'subject_id': subjectId,
      'classroom_id': classroomId,

      // ✅ Using your EnumHelper for serialization
      'mark_type': markTypeString(markType),

      'weight': weight,
      'max_score': maxScore,
      'marks_data': marksData ?? {},
      'running_year': runningYear,
      'date_time': dateTime ?? FieldValue.serverTimestamp(),
      'created_at': createdAt ?? FieldValue.serverTimestamp(),
      'updated_at': FieldValue.serverTimestamp(),
    };

    jsonMap.removeWhere((key, value) => value == null);
    return jsonMap;
  }

  // --- ENUM HELPERS ---

  static MarkType? markTypeEnum(String? value) {
    final data = EnumHelper.mapStringKey(MarkType.values);
    return data[value];
  }

  static String? markTypeString(MarkType? value) {
    final data = EnumHelper.mapEnumKey(MarkType.values);
    return data[value];
  }
}
