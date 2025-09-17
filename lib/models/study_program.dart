import 'package:cloud_firestore/cloud_firestore.dart';

/// Model for StudyProgram as a learning template.
/// This serves as a master template that can be assigned to multiple classes via [assignedClassIds].
class StudyProgram {
  final String id;
  final String userId;
  final String subjectId;
  final String name;
  final String academicYear;
  final String? syllabusUrl;
  final String? image; // Added image field
  final List<String> objectives;
  final List<String> assignedClassIds;
  final Timestamp createdAt;
  final Timestamp updatedAt;
  final DocumentReference? reference; // Stores the Firestore document reference for easy updates/deletes.

  StudyProgram({
    required this.id,
    required this.userId,
    required this.subjectId,
    required this.name,
    required this.academicYear,
    this.syllabusUrl,
    this.image, // Added to constructor
    this.objectives = const [],
    this.assignedClassIds = const [],
    required this.createdAt,
    required this.updatedAt,
    this.reference, // Optional, populated during fromFirestore.
  });

  /// Converts the object to a Map for saving to Firestore.
  /// Skips null fields to optimize storage.
  Map<String, dynamic> toFirestore() {
    final jsonMap = {
      'userId': userId,
      'subjectId': subjectId,
      'name': name,
      'academicYear': academicYear,
      'syllabusUrl': syllabusUrl,
      'image': image, // Added to Firestore map
      'objectives': objectives,
      'assignedClassIds': assignedClassIds,
      'createdAt': createdAt,
      'updatedAt': updatedAt,
    };
    jsonMap.removeWhere((key, value) => value == null); // Remove any null values
    return jsonMap;
  }

  /// Factory constructor to create an instance from a Firestore DocumentSnapshot.
  /// Handles missing data with default values to prevent crashes.
  factory StudyProgram.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {}; // Fallback to empty map if data is null.
    return StudyProgram(
      id: doc.id,
      userId: data['userId'] as String? ?? '', // Default to empty string if missing.
      subjectId: data['subjectId'] as String? ?? '',
      name: data['name'] as String? ?? '',
      academicYear: data['academicYear'] as String? ?? '',
      syllabusUrl: data['syllabusUrl'] as String?,
      image: data['image'] as String?, // Added image field
      objectives: List<String>.from(data['objectives'] ?? []),
      assignedClassIds: List<String>.from(data['assignedClassIds'] ?? []),
      createdAt: data['createdAt'] as Timestamp? ?? Timestamp.now(),
      updatedAt: data['updatedAt'] as Timestamp? ?? Timestamp.now(),
      reference: doc.reference, // Store the document reference.
    );
  }

  /// Creates a copy of the object with optional overrides (immutable update pattern).
  StudyProgram copyWith({
    String? id,
    String? userId,
    String? subjectId,
    String? name,
    String? academicYear,
    String? syllabusUrl,
    String? image, // Added to copyWith
    List<String>? objectives,
    List<String>? assignedClassIds,
    Timestamp? createdAt,
    Timestamp? updatedAt,
    DocumentReference? reference,
  }) {
    return StudyProgram(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      subjectId: subjectId ?? this.subjectId,
      name: name ?? this.name,
      academicYear: academicYear ?? this.academicYear,
      syllabusUrl: syllabusUrl ?? this.syllabusUrl,
      image: image ?? this.image, // Added to copyWith
      objectives: objectives ?? this.objectives,
      assignedClassIds: assignedClassIds ?? this.assignedClassIds,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      reference: reference ?? this.reference,
    );
  }

  // Overrides equality for comparing objects (based on key fields).
  @override
  bool operator ==(Object other) => identical(this, other) || other is StudyProgram && runtimeType == other.runtimeType && id == other.id && userId == other.userId && subjectId == other.subjectId && name == other.name && academicYear == other.academicYear;

  @override
  int get hashCode => id.hashCode ^ userId.hashCode ^ subjectId.hashCode ^ name.hashCode ^ academicYear.hashCode;
}
