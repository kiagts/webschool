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
  final int order;
  final List<String> assignedClassIds;
  final DocumentReference? reference; // Stores the Firestore document reference for easy updates/deletes.

  Module({
    required this.id,
    required this.userId,
    required this.studyProgramId,
    required this.title,
    this.lessonPlanUrl,
    this.lessonPlanContent,
    required this.order,
    this.assignedClassIds = const [],
    this.reference, // Optional, populated during fromFirestore.
  });

  /// Converts the object to a Map for saving to Firestore.
  /// Skips null fields to optimize storage.
  Map<String, dynamic> toFirestore() {
    final jsonMap = {
      'userId': userId,
      'studyProgramId': studyProgramId,
      'title': title,
      'lessonPlanUrl': lessonPlanUrl,
      'lessonPlanContent': lessonPlanContent,
      'order': order,
      'assignedClassIds': assignedClassIds,
    };
    jsonMap.removeWhere((key, value) => value == null); // Remove any null values.
    return jsonMap;
  }

  /// Factory constructor to create an instance from a Firestore DocumentSnapshot.
  /// Handles missing data with default values to prevent crashes.
  factory Module.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {}; // Fallback to empty map if data is null.
    return Module(
      id: doc.id, // Use doc.id instead of data['id'] for accuracy.
      userId: data['userId'] as String? ?? '', // Default to empty string if missing.
      studyProgramId: data['studyProgramId'] as String? ?? '',
      title: data['title'] as String? ?? '',
      lessonPlanUrl: data['lessonPlanUrl'] as String?,
      lessonPlanContent: data['lessonPlanContent'] as String?,
      order: data['order'] as int? ?? 0,
      assignedClassIds: List<String>.from(data['assignedClassIds'] ?? []),
      reference: doc.reference, // Store the document reference.
    );
  }

  /// Creates a copy of the object with optional overrides (immutable update pattern).
  Module copyWith({
    String? id,
    String? userId,
    String? studyProgramId,
    String? title,
    String? lessonPlanUrl,
    String? lessonPlanContent,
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
      order: order ?? this.order,
      assignedClassIds: assignedClassIds ?? this.assignedClassIds,
      reference: reference ?? this.reference,
    );
  }

  // Overrides equality for comparing objects (based on key fields).
  @override
  bool operator ==(Object other) => identical(this, other) || other is Module && runtimeType == other.runtimeType && id == other.id && userId == other.userId && studyProgramId == other.studyProgramId && title == other.title && order == other.order;

  @override
  int get hashCode => id.hashCode ^ userId.hashCode ^ studyProgramId.hashCode ^ title.hashCode ^ order.hashCode;
}
