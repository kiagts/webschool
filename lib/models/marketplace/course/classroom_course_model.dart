import 'package:cloud_firestore/cloud_firestore.dart';

class ClassroomCourseModel {
  final String? id;
  final String? classroomId; // Relasi ke Kelas (misal: Kelas 10A)
  final String? courseId; // Relasi ke Master Course (misal: Biologi Semester 1)
  final String? assignedBy; // ID Guru yang menugaskan
  final bool isActive; // Jika false, siswa di kelas belum bisa melihatnya
  final Timestamp? assignedAt;

  ClassroomCourseModel({
    this.id,
    this.classroomId,
    this.courseId,
    this.assignedBy,
    this.isActive = true,
    this.assignedAt,
  });

  factory ClassroomCourseModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return ClassroomCourseModel(
      id: doc.id,
      classroomId: data['classroom_id'],
      courseId: data['course_id'],
      assignedBy: data['assigned_by'],
      isActive: data['is_active'] ?? true,
      assignedAt: data['assigned_at'] as Timestamp?,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'classroom_id': classroomId,
      'course_id': courseId,
      'assigned_by': assignedBy,
      'is_active': isActive,
      'assigned_at': assignedAt ?? FieldValue.serverTimestamp(),
    }..removeWhere((_, v) => v == null);
  }
}
