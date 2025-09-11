import 'package:cloud_firestore/cloud_firestore.dart';
part 'task_settings.dart';
part 'quiz_settings.dart';
part 'lock_settings.dart';

class Activity {
  final String id;
  final String userId;
  final String studyProgramId;
  final String? moduleId; // null kalau langsung di level program
  final String? unitId; // null kalau di level modul/program
  final String type; // lesson, quiz, task, final_quiz, final_task, lesson_plan
  final String title;
  final List<Map<String, dynamic>> content;
  final int order;

  /// Lock per kelas
  final Map<String, LockSettings> lockSettingsByClass;

  /// Flexible settings tergantung type
  final Map<String, dynamic> settings;

  /// NEW: ID kelas khusus jika aktivitas hanya berlaku untuk satu kelas
  final String? assignedClassId;

  Activity({
    required this.id,
    required this.userId,
    required this.studyProgramId,
    this.moduleId,
    this.unitId,
    required this.type,
    required this.title,
    this.content = const [],
    required this.order,
    this.lockSettingsByClass = const {},
    this.settings = const {},
    this.assignedClassId, // NEW
  });

  Map<String, dynamic> toFirebase() {
    return {
      'userId': userId,
      'studyProgramId': studyProgramId,
      'moduleId': moduleId,
      'unitId': unitId,
      'type': type,
      'title': title,
      'content': content,
      'order': order,
      'lockSettingsByClass': lockSettingsByClass.map(
        (key, value) => MapEntry(key, value.toFirebase()),
      ),
      'settings': settings,
      'assignedClassId': assignedClassId, // NEW
    };
  }

  factory Activity.fromFirebase(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    // Handle legacy data where content might be Map<String, dynamic>
    final rawContent = data['content'];
    List<Map<String, dynamic>> contentList;
    if (rawContent is List) {
      contentList = List<Map<String, dynamic>>.from(rawContent);
    } else if (rawContent is Map<String, dynamic>) {
      // Convert legacy Map to List<Map> by mapping values to { 'text': value }
      contentList = rawContent.entries.map((entry) => <String, dynamic>{'text': entry.value}).toList();
    } else {
      contentList = [];
    }

    return Activity(
      id: doc.id,
      userId: data['userId'] ?? '',
      studyProgramId: data['studyProgramId'] ?? '',
      moduleId: data['moduleId'],
      unitId: data['unitId'],
      type: data['type'] ?? '',
      title: data['title'] ?? '',
      content: contentList,
      order: data['order'] ?? 0,
      lockSettingsByClass: (data['lockSettingsByClass'] as Map<String, dynamic>? ?? {}).map((key, value) => MapEntry(key, LockSettings.fromFirebase(value))),
      settings: Map<String, dynamic>.from(data['settings'] ?? {}),
      assignedClassId: data['assignedClassId'], // NEW
    );
  }

  Activity copyWith({
    String? id,
    String? userId,
    String? studyProgramId,
    String? moduleId,
    String? unitId,
    String? type,
    String? title,
    List<Map<String, dynamic>>? content,
    int? order,
    Map<String, LockSettings>? lockSettingsByClass,
    Map<String, dynamic>? settings,
    String? assignedClassId, // NEW
  }) {
    return Activity(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      studyProgramId: studyProgramId ?? this.studyProgramId,
      moduleId: moduleId ?? this.moduleId,
      unitId: unitId ?? this.unitId,
      type: type ?? this.type,
      title: title ?? this.title,
      content: content ?? this.content,
      order: order ?? this.order,
      lockSettingsByClass: lockSettingsByClass ?? this.lockSettingsByClass,
      settings: settings ?? this.settings,
      assignedClassId: assignedClassId ?? this.assignedClassId, // NEW
    );
  }

  QuizSettings? get quizSettings => type.contains('quiz') ? QuizSettings.fromFirebase(settings) : null;

  TaskSettings? get taskSettings => type.contains('task') ? TaskSettings.fromFirebase(settings) : null;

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

  bool get isFinalActivity => type == 'final_quiz' || type == 'final_task';
}
