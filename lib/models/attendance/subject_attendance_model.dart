import 'package:cloud_firestore/cloud_firestore.dart';

class SubjectAttendanceModel {
  final String? id;
  final String? title;
  final String? note;
  final String? teacherId;
  final String? subjectId;
  final String? classroomId;
  final String? lessonId;
  final Timestamp? dateTime;
  final Map<String, dynamic>? attendanceData;
  final List<String>? listStudentId;
  final String runningYear;
  final List<int>? slotNumbers;

  SubjectAttendanceModel({
    this.id,
    this.title,
    this.note,
    this.teacherId,
    this.subjectId,
    this.classroomId,
    this.lessonId,
    this.dateTime,
    this.attendanceData,
    this.listStudentId,
    required this.runningYear,
    this.slotNumbers,
  });

  factory SubjectAttendanceModel.fromFirestore(DocumentSnapshot document) {
    Map<String, dynamic> data = document.exists ? document.data() as Map<String, dynamic> : {};
    return SubjectAttendanceModel(
      id: data['id'] as String? ?? '',
      title: data['title'] as String? ?? '',
      note: data['note'] as String? ?? '',
      teacherId: data['teacher_id'] as String? ?? '',
      subjectId: data['subject_id'] as String? ?? '',
      classroomId: data['classroom_id'] as String? ?? '',
      lessonId: data['lesson_id'] as String? ?? '',
      dateTime: data['date_time'] is Timestamp ? data['date_time'] as Timestamp : Timestamp.now(),
      attendanceData: data['attendance_data'] is Map ? Map<String, dynamic>.from(data['attendance_data']) : {},
      listStudentId: data['list_student_id'] is List ? List<String>.from(data['list_student_id']) : [],
      runningYear: data['running_year'] as String? ?? '2024-2025',
      slotNumbers: data['slot_numbers'] is List ? List<int>.from(data['slot_numbers'].map((e) => int.tryParse('$e') ?? 0)) : [],
    );
  }

  Map<String, dynamic> toFirestore({bool exceptNull = false}) {
    final Map<String, dynamic> jsonMap = {
      'id': id,
      'title': title,
      'note': note,
      'teacher_id': teacherId,
      'subject_id': subjectId,
      'classroom_id': classroomId,
      'lesson_id': lessonId,
      'date_time': dateTime ?? FieldValue.serverTimestamp(),
      'attendance_data': attendanceData,
      'list_student_id': listStudentId,
      'running_year': runningYear,
      'slot_numbers': slotNumbers,
    };
    if (exceptNull) {
      jsonMap.removeWhere((key, value) => value == null);
    }
    return jsonMap;
  }
}
