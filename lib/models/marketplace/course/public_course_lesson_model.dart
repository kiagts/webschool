import 'package:cloud_firestore/cloud_firestore.dart';

enum PublicLessonType { video, reading, quiz }

class PublicCourseLessonModel {
  final String id;
  final String sectionId;
  final int lessonNumber;
  final String title;
  final PublicLessonType type;
  final int? durationInSeconds; // 🔹 DIKEMBALIKAN KE SINI
  final bool isFreePreview;

  // --- VIDEO SPECIFIC ---
  final String? videoUrl;

  // --- READING / DOCUMENT SPECIFIC ---
  final List<Map<String, dynamic>>? textContent;
  final String? documentUrl;
  final String? documentName;
  final int? documentSize;

  // --- QUIZ SPECIFIC ---
  final List<String>? quizQuestionIds;
  final int? quizQuestionCount;
  final int? quizPassingGrade;
  final int? quizNumberOfAttempt;
  final Timestamp? startDate;
  final Timestamp? endDate;

  PublicCourseLessonModel({
    required this.id,
    required this.sectionId,
    required this.lessonNumber,
    required this.title,
    this.type = PublicLessonType.video,
    this.durationInSeconds, // 🔹 DIKEMBALIKAN
    this.isFreePreview = false,
    this.videoUrl,
    this.textContent,
    this.documentUrl,
    this.documentName,
    this.documentSize,
    this.quizQuestionIds,
    this.quizQuestionCount,
    this.quizPassingGrade,
    this.quizNumberOfAttempt,
    this.startDate,
    this.endDate,
  });

  factory PublicCourseLessonModel.fromMap(Map<String, dynamic> map) {
    return PublicCourseLessonModel(
      id: map['id'] ?? '',
      sectionId: map['section_id'] ?? '',
      lessonNumber: map['lesson_number'] ?? 0,
      title: map['title'] ?? '',
      type: _parseLessonType(map['type'] as String?),
      durationInSeconds: map['duration_in_seconds'], // 🔹 DIKEMBALIKAN
      isFreePreview: map['is_free_preview'] ?? false,
      videoUrl: map['video_url'],
      textContent: map['text_content'] is List ? List<Map<String, dynamic>>.from(map['text_content']) : null,
      documentUrl: map['document_url'],
      documentName: map['document_name'],
      documentSize: map['document_size'],
      quizQuestionIds: map['quiz_question_ids'] != null ? List<String>.from(map['quiz_question_ids']) : null,
      quizQuestionCount: map['quiz_question_count'],
      quizPassingGrade: map['quiz_passing_grade'],
      quizNumberOfAttempt: map['quiz_number_of_attempt'],
      startDate: map['start_date'] as Timestamp?,
      endDate: map['end_date'] as Timestamp?,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'section_id': sectionId,
      'lesson_number': lessonNumber,
      'title': title,
      'type': type.name,
      'duration_in_seconds': durationInSeconds, // 🔹 DIKEMBALIKAN
      'is_free_preview': isFreePreview,
      'video_url': videoUrl,
      'text_content': textContent,
      'document_url': documentUrl,
      'document_name': documentName,
      'document_size': documentSize,
      'quiz_question_ids': quizQuestionIds,
      'quiz_question_count': quizQuestionCount,
      'quiz_passing_grade': quizPassingGrade,
      'quiz_number_of_attempt': quizNumberOfAttempt,
      'start_date': startDate,
      'end_date': endDate,
    }..removeWhere((_, v) => v == null);
  }

  static PublicLessonType _parseLessonType(String? value) {
    if (value == null) return PublicLessonType.video;
    return PublicLessonType.values.firstWhere((e) => e.name == value, orElse: () => PublicLessonType.video);
  }
}
