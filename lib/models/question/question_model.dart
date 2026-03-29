import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:skulhub/utils/helpers/enum_helper.dart';

const int defaultQuestionTimer = 120;

class QuestionModel {
  final String id;
  String? authorId;
  final List<String?> authorisedUsers;
  String? prompt;
  List<dynamic>? questionContent;
  QuestionType? questionType;
  List<McqOptionModel>? mcqOptions;
  List<String>? mcqAnswers;
  int? crosswordGrid;
  List<String>? crosswordAnswers;

  // CHANGED: Store a list of encoded JSON strings, one for each variation
  List<String>? crosswordLayouts;

  List<String>? subjectivePossibleAnswers;
  bool? subjectiveAutoValidate;
  bool? subjectiveAllowFileUpload;
  double? mark;
  int? timer;
  String? groupId;
  Timestamp? createdAt;
  String? explanation;

  QuestionModel({
    required this.id,
    this.authorId,
    required this.authorisedUsers,
    this.prompt,
    this.questionContent,
    this.questionType,
    this.mcqOptions,
    this.mcqAnswers,
    this.crosswordGrid,
    this.crosswordAnswers,
    this.crosswordLayouts, // Updated
    this.subjectivePossibleAnswers,
    this.subjectiveAutoValidate,
    this.subjectiveAllowFileUpload,
    this.mark,
    this.timer,
    this.groupId,
    this.createdAt,
    this.explanation,
  });

  factory QuestionModel.fromFirestore(DocumentSnapshot document) {
    Map<String, dynamic> data = document.exists ? document.data() as Map<String, dynamic> : {};
    int timer = int.tryParse('${data['timer']}') ?? defaultQuestionTimer;
    timer = timer < 1 ? defaultQuestionTimer : timer;

    return QuestionModel(
      id: data['id'] as String? ?? document.id,
      authorId: data['author_id'] as String? ?? '',
      authorisedUsers: data['authorised_users'] is List ? List<String>.from(data['authorised_users'].map((e) => e as String? ?? '')) : [],
      prompt: data['prompt'] as String? ?? '',
      groupId: data['group_id'] as String?,
      questionContent: data['question_content'] is List ? List<dynamic>.from(data['question_content']) : [],
      questionType: questionTypeEnum(data['question_type']),
      mcqOptions: data['mcq_options'] is List ? (data['mcq_options'] as List).map((e) => McqOptionModel.fromMap(e as Map<String, dynamic>)).toList() : [],
      mcqAnswers: data['mcq_answers'] is List ? List<String>.from(data['mcq_answers'].map((e) => e as String? ?? '')) : [],
      crosswordAnswers: data['crossword_answers'] is List ? List<String>.from(data['crossword_answers'].map((e) => e as String? ?? '')) : [],

      // Load List<String> from Firestore
      crosswordLayouts: data['crossword_layouts'] is List ? List<String>.from(data['crossword_layouts'].map((e) => e.toString())) : [],

      subjectivePossibleAnswers: data['subjective_possible_answers'] is List ? List<String>.from(data['subjective_possible_answers'].map((e) => e as String? ?? '')) : [],
      subjectiveAutoValidate: data['subjective_auto_validate'] is bool ? data['subjective_auto_validate'] as bool : false,
      subjectiveAllowFileUpload: data['subjective_allow_file_upload'] is bool ? data['subjective_allow_file_upload'] as bool : false,
      crosswordGrid: int.tryParse('${data['crossword_grid']}') ?? 5,
      mark: double.tryParse('${data['mark']}') ?? 0.0,
      timer: timer,
      createdAt: data['created_at'] is Timestamp ? data['created_at'] as Timestamp : Timestamp.now(),
      explanation: data['explanation'] as String? ?? '',
    );
  }

  Map<String, dynamic> toFirestore() {
    final Map<String, dynamic> jsonMap = {
      'id': id,
      'author_id': authorId,
      'authorised_users': authorisedUsers,
      'prompt': prompt,
      'group_id': groupId,
      'question_content': questionContent,
      'question_type': questionTypeString(questionType),
      'mcq_options': mcqOptions?.map((option) => option.toMap()).toList(),
      'mcq_answers': mcqAnswers,
      'crossword_grid': crosswordGrid,
      'crossword_answers': crosswordAnswers,
      'crossword_layouts': crosswordLayouts, // Save List<String>
      'subjective_possible_answers': subjectivePossibleAnswers,
      'subjective_auto_validate': subjectiveAutoValidate,
      'subjective_allow_file_upload': subjectiveAllowFileUpload,
      'mark': mark,
      'timer': timer,
      'created_at': createdAt ?? FieldValue.serverTimestamp(),
      'explanation': explanation,
    };
    jsonMap.removeWhere((key, value) => value == null);
    return jsonMap;
  }

  QuestionModel copyWith({
    String? id,
    String? authorId,
    List<String?>? authorisedUsers,
    String? prompt,
    List<dynamic>? questionContent,
    QuestionType? questionType,
    List<McqOptionModel>? mcqOptions,
    List<String>? mcqAnswers,
    int? crosswordGrid,
    List<String>? crosswordAnswers,
    List<String>? crosswordLayouts, // Updated
    List<String>? subjectivePossibleAnswers,
    bool? subjectiveAutoValidate,
    bool? subjectiveAllowFileUpload,
    double? mark,
    int? timer,
    String? groupId,
    Timestamp? createdAt,
    String? explanation,
  }) {
    return QuestionModel(
      id: id ?? this.id,
      authorId: authorId ?? this.authorId,
      authorisedUsers: authorisedUsers ?? this.authorisedUsers,
      prompt: prompt ?? this.prompt,
      questionContent: questionContent ?? this.questionContent,
      questionType: questionType ?? this.questionType,
      mcqOptions: mcqOptions ?? this.mcqOptions,
      mcqAnswers: mcqAnswers ?? this.mcqAnswers,
      crosswordGrid: crosswordGrid ?? this.crosswordGrid,
      crosswordAnswers: crosswordAnswers ?? this.crosswordAnswers,
      crosswordLayouts: crosswordLayouts ?? this.crosswordLayouts,
      subjectivePossibleAnswers: subjectivePossibleAnswers ?? this.subjectivePossibleAnswers,
      subjectiveAutoValidate: subjectiveAutoValidate ?? this.subjectiveAutoValidate,
      subjectiveAllowFileUpload: subjectiveAllowFileUpload ?? this.subjectiveAllowFileUpload,
      mark: mark ?? this.mark,
      timer: timer ?? this.timer,
      groupId: groupId ?? this.groupId,
      createdAt: createdAt ?? this.createdAt,
      explanation: explanation ?? this.explanation,
    );
  }

  static QuestionType? questionTypeEnum(value) {
    Map data = EnumHelper.mapStringKey(QuestionType.values);
    return data[value];
  }

  static String? questionTypeString(value) {
    Map data = EnumHelper.mapEnumKey(QuestionType.values);
    return data[value];
  }

  static String? questionTypeText(QuestionType? value) {
    switch (value) {
      case QuestionType.mcqSingleAnswer:
        return 'MC (Single Answer)';
      case QuestionType.mcqMultipleAnswer:
        return 'MC (Multi Answers)';
      case QuestionType.crossWord:
        return 'CrossWord';
      case QuestionType.subjective:
        return 'Subjective';
      default:
        return null;
    }
  }
}

enum QuestionType { mcqSingleAnswer, mcqMultipleAnswer, crossWord, subjective }

class McqOptionModel {
  String? id;
  String? text;

  McqOptionModel({
    this.id,
    this.text,
  });

  factory McqOptionModel.fromMap(Map<String, dynamic> data) {
    return McqOptionModel(
      id: data['id'] as String? ?? '',
      text: data['text'] as String? ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    final Map<String, dynamic> jsonMap = {
      'id': id,
      'text': text,
    };
    jsonMap.removeWhere((key, value) => value == null);
    return jsonMap;
  }

  // Tambahkan method copyWith di sini
  McqOptionModel copyWith({
    String? id,
    String? text,
  }) {
    return McqOptionModel(
      id: id ?? this.id,
      text: text ?? this.text,
    );
  }
}
