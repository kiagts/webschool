import 'package:cloud_firestore/cloud_firestore.dart';

class CourseSectionModel {
  final String? id;
  final String? courseId; // Relasi ke Course
  final String? title;
  final String? description;
  final int order; // Urutan section (Bab 1, Bab 2, dst)
  final Timestamp? createdAt;

  CourseSectionModel({
    this.id,
    this.courseId,
    this.title,
    this.description,
    this.order = 0,
    this.createdAt,
  });

  factory CourseSectionModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return CourseSectionModel(
      id: doc.id,
      courseId: data['course_id'],
      title: data['title'],
      description: data['description'],
      order: data['order'] ?? 0,
      createdAt: data['created_at'] as Timestamp?,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'course_id': courseId,
      'title': title,
      'description': description,
      'order': order,
      'created_at': createdAt ?? FieldValue.serverTimestamp(),
    }..removeWhere((_, v) => v == null);
  }
}
