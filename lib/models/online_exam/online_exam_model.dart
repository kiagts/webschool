import 'package:cloud_firestore/cloud_firestore.dart';

class OnlineExamModel {
  final String id;
  final String? examEventId;
  final String? code;
  final String title;
  final String? description;
  final String academicYear;
  final String semester;
  final String category;
  final String subjectId;

  // Guru Pengampu (Pembuat Soal / Penilai)
  final List<String> teacherIds;
  final Map<String, List<String>> classTeachers;

  // Proktor (Admin Sistem/Kendala Teknis)
  final List<String> proctorIds;
  final Map<String, List<String>> classProctors;

  // Pengawas (Penjaga Ruangan/Kelas)
  final List<String> pengawasIds;
  final Map<String, List<String>> classPengawas;

  final Map<String, ExamTimeWindow> classSchedules;
  final List<String> assignedClassIds;

  final int durationMinutes;
  final int passingGrade;
  final int maxAttempts;
  final bool isRandomQuestion;

  // --- 1. SECURITY: APP SWITCHING ---
  final bool enableSuspiciousProtection;
  final int suspiciousTolerance;

  // --- 2. SECURITY: AI PROCTORING (WAJAH & HP) ---
  final bool enableAiProctoring;
  final int aiProctoringTolerance;

  // --- 3. SECURITY: VERIFIKASI WAJAH AWAL ---
  final bool needsFaceVerification;

  final bool disableScreenCapture;
  final bool kioskMode;
  final bool viewStatisticAfterExamFinish;
  final List<String> supportedPlatforms;

  // Token & Submission Rules
  final String? startToken;
  final String? endToken;
  final int? submissionAllowedInLastMinutes;
  final int? numberOfQuestions;
  final List<dynamic>? questions;

  OnlineExamModel({
    required this.id,
    this.examEventId,
    this.code,
    required this.title,
    this.description,
    required this.academicYear,
    required this.semester,
    required this.category,
    required this.subjectId,

    this.teacherIds = const [],
    this.classTeachers = const {},

    this.proctorIds = const [],
    this.classProctors = const {},

    this.pengawasIds = const [],
    this.classPengawas = const {},

    required this.classSchedules,
    required this.durationMinutes,
    this.passingGrade = 75,
    this.maxAttempts = 1,
    this.isRandomQuestion = true,

    this.enableSuspiciousProtection = false,
    this.suspiciousTolerance = 0,

    this.enableAiProctoring = false,
    this.aiProctoringTolerance = 0,

    this.needsFaceVerification = false, // Default false

    this.disableScreenCapture = false,
    this.kioskMode = false,
    this.viewStatisticAfterExamFinish = false,
    this.supportedPlatforms = const ['web', 'android', 'ios', 'windows'],
    this.startToken,
    this.endToken,
    this.submissionAllowedInLastMinutes,
    this.numberOfQuestions,
    this.questions,
  }) : assignedClassIds = classSchedules.keys.toList();

  OnlineExamModel copyWith({
    String? id,
    String? examEventId,
    String? code,
    String? title,
    String? description,
    String? academicYear,
    String? semester,
    String? category,
    String? subjectId,

    List<String>? teacherIds,
    Map<String, List<String>>? classTeachers,

    List<String>? proctorIds,
    Map<String, List<String>>? classProctors,

    List<String>? pengawasIds,
    Map<String, List<String>>? classPengawas,

    Map<String, ExamTimeWindow>? classSchedules,
    int? durationMinutes,
    int? passingGrade,
    int? maxAttempts,
    bool? isRandomQuestion,

    bool? enableSuspiciousProtection,
    int? suspiciousTolerance,

    bool? enableAiProctoring,
    int? aiProctoringTolerance,

    bool? needsFaceVerification,

    bool? disableScreenCapture,
    bool? kioskMode,
    bool? viewStatisticAfterExamFinish,
    List<String>? supportedPlatforms,
    String? startToken,
    String? endToken,
    int? submissionAllowedInLastMinutes,
    int? numberOfQuestions,
    List<dynamic>? questions,
  }) {
    return OnlineExamModel(
      id: id ?? this.id,
      examEventId: examEventId ?? this.examEventId,
      code: code ?? this.code,
      title: title ?? this.title,
      description: description ?? this.description,
      academicYear: academicYear ?? this.academicYear,
      semester: semester ?? this.semester,
      category: category ?? this.category,
      subjectId: subjectId ?? this.subjectId,

      teacherIds: teacherIds ?? this.teacherIds,
      classTeachers: classTeachers ?? this.classTeachers,

      proctorIds: proctorIds ?? this.proctorIds,
      classProctors: classProctors ?? this.classProctors,

      pengawasIds: pengawasIds ?? this.pengawasIds,
      classPengawas: classPengawas ?? this.classPengawas,

      classSchedules: classSchedules ?? this.classSchedules,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      passingGrade: passingGrade ?? this.passingGrade,
      maxAttempts: maxAttempts ?? this.maxAttempts,
      isRandomQuestion: isRandomQuestion ?? this.isRandomQuestion,

      enableSuspiciousProtection: enableSuspiciousProtection ?? this.enableSuspiciousProtection,
      suspiciousTolerance: suspiciousTolerance ?? this.suspiciousTolerance,

      enableAiProctoring: enableAiProctoring ?? this.enableAiProctoring,
      aiProctoringTolerance: aiProctoringTolerance ?? this.aiProctoringTolerance,

      needsFaceVerification: needsFaceVerification ?? this.needsFaceVerification,

      disableScreenCapture: disableScreenCapture ?? this.disableScreenCapture,
      kioskMode: kioskMode ?? this.kioskMode,
      viewStatisticAfterExamFinish: viewStatisticAfterExamFinish ?? this.viewStatisticAfterExamFinish,
      supportedPlatforms: supportedPlatforms ?? this.supportedPlatforms,
      startToken: startToken ?? this.startToken,
      endToken: endToken ?? this.endToken,
      submissionAllowedInLastMinutes: submissionAllowedInLastMinutes ?? this.submissionAllowedInLastMinutes,
      numberOfQuestions: numberOfQuestions ?? this.numberOfQuestions,
      questions: questions ?? this.questions,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'id': id,
      'examEventId': examEventId,
      'code': code,
      'title': title,
      'description': description,
      'academicYear': academicYear,
      'semester': semester,
      'category': category,
      'subjectId': subjectId,

      'teacherIds': teacherIds,
      'classTeachers': classTeachers,

      'proctorIds': proctorIds,
      'classProctors': classProctors,

      'pengawasIds': pengawasIds,
      'classPengawas': classPengawas,

      'classSchedules': classSchedules.map((key, value) => MapEntry(key, value.toFirestore())),
      'assignedClassIds': classSchedules.keys.toList(),
      'durationMinutes': durationMinutes,
      'passingGrade': passingGrade,
      'maxAttempts': maxAttempts,
      'isRandomQuestion': isRandomQuestion,

      'enableSuspiciousProtection': enableSuspiciousProtection,
      'suspiciousTolerance': suspiciousTolerance,
      'enableAiProctoring': enableAiProctoring,
      'aiProctoringTolerance': aiProctoringTolerance,

      'needsFaceVerification': needsFaceVerification,

      'disableScreenCapture': disableScreenCapture,
      'kiosk_mode': kioskMode,
      'viewStatisticAfterExamFinish': viewStatisticAfterExamFinish,
      'supportedPlatforms': supportedPlatforms,
      'startToken': startToken,
      'endToken': endToken,
      'submissionAllowedInLastMinutes': submissionAllowedInLastMinutes,
      'numberOfQuestions': numberOfQuestions,
      'questions': questions,
    };
  }

  factory OnlineExamModel.fromFirestore(DocumentSnapshot doc) {
    final map = doc.data() as Map<String, dynamic>? ?? {};
    final docId = doc.id;

    Map<String, ExamTimeWindow> schedules = {};
    if (map['classSchedules'] != null) {
      (map['classSchedules'] as Map<String, dynamic>).forEach((key, value) {
        if (value != null) schedules[key] = ExamTimeWindow.fromFirestore(value as Map<String, dynamic>);
      });
    }

    Map<String, List<String>> cTeachers = {};
    if (map['classTeachers'] != null) {
      (map['classTeachers'] as Map<String, dynamic>).forEach((key, value) {
        if (value != null) cTeachers[key] = List<String>.from(value);
      });
    }

    Map<String, List<String>> cProctors = {};
    if (map['classProctors'] != null) {
      (map['classProctors'] as Map<String, dynamic>).forEach((key, value) {
        if (value != null) cProctors[key] = List<String>.from(value);
      });
    }

    Map<String, List<String>> cPengawas = {};
    if (map['classPengawas'] != null) {
      (map['classPengawas'] as Map<String, dynamic>).forEach((key, value) {
        if (value != null) cPengawas[key] = List<String>.from(value);
      });
    }

    return OnlineExamModel(
      id: docId,
      examEventId: map['examEventId'],
      code: map['code'],
      title: map['title'] ?? '',
      description: map['description'],
      academicYear: map['academicYear'] ?? '',
      semester: map['semester'] ?? '',
      category: map['category'] ?? 'UAS',
      subjectId: map['subjectId'] ?? '',

      teacherIds: List<String>.from(map['teacherIds'] ?? []),
      classTeachers: cTeachers,

      proctorIds: List<String>.from(map['proctorIds'] ?? []),
      classProctors: cProctors,

      pengawasIds: List<String>.from(map['pengawasIds'] ?? []),
      classPengawas: cPengawas,

      classSchedules: schedules,
      durationMinutes: map['durationMinutes'] ?? 90,
      passingGrade: map['passingGrade'] ?? 75,
      maxAttempts: map['maxAttempts'] ?? 1,
      isRandomQuestion: map['isRandomQuestion'] ?? false,

      enableSuspiciousProtection: map['enableSuspiciousProtection'] ?? false,
      suspiciousTolerance: map['suspiciousTolerance'] ?? 3,

      enableAiProctoring: map['enableAiProctoring'] ?? false,
      aiProctoringTolerance: map['aiProctoringTolerance'] ?? 2,

      needsFaceVerification: map['needsFaceVerification'] ?? false,

      disableScreenCapture: map['disableScreenCapture'] ?? false,
      kioskMode: map['kiosk_mode'] ?? false,
      viewStatisticAfterExamFinish: map['viewStatisticAfterExamFinish'] ?? false,

      supportedPlatforms: List<String>.from(map['supportedPlatforms'] ?? ['web', 'android', 'ios', 'windows']).map((e) => e.toLowerCase()).toList(),

      startToken: map['startToken'],
      endToken: map['endToken'],
      submissionAllowedInLastMinutes: map['submissionAllowedInLastMinutes'],
      numberOfQuestions: map['numberOfQuestions'],
      questions: map['questions'] as List<dynamic>?,
    );
  }
}

class ExamTimeWindow {
  final DateTime start;
  final DateTime end;

  ExamTimeWindow({required this.start, required this.end});

  Map<String, dynamic> toFirestore() {
    return {
      'start': Timestamp.fromDate(start),
      'end': Timestamp.fromDate(end),
    };
  }

  factory ExamTimeWindow.fromFirestore(Map<String, dynamic> map) {
    return ExamTimeWindow(
      start: (map['start'] as Timestamp).toDate(),
      end: (map['end'] as Timestamp).toDate(),
    );
  }
}
