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
      'timestamp': timestamp ?? FieldValue.serverTimestamp(),
    };
    jsonMap.removeWhere((key, value) => value == null);
    return jsonMap;
  }
}
