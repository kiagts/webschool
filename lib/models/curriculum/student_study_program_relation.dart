import 'package:cloud_firestore/cloud_firestore.dart';

class StudentStudyProgramRelation {
  final String id; // Unique ID for the relation (e.g., studentId_studyProgramId)
  final String studentId;
  final String studyProgramId;
  final String classroomId;
  final List<ActivityProgress> activityProgress;
  final Timestamp createdAt;
  final Timestamp updatedAt;

  StudentStudyProgramRelation({
    required this.id,
    required this.studentId,
    required this.studyProgramId,
    required this.classroomId,
    this.activityProgress = const [],
    required this.createdAt,
    required this.updatedAt,
  });

  Map<String, dynamic> toFirestore() {
    return {
      'id': id,
      'studentId': studentId,
      'studyProgramId': studyProgramId,
      'classroomId': classroomId,
      'activityProgress': activityProgress.map((progress) => progress.toFirestore()).toList(),
      'createdAt': createdAt,
      'updatedAt': updatedAt,
    }..removeWhere((key, value) => value == null);
  }

  factory StudentStudyProgramRelation.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return StudentStudyProgramRelation(
      id: doc.id,
      studentId: data['studentId'] ?? '',
      studyProgramId: data['studyProgramId'] ?? '',
      classroomId: data['classroomId'] ?? '',
      activityProgress: (data['activityProgress'] as List<dynamic>? ?? []).map((item) => ActivityProgress.fromFirestore(item as Map<String, dynamic>)).toList(),
      createdAt: data['createdAt'] as Timestamp? ?? Timestamp.now(),
      updatedAt: data['updatedAt'] as Timestamp? ?? Timestamp.now(),
    );
  }

  // Add copyWith method
  StudentStudyProgramRelation copyWith({
    String? id,
    String? studentId,
    String? studyProgramId,
    String? classroomId,
    List<ActivityProgress>? activityProgress,
    Timestamp? createdAt,
    Timestamp? updatedAt,
  }) {
    return StudentStudyProgramRelation(
      id: id ?? this.id,
      studentId: studentId ?? this.studentId,
      studyProgramId: studyProgramId ?? this.studyProgramId,
      classroomId: classroomId ?? this.classroomId,
      activityProgress: activityProgress ?? this.activityProgress,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

class ActivityProgress {
  final String activityId;
  final Timestamp firstAccessedAt;
  final Timestamp? lastAccessedAt;
  final int totalTimeSpentSeconds; // Total time spent in seconds
  final bool isLearned; // Marked as learned if time spent >= 5 minutes

  ActivityProgress({
    required this.activityId,
    required this.firstAccessedAt,
    this.lastAccessedAt,
    this.totalTimeSpentSeconds = 0,
    this.isLearned = false,
  });

  Map<String, dynamic> toFirestore() {
    return {
      'activityId': activityId,
      'firstAccessedAt': firstAccessedAt,
      'lastAccessedAt': lastAccessedAt,
      'totalTimeSpentSeconds': totalTimeSpentSeconds,
      'isLearned': isLearned,
    }..removeWhere((key, value) => value == null);
  }

  factory ActivityProgress.fromFirestore(Map<String, dynamic> data) {
    return ActivityProgress(
      activityId: data['activityId'] ?? '',
      firstAccessedAt: data['firstAccessedAt'] as Timestamp? ?? Timestamp.now(),
      lastAccessedAt: data['lastAccessedAt'] as Timestamp?,
      totalTimeSpentSeconds: data['totalTimeSpentSeconds'] ?? 0,
      isLearned: data['isLearned'] ?? false,
    );
  }
}
