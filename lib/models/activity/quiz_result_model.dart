import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:skulhub/utils/helpers/enum_helper.dart';

class QuizResultModel {
  final String id;
  final String classroomId; // Made non-nullable
  final String activityId; // Made non-nullable
  final String programId; // Made non-nullable
  final String? userId;
  Timestamp? startAt;
  Timestamp? endAt;
  Timestamp? finishAt;
  int? duration;
  List<dynamic>? questions;
  List<dynamic>? answers;
  String? currentQuestion;
  double? totalMark;
  double? maxMark;
  double? markPercentage;
  int? timeSpent;
  QuizResultStatus? status;
  QuizResultPassingStatus? passingStatus;
  int? passingGrade;
  bool? questionTimer;
  int? suspiciousAttempted;
  bool? isValidated;
  String? validatedBy;
  final String? runningYear;

  QuizResultModel({
    required this.id,
    required this.classroomId,
    required this.activityId,
    required this.programId,
    this.userId,
    this.startAt,
    this.endAt,
    this.finishAt,
    this.duration,
    this.questions,
    this.answers,
    this.currentQuestion,
    this.totalMark,
    this.maxMark,
    this.markPercentage,
    this.timeSpent,
    this.status,
    this.passingStatus,
    this.passingGrade,
    this.questionTimer,
    this.suspiciousAttempted,
    this.isValidated,
    this.validatedBy,
    required this.runningYear,
  });

  factory QuizResultModel.fromFirestore(DocumentSnapshot document) {
    Map<String, dynamic> data = document.exists ? document.data() as Map<String, dynamic> : {};
    return QuizResultModel(
      id: data['id'] as String? ?? document.id,
      classroomId: data['classroomId'] as String? ?? '',
      activityId: data['activityId'] as String? ?? '',
      programId: data['programId'] as String? ?? '',
      userId: data['userId'] as String? ?? '',
      startAt: data['startAt'] is Timestamp ? data['startAt'] as Timestamp : Timestamp.now(),
      endAt: data['endAt'] is Timestamp ? data['endAt'] as Timestamp : Timestamp.now(),
      finishAt: data['finishAt'] is Timestamp ? data['finishAt'] as Timestamp : null,
      duration: int.tryParse('${data['duration']}') ?? 0,
      questions: data['questions'] is List ? List<dynamic>.from(data['questions']) : [],
      answers: data['answers'] is List ? List<dynamic>.from(data['answers']) : [],
      currentQuestion: data['currentQuestion'] as String? ?? '',
      totalMark: double.tryParse('${data['totalMark']}') ?? 0.0,
      maxMark: double.tryParse('${data['maxMark']}') ?? 0.0,
      markPercentage: double.tryParse('${data['markPercentage']}') ?? 0.0,
      timeSpent: int.tryParse('${data['timeSpent']}') ?? 0,
      status: quizResultStatusResponse(data['status']) ?? QuizResultStatus.pending,
      passingStatus: quizResultPassingStatusResponse(data['passingStatus']) ?? QuizResultPassingStatus.failed,
      passingGrade: int.tryParse('${data['passingGrade']}') ?? 0,
      questionTimer: data['questionTimer'] is bool ? data['questionTimer'] as bool : false,
      suspiciousAttempted: int.tryParse('${data['suspiciousAttempted']}') ?? 0,
      isValidated: data['isValidated'] is bool ? data['isValidated'] as bool : true,
      validatedBy: data['validatedBy'] as String? ?? '',
      runningYear: data['runningYear'] as String? ?? '2024-2025',
    );
  }

  Map<String, dynamic> toFirestore() {
    final Map<String, dynamic> jsonMap = {
      'id': id,
      'classroomId': classroomId,
      'activityId': activityId,
      'programId': programId,
      'userId': userId,
      'startAt': startAt,
      'endAt': endAt,
      'finishAt': finishAt,
      'duration': duration,
      'questions': questions,
      'answers': answers,
      'currentQuestion': currentQuestion,
      'totalMark': totalMark,
      'maxMark': maxMark,
      'markPercentage': markPercentage,
      'timeSpent': timeSpent,
      'status': quizResultStatusRequest(status),
      'passingStatus': quizResultPassingStatusRequest(passingStatus),
      'passingGrade': passingGrade,
      'questionTimer': questionTimer,
      'suspiciousAttempted': suspiciousAttempted,
      'isValidated': isValidated,
      'validatedBy': validatedBy,
      'runningYear': runningYear,
    };
    jsonMap.removeWhere((key, value) => value == null);
    return jsonMap;
  }
}

enum QuizResultStatus { pending, progress, finish }

QuizResultStatus? quizResultStatusResponse(value) {
  Map data = EnumHelper.mapStringKey(QuizResultStatus.values);
  return data[value];
}

String? quizResultStatusRequest(value) {
  Map data = EnumHelper.mapEnumKey(QuizResultStatus.values);
  return data[value];
}

enum QuizResultPassingStatus { failed, passed }

QuizResultPassingStatus? quizResultPassingStatusResponse(value) {
  Map data = EnumHelper.mapStringKey(QuizResultPassingStatus.values);
  return data[value];
}

String? quizResultPassingStatusRequest(value) {
  Map data = EnumHelper.mapEnumKey(QuizResultPassingStatus.values);
  return data[value];
}

class ExamResultAnswerModel {
  String? questionId;
  List<dynamic>? mcqAnswer;
  List<dynamic>? crosswordAnswer;
  String? crosswordGrid; // Changed to String to store encoded JSON
  String? subjectiveAnswer;
  String? answerFile;
  bool? inReview;
  double? mark;
  double? maxMark;

  ExamResultAnswerModel({
    this.questionId,
    this.mcqAnswer,
    this.crosswordAnswer,
    this.crosswordGrid,
    this.subjectiveAnswer,
    this.answerFile,
    this.inReview,
    this.mark,
    this.maxMark,
  });

  factory ExamResultAnswerModel.fromMap(Map<String, dynamic> data) {
    return ExamResultAnswerModel(
      questionId: data['questionId'] as String? ?? '',
      mcqAnswer: data['mcqAnswer'] is List ? List<dynamic>.from(data['mcqAnswer']) : [],
      crosswordAnswer: data['crosswordAnswer'] is List ? List<dynamic>.from(data['crosswordAnswer']) : [],
      crosswordGrid: data['crosswordGrid'] as String?, // Parse as String
      subjectiveAnswer: data['subjectiveAnswer'] as String? ?? '',
      answerFile: data['answerFile'] as String? ?? '',
      inReview: data['inReview'] is bool ? data['inReview'] as bool : false,
      mark: double.tryParse('${data['mark']}') ?? 0.0,
      maxMark: double.tryParse('${data['maxMark']}') ?? 0.0,
    );
  }

  Map<String, dynamic> toMap() {
    final Map<String, dynamic> jsonMap = {
      'questionId': questionId,
      'mcqAnswer': mcqAnswer,
      'crosswordAnswer': crosswordAnswer,
      'crosswordGrid': crosswordGrid, // Store as String
      'subjectiveAnswer': subjectiveAnswer,
      'answerFile': answerFile,
      'inReview': inReview,
      'mark': mark,
      'maxMark': maxMark,
    };
    return jsonMap;
  }
}
