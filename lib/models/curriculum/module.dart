import 'package:cloud_firestore/cloud_firestore.dart';

/// Model for Module as part of the learning hierarchy under a StudyProgram.
/// This represents a module that can be assigned to multiple classes via [assignedClassIds],
/// allowing overrides or differences from the parent StudyProgram's assignments.
class Module {
  final String id;
  final String userId;
  final String studyProgramId;
  final String title;
  final String? lessonPlanUrl;
  final String? lessonPlanContent;
  final String? briefDescription; // Added briefDescription field
  final int order;
  final List<String> assignedClassIds;
  final DocumentReference? reference;

  Module({
    required this.id,
    required this.userId,
    required this.studyProgramId,
    required this.title,
    this.lessonPlanUrl,
    this.lessonPlanContent,
    this.briefDescription, // Added to constructor
    required this.order,
    this.assignedClassIds = const [],
    this.reference,
  });

  Map<String, dynamic> toFirestore() {
    final jsonMap = {
      'userId': userId,
      'studyProgramId': studyProgramId,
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

  factory Module.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return Module(
      id: doc.id,
      userId: data['userId'] as String? ?? '',
      studyProgramId: data['studyProgramId'] as String? ?? '',
      title: data['title'] as String? ?? '',
      lessonPlanUrl: data['lessonPlanUrl'] as String?,
      lessonPlanContent: data['lessonPlanContent'] as String?,
      briefDescription: data['briefDescription'] as String?, // Added to fromFirestore
      order: data['order'] as int? ?? 0,
      assignedClassIds: List<String>.from(data['assignedClassIds'] ?? []),
      reference: doc.reference,
    );
  }

  Module copyWith({
    String? id,
    String? userId,
    String? studyProgramId,
    String? title,
    String? lessonPlanUrl,
    String? lessonPlanContent,
    String? briefDescription, // Added to copyWith
    int? order,
    List<String>? assignedClassIds,
    DocumentReference? reference,
  }) {
    return Module(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      studyProgramId: studyProgramId ?? this.studyProgramId,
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
  bool operator ==(Object other) => identical(this, other) || other is Module && runtimeType == other.runtimeType && id == other.id && userId == other.userId && studyProgramId == other.studyProgramId && title == other.title && order == other.order;

  @override
  int get hashCode => id.hashCode ^ userId.hashCode ^ studyProgramId.hashCode ^ title.hashCode ^ order.hashCode;
}
