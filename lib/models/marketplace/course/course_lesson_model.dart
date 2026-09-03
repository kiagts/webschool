import 'package:cloud_firestore/cloud_firestore.dart';

import '../content_body_model.dart';

enum LessonType { material, quiz, task, slide }

class CourseLessonModel {
  final String? id;
  final String? courseId;
  final String? sectionId;
  final String? title;
  final LessonType? type;
  final int order;
  final int durationMinutes;
  final bool isFreePreview;

  final MaterialData? materialData;
  final QuizData? quizData;
  final TaskData? taskData;

  final SlideData? slideData;

  final Timestamp? createdAt;

  CourseLessonModel({
    this.id,
    this.courseId,
    this.sectionId,
    this.title,
    this.type = LessonType.material,
    this.order = 0,
    this.durationMinutes = 15,
    this.isFreePreview = false,
    this.materialData,
    this.quizData,
    this.taskData,
    this.slideData, // Initialize
    this.createdAt,
  });

  factory CourseLessonModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    final typeStr = data['type'] as String?;

    // Safety check fallback
    final type = LessonType.values.firstWhere((e) => e.name == typeStr, orElse: () => LessonType.material);

    return CourseLessonModel(
      id: doc.id,
      courseId: data['course_id'],
      sectionId: data['section_id'],
      title: data['title'],
      type: type,
      order: data['order'] ?? 0,
      durationMinutes: data['duration_minutes'] ?? 0,
      isFreePreview: data['is_free_preview'] ?? false,

      // Map data spesifik berdasarkan tipe lesson
      materialData: type == LessonType.material && data['material_data'] != null ? MaterialData.fromMap(data['material_data']) : null,
      quizData: type == LessonType.quiz && data['quiz_data'] != null ? QuizData.fromMap(data['quiz_data']) : null,
      taskData: type == LessonType.task && data['task_data'] != null ? TaskData.fromMap(data['task_data']) : null,

      // 3. Parsing untuk SlideData
      slideData: type == LessonType.slide && data['slide_data'] != null ? SlideData.fromMap(data['slide_data']) : null,

      createdAt: data['created_at'] as Timestamp?,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'course_id': courseId,
      'section_id': sectionId,
      'title': title,
      'type': type?.name,
      'order': order,
      'duration_minutes': durationMinutes,
      'is_free_preview': isFreePreview,

      // Simpan data spesifik
      'material_data': materialData?.toMap(),
      'quiz_data': quizData?.toMap(),
      'task_data': taskData?.toMap(),

      // 4. Simpan SlideData
      'slide_data': slideData?.toMap(),

      'created_at': createdAt ?? FieldValue.serverTimestamp(),
    }..removeWhere((_, v) => v == null);
  }
}

// --- CLASS DATA SPESIFIK ---

class MaterialData {
  final List<ContentBodyModel> contents;
  final List<String>? attachmentUrls;

  MaterialData({this.contents = const [], this.attachmentUrls});

  factory MaterialData.fromMap(Map<String, dynamic> map) {
    List<ContentBodyModel> parsedContents = [];
    if (map['contents'] != null && map['contents'] is List) {
      parsedContents = (map['contents'] as List).map((e) => ContentBodyModel.fromMap(e)).toList();
    }

    return MaterialData(
      contents: parsedContents,
      attachmentUrls: List<String>.from(map['attachment_urls'] ?? []),
    );
  }

  Map<String, dynamic> toMap() => {
    'contents': contents.map((e) => e.toMap()).toList(),
    'attachment_urls': attachmentUrls,
  };
}

class QuizData {
  final int passingScore;
  final int maxAttempts;
  final List<String> questionIds;

  QuizData({this.passingScore = 70, this.maxAttempts = 3, this.questionIds = const []});

  factory QuizData.fromMap(Map<String, dynamic> map) => QuizData(
    passingScore: map['passing_score'] ?? 70,
    maxAttempts: map['max_attempts'] ?? 3,
    questionIds: List<String>.from(map['question_ids'] ?? []),
  );

  Map<String, dynamic> toMap() => {
    'passing_score': passingScore,
    'max_attempts': maxAttempts,
    'question_ids': questionIds,
  };
}

class TaskData {
  final String? instructions;
  final List<String>? referenceFileUrls;
  final String? submissionType;

  TaskData({this.instructions, this.referenceFileUrls, this.submissionType});

  factory TaskData.fromMap(Map<String, dynamic> map) => TaskData(
    instructions: map['instructions'],
    referenceFileUrls: List<String>.from(map['reference_file_urls'] ?? []),
    submissionType: map['submission_type'] ?? 'file_upload',
  );

  Map<String, dynamic> toMap() => {
    'instructions': instructions,
    'reference_file_urls': referenceFileUrls,
    'submission_type': submissionType,
  };
}

// 5. Buat class khusus untuk menyimpan data Slide AI
class SlideData {
  final List<String> htmlSlides;

  SlideData({this.htmlSlides = const []});

  factory SlideData.fromMap(Map<String, dynamic> map) {
    return SlideData(
      htmlSlides: List<String>.from(map['html_slides'] ?? []),
    );
  }

  Map<String, dynamic> toMap() => {
    'html_slides': htmlSlides,
  };
}
