import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:skulhub/utils/helpers/enum_helper.dart';

enum StageResultStatus { pending, playing, paused, submitted, auto_submitted, suspended }

StageResultStatus? stageResultStatusResponse(dynamic value) {
  Map data = EnumHelper.mapStringKey(StageResultStatus.values);
  return data[value];
}

String? stageResultStatusRequest(StageResultStatus? value) {
  Map data = EnumHelper.mapEnumKey(StageResultStatus.values);
  return data[value];
}

// ==========================================
// 🔹 SUB-MODEL BARU: LOG DEVICE STAGE
// ==========================================
class StageDeviceLogModel {
  final String deviceId;
  final String deviceInfo;
  final Timestamp timestamp;

  StageDeviceLogModel({
    required this.deviceId,
    required this.deviceInfo,
    required this.timestamp,
  });

  factory StageDeviceLogModel.fromMap(Map<String, dynamic> data) {
    return StageDeviceLogModel(
      deviceId: data['deviceId'] as String? ?? 'UNKNOWN',
      deviceInfo: data['deviceInfo'] as String? ?? 'UNKNOWN',
      timestamp: data['timestamp'] is Timestamp ? data['timestamp'] as Timestamp : Timestamp.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'deviceId': deviceId,
      'deviceInfo': deviceInfo,
      'timestamp': timestamp,
    };
  }
}

// ==========================================
// SUB-MODEL: LOG PELANGGARAN STAGE
// ==========================================
class StageViolationLogModel {
  final String type;
  final String message;
  final Timestamp timestamp;
  final String? photoUrl;

  StageViolationLogModel({
    required this.type,
    required this.message,
    required this.timestamp,
    this.photoUrl,
  });

  factory StageViolationLogModel.fromMap(Map<String, dynamic> data) {
    return StageViolationLogModel(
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

class StageResultAnswerModel {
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

  StageResultAnswerModel({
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

  factory StageResultAnswerModel.fromMap(Map<String, dynamic> data) {
    return StageResultAnswerModel(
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

class CompetitionStageResultModel {
  final String id;
  final String competitionId;
  final String stageId;
  final String participantId;
  final String userId;

  Timestamp? startAt;
  Timestamp? endAt;
  Timestamp? finishAt;

  int totalTimeSeconds;
  int remainingSeconds;

  StageResultStatus status;
  bool isPaused;
  int suspiciousAttempts;

  List<StageViolationLogModel> violationLogs;
  String proctorMessage;

  // 🔹 INFO PERANGKAT (isLogin DIHAPUS, DIGANTI LOG ARRAY)
  final String? deviceId;
  final String? deviceInfo;
  List<StageDeviceLogModel> deviceLogs;
  List<String> faceVerificationUrls;

  List<dynamic> questionIds;
  List<StageResultAnswerModel> answers;
  String currentQuestionId;

  double totalMark;
  bool isPassed;

  CompetitionStageResultModel({
    required this.id,
    required this.competitionId,
    required this.stageId,
    required this.participantId,
    required this.userId,
    this.startAt,
    this.endAt,
    this.finishAt,
    this.totalTimeSeconds = 0,
    this.remainingSeconds = 0,
    this.status = StageResultStatus.pending,
    this.isPaused = false,
    this.suspiciousAttempts = 0,
    this.violationLogs = const [],
    this.proctorMessage = '',
    this.deviceId,
    this.deviceInfo,
    this.deviceLogs = const [],
    this.faceVerificationUrls = const [],
    this.questionIds = const [],
    this.answers = const [],
    this.currentQuestionId = '',
    this.totalMark = 0.0,
    this.isPassed = false,
  });

  factory CompetitionStageResultModel.fromFirestore(DocumentSnapshot document) {
    Map<String, dynamic> data = document.exists ? document.data() as Map<String, dynamic> : {};

    List<StageResultAnswerModel> parsedAnswers = [];
    if (data['answers'] is List) {
      parsedAnswers = (data['answers'] as List).map((e) => StageResultAnswerModel.fromMap(e as Map<String, dynamic>)).toList();
    }

    List<StageViolationLogModel> parsedLogs = [];
    if (data['violationLogs'] is List) {
      parsedLogs = (data['violationLogs'] as List).map((e) => StageViolationLogModel.fromMap(e as Map<String, dynamic>)).toList();
    }

    // 🔹 Parsing Histori Log Device
    List<StageDeviceLogModel> parsedDeviceLogs = [];
    if (data['deviceLogs'] is List) {
      parsedDeviceLogs = (data['deviceLogs'] as List).map((e) => StageDeviceLogModel.fromMap(e as Map<String, dynamic>)).toList();
    }

    return CompetitionStageResultModel(
      id: document.id,
      competitionId: data['competitionId'] as String? ?? '',
      stageId: data['stageId'] as String? ?? '',
      participantId: data['participantId'] as String? ?? '',
      userId: data['userId'] as String? ?? '',
      startAt: data['startAt'] is Timestamp ? data['startAt'] as Timestamp : null,
      endAt: data['endAt'] is Timestamp ? data['endAt'] as Timestamp : null,
      finishAt: data['finishAt'] is Timestamp ? data['finishAt'] as Timestamp : null,
      totalTimeSeconds: int.tryParse('${data['totalTimeSeconds']}') ?? 0,
      remainingSeconds: int.tryParse('${data['remainingSeconds']}') ?? 0,
      status: stageResultStatusResponse(data['status']) ?? StageResultStatus.pending,
      isPaused: data['isPaused'] is bool ? data['isPaused'] as bool : false,
      suspiciousAttempts: int.tryParse('${data['suspiciousAttempts']}') ?? 0,
      violationLogs: parsedLogs,
      proctorMessage: data['proctorMessage'] as String? ?? '',

      deviceId: data['deviceId'] as String?,
      deviceInfo: data['deviceInfo'] as String?,
      deviceLogs: parsedDeviceLogs,
      faceVerificationUrls: data['faceVerificationUrls'] is List ? List<String>.from(data['faceVerificationUrls']) : [],

      questionIds: data['questionIds'] is List ? List<dynamic>.from(data['questionIds']) : [],
      answers: parsedAnswers,
      currentQuestionId: data['currentQuestionId'] as String? ?? '',
      totalMark: double.tryParse('${data['totalMark']}') ?? 0.0,
      isPassed: data['isPassed'] is bool ? data['isPassed'] as bool : false,
    );
  }

  Map<String, dynamic> toFirestore() {
    final Map<String, dynamic> jsonMap = {
      'competitionId': competitionId,
      'stageId': stageId,
      'participantId': participantId,
      'userId': userId,
      'startAt': startAt ?? FieldValue.serverTimestamp(),
      'endAt': endAt,
      'finishAt': finishAt,
      'totalTimeSeconds': totalTimeSeconds,
      'remainingSeconds': remainingSeconds,
      'status': stageResultStatusRequest(status),
      'isPaused': isPaused,
      'suspiciousAttempts': suspiciousAttempts,
      'violationLogs': violationLogs.map((l) => l.toMap()).toList(),
      'proctorMessage': proctorMessage,

      'deviceId': deviceId,
      'deviceInfo': deviceInfo,
      'deviceLogs': deviceLogs.map((l) => l.toMap()).toList(),
      'faceVerificationUrls': faceVerificationUrls,

      'questionIds': questionIds,
      'answers': answers.map((a) => a.toMap()).toList(),
      'currentQuestionId': currentQuestionId,
      'totalMark': totalMark,
      'isPassed': isPassed,
    };
    jsonMap.removeWhere((key, value) => value == null);
    return jsonMap;
  }
}
