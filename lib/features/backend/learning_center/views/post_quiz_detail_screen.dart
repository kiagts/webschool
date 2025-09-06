import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/learning_center/learning_center_feed_post_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import '../controllers/learning_center_detail_controller.dart';

class QuizResult {
  final String userId;
  final String userName;
  final int score;
  final List<int> selectedAnswers;
  final Timestamp submittedAt;

  QuizResult({
    required this.userId,
    required this.userName,
    required this.score,
    required this.selectedAnswers,
    required this.submittedAt,
  });

  factory QuizResult.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return QuizResult(
      userId: data['userId'] ?? '',
      userName: data['userName'] ?? 'Unknown',
      score: data['score'] ?? 0,
      selectedAnswers: List<int>.from(data['selectedAnswers'] ?? []),
      submittedAt: data['submittedAt'] ?? Timestamp.now(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'userId': userId,
      'userName': userName,
      'score': score,
      'selectedAnswers': selectedAnswers,
      'submittedAt': submittedAt,
    };
  }
}

class PostQuizDetailScreen extends StatefulWidget {
  final LearningCenterFeedPost post;
  final LearningCenterDetailController controller;
  final bool isTutor;

  const PostQuizDetailScreen({super.key, required this.post, required this.isTutor, required this.controller});

  @override
  State<PostQuizDetailScreen> createState() => _PostQuizDetailScreenState();
}

class _PostQuizDetailScreenState extends State<PostQuizDetailScreen> {
  List<int> _selectedAnswers = [];
  QuizResult? _userResult;
  List<QuizResult> _allResults = [];
  bool _isLoading = true;
  int _currentQuestionIndex = 0;
  bool _firstLoading = true;

  @override
  void initState() {
    super.initState();
    final questions = widget.post.contentData?.questions ?? [];
    _selectedAnswers = List.filled(questions.length, -1);
    _fetchQuizResults();
  }

  Future<void> _fetchQuizResults() async {
    setState(() => _isLoading = true);
    try {
      final snapshot = await Get.find<FirestoreReferences>().learningCentersRef.doc(widget.controller.learningCenterId).collection('posts').doc(widget.post.id).collection('results').get();

      _allResults = snapshot.docs.map((doc) => QuizResult.fromFirestore(doc)).toList();
      _userResult = _allResults.firstWhereOrNull((result) => result.userId == widget.controller.userId);
    } catch (e) {
      AppSnackbar.error(context, AppHelper.translate('failed_to_fetch_results').toSentenceCase());
    } finally {
      setState(() {
        _isLoading = false;
        _firstLoading = false;
      });
    }
  }

  Future<void> _submitQuiz() async {
    if (_selectedAnswers.contains(-1)) {
      AppSnackbar.error(context, AppHelper.translate('please_answer_all_questions').toSentenceCase());
      return;
    }

    setState(() => _isLoading = true);
    try {
      int score = 0;
      final questions = widget.post.contentData?.questions ?? [];
      for (int i = 0; i < questions.length; i++) {
        if (_selectedAnswers[i] == questions[i].correctOptionIndex) {
          score++;
        }
      }

      final result = QuizResult(
        userId: widget.controller.userId,
        userName: widget.controller.userName,
        score: score,
        selectedAnswers: _selectedAnswers,
        submittedAt: Timestamp.now(),
      );

      await Get.find<FirestoreReferences>().learningCentersRef.doc(widget.controller.learningCenterId).collection('posts').doc(widget.post.id).collection('results').doc(widget.controller.userId).set(result.toFirestore());

      setState(() {
        _userResult = result;
        _allResults.add(result);
      });

      AppSnackbar.success(context, AppHelper.translate('quiz_submitted_successfully').toSentenceCase());
    } catch (e) {
      debugPrint('Error submitting quiz: $e');
      AppSnackbar.error(context, AppHelper.translate('failed_to_submit_quiz').toSentenceCase());
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _nextQuestion() {
    if (_currentQuestionIndex < (widget.post.contentData?.questions?.length ?? 0) - 1) {
      setState(() => _currentQuestionIndex++);
    }
  }

  void _previousQuestion() {
    if (_currentQuestionIndex > 0) {
      setState(() => _currentQuestionIndex--);
    }
  }

  Widget _buildStudentTakeQuiz() {
    final questions = widget.post.contentData?.questions ?? [];
    if (questions.isEmpty) {
      return Center(
        child: Text(
          AppHelper.translate('no_questions_available').toSentenceCase(),
          style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: 16, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
        ),
      );
    }

    final question = questions[_currentQuestionIndex];
    final isLastQuestion = _currentQuestionIndex == questions.length - 1;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Quiz Header
        Text(
          widget.post.contentData!.title,
          style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        SizedBox(height: 8),
        Row(
          children: [
            Text(
              '${AppHelper.translate('start_at').toSentenceCase()}: ${DateFormat('dd/MM/yyyy HH:mm a').format(widget.post.contentData!.startDate!.toDate())}',
              style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: 12, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
            ),
            SizedBox(width: 16),
            Text(
              '${AppHelper.translate('end_at').toSentenceCase()}: ${DateFormat('dd/MM/yyyy HH:mm a').format(widget.post.contentData!.dueDate!.toDate())}',
              style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: 12, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
            ),
          ],
        ),
        SizedBox(height: 16),

        // Question Card
        Container(
          padding: const EdgeInsets.all(kSpacing),
          decoration: BoxDecoration(color: Theme.of(context).cardColor, borderRadius: BorderRadius.circular(kBorderRadius)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${AppHelper.translate('question').toSentenceCase()} ${_currentQuestionIndex + 1}/${questions.length}',
                style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: 13, fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.primary),
              ),
              SizedBox(height: 8),
              Text(
                question.question,
                style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: 13),
              ),
              SizedBox(height: 16),
              ...question.options.asMap().entries.map((optionEntry) {
                int optionIndex = optionEntry.key;
                return RadioListTile<int>(
                  value: optionIndex,
                  groupValue: _selectedAnswers[_currentQuestionIndex],
                  onChanged: (value) {
                    setState(() {
                      _selectedAnswers[_currentQuestionIndex] = value!;
                    });
                  },
                  title: Text(
                    optionEntry.value,
                    style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: 14, color: Colors.black54),
                  ),
                  activeColor: Theme.of(context).colorScheme.primary,
                );
              }),
            ],
          ),
        ),
        SizedBox(height: 24),

        // Navigation Buttons
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _currentQuestionIndex > 0
                ? DynamicButton(
                    backgroundColor: Theme.of(context).colorScheme.primary,
                    hoverColor: Theme.of(context).colorScheme.primary.withOpacity(0.8),
                    onTap: _previousQuestion,
                    builder: (isHovered) => Text(
                      AppHelper.translate('previous').toTitleCase(),
                      style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: 14, color: Colors.white),
                    ),
                  )
                : SizedBox.shrink(),
            isLastQuestion
                ? DynamicButton(
                    backgroundColor: Theme.of(context).colorScheme.primary,
                    hoverColor: Theme.of(context).colorScheme.primary.withOpacity(0.8),
                    onTap: _submitQuiz,
                    builder: (isHovered) => Text(
                      AppHelper.translate('submit_quiz').toTitleCase(),
                      style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: 14, color: Colors.white),
                    ),
                  )
                : DynamicButton(
                    backgroundColor: Theme.of(context).colorScheme.primary,
                    hoverColor: Theme.of(context).colorScheme.primary.withOpacity(0.8),
                    onTap: _nextQuestion,
                    builder: (isHovered) => Text(
                      AppHelper.translate('next').toTitleCase(),
                      style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: 14, color: Colors.white),
                    ),
                  ),
          ],
        ),
      ],
    );
  }

  Widget _buildResultsAndLeaderboard() {
    if (_isLoading) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(color: Theme.of(context).colorScheme.primary),
            SizedBox(height: 16),
            Text(
              AppHelper.translate('loading_results').toSentenceCase(),
              style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: 16, color: Theme.of(context).colorScheme.primary),
            ),
          ],
        ),
      );
    }

    final questions = widget.post.contentData?.questions ?? [];
    final totalQuestions = questions.length;
    final averageScore = _allResults.isNotEmpty ? _allResults.map((r) => r.score).reduce((a, b) => a + b) / _allResults.length : 0.0;
    _allResults.sort((a, b) => b.score.compareTo(a.score));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.post.contentData!.title,
          style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: 14, fontWeight: FontWeight.bold),
        ),
        SizedBox(height: 16),
        Text(
          AppHelper.translate('your_result').toSentenceCase(),
          style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: 14, fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.primary),
        ),
        SizedBox(height: 8),
        if (_userResult != null) ...[
          Container(
            padding: const EdgeInsets.all(kSpacing),
            decoration: BoxDecoration(color: Theme.of(context).cardColor, borderRadius: BorderRadius.circular(kBorderRadius)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${AppHelper.translate('score').toSentenceCase()}: ${_userResult!.score} / $totalQuestions',
                  style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: 13),
                ),
                SizedBox(height: 8),
                Text(
                  '${AppHelper.translate('submitted_at').toSentenceCase()}: ${DateFormat('dd/MM/yyyy HH:mm a').format(_userResult!.submittedAt.toDate())}',
                  style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: 14, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                ),
              ],
            ),
          ),
          SizedBox(height: 16),
          Text(
            AppHelper.translate('your_answers').toSentenceCase(),
            style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: 18, fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.primary),
          ),
          ...questions.asMap().entries.map((entry) {
            int index = entry.key;
            final question = entry.value;
            final selectedAnswer = _userResult!.selectedAnswers[index];
            final isCorrect = selectedAnswer == question.correctOptionIndex;
            return Container(
              margin: EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(kSpacing),
              decoration: BoxDecoration(color: Theme.of(context).cardColor, borderRadius: BorderRadius.circular(kBorderRadius)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${AppHelper.translate('question').toSentenceCase()} ${index + 1}: ${question.question}',
                    style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: 13, fontWeight: FontWeight.bold),
                  ),
                  SizedBox(height: 4),
                  Text(
                    '${AppHelper.translate('your_answer').toSentenceCase()}: ${question.options[selectedAnswer]}',
                    style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: 13, color: isCorrect ? Colors.green : Colors.red),
                  ),
                  if (!isCorrect)
                    Text(
                      '${AppHelper.translate('correct_answer').toSentenceCase()}: ${question.options[question.correctOptionIndex]}',
                      style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: 13, color: Colors.green),
                    ),
                ],
              ),
            );
          }),
        ],
        SizedBox(height: 16),
        Text(
          AppHelper.translate('statistics').toSentenceCase(),
          style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: 18, fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.primary),
        ),
        SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(kSpacing),
          decoration: BoxDecoration(color: Theme.of(context).cardColor, borderRadius: BorderRadius.circular(kBorderRadius)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${AppHelper.translate('average_score').toSentenceCase()}: ${averageScore.toStringAsFixed(1)} / $totalQuestions',
                style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: 14),
              ),
              SizedBox(height: 4),
              Text(
                '${AppHelper.translate('participants').toSentenceCase()}: ${_allResults.length}',
                style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: 14),
              ),
            ],
          ),
        ),
        SizedBox(height: 16),
        Text(
          AppHelper.translate('leaderboard').toSentenceCase(),
          style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: 18, fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.primary),
        ),
        SizedBox(height: 8),
        ..._allResults.take(5).map((result) {
          final rank = _allResults.indexOf(result) + 1;
          return Container(
            decoration: BoxDecoration(color: Theme.of(context).cardColor, borderRadius: BorderRadius.circular(kBorderRadius)),
            child: ListTile(
              leading: Text(
                '$rank',
                style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: 13, fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.primary),
              ),
              title: Text(
                result.userName,
                style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: 13),
              ),
              trailing: Text(
                '${result.score} / $totalQuestions',
                style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: 13),
              ),
            ),
          );
        }),
        if (_allResults.isEmpty)
          Text(
            AppHelper.translate('no_participants_yet').toSentenceCase(),
            style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: 14, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
          ),
      ],
    );
  }

  Widget _buildTutorManageQuiz() {
    if (_isLoading) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(color: Theme.of(context).colorScheme.primary),
            SizedBox(height: 16),
            Text(
              AppHelper.translate('loading_results').toSentenceCase(),
              style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: 16, color: Theme.of(context).colorScheme.primary),
            ),
          ],
        ),
      );
    }

    final questions = widget.post.contentData?.questions ?? [];
    final totalQuestions = questions.length;
    final averageScore = _allResults.isNotEmpty ? _allResults.map((r) => r.score).reduce((a, b) => a + b) / _allResults.length : 0.0;
    _allResults.sort((a, b) => b.score.compareTo(a.score));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.post.contentData!.title,
          style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: 14, fontWeight: FontWeight.bold),
        ),
        SizedBox(height: 8),
        Row(
          children: [
            Text(
              '${AppHelper.translate('start_at').toSentenceCase()}: ${DateFormat('dd/MM/yyyy HH:mm a').format(widget.post.contentData!.startDate!.toDate())}',
              style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: 12, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
            ),
            SizedBox(width: 16),
            Text(
              '${AppHelper.translate('end_at').toSentenceCase()}: ${DateFormat('dd/MM/yyyy HH:mm a').format(widget.post.contentData!.dueDate!.toDate())}',
              style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: 12, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
            ),
          ],
        ),
        SizedBox(height: 16),
        Text(
          AppHelper.translate('statistics').toSentenceCase(),
          style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: 14, fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.primary),
        ),
        SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(kSpacing),
          decoration: BoxDecoration(color: Theme.of(context).cardColor, borderRadius: BorderRadius.circular(kBorderRadius)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${AppHelper.translate('average_score').toSentenceCase()}: ${averageScore.toStringAsFixed(1)} / $totalQuestions',
                style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: 14),
              ),
              SizedBox(height: 4),
              Text(
                '${AppHelper.translate('participants').toSentenceCase()}: ${_allResults.length}',
                style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: 14),
              ),
            ],
          ),
        ),
        SizedBox(height: 16),
        Text(
          AppHelper.translate('student_results').toSentenceCase(),
          style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: 14, fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.primary),
        ),
        SizedBox(height: 8),
        ..._allResults.map((result) {
          return Container(
            margin: const EdgeInsets.only(bottom: 8.0),
            decoration: BoxDecoration(color: Theme.of(context).cardColor, borderRadius: BorderRadius.circular(kBorderRadius)),
            child: ListTile(
              title: Text(
                result.userName,
                style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: 13),
              ),
              trailing: Text(
                '${result.score} / $totalQuestions',
                style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: 12),
              ),
              onTap: () {
                showDialog(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: Text(
                      '${result.userName}\'s ${AppHelper.translate('result').toSentenceCase()}',
                      style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    content: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '${AppHelper.translate('score').toSentenceCase()}: ${result.score} / $totalQuestions',
                            style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: 14),
                          ),
                          SizedBox(height: 8),
                          Text(
                            '${AppHelper.translate('submitted_at').toSentenceCase()}: ${DateFormat('dd/MM/yyyy HH:mm a').format(result.submittedAt.toDate())}',
                            style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: 14, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                          ),
                          SizedBox(height: 16),
                          ...questions.asMap().entries.map((qEntry) {
                            int qIndex = qEntry.key;
                            final question = qEntry.value;
                            final selectedAnswer = result.selectedAnswers[qIndex];
                            final isCorrect = selectedAnswer == question.correctOptionIndex;
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 8.0),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${AppHelper.translate('question').toSentenceCase()} ${qIndex + 1}: ${question.question}',
                                    style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Text(
                                    '${AppHelper.translate('selected_answer').toSentenceCase()}: ${question.options[selectedAnswer]}',
                                    style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: 14, color: isCorrect ? Colors.green : Colors.red),
                                  ),
                                  if (!isCorrect)
                                    Text(
                                      '${AppHelper.translate('correct_answer').toSentenceCase()}: ${question.options[question.correctOptionIndex]}',
                                      style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: 14, color: Colors.green),
                                    ),
                                ],
                              ),
                            );
                          }),
                        ],
                      ),
                    ),
                    actions: [
                      DynamicButton(
                        backgroundColor: Theme.of(context).colorScheme.primary,
                        hoverColor: Theme.of(context).colorScheme.primary.withOpacity(0.8),
                        onTap: () => AppRoutes.goBack(context: context),
                        builder: (isHovered) => Text(
                          AppHelper.translate('close').toSentenceCase(),
                          style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: 14, color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          );
        }),
        if (_allResults.isEmpty)
          Text(
            AppHelper.translate('no_participants_yet').toSentenceCase(),
            style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: 14, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).cardColor,
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => AppRoutes.goBack(context: context),
          icon: Icon(Remix.close_line),
        ),
        title: Text(
          AppHelper.translate('quiz_details').toTitleCase(),
          style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: 15, fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
        elevation: 0,
      ),
      body: _firstLoading
          ? LoadingAnimationWidget()
          : SingleChildScrollView(
              padding: EdgeInsets.symmetric(horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing, vertical: kSpacing),
              child: widget.isTutor ? _buildTutorManageQuiz() : (_userResult == null ? _buildStudentTakeQuiz() : _buildResultsAndLeaderboard()),
            ),
    );
  }
}
