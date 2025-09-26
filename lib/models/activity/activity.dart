import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:skulhub/utils/helpers/enum_helper.dart';
part 'lock_settings.dart';
part 'group_assignment.dart';

enum ActivityType { lessonPlan, textLesson, readingMaterial, youtubeVideo, quiz, task, slideDeck, assignmentGrader }

class ProcedureStep {
  final String title;
  final String description;
  final String? duration;

  ProcedureStep({
    required this.title,
    required this.description,
    this.duration,
  });

  Map<String, dynamic> toFirebase() {
    return {
      'title': title,
      'description': description,
      'duration': duration,
    }..removeWhere((key, value) => value == null);
  }

  factory ProcedureStep.fromFirebase(Map<String, dynamic> data) {
    return ProcedureStep(
      title: data['title'] ?? '',
      description: data['description'] ?? '',
      duration: data['duration'],
    );
  }
}

class Activity {
  final String id;
  final String userId;
  final String studyProgramId;
  final String? moduleId;
  final String? unitId;
  final ActivityType type;
  final String title;
  final int order;
  final Map<String, LockSettings> lockSettingsByClass;
  final List<String>? assignedClassIds;
  final Map<String, Map<String, Timestamp?>>? classSchedules;
  final Map<String, bool>? taskIsGroupTask;
  final String? attachment;
  // Lesson-specific fields (for textLesson, readingMaterial, youtubeVideo)
  final List<Map<String, dynamic>>? lessonTextContent;
  final String? lessonVideoUrl;
  final String? lessonVideoDuration;
  final String? lessonDocumentUrl;
  final String? lessonDocumentName;
  final int? lessonDocumentSize;
  final String? lessonNote;
  // Lesson Plan-specific fields
  final String? lessonPlanOverview;
  final String? lessonPlanObjectives;
  final String? lessonPlanMaterials;
  final List<ProcedureStep>? lessonPlanProcedure;
  final String? lessonPlanAssessment;
  final String? lessonPlanHomework;
  // Quiz-specific fields
  final String? quizInstruction;
  final int? quizNumberOfQuestion;
  final List<dynamic>? quizQuestions;
  final bool? quizRandomQuestion;
  final bool? quizSuspiciousProtection;
  final int? quizDuration;
  final bool? quizQuestionTimer;
  final int? quizNumberOfAttempt;
  final int? quizPassingGrade;
  final int? quizSuspiciousTolerance;
  // Task-specific fields
  final List<Map<String, dynamic>>? taskContent;
  final List<Map<String, dynamic>>? taskRubric;
  final String? taskPriority;
  final String? taskSubmissionType;
  final int? taskMaxFileSizeMB;
  final List<String>? taskAllowedFileTypes;
  final Map<String, List<GroupAssignment>>? taskGroups;
  final int? taskPassingGrade;
  // AI-specific fields (for slideDeck, assignmentGrader)
  final List<RubricItem>? aiRubricItems;
  final List<SlideItem>? aiSlides;
  final String? aiLanguage;
  final String? aiCategory;
  final String? aiAssignmentGraderDetails;
  final String? aiAssignmentGraderInstructions;
  final bool? aiAllowAssignmentGraderSubmission;
  final String? aiSearchIndex;

  Activity({
    required this.id,
    required this.userId,
    required this.studyProgramId,
    this.moduleId,
    this.unitId,
    required this.type,
    required this.title,
    required this.order,
    this.lockSettingsByClass = const {},
    this.assignedClassIds,
    this.classSchedules,
    this.taskIsGroupTask,
    this.attachment,
    this.lessonTextContent,
    this.lessonVideoUrl,
    this.lessonVideoDuration,
    this.lessonDocumentUrl,
    this.lessonDocumentName,
    this.lessonDocumentSize,
    this.lessonNote,
    // Lesson Plan fields
    this.lessonPlanOverview,
    this.lessonPlanObjectives,
    this.lessonPlanMaterials,
    this.lessonPlanProcedure,
    this.lessonPlanAssessment,
    this.lessonPlanHomework,
    this.quizInstruction,
    this.quizNumberOfQuestion,
    this.quizQuestions,
    this.quizRandomQuestion,
    this.quizSuspiciousProtection,
    this.quizDuration,
    this.quizQuestionTimer,
    this.quizNumberOfAttempt,
    this.quizPassingGrade,
    this.quizSuspiciousTolerance,
    this.taskContent,
    this.taskRubric,
    this.taskPriority,
    this.taskSubmissionType,
    this.taskMaxFileSizeMB,
    this.taskAllowedFileTypes,
    this.taskGroups,
    this.taskPassingGrade,
    this.aiRubricItems,
    this.aiSlides,
    this.aiLanguage,
    this.aiCategory,
    this.aiAssignmentGraderDetails,
    this.aiAssignmentGraderInstructions,
    this.aiAllowAssignmentGraderSubmission,
    this.aiSearchIndex,
  });

  Activity copyWith({
    String? id,
    String? userId,
    String? studyProgramId,
    String? moduleId,
    String? unitId,
    ActivityType? type,
    String? title,
    int? order,
    Map<String, LockSettings>? lockSettingsByClass,
    List<String>? assignedClassIds,
    Map<String, Map<String, Timestamp?>>? classSchedules,
    Map<String, bool>? taskIsGroupTask,
    String? attachment,
    List<Map<String, dynamic>>? lessonTextContent,
    String? lessonVideoUrl,
    String? lessonVideoDuration,
    String? lessonDocumentUrl,
    String? lessonDocumentName,
    int? lessonDocumentSize,
    String? lessonNote,
    // Lesson Plan fields
    String? lessonPlanOverview,
    String? lessonPlanObjectives,
    String? lessonPlanMaterials,
    List<ProcedureStep>? lessonPlanProcedure,
    String? lessonPlanAssessment,
    String? lessonPlanHomework,
    String? quizInstruction,
    int? quizNumberOfQuestion,
    List<dynamic>? quizQuestions,
    bool? quizRandomQuestion,
    bool? quizSuspiciousProtection,
    int? quizDuration,
    bool? quizQuestionTimer,
    int? quizNumberOfAttempt,
    int? quizPassingGrade,
    int? quizSuspiciousTolerance,
    List<Map<String, dynamic>>? taskContent,
    List<Map<String, dynamic>>? taskRubric,
    String? taskPriority,
    String? taskSubmissionType,
    int? taskMaxFileSizeMB,
    List<String>? taskAllowedFileTypes,
    Map<String, List<GroupAssignment>>? taskGroups,
    int? taskPassingGrade,
    List<RubricItem>? aiRubricItems,
    List<SlideItem>? aiSlides,
    String? aiLanguage,
    String? aiCategory,
    String? aiAssignmentGraderDetails,
    String? aiAssignmentGraderInstructions,
    bool? aiAllowAssignmentGraderSubmission,
    String? aiSearchIndex,
  }) {
    return Activity(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      studyProgramId: studyProgramId ?? this.studyProgramId,
      moduleId: moduleId ?? this.moduleId,
      unitId: unitId ?? this.unitId,
      type: type ?? this.type,
      title: title ?? this.title,
      order: order ?? this.order,
      lockSettingsByClass: lockSettingsByClass ?? this.lockSettingsByClass,
      assignedClassIds: assignedClassIds ?? this.assignedClassIds,
      classSchedules: classSchedules ?? this.classSchedules,
      taskIsGroupTask: taskIsGroupTask ?? this.taskIsGroupTask,
      attachment: attachment ?? this.attachment,
      lessonTextContent: lessonTextContent ?? this.lessonTextContent,
      lessonVideoUrl: lessonVideoUrl ?? this.lessonVideoUrl,
      lessonVideoDuration: lessonVideoDuration ?? this.lessonVideoDuration,
      lessonDocumentUrl: lessonDocumentUrl ?? this.lessonDocumentUrl,
      lessonDocumentName: lessonDocumentName ?? this.lessonDocumentName,
      lessonDocumentSize: lessonDocumentSize ?? this.lessonDocumentSize,
      lessonNote: lessonNote ?? this.lessonNote,
      // Lesson Plan fields
      lessonPlanOverview: lessonPlanOverview ?? this.lessonPlanOverview,
      lessonPlanObjectives: lessonPlanObjectives ?? this.lessonPlanObjectives,
      lessonPlanMaterials: lessonPlanMaterials ?? this.lessonPlanMaterials,
      lessonPlanProcedure: lessonPlanProcedure ?? this.lessonPlanProcedure,
      lessonPlanAssessment: lessonPlanAssessment ?? this.lessonPlanAssessment,
      lessonPlanHomework: lessonPlanHomework ?? this.lessonPlanHomework,
      quizInstruction: quizInstruction ?? this.quizInstruction,
      quizNumberOfQuestion: quizNumberOfQuestion ?? this.quizNumberOfQuestion,
      quizQuestions: quizQuestions ?? this.quizQuestions,
      quizRandomQuestion: quizRandomQuestion ?? this.quizRandomQuestion,
      quizSuspiciousProtection: quizSuspiciousProtection ?? this.quizSuspiciousProtection,
      quizDuration: quizDuration ?? this.quizDuration,
      quizQuestionTimer: quizQuestionTimer ?? this.quizQuestionTimer,
      quizNumberOfAttempt: quizNumberOfAttempt ?? this.quizNumberOfAttempt,
      quizPassingGrade: quizPassingGrade ?? this.quizPassingGrade,
      quizSuspiciousTolerance: quizSuspiciousTolerance ?? this.quizSuspiciousTolerance,
      taskContent: taskContent ?? this.taskContent,
      taskRubric: taskRubric ?? this.taskRubric,
      taskPriority: taskPriority ?? this.taskPriority,
      taskSubmissionType: taskSubmissionType ?? this.taskSubmissionType,
      taskMaxFileSizeMB: taskMaxFileSizeMB ?? this.taskMaxFileSizeMB,
      taskAllowedFileTypes: taskAllowedFileTypes ?? this.taskAllowedFileTypes,
      taskGroups: taskGroups ?? this.taskGroups,
      taskPassingGrade: taskPassingGrade ?? this.taskPassingGrade,
      aiRubricItems: aiRubricItems ?? this.aiRubricItems,
      aiSlides: aiSlides ?? this.aiSlides,
      aiLanguage: aiLanguage ?? this.aiLanguage,
      aiCategory: aiCategory ?? this.aiCategory,
      aiAssignmentGraderDetails: aiAssignmentGraderDetails ?? this.aiAssignmentGraderDetails,
      aiAssignmentGraderInstructions: aiAssignmentGraderInstructions ?? this.aiAssignmentGraderInstructions,
      aiAllowAssignmentGraderSubmission: aiAllowAssignmentGraderSubmission ?? this.aiAllowAssignmentGraderSubmission,
      aiSearchIndex: aiSearchIndex ?? this.aiSearchIndex,
    );
  }

  Map<String, dynamic> toFirebase() {
    return {
      'id': id,
      'userId': userId,
      'studyProgramId': studyProgramId,
      'moduleId': moduleId,
      'unitId': unitId,
      'type': activityTypeString(type),
      'title': title,
      'order': order,
      'lockSettingsByClass': lockSettingsByClass.map((key, value) => MapEntry(key, value.toFirebase())),
      'assignedClassIds': assignedClassIds,
      'classSchedules': classSchedules,
      'taskIsGroupTask': taskIsGroupTask,
      'attachment': attachment,
      'lessonTextContent': lessonTextContent,
      'lessonVideoUrl': lessonVideoUrl,
      'lessonVideoDuration': lessonVideoDuration,
      'lessonDocumentUrl': lessonDocumentUrl,
      'lessonDocumentName': lessonDocumentName,
      'lessonDocumentSize': lessonDocumentSize,
      'lessonNote': lessonNote,
      // Lesson Plan fields
      'lessonPlanOverview': lessonPlanOverview,
      'lessonPlanObjectives': lessonPlanObjectives,
      'lessonPlanMaterials': lessonPlanMaterials,
      'lessonPlanProcedure': lessonPlanProcedure?.map((step) => step.toFirebase()).toList(),
      'lessonPlanAssessment': lessonPlanAssessment,
      'lessonPlanHomework': lessonPlanHomework,
      'quizInstruction': quizInstruction,
      'quizNumberOfQuestion': quizNumberOfQuestion,
      'quizQuestions': quizQuestions,
      'quizRandomQuestion': quizRandomQuestion,
      'quizSuspiciousProtection': quizSuspiciousProtection,
      'quizDuration': quizDuration,
      'quizQuestionTimer': quizQuestionTimer,
      'quizNumberOfAttempt': quizNumberOfAttempt,
      'quizPassingGrade': quizPassingGrade,
      'quizSuspiciousTolerance': quizSuspiciousTolerance,
      'taskContent': taskContent,
      'taskRubric': taskRubric,
      'taskPriority': taskPriority,
      'taskSubmissionType': taskSubmissionType,
      'taskMaxFileSizeMB': taskMaxFileSizeMB,
      'taskAllowedFileTypes': taskAllowedFileTypes,
      'taskGroups': taskGroups?.map((key, value) => MapEntry(key, value.map((group) => group.toFirebase()).toList())),
      'taskPassingGrade': taskPassingGrade,
      'aiRubricItems': aiRubricItems?.map((item) => item.toFirestore()).toList(),
      'aiSlides': aiSlides?.map((item) => item.toFirestore()).toList(),
      'aiLanguage': aiLanguage,
      'aiCategory': aiCategory,
      'aiAssignmentGraderDetails': aiAssignmentGraderDetails,
      'aiAssignmentGraderInstructions': aiAssignmentGraderInstructions,
      'aiAllowAssignmentGraderSubmission': aiAllowAssignmentGraderSubmission,
      'aiSearchIndex': aiSearchIndex,
    }..removeWhere((key, value) => value == null);
  }

  factory Activity.fromFirebase(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return Activity(
      id: doc.id,
      userId: data['userId'] ?? '',
      studyProgramId: data['studyProgramId'] ?? '',
      moduleId: data['moduleId'],
      unitId: data['unitId'],
      type: activityTypeEnum(data['type'] ?? '') ?? ActivityType.lessonPlan,
      title: data['title'] ?? '',
      order: data['order'] ?? 0,
      lockSettingsByClass: (data['lockSettingsByClass'] as Map<String, dynamic>? ?? {}).map((key, value) => MapEntry(key, LockSettings.fromFirebase(value))),
      assignedClassIds: data['assignedClassIds'] is List ? List<String>.from(data['assignedClassIds']) : null,
      classSchedules: data['classSchedules'] is Map ? Map<String, Map<String, Timestamp>>.from(data['classSchedules'].map((k, v) => MapEntry(k, Map<String, Timestamp>.from(v)))) : null,
      taskIsGroupTask: data['taskIsGroupTask'] is Map ? Map<String, bool>.from(data['taskIsGroupTask']) : null,
      attachment: data['attachment'] ?? '',
      lessonTextContent: data['lessonTextContent'] is List ? List<Map<String, dynamic>>.from(data['lessonTextContent'].map((item) => Map<String, dynamic>.from(item))) : null,
      lessonVideoUrl: data['lessonVideoUrl'],
      lessonVideoDuration: data['lessonVideoDuration'],
      lessonDocumentUrl: data['lessonDocumentUrl'],
      lessonDocumentName: data['lessonDocumentName'],
      lessonDocumentSize: data['lessonDocumentSize'],
      lessonNote: data['lessonNote'],
      // Lesson Plan fields
      lessonPlanOverview: data['lessonPlanOverview'],
      lessonPlanObjectives: data['lessonPlanObjectives'],
      lessonPlanMaterials: data['lessonPlanMaterials'],
      lessonPlanProcedure: data['lessonPlanProcedure'] is List ? (data['lessonPlanProcedure'] as List).map((item) => ProcedureStep.fromFirebase(item as Map<String, dynamic>)).toList() : null,
      lessonPlanAssessment: data['lessonPlanAssessment'],
      lessonPlanHomework: data['lessonPlanHomework'],
      quizInstruction: data['quizInstruction'],
      quizNumberOfQuestion: data['quizNumberOfQuestion'],
      quizQuestions: data['quizQuestions'],
      quizRandomQuestion: data['quizRandomQuestion'],
      quizSuspiciousProtection: data['quizSuspiciousProtection'],
      quizDuration: data['quizDuration'],
      quizQuestionTimer: data['quizQuestionTimer'],
      quizNumberOfAttempt: data['quizNumberOfAttempt'],
      quizPassingGrade: data['quizPassingGrade'],
      quizSuspiciousTolerance: data['quizSuspiciousTolerance'],
      taskContent: data['taskContent'] is List ? List<Map<String, dynamic>>.from(data['taskContent']) : null,
      taskRubric: data['taskRubric'] is List ? List<Map<String, dynamic>>.from(data['taskRubric']) : null,
      taskPriority: data['taskPriority'],
      taskSubmissionType: data['taskSubmissionType'],
      taskMaxFileSizeMB: data['taskMaxFileSizeMB'],
      taskAllowedFileTypes: data['taskAllowedFileTypes'] is List ? List<String>.from(data['taskAllowedFileTypes']) : null,
      taskGroups: data['taskGroups'] is Map ? Map<String, List<GroupAssignment>>.from(data['taskGroups'].map((k, v) => MapEntry(k, (v as List).map((item) => GroupAssignment.fromFirebase(item)).toList()))) : null,
      taskPassingGrade: data['taskPassingGrade'],
      aiRubricItems: data['aiRubricItems'] is List ? (data['aiRubricItems'] as List).map((item) => RubricItem.fromFirestore(item as Map<String, dynamic>)).toList() : null,
      aiSlides: data['aiSlides'] is List ? (data['aiSlides'] as List).map((item) => SlideItem.fromFirestore(item as Map<String, dynamic>)).toList() : null,
      aiLanguage: data['aiLanguage'],
      aiCategory: data['aiCategory'],
      aiAssignmentGraderDetails: data['aiAssignmentGraderDetails'],
      aiAssignmentGraderInstructions: data['aiAssignmentGraderInstructions'],
      aiAllowAssignmentGraderSubmission: data['aiAllowAssignmentGraderSubmission'],
      aiSearchIndex: data['aiSearchIndex'],
    );
  }

  String get level {
    if (moduleId == null && unitId == null) {
      return 'program-level';
    } else if (moduleId != null && unitId == null) {
      return 'module-level';
    } else if (moduleId != null && unitId != null) {
      return 'unit-level';
    }
    return 'unknown';
  }

  bool get isFinalActivity => type == ActivityType.quiz || type == ActivityType.task;

  static ActivityType? activityTypeEnum(String? value) {
    final data = EnumHelper.mapStringKey(ActivityType.values);
    return data[value];
  }

  static String? activityTypeString(ActivityType? value) {
    final data = EnumHelper.mapEnumKey(ActivityType.values);
    return data[value];
  }
}

class RubricItem {
  final String content;
  final String description;
  final int score;

  RubricItem({
    required this.content,
    required this.description,
    required this.score,
  });

  factory RubricItem.fromFirestore(Map<String, dynamic> data) {
    return RubricItem(
      content: data['content'] as String? ?? '',
      description: data['description'] as String? ?? '',
      score: int.tryParse('${data['score']}') ?? 0,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'content': content,
      'description': description,
      'score': score,
    };
  }
}

class SlideItem {
  final String id;
  String title;
  String? description;
  String? image;
  String? imagePosition;
  String? imageQuery;
  List<String>? availableImages;
  Map<String, double>? titleOffset;
  Map<String, double>? titleSize;
  Map<String, double>? descriptionOffset;
  Map<String, double>? descriptionSize;
  Map<String, double>? imageOffset;
  Map<String, double>? imageSize;
  double? imageRotation;
  int? backgroundIndex;

  SlideItem({
    String? id,
    required this.title,
    this.description,
    this.image,
    this.imagePosition,
    this.imageQuery,
    this.availableImages,
    this.titleOffset,
    this.titleSize,
    this.descriptionOffset,
    this.descriptionSize,
    this.imageOffset,
    this.imageSize,
    this.imageRotation,
    this.backgroundIndex,
  }) : id = id ?? DateTime.now().millisecondsSinceEpoch.toString();

  factory SlideItem.fromFirestore(Map<String, dynamic> data) {
    return SlideItem(
      id: data['id'] as String? ?? DateTime.now().millisecondsSinceEpoch.toString(),
      title: data['title'] as String? ?? '',
      description: data['description'] as String?,
      image: data['image'] as String?,
      imagePosition: data['imagePosition'] as String?,
      imageQuery: data['imageQuery'] as String?,
      availableImages: data['availableImages'] is List ? List<String>.from(data['availableImages']) : [],
      titleOffset: data['titleOffset'] is Map ? Map<String, double>.from(data['titleOffset'].map((k, v) => MapEntry(k as String, double.tryParse('$v') ?? 0.0))) : null,
      titleSize: data['titleSize'] is Map ? Map<String, double>.from(data['titleSize'].map((k, v) => MapEntry(k as String, double.tryParse('$v') ?? 0.0))) : null,
      descriptionOffset: data['descriptionOffset'] is Map ? Map<String, double>.from(data['descriptionOffset'].map((k, v) => MapEntry(k as String, double.tryParse('$v') ?? 0.0))) : null,
      descriptionSize: data['descriptionSize'] is Map ? Map<String, double>.from(data['descriptionSize'].map((k, v) => MapEntry(k as String, double.tryParse('$v') ?? 0.0))) : null,
      imageOffset: data['imageOffset'] is Map ? Map<String, double>.from(data['imageOffset'].map((k, v) => MapEntry(k as String, double.tryParse('$v') ?? 0.0))) : null,
      imageSize: data['imageSize'] is Map ? Map<String, double>.from(data['imageSize'].map((k, v) => MapEntry(k as String, double.tryParse('$v') ?? 0.0))) : null,
      imageRotation: data['imageRotation'] != null ? double.tryParse('${data['imageRotation']}') ?? 0.0 : null,
      backgroundIndex: data['backgroundIndex'] != null ? int.tryParse('${data['backgroundIndex']}') ?? 0 : null,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'image': image,
      'imagePosition': imagePosition,
      'imageQuery': imageQuery,
      'availableImages': availableImages,
      'titleOffset': titleOffset,
      'titleSize': titleSize,
      'descriptionOffset': descriptionOffset,
      'descriptionSize': descriptionSize,
      'imageOffset': imageOffset,
      'imageSize': imageSize,
      'imageRotation': imageRotation,
      'backgroundIndex': backgroundIndex,
    }..removeWhere((key, value) => value == null);
  }
}
