import 'package:cloud_firestore/cloud_firestore.dart';

class ClassroomLessonModel {
  final String? id; // Praktik terbaik: gabungkan ID (contoh: classroomId_lessonId)
  final String? classroomId;
  final String? courseId;
  final String? lessonId; // Merujuk ke CourseLessonModel (Master Data)

  // --- KONTROL VISIBILITAS & JADWAL ---
  final bool isActive; // Jika false, Lesson ini disembunyikan dari kelas ini
  final Timestamp? startDate; // Kapan siswa mulai bisa mengakses/melihat Lesson ini
  final Timestamp? dueDate; // Tenggat waktu (deadline) pengumpulan Task/Quiz

  // --- SETTING KUSTOM PER-KELAS (Opsional tapi berguna) ---
  final int? customPassingScore; // Override passing score kuis khusus kelas ini (opsional)
  final bool isStrictDeadline; // Jika true, siswa tidak bisa submit lewat deadline

  final String? assignedBy; // ID Guru yang mengatur jadwal ini
  final Timestamp? updatedAt;

  ClassroomLessonModel({
    this.id,
    this.classroomId,
    this.courseId,
    this.lessonId,
    this.isActive = true,
    this.startDate,
    this.dueDate,
    this.customPassingScore,
    this.isStrictDeadline = false,
    this.assignedBy,
    this.updatedAt,
  });

  factory ClassroomLessonModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return ClassroomLessonModel(
      id: doc.id,
      classroomId: data['classroom_id'],
      courseId: data['course_id'],
      lessonId: data['lesson_id'],
      isActive: data['is_active'] ?? true,
      startDate: data['start_date'] as Timestamp?,
      dueDate: data['due_date'] as Timestamp?,
      customPassingScore: data['custom_passing_score'],
      isStrictDeadline: data['is_strict_deadline'] ?? false,
      assignedBy: data['assigned_by'],
      updatedAt: data['updated_at'] as Timestamp?,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'classroom_id': classroomId,
      'course_id': courseId,
      'lesson_id': lessonId,
      'is_active': isActive,
      'start_date': startDate,
      'due_date': dueDate,
      'custom_passing_score': customPassingScore,
      'is_strict_deadline': isStrictDeadline,
      'assigned_by': assignedBy,
      'updated_at': FieldValue.serverTimestamp(),
    }..removeWhere((_, v) => v == null);
  }
}
