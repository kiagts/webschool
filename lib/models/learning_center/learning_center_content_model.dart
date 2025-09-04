// learning_center_content_model.dart
import 'package:cloud_firestore/cloud_firestore.dart';

class LearningCenterContent {
  final String type;
  final String title;
  final List<QuizQuestion>? questions;
  final String? url;
  final String? contentType;
  final String createdBy;
  final Timestamp createdAt;
  final Timestamp? startDate;
  final Timestamp? dueDate;

  LearningCenterContent({
    required this.type,
    required this.title,
    this.questions,
    this.url,
    this.contentType,
    required this.createdBy,
    required this.createdAt,
    this.startDate,
    this.dueDate,
  });

  factory LearningCenterContent.fromJson(Map<String, dynamic> data) {
    return LearningCenterContent(
      type: data['type'] as String? ?? '',
      title: data['title'] as String? ?? '',
      questions: data['questions'] is List ? (data['questions'] as List<dynamic>).map((q) => QuizQuestion.fromJson(q as Map<String, dynamic>)).toList() : null,
      url: data['url'] as String?,
      contentType: data['content_type'] as String?,
      createdBy: data['created_by'] as String? ?? '',
      createdAt: data['created_at'] is Timestamp ? data['created_at'] as Timestamp : Timestamp.now(),
      startDate: data['start_date'] is Timestamp ? data['start_date'] as Timestamp : null,
      dueDate: data['due_date'] is Timestamp ? data['due_date'] as Timestamp : null,
    );
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> jsonMap = {
      'type': type,
      'title': title,
      'questions': questions?.map((q) => q.toJson()).toList(),
      'url': url,
      'content_type': contentType,
      'created_by': createdBy,
      'created_at': createdAt,
      'start_date': startDate,
      'due_date': dueDate,
    };
    jsonMap.removeWhere((key, value) => value == null);
    return jsonMap;
  }
}

class QuizQuestion {
  final String question;
  final List<String> options;
  final int correctOptionIndex;

  QuizQuestion({
    required this.question,
    required this.options,
    required this.correctOptionIndex,
  });

  factory QuizQuestion.fromJson(Map<String, dynamic> json) {
    return QuizQuestion(
      question: json['question'] as String? ?? '',
      options: json['options'] is List ? List<String>.from(json['options'].map((e) => e as String? ?? '')) : [],
      correctOptionIndex: int.tryParse('${json['correct_option_index']}') ?? -1,
    );
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> jsonMap = {
      'question': question,
      'options': options,
      'correct_option_index': correctOptionIndex,
    };
    jsonMap.removeWhere((key, value) => value == null);
    return jsonMap;
  }
}
