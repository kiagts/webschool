import 'package:cloud_firestore/cloud_firestore.dart';

class Module {
  final String id;
  final String userId;
  final String studyProgramId;
  final String title;
  final String? lessonPlanUrl;
  final String? lessonPlanContent;
  final int order;

  Module({
    required this.id,
    required this.userId,
    required this.studyProgramId,
    required this.title,
    this.lessonPlanUrl,
    this.lessonPlanContent,
    required this.order,
  });

  Map<String, dynamic> toFirebase() {
    return {
      'id': id,
      'userId': userId,
      'studyProgramId': studyProgramId,
      'title': title,
      'lessonPlanUrl': lessonPlanUrl,
      'lessonPlanContent': lessonPlanContent,
      'order': order,
    };
  }

  factory Module.fromFirebase(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return Module(
      id: data['id'],
      userId: data['userId'],
      studyProgramId: data['studyProgramId'],
      title: data['title'],
      lessonPlanUrl: data['lessonPlanUrl'],
      lessonPlanContent: data['lessonPlanContent'],
      order: data['order'],
    );
  }

  Module copyWith({
    String? id,
    String? userId,
    String? studyProgramId,
    String? title,
    String? lessonPlanUrl,
    String? lessonPlanContent,
    int? order,
  }) {
    return Module(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      studyProgramId: studyProgramId ?? this.studyProgramId,
      title: title ?? this.title,
      lessonPlanUrl: lessonPlanUrl ?? this.lessonPlanUrl,
      lessonPlanContent: lessonPlanContent ?? this.lessonPlanContent,
      order: order ?? this.order,
    );
  }
}
