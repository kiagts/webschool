import 'package:cloud_firestore/cloud_firestore.dart';

// Class for SubmissionData
class SubmissionData {
  final String content;
  final String type;

  SubmissionData({
    required this.content,
    required this.type,
  });

  factory SubmissionData.fromMap(Map<String, dynamic> map) {
    return SubmissionData(
      content: map['content'] as String? ?? '',
      type: map['type'] as String? ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'content': content,
      'type': type,
    };
  }
}

// Class for RevisionData
class RevisionData {
  final String content;
  final String type;

  RevisionData({
    required this.content,
    required this.type,
  });

  factory RevisionData.fromMap(Map<String, dynamic> map) {
    return RevisionData(
      content: map['content'] as String? ?? '',
      type: map['type'] as String? ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'content': content,
      'type': type,
    };
  }
}

// Class for Attachment
class Attachment {
  final String data;
  final String type;

  Attachment({
    required this.data,
    required this.type,
  });

  factory Attachment.fromMap(Map<String, dynamic> map) {
    return Attachment(
      data: map['data'] as String? ?? '',
      type: map['type'] as String? ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'data': data,
      'type': type,
    };
  }
}

// Class for SubmissionLog
class SubmissionLog {
  final String status;
  final Timestamp timestamp;
  final String userId;

  SubmissionLog({
    required this.status,
    required this.timestamp,
    required this.userId,
  });

  factory SubmissionLog.fromMap(Map<String, dynamic> map) {
    return SubmissionLog(
      status: map['status'] as String? ?? '',
      timestamp: map['timestamp'] is Timestamp ? map['timestamp'] as Timestamp : Timestamp.now(),
      userId: map['userId'] as String? ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'status': status,
      'timestamp': timestamp,
      'userId': userId,
    };
  }
}

// Updated TaskSubmission class
class TaskSubmission {
  String? id;
  final String classroomId; // Made non-nullable
  final String activityId; // Made non-nullable
  final String programId; // Made non-nullable
  List<String>? studentIds;
  String? submittedBy;
  List<SubmissionData>? submissionData;
  List<RevisionData>? revisionData;
  List<SubmissionLog>? submissionLog;
  List<Attachment>? attachments;
  Timestamp? submittedAt;
  Timestamp? editedAt;
  Timestamp? reviewedAt;
  String? status;
  int? grade;
  String? feedback;
  List<Map<String, dynamic>>? rubrics;
  String? runningYear;
  String? groupId; // New field for group ID
  bool? isGroupTask; // New field to indicate group task

  TaskSubmission({
    this.id,
    required this.classroomId,
    required this.activityId,
    required this.programId,
    this.studentIds,
    this.submittedBy,
    this.submissionData,
    this.revisionData,
    this.submissionLog,
    this.attachments,
    this.submittedAt,
    this.editedAt,
    this.reviewedAt,
    this.status = 'pending',
    this.grade,
    this.feedback,
    this.rubrics,
    this.runningYear,
    this.groupId,
    this.isGroupTask,
  });

  factory TaskSubmission.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return TaskSubmission(
      id: data['id'] ?? doc.id,
      classroomId: data['classroomId'] as String? ?? '',
      activityId: data['activityId'] as String? ?? '',
      programId: data['studyProgramId'] as String? ?? '',
      studentIds: data['studentIds'] is List ? List<String>.from(data['studentIds'].map((e) => e as String? ?? '')) : null,
      submittedBy: data['submittedBy'] as String? ?? '',
      submissionData: data['submissionData'] is List ? List<SubmissionData>.from(data['submissionData'].map((e) => SubmissionData.fromMap(e as Map<String, dynamic>))) : null,
      revisionData: data['revisionData'] is List ? List<RevisionData>.from(data['revisionData'].map((e) => RevisionData.fromMap(e as Map<String, dynamic>))) : null,
      submissionLog: data['submissionLog'] is List ? List<SubmissionLog>.from(data['submissionLog'].map((e) => SubmissionLog.fromMap(e as Map<String, dynamic>))) : null,
      attachments: data['attachments'] is List ? List<Attachment>.from(data['attachments'].map((e) => Attachment.fromMap(e as Map<String, dynamic>))) : null,
      submittedAt: data['submittedAt'] is Timestamp ? data['submittedAt'] as Timestamp : null,
      editedAt: data['editedAt'] is Timestamp ? data['editedAt'] as Timestamp : null,
      reviewedAt: data['reviewedAt'] is Timestamp ? data['reviewedAt'] as Timestamp : null,
      status: data['status'] as String? ?? 'pending',
      grade: int.tryParse('${data['grade']}'),
      feedback: data['feedback'] as String?,
      rubrics: data['rubrics'] is List ? List<Map<String, dynamic>>.from(data['rubrics'].map((e) => Map<String, dynamic>.from(e as Map))) : null,
      runningYear: data['runningYear'] as String? ?? '',
      groupId: data['groupId'] as String?,
      isGroupTask: data['isGroupTask'] as bool?,
    );
  }

  Map<String, dynamic> toFirestore() {
    final Map<String, dynamic> jsonMap = {
      'id': id,
      'classroomId': classroomId,
      'activityId': activityId,
      'studyProgramId': programId,
      'studentIds': studentIds,
      'submittedBy': submittedBy,
      'submissionData': submissionData?.map((e) => e.toMap()).toList(),
      'revisionData': revisionData?.map((e) => e.toMap()).toList(),
      'submissionLog': submissionLog?.map((e) => e.toMap()).toList(),
      'attachments': attachments?.map((e) => e.toMap()).toList(),
      'submittedAt': submittedAt,
      'editedAt': editedAt,
      'reviewedAt': reviewedAt,
      'status': status,
      'grade': grade,
      'feedback': feedback,
      'rubrics': rubrics,
      'runningYear': runningYear,
      'groupId': groupId,
      'isGroupTask': isGroupTask,
    };
    jsonMap.removeWhere((key, value) => value == null);
    return jsonMap;
  }

  TaskSubmission copyWith({
    String? id,
    String? classroomId,
    String? activityId,
    String? programId,
    List<String>? studentIds,
    String? submittedBy,
    List<SubmissionData>? submissionData,
    List<RevisionData>? revisionData,
    List<SubmissionLog>? submissionLog,
    List<Attachment>? attachments,
    Timestamp? submittedAt,
    Timestamp? editedAt,
    Timestamp? reviewedAt,
    String? status,
    int? grade,
    String? feedback,
    List<Map<String, dynamic>>? rubrics,
    String? runningYear,
    String? groupId,
    bool? isGroupTask,
  }) {
    return TaskSubmission(
      id: id ?? this.id,
      classroomId: classroomId ?? this.classroomId,
      activityId: activityId ?? this.activityId,
      programId: programId ?? this.programId,
      studentIds: studentIds ?? this.studentIds,
      submittedBy: submittedBy ?? this.submittedBy,
      submissionData: submissionData ?? this.submissionData,
      revisionData: revisionData ?? this.revisionData,
      submissionLog: submissionLog ?? this.submissionLog,
      attachments: attachments ?? this.attachments,
      submittedAt: submittedAt ?? this.submittedAt,
      editedAt: editedAt ?? this.editedAt,
      reviewedAt: reviewedAt ?? this.reviewedAt,
      status: status ?? this.status,
      grade: grade ?? this.grade,
      feedback: feedback ?? this.feedback,
      rubrics: rubrics ?? this.rubrics,
      runningYear: runningYear ?? this.runningYear,
      groupId: groupId ?? this.groupId,
      isGroupTask: isGroupTask ?? this.isGroupTask,
    );
  }
}
