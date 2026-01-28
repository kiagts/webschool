import 'package:cloud_firestore/cloud_firestore.dart';

class AssignmentGraderSubmissionModel {
  final String id;
  final String classroomId;
  final String assignmentId;
  final String userId;
  final String? userName;
  final String? content;
  final String? fileUrl;
  String? feedback;
  final double? grade;
  final Timestamp? timestamp;

  AssignmentGraderSubmissionModel({
    required this.id,
    required this.classroomId,
    required this.assignmentId,
    required this.userId,
    this.userName,
    this.content,
    this.fileUrl,
    this.feedback,
    this.grade,
    this.timestamp,
  });

  factory AssignmentGraderSubmissionModel.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.exists ? doc.data() as Map<String, dynamic> : {};
    return AssignmentGraderSubmissionModel(
      id: data['id'] ?? doc.id,
      classroomId: data['classroom_id'] as String? ?? '',
      assignmentId: data['assignment_id'] as String? ?? '',
      userId: data['user_id'] as String? ?? '',
      userName: data['user_name'] as String?,
      content: data['content'] as String?,
      fileUrl: data['file_url'] as String?,
      feedback: data['feedback'] as String?,
      grade: (data['grade'] as num?)?.toDouble(),
      timestamp: data['timestamp'] is Timestamp ? data['timestamp'] as Timestamp : Timestamp.now(),
    );
  }

  Map<String, dynamic> toFirestore() {
    final Map<String, dynamic> jsonMap = {
      'id': id,
      'classroom_id': classroomId,
      'assignment_id': assignmentId,
      'user_id': userId,
      'user_name': userName,
      'content': content,
      'file_url': fileUrl,
      'feedback': feedback,
      'grade': grade,
      'timestamp': timestamp,
    };
    return jsonMap;
  }

  // --- ADD THIS METHOD ---
  AssignmentGraderSubmissionModel copyWith({
    String? id,
    String? classroomId,
    String? assignmentId,
    String? userId,
    String? userName,
    String? content,
    String? fileUrl,
    String? feedback,
    double? grade,
    Timestamp? timestamp,
  }) {
    return AssignmentGraderSubmissionModel(
      id: id ?? this.id,
      classroomId: classroomId ?? this.classroomId,
      assignmentId: assignmentId ?? this.assignmentId,
      userId: userId ?? this.userId,
      userName: userName ?? this.userName,
      content: content ?? this.content,
      fileUrl: fileUrl ?? this.fileUrl,
      feedback: feedback ?? this.feedback,
      grade: grade ?? this.grade,
      timestamp: timestamp ?? this.timestamp,
    );
  }
}
