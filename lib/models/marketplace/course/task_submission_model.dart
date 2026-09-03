import 'package:cloud_firestore/cloud_firestore.dart';

enum SubmissionStatus { submitted, graded, returned_for_revision, late }

class TaskSubmissionModel {
  final String? id;
  final String? studentId;
  final String? classroomId;
  final String? lessonId; // Merujuk ke tugas yang mana

  // Data Pengumpulan Siswa
  final String? studentNotes;
  final List<String>? submittedFileUrls;
  final String? submittedLink;
  final Timestamp? submittedAt;
  final SubmissionStatus? status;

  // Data Penilaian Guru
  final double? grade; // Nilai (0-100)
  final String? teacherFeedback;
  final Timestamp? gradedAt;

  TaskSubmissionModel({
    this.id,
    this.studentId,
    this.classroomId,
    this.lessonId,
    this.studentNotes,
    this.submittedFileUrls,
    this.submittedLink,
    this.submittedAt,
    this.status = SubmissionStatus.submitted,
    this.grade,
    this.teacherFeedback,
    this.gradedAt,
  });

  factory TaskSubmissionModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return TaskSubmissionModel(
      id: doc.id,
      studentId: data['student_id'],
      classroomId: data['classroom_id'],
      lessonId: data['lesson_id'],
      studentNotes: data['student_notes'],
      submittedFileUrls: List<String>.from(data['submitted_file_urls'] ?? []),
      submittedLink: data['submitted_link'],
      submittedAt: data['submitted_at'] as Timestamp?,
      status: _parseStatus(data['status']),
      grade: (data['grade'] ?? 0).toDouble(),
      teacherFeedback: data['teacher_feedback'],
      gradedAt: data['graded_at'] as Timestamp?,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'student_id': studentId,
      'classroom_id': classroomId,
      'lesson_id': lessonId,
      'student_notes': studentNotes,
      'submitted_file_urls': submittedFileUrls,
      'submitted_link': submittedLink,
      'submitted_at': submittedAt ?? FieldValue.serverTimestamp(),
      'status': status?.name,
      'grade': grade,
      'teacher_feedback': teacherFeedback,
      'graded_at': gradedAt,
    }..removeWhere((_, v) => v == null);
  }

  static SubmissionStatus _parseStatus(String? val) => SubmissionStatus.values.firstWhere((e) => e.name == val, orElse: () => SubmissionStatus.submitted);
}
