import 'package:cloud_firestore/cloud_firestore.dart';

class StudentLessonProgressModel {
  final String? id; // Format ideal: studentId_lessonId_classroomId
  final String? studentId;
  final String? classroomId;
  final String? lessonId; // ID dari CourseLessonModel
  final bool isCompleted; // Centang hijau jika sudah selesai
  final Timestamp? completedAt;

  StudentLessonProgressModel({
    this.id,
    this.studentId,
    this.classroomId,
    this.lessonId,
    this.isCompleted = false,
    this.completedAt,
  });

  factory StudentLessonProgressModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return StudentLessonProgressModel(
      id: doc.id,
      studentId: data['student_id'],
      classroomId: data['classroom_id'],
      lessonId: data['lesson_id'],
      isCompleted: data['is_completed'] ?? false,
      completedAt: data['completed_at'] as Timestamp?,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'student_id': studentId,
      'classroom_id': classroomId,
      'lesson_id': lessonId,
      'is_completed': isCompleted,
      'completed_at': completedAt,
    }..removeWhere((_, v) => v == null);
  }
}
