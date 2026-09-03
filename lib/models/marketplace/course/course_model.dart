import 'package:cloud_firestore/cloud_firestore.dart';

enum CourseLevel { beginner, intermediate, advanced, all }

enum CourseStatus { draft, published, archived }

class CourseModel {
  final String? id;
  final String? institutionId; // Jika terkait dengan institusi
  final String? instructorId;
  final String? instructorName; // Denormalized untuk UI cepat
  final String? title;
  final String? description;
  final String? thumbnailUrl;
  final CourseLevel? level;
  final CourseStatus? status;
  final double? price;
  final bool isFree;
  final int totalSections;
  final int totalLessons;
  final Timestamp? createdAt;

  CourseModel({
    this.id,
    this.institutionId,
    this.instructorId,
    this.instructorName,
    this.title,
    this.description,
    this.thumbnailUrl,
    this.level = CourseLevel.beginner,
    this.status = CourseStatus.draft,
    this.price = 0.0,
    this.isFree = true,
    this.totalSections = 0,
    this.totalLessons = 0,
    this.createdAt,
  });

  factory CourseModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return CourseModel(
      id: doc.id,
      institutionId: data['institution_id'],
      instructorId: data['instructor_id'],
      instructorName: data['instructor_name'],
      title: data['title'],
      description: data['description'],
      thumbnailUrl: data['thumbnail_url'],
      level: _parseLevel(data['level']),
      status: _parseStatus(data['status']),
      price: (data['price'] ?? 0).toDouble(),
      isFree: data['is_free'] ?? true,
      totalSections: data['total_sections'] ?? 0,
      totalLessons: data['total_lessons'] ?? 0,
      createdAt: data['created_at'] as Timestamp?,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'institution_id': institutionId,
      'instructor_id': instructorId,
      'instructor_name': instructorName,
      'title': title,
      'description': description,
      'thumbnail_url': thumbnailUrl,
      'level': level?.name,
      'status': status?.name,
      'price': price,
      'is_free': isFree,
      'total_sections': totalSections,
      'total_lessons': totalLessons,
      'created_at': createdAt ?? FieldValue.serverTimestamp(),
    }..removeWhere((_, v) => v == null);
  }

  static CourseLevel _parseLevel(String? val) => CourseLevel.values.firstWhere((e) => e.name == val, orElse: () => CourseLevel.beginner);
  static CourseStatus _parseStatus(String? val) => CourseStatus.values.firstWhere((e) => e.name == val, orElse: () => CourseStatus.draft);
}
