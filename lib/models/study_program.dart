import 'package:cloud_firestore/cloud_firestore.dart';

class StudyProgram {
  final String id;
  final String userId;
  final String subjectId;
  final String name;
  final String academicYear;
  final String? syllabusUrl;
  final List<String> objectives;
  final List<String> assignedClassIds;
  final Timestamp createdAt;
  final Timestamp updatedAt;

  StudyProgram({
    required this.id,
    required this.userId,
    required this.subjectId,
    required this.name,
    required this.academicYear,
    this.syllabusUrl,
    this.objectives = const [],
    this.assignedClassIds = const [],
    required this.createdAt,
    required this.updatedAt,
  });

  Map<String, dynamic> toFirebase() {
    return {
      'userId': userId,
      'subjectId': subjectId,
      'name': name,
      'academicYear': academicYear,
      'syllabusUrl': syllabusUrl,
      'objectives': objectives,
      'assignedClassIds': assignedClassIds,
      'createdAt': createdAt,
      'updatedAt': updatedAt,
    };
  }

  factory StudyProgram.fromFirebase(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return StudyProgram(
      id: doc.id,
      userId: data['userId'],
      subjectId: data['subjectId'],
      name: data['name'],
      academicYear: data['academicYear'],
      syllabusUrl: data['syllabusUrl'],
      objectives: List<String>.from(data['objectives'] ?? []),
      assignedClassIds: List<String>.from(data['assignedClassIds'] ?? []),
      createdAt: data['createdAt'] as Timestamp,
      updatedAt: data['updatedAt'] as Timestamp,
    );
  }

  StudyProgram copyWith({
    String? id,
    String? userId,
    String? subjectId,
    String? name,
    String? academicYear,
    String? syllabusUrl,
    List<String>? objectives,
    List<String>? assignedClassIds,
    Timestamp? createdAt,
    Timestamp? updatedAt,
  }) {
    return StudyProgram(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      subjectId: subjectId ?? this.subjectId,
      name: name ?? this.name,
      academicYear: academicYear ?? this.academicYear,
      syllabusUrl: syllabusUrl ?? this.syllabusUrl,
      objectives: objectives ?? this.objectives,
      assignedClassIds: assignedClassIds ?? this.assignedClassIds,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
