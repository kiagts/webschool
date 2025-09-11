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
  final int order;
  final List<String>? assignedClassIds; // Added to allow class-specific assignments.
  final DocumentReference? reference; // Stores the Firestore document reference for easy updates/deletes.

  LearningUnit({
    required this.id,
    required this.userId,
    required this.studyProgramId,
    required this.moduleId,
    required this.title,
    this.lessonPlanUrl,
    this.lessonPlanContent,
    required this.order,
    this.assignedClassIds, // Optional, allows null or empty list for unassigned units.
    this.reference, // Optional, populated during fromFirestore.
  });

  /// Converts the object to a Map for saving to Firestore.
  /// Skips null fields to optimize storage.
  Map<String, dynamic> toFirestore() {
    final jsonMap = {
      'id': id,
      'userId': userId,
      'studyProgramId': studyProgramId,
      'moduleId': moduleId,
      'title': title,
      'lessonPlanUrl': lessonPlanUrl,
      'lessonPlanContent': lessonPlanContent,
      'order': order,
      'assignedClassIds': assignedClassIds, // Include assignedClassIds, null is valid.
    };
    jsonMap.removeWhere((key, value) => value == null); // Remove any null values.
    return jsonMap;
  }

  /// Factory constructor to create an instance from a Firestore DocumentSnapshot.
  /// Handles missing data with default values to prevent crashes.
  factory LearningUnit.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {}; // Fallback to empty map if data is null.
    return LearningUnit(
      id: doc.id, // Use doc.id for accuracy.
      userId: data['userId'] as String? ?? '', // Default to empty string if missing.
      studyProgramId: data['studyProgramId'] as String? ?? '',
      moduleId: data['moduleId'] as String? ?? '',
      title: data['title'] as String? ?? '',
      lessonPlanUrl: data['lessonPlanUrl'] as String?,
      lessonPlanContent: data['lessonPlanContent'] as String?,
      order: data['order'] as int? ?? 0,
      assignedClassIds: data['assignedClassIds'] != null ? List<String>.from(data['assignedClassIds']) : null, // Handle null or populated assignedClassIds.
      reference: doc.reference, // Store the document reference.
    );
  }

  /// Creates a copy of the object with optional overrides (immutable update pattern).
  LearningUnit copyWith({
    String? id,
    String? studyProgramId,
    String? userId,
    String? moduleId,
    String? title,
    String? lessonPlanUrl,
    String? lessonPlanContent,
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
      order: order ?? this.order,
      assignedClassIds: assignedClassIds ?? this.assignedClassIds,
      reference: reference ?? this.reference,
    );
  }

  // Overrides equality for comparing objects (based on key fields).
  @override
  bool operator ==(Object other) => identical(this, other) || other is LearningUnit && runtimeType == other.runtimeType && id == other.id && userId == other.userId && moduleId == other.moduleId && title == other.title && order == other.order;

  @override
  int get hashCode => id.hashCode ^ userId.hashCode ^ moduleId.hashCode ^ title.hashCode ^ order.hashCode;
}
