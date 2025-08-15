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
  final Map<String, dynamic> content;
  final int order;

  /// Lock per kelas
  final Map<String, LockSettings> lockSettingsByClass;

  /// Flexible settings tergantung type
  final Map<String, dynamic> settings;

  Activity({
    required this.id,
    required this.userId,
    required this.studyProgramId,
    this.moduleId,
    this.unitId,
    required this.type,
    required this.title,
    this.content = const {},
    required this.order,
    this.lockSettingsByClass = const {},
    this.settings = const {},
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
    };
  }

  factory Activity.fromFirebase(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return Activity(
      id: doc.id,
      userId: data['userId'],
      studyProgramId: data['studyProgramId'],
      moduleId: data['moduleId'],
      unitId: data['unitId'],
      type: data['type'],
      title: data['title'],
      content: Map<String, dynamic>.from(data['content'] ?? {}),
      order: data['order'],
      lockSettingsByClass: (data['lockSettingsByClass'] as Map<String, dynamic>? ?? {}).map((key, value) => MapEntry(key, LockSettings.fromFirebase(value))),
      settings: Map<String, dynamic>.from(data['settings'] ?? {}),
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
    Map<String, dynamic>? content,
    int? order,
    Map<String, LockSettings>? lockSettingsByClass,
    Map<String, dynamic>? settings,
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
    );
  }

  QuizSettings? get quizSettings => type.contains('quiz') ? QuizSettings.fromFirebase(settings) : null;

  TaskSettings? get taskSettings => type.contains('task') ? TaskSettings.fromFirebase(settings) : null;

  /// Helper untuk menentukan level activity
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

  /// Helper untuk mengecek apakah activity ini final
  bool get isFinalActivity => type == 'final_quiz' || type == 'final_task';
}
