import 'package:cloud_firestore/cloud_firestore.dart';

class UserActivity {
  final String userId;
  final String activityId;
  final String studyProgramId; // Tambahan
  final String classId;
  final String status; // "started", "completed"
  final Timestamp? accessedAt;
  final Timestamp? completedAt;

  UserActivity({
    required this.userId,
    required this.activityId,
    required this.studyProgramId, // wajib isi
    required this.classId,
    required this.status,
    this.accessedAt,
    this.completedAt,
  });

  Map<String, dynamic> toFirebase() {
    return {
      'userId': userId,
      'activityId': activityId,
      'studyProgramId': studyProgramId, // simpan langsung
      'classId': classId,
      'status': status,
      'accessedAt': accessedAt,
      'completedAt': completedAt,
    };
  }

  factory UserActivity.fromFirebase(Map<String, dynamic> map) {
    return UserActivity(
      userId: map['userId'] ?? '',
      activityId: map['activityId'] ?? '',
      studyProgramId: map['studyProgramId'] ?? '',
      classId: map['classId'] ?? '',
      status: map['status'] ?? 'started',
      accessedAt: map['accessedAt'],
      completedAt: map['completedAt'],
    );
  }

  UserActivity copyWith({
    String? userId,
    String? activityId,
    String? studyProgramId,
    String? classId,
    String? status,
    Timestamp? accessedAt,
    Timestamp? completedAt,
  }) {
    return UserActivity(
      userId: userId ?? this.userId,
      activityId: activityId ?? this.activityId,
      studyProgramId: studyProgramId ?? this.studyProgramId,
      classId: classId ?? this.classId,
      status: status ?? this.status,
      accessedAt: accessedAt ?? this.accessedAt,
      completedAt: completedAt ?? this.completedAt,
    );
  }
}
