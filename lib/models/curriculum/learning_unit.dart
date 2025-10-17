import 'package:cloud_firestore/cloud_firestore.dart';

/// Model for LearningUnit as part of the learning hierarchy under a Module.
/// This can be assigned to specific classes via [assignedClassIds], allowing overrides
/// or differences from the parent Module or StudyProgram assignments.
class LearningUnit {
  final String id;
  final String userId;
  final String studyProgramId;
  final String? moduleId;
  final String title;
  final String? lessonPlanUrl;
  final String? lessonPlanContent;
  final String? briefDescription; // Added briefDescription field
  final int order;
  final List<String>? assignedClassIds;
  final DocumentReference? reference;

  LearningUnit({
    required this.id,
    required this.userId,
    required this.studyProgramId,
    required this.moduleId,
    required this.title,
    this.lessonPlanUrl,
    this.lessonPlanContent,
    this.briefDescription, // Added to constructor
    required this.order,
    this.assignedClassIds,
    this.reference,
  });

  Map<String, dynamic> toFirestore() {
    final jsonMap = {
      'id': id,
      'userId': userId,
      'studyProgramId': studyProgramId,
      'moduleId': moduleId,
      'title': title,
      'lessonPlanUrl': lessonPlanUrl,
      'lessonPlanContent': lessonPlanContent,
      'briefDescription': briefDescription, // Added to Firestore map
      'order': order,
      'assignedClassIds': assignedClassIds,
    };
    jsonMap.removeWhere((key, value) => value == null);
    return jsonMap;
  }

  factory LearningUnit.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return LearningUnit(
      id: doc.id,
      userId: data['userId'] as String? ?? '',
      studyProgramId: data['studyProgramId'] as String? ?? '',
      moduleId: data['moduleId'] as String? ?? '',
      title: data['title'] as String? ?? '',
      lessonPlanUrl: data['lessonPlanUrl'] as String?,
      lessonPlanContent: data['lessonPlanContent'] as String?,
      briefDescription: data['briefDescription'] as String?, // Added to fromFirestore
      order: data['order'] as int? ?? 0,
      assignedClassIds: data['assignedClassIds'] != null ? List<String>.from(data['assignedClassIds']) : null,
      reference: doc.reference,
    );
  }

  LearningUnit copyWith({
    String? id,
    String? studyProgramId,
    String? userId,
    String? moduleId,
    String? title,
    String? lessonPlanUrl,
    String? lessonPlanContent,
    String? briefDescription, // Added to copyWith
    int? order,
    List<String>? assignedClassIds,
    DocumentReference? reference,
  }) {
    return LearningUnit(
      id: id ?? this.id,
      studyProgramId: studyProgramId ?? this.studyProgramId,
      userId: userId ?? this.userId,
      moduleId: moduleId ?? this.moduleId,
      title: title ?? this.title,
      lessonPlanUrl: lessonPlanUrl ?? this.lessonPlanUrl,
      lessonPlanContent: lessonPlanContent ?? this.lessonPlanContent,
      briefDescription: briefDescription ?? this.briefDescription, // Added to copyWith
      order: order ?? this.order,
      assignedClassIds: assignedClassIds ?? this.assignedClassIds,
      reference: reference ?? this.reference,
    );
  }

  @override
  bool operator ==(Object other) => identical(this, other) || other is LearningUnit && runtimeType == other.runtimeType && id == other.id && userId == other.userId && moduleId == other.moduleId && title == other.title && order == other.order;

  @override
  int get hashCode => id.hashCode ^ userId.hashCode ^ moduleId.hashCode ^ title.hashCode ^ order.hashCode;
}
