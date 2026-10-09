import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:skulhub/utils/helpers/enum_helper.dart';

// ==========================================
// ENUMS & HELPERS
// ==========================================

enum ExamResultStatus { pending, working, paused, disconnected, submitted, auto_submitted, suspended }

ExamResultStatus? examResultStatusResponse(dynamic value) {
  Map data = EnumHelper.mapStringKey(ExamResultStatus.values);
  return data[value];
}

String? examResultStatusRequest(ExamResultStatus? value) {
  Map data = EnumHelper.mapEnumKey(ExamResultStatus.values);
  return data[value];
}

enum ExamPassingStatus { pending, failed, passed }

ExamPassingStatus? examPassingStatusResponse(dynamic value) {
  Map data = EnumHelper.mapStringKey(ExamPassingStatus.values);
  return data[value];
}

String? examPassingStatusRequest(ExamPassingStatus? value) {
  Map data = EnumHelper.mapEnumKey(ExamPassingStatus.values);
  return data[value];
}

// ==========================================
// EXAM VIOLATION LOG MODEL
// ==========================================
class ExamViolationLogModel {
  final String type;
  final String message;
  final Timestamp timestamp;
  final String? photoUrl;

  ExamViolationLogModel({
    required this.type,
    required this.message,
    required this.timestamp,
    this.photoUrl,
  });

  factory ExamViolationLogModel.fromMap(Map<String, dynamic> data) {
    return ExamViolationLogModel(
      type: data['type'] as String? ?? 'UNKNOWN',
      message: data['message'] as String? ?? '',
      timestamp: data['timestamp'] is Timestamp ? data['timestamp'] as Timestamp : Timestamp.now(),
      photoUrl: data['photoUrl'] as String?,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'type': type,
      'message': message,
      'timestamp': timestamp,
      if (photoUrl != null) 'photoUrl': photoUrl,
    };
  }
}

// ==========================================
// EXAM ANSWER MODEL
// ==========================================
class ExamResultAnswerModel {
  String questionId;
  List<dynamic> mcqAnswer;
  List<dynamic> crosswordAnswer;
  String? crosswordGrid;
  String subjectiveAnswer;
  String answerFile;
  bool isCorrect;
  bool inReview;
  double mark;
  double maxMark;

  ExamResultAnswerModel({
    required this.questionId,
    this.mcqAnswer = const [],
    this.crosswordAnswer = const [],
    this.crosswordGrid,
    this.subjectiveAnswer = '',
    this.answerFile = '',
    this.isCorrect = false,
    this.inReview = false,
    this.mark = 0.0,
    this.maxMark = 0.0,
  });

  factory ExamResultAnswerModel.fromMap(Map<String, dynamic> data) {
    return ExamResultAnswerModel(
      questionId: data['questionId'] as String? ?? '',
      mcqAnswer: data['mcqAnswer'] is List ? List<dynamic>.from(data['mcqAnswer']) : [],
      crosswordAnswer: data['crosswordAnswer'] is List ? List<dynamic>.from(data['crosswordAnswer']) : [],
      crosswordGrid: data['crosswordGrid'] as String?,
      subjectiveAnswer: data['subjectiveAnswer'] as String? ?? '',
      answerFile: data['answerFile'] as String? ?? '',
      isCorrect: data['isCorrect'] is bool ? data['isCorrect'] as bool : false,
      inReview: data['inReview'] is bool ? data['inReview'] as bool : false,
      mark: double.tryParse('${data['mark']}') ?? 0.0,
      maxMark: double.tryParse('${data['maxMark']}') ?? 0.0,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'questionId': questionId,
      'mcqAnswer': mcqAnswer,
      'crosswordAnswer': crosswordAnswer,
      'crosswordGrid': crosswordGrid,
      'subjectiveAnswer': subjectiveAnswer,
      'answerFile': answerFile,
      'isCorrect': isCorrect,
      'inReview': inReview,
      'mark': mark,
      'maxMark': maxMark,
    };
  }
}

// ==========================================
// EXAM RESULT MODEL
// ==========================================
class ExamResultModel {
  final String id;

  // --- DATA DENORMALISASI ---
  final String studentId;
  final String studentName;
  final String studentImage;
  final String classroomId;
  final String classroomName;

  final String examId;
  final String examEventId;
  final String runningYear;

  Timestamp? startAt;
  Timestamp? endAt;
  Timestamp? finishAt;
  int durationMinutes;
  int remainingSeconds;
  int timeSpentSeconds;

  ExamResultStatus status;
  bool isPaused;
  String proctorMessage;

  // --- TRACKING PELANGGARAN ---
  int suspiciousAttempts;
  int aiSuspiciousAttempts;
  List<ExamViolationLogModel> violationLogs;

  // --- INFO PERANGKAT & LOGIN ---
  final String? deviceId;
  final String? deviceInfo;
  bool isLogin;

  // --- BUKTI VERIFIKASI WAJAH ---
  List<String> faceVerificationUrls; // Array untuk menyimpan histori URL foto wajah

  List<dynamic> questions;
  List<ExamResultAnswerModel> answers;
  String currentQuestionId;

  // ==========================================
  // DART GETTERS
  // ==========================================
  int get totalQuestionsCount => questions.length;
  int get answeredCount => answers.where((a) => a.mcqAnswer.isNotEmpty || a.subjectiveAnswer.isNotEmpty || a.answerFile.isNotEmpty || a.crosswordAnswer.isNotEmpty).length;

  bool isGraded;
  bool isValidated;
  String validatedBy;
  double totalMark;
  double maxMark;
  double markPercentage;
  ExamPassingStatus passingStatus;
  int passingGrade;

  ExamResultModel({
    required this.id,
    required this.studentId,
    this.studentName = '',
    this.studentImage = '',
    required this.classroomId,
    this.classroomName = '',
    required this.examId,
    required this.examEventId,
    required this.runningYear,

    this.startAt,
    this.endAt,
    this.finishAt,
    this.durationMinutes = 0,
    this.remainingSeconds = 0,
    this.timeSpentSeconds = 0,

    this.status = ExamResultStatus.pending,
    this.isPaused = false,
    this.proctorMessage = '',

    this.suspiciousAttempts = 0,
    this.aiSuspiciousAttempts = 0,
    this.violationLogs = const [],

    this.deviceId,
    this.deviceInfo,
    this.isLogin = false,
    this.faceVerificationUrls = const [],

    this.questions = const [],
    this.answers = const [],
    this.currentQuestionId = '',

    this.isGraded = false,
    this.isValidated = false,
    this.validatedBy = '',
    this.totalMark = 0.0,
    this.maxMark = 0.0,
    this.markPercentage = 0.0,
    this.passingStatus = ExamPassingStatus.pending,
    this.passingGrade = 0,
  });

  factory ExamResultModel.fromFirestore(DocumentSnapshot document) {
    Map<String, dynamic> data = document.exists ? document.data() as Map<String, dynamic> : {};

    List<ExamResultAnswerModel> parsedAnswers = [];
    if (data['answers'] is List) {
      parsedAnswers = (data['answers'] as List).map((e) => ExamResultAnswerModel.fromMap(e as Map<String, dynamic>)).toList();
    }

    List<ExamViolationLogModel> parsedLogs = [];
    if (data['violationLogs'] is List) {
      parsedLogs = (data['violationLogs'] as List).map((e) => ExamViolationLogModel.fromMap(e as Map<String, dynamic>)).toList();
    }

    return ExamResultModel(
      id: document.id,
      studentId: data['studentId'] as String? ?? '',
      studentName: data['studentName'] as String? ?? '',
      studentImage: data['studentImage'] as String? ?? '',
      classroomId: data['classroomId'] as String? ?? '',
      classroomName: data['classroomName'] as String? ?? '',

      examId: data['examId'] as String? ?? '',
      examEventId: data['examEventId'] as String? ?? '',
      runningYear: data['runningYear'] as String? ?? '',

      startAt: data['startAt'] is Timestamp ? data['startAt'] as Timestamp : null,
      endAt: data['endAt'] is Timestamp ? data['endAt'] as Timestamp : null,
      finishAt: data['finishAt'] is Timestamp ? data['finishAt'] as Timestamp : null,

      durationMinutes: int.tryParse('${data['durationMinutes']}') ?? 0,
      remainingSeconds: int.tryParse('${data['remainingSeconds']}') ?? 0,
      timeSpentSeconds: int.tryParse('${data['timeSpentSeconds']}') ?? 0,

      status: examResultStatusResponse(data['status']) ?? ExamResultStatus.pending,
      isPaused: data['isPaused'] is bool ? data['isPaused'] as bool : false,
      proctorMessage: data['proctorMessage'] as String? ?? '',

      suspiciousAttempts: int.tryParse('${data['suspiciousAttempts']}') ?? 0,
      aiSuspiciousAttempts: int.tryParse('${data['aiSuspiciousAttempts']}') ?? 0,
      violationLogs: parsedLogs,

      deviceId: data['deviceId'] as String?,
      deviceInfo: data['deviceInfo'] as String?,
      isLogin: data['isLogin'] is bool ? data['isLogin'] as bool : false,
      faceVerificationUrls: data['faceVerificationUrls'] is List ? List<String>.from(data['faceVerificationUrls']) : [],

      questions: data['questions'] is List ? List<dynamic>.from(data['questions']) : [],
      answers: parsedAnswers,
      currentQuestionId: data['currentQuestionId'] as String? ?? '',

      isGraded: data['isGraded'] is bool ? data['isGraded'] as bool : false,
      isValidated: data['isValidated'] is bool ? data['isValidated'] as bool : false,
      validatedBy: data['validatedBy'] as String? ?? '',
      totalMark: double.tryParse('${data['totalMark']}') ?? 0.0,
      maxMark: double.tryParse('${data['maxMark']}') ?? 0.0,
      markPercentage: double.tryParse('${data['markPercentage']}') ?? 0.0,
      passingStatus: examPassingStatusResponse(data['passingStatus']) ?? ExamPassingStatus.pending,
      passingGrade: int.tryParse('${data['passingGrade']}') ?? 0,
    );
  }

  Map<String, dynamic> toFirestore() {
    final Map<String, dynamic> jsonMap = {
      'studentId': studentId,
      'studentName': studentName,
      'studentImage': studentImage,
      'classroomId': classroomId,
      'classroomName': classroomName,

      'examId': examId,
      'examEventId': examEventId,
      'runningYear': runningYear,

      'startAt': startAt,
      'endAt': endAt,
      'finishAt': finishAt,
      'durationMinutes': durationMinutes,
      'remainingSeconds': remainingSeconds,
      'timeSpentSeconds': timeSpentSeconds,

      'status': examResultStatusRequest(status),
      'isPaused': isPaused,
      'proctorMessage': proctorMessage,

      'suspiciousAttempts': suspiciousAttempts,
      'aiSuspiciousAttempts': aiSuspiciousAttempts,
      'violationLogs': violationLogs.map((l) => l.toMap()).toList(),

      'deviceId': deviceId,
      'deviceInfo': deviceInfo,
      'isLogin': isLogin,
      'faceVerificationUrls': faceVerificationUrls,

      'questions': questions,
      'answers': answers.map((a) => a.toMap()).toList(),
      'currentQuestionId': currentQuestionId,

      'isGraded': isGraded,
      'isValidated': isValidated,
      'validatedBy': validatedBy,
      'totalMark': totalMark,
      'maxMark': maxMark,
      'markPercentage': markPercentage,
      'passingStatus': examPassingStatusRequest(passingStatus),
      'passingGrade': passingGrade,
    };

    jsonMap.removeWhere((key, value) => value == null);
    return jsonMap;
  }
}
