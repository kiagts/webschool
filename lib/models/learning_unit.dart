import 'package:cloud_firestore/cloud_firestore.dart';

class LearningUnit {
  final String id;
  final String userId;
  final String moduleId;
  final String title;
  final String? lessonPlanUrl;
  final String? lessonPlanContent;
  final int order;

  LearningUnit({
    required this.id,
    required this.userId,
    required this.moduleId,
    required this.title,
    this.lessonPlanUrl,
    this.lessonPlanContent,
    required this.order,
  });

  Map<String, dynamic> toFirebase() {
    return {
      'id': id,
      'userId': userId,
      'moduleId': moduleId,
      'title': title,
      'lessonPlanUrl': lessonPlanUrl,
      'lessonPlanContent': lessonPlanContent,
      'order': order,
    };
  }

  factory LearningUnit.fromFirebase(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return LearningUnit(
      id: data['id'],
      userId: data['userId'],
      moduleId: data['moduleId'],
      title: data['title'],
      lessonPlanUrl: data['lessonPlanUrl'],
      lessonPlanContent: data['lessonPlanContent'],
      order: data['order'],
    );
  }

  LearningUnit copyWith({
    String? id,
    String? userId,
    String? moduleId,
    String? title,
    String? lessonPlanUrl,
    String? lessonPlanContent,
    int? order,
  }) {
    return LearningUnit(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      moduleId: moduleId ?? this.moduleId,
      title: title ?? this.title,
      lessonPlanUrl: lessonPlanUrl ?? this.lessonPlanUrl,
      lessonPlanContent: lessonPlanContent ?? this.lessonPlanContent,
      order: order ?? this.order,
    );
  }
}
