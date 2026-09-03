import 'package:cloud_firestore/cloud_firestore.dart';

// ---> NAMBAHAN ENUM STATUS <---
enum QuizAttemptStatus { pending, onprogress, completed }

class QuizAttemptModel {
  final String? id;
  final String? studentId;
  final String? classroomId;
  final String? lessonId;

  final int attemptNumber;
  final double score;
  final bool isPassed;

  // Status Ujian
  final QuizAttemptStatus status;

  final Map<String, dynamic>? studentAnswers;

  final Timestamp? startedAt;
  final Timestamp? completedAt;

  QuizAttemptModel({
    this.id,
    this.studentId,
    this.classroomId,
    this.lessonId,
    this.attemptNumber = 1,
    this.score = 0.0,
    this.isPassed = false,
    this.status = QuizAttemptStatus.pending, // Default
    this.studentAnswers,
    this.startedAt,
    this.completedAt,
  });

  factory QuizAttemptModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return QuizAttemptModel(
      id: doc.id,
      studentId: data['student_id'],
      classroomId: data['classroom_id'],
      lessonId: data['lesson_id'],
      attemptNumber: data['attempt_number'] ?? 1,
      score: (data['score'] ?? 0).toDouble(),
      isPassed: data['is_passed'] ?? false,
      status: _parseStatus(data), // Gunakan smart parser
      studentAnswers: data['student_answers'] as Map<String, dynamic>?,
      startedAt: data['started_at'] as Timestamp?,
      completedAt: data['completed_at'] as Timestamp?,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'student_id': studentId,
      'classroom_id': classroomId,
      'lesson_id': lessonId,
      'attempt_number': attemptNumber,
      'score': score,
      'is_passed': isPassed,
      'status': status.name, // Simpan Enum sebagai String
      'student_answers': studentAnswers,
      'started_at': startedAt,
      'completed_at': completedAt, // Hilangkan serverTimestamp() otomatis di sini, kita set di controller
    }..removeWhere((_, v) => v == null);
  }

  // Smart Parser: Mendukung data baru dan transisi data lama
  static QuizAttemptStatus _parseStatus(Map<String, dynamic> data) {
    if (data.containsKey('status')) {
      final val = data['status'] as String?;
      return QuizAttemptStatus.values.firstWhere((e) => e.name == val, orElse: () => QuizAttemptStatus.completed);
    }
    // Fallback jika membaca data lama yang belum punya field 'status'
    if (data['completed_at'] != null) return QuizAttemptStatus.completed;
    if (data['started_at'] != null) return QuizAttemptStatus.onprogress;
    return QuizAttemptStatus.pending;
  }
}
