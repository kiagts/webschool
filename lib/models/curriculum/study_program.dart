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
  final String? image;
  final String? briefDescription; // Added briefDescription field
  final List<String> objectives;
  final List<String> assignedClassIds;
  final Timestamp createdAt;
  final Timestamp updatedAt;
  final DocumentReference? reference;

  StudyProgram({
    required this.id,
    required this.userId,
    required this.subjectId,
    required this.name,
    required this.academicYear,
    this.syllabusUrl,
    this.image,
    this.briefDescription, // Added to constructor
    this.objectives = const [],
    this.assignedClassIds = const [],
    required this.createdAt,
    required this.updatedAt,
    this.reference,
  });

  Map<String, dynamic> toFirestore() {
    final jsonMap = {
      'id': id,
      'userId': userId,
      'subjectId': subjectId,
      'name': name,
      'academicYear': academicYear,
      'syllabusUrl': syllabusUrl,
      'image': image,
      'briefDescription': briefDescription, // Added to Firestore map
      'objectives': objectives,
      'assignedClassIds': assignedClassIds,
      'createdAt': createdAt,
      'updatedAt': updatedAt,
    };
    jsonMap.removeWhere((key, value) => value == null);
    return jsonMap;
  }

  factory StudyProgram.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return StudyProgram(
      id: data['id'] ?? doc.id,
      userId: data['userId'] as String? ?? '',
      subjectId: data['subjectId'] as String? ?? '',
      name: data['name'] as String? ?? '',
      academicYear: data['academicYear'] as String? ?? '',
      syllabusUrl: data['syllabusUrl'] as String?,
      image: data['image'] as String?,
      briefDescription: data['briefDescription'] as String?, // Added to fromFirestore
      objectives: List<String>.from(data['objectives'] ?? []),
      assignedClassIds: List<String>.from(data['assignedClassIds'] ?? []),
      createdAt: data['createdAt'] as Timestamp? ?? Timestamp.now(),
      updatedAt: data['updatedAt'] as Timestamp? ?? Timestamp.now(),
      reference: doc.reference,
    );
  }

  StudyProgram copyWith({
    String? id,
    String? userId,
    String? subjectId,
    String? name,
    String? academicYear,
    String? syllabusUrl,
    String? image,
    String? briefDescription, // Added to copyWith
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
      image: image ?? this.image,
      briefDescription: briefDescription ?? this.briefDescription, // Added to copyWith
      objectives: objectives ?? this.objectives,
      assignedClassIds: assignedClassIds ?? this.assignedClassIds,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      reference: reference ?? this.reference,
    );
  }

  @override
  bool operator ==(Object other) => identical(this, other) || other is StudyProgram && runtimeType == other.runtimeType && id == other.id && userId == other.userId && subjectId == other.subjectId && name == other.name && academicYear == other.academicYear;

  @override
  int get hashCode => id.hashCode ^ userId.hashCode ^ subjectId.hashCode ^ name.hashCode ^ academicYear.hashCode;
}
