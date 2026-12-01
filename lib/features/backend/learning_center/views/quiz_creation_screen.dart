import 'package:material_ui/material_ui.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/learning_center/learning_center_content_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:time_range_picker_plus/time_range_picker.dart';

import '../controllers/learning_center_detail_controller.dart';

class QuizCreationScreen extends StatefulWidget {
  final LearningCenterDetailController controller;

  const QuizCreationScreen({super.key, required this.controller});

  @override
  State<QuizCreationScreen> createState() => _QuizCreationScreenState();
}

class _QuizCreationScreenState extends State<QuizCreationScreen> {
  DateTime? _startDateTime;
  DateTime? _dueDateTime;

  // Store controllers for questions and options
  final List<TextEditingController> _questionControllers = [];
  final List<List<TextEditingController>> _optionControllers = [];
  final ScrollController _scrollController = ScrollController();
  final List<GlobalKey> _questionKeys = []; // Keys to scroll to questions

  @override
  void initState() {
    super.initState();
    widget.controller.quizQuestions.clear();
    widget.controller.quizQuestions.add(
      QuizQuestion(
        question: '',
        options: ['', ''],
        correctOptionIndex: -1,
      ),
    );
    // Initialize controllers for the initial question and options
    _questionControllers.add(TextEditingController());
    _optionControllers.add([TextEditingController(), TextEditingController()]);
    _questionKeys.add(GlobalKey());
  }

  @override
  void dispose() {
    // Dispose of all controllers to prevent memory leaks
    for (var controller in _questionControllers) {
      controller.dispose();
    }
    for (var optionList in _optionControllers) {
      for (var controller in optionList) {
        controller.dispose();
      }
    }
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _pickDateTimeRange(BuildContext context) async {
    final DateTimeRange? dateRange = await showDateRangePicker(
      context: context,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(Duration(days: 365)),
      initialDateRange: DateTimeRange(
        start: DateTime.now(),
        end: DateTime.now().add(Duration(days: 1)),
      ),
    );

    if (dateRange == null) return;

    final TimeRange? startTimeRange = await showTimeRangePicker(
      context: context,
      start: TimeOfDay(hour: 9, minute: 0),
      end: TimeOfDay(hour: 17, minute: 0),
      interval: Duration(minutes: 30),
      use24HourFormat: true,
    );

    if (startTimeRange == null) return;

    final DateTime startDate = dateRange.start;
    final DateTime startDateTime = DateTime(
      startDate.year,
      startDate.month,
      startDate.day,
      startTimeRange.startTime.hour,
      startTimeRange.startTime.minute,
    );

    final TimeRange? dueTimeRange = await showTimeRangePicker(
      context: context,
      start: TimeOfDay(hour: 9, minute: 0),
      end: TimeOfDay(hour: 17, minute: 0),
      interval: Duration(minutes: 30),
      use24HourFormat: true,
    );

    if (dueTimeRange == null) return;

    final DateTime dueDate = dateRange.end;
    final DateTime dueDateTime = DateTime(
      dueDate.year,
      dueDate.month,
      dueDate.day,
      dueTimeRange.endTime.hour,
      dueTimeRange.endTime.minute,
    );

    if (dueDateTime.isBefore(startDateTime)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppHelper.translate('due_date_must_be_after_start_date').toSentenceCase())),
      );
      return;
    }

    setState(() {
      _startDateTime = startDateTime;
      _dueDateTime = dueDateTime;
    });
  }

  void _updateQuizQuestions() {
    final updatedQuestions = <QuizQuestion>[];
    for (int i = 0; i < widget.controller.quizQuestions.length; i++) {
      updatedQuestions.add(
        QuizQuestion(
          question: _questionControllers[i].text.trim(),
          options: _optionControllers[i].map((controller) => controller.text.trim()).toList(),
          correctOptionIndex: widget.controller.quizQuestions[i].correctOptionIndex,
        ),
      );
    }
    widget.controller.quizQuestions.assignAll(updatedQuestions);
  }

  bool _validateQuizQuestions() {
    _updateQuizQuestions(); // Ensure latest input is saved
    for (int i = 0; i < widget.controller.quizQuestions.length; i++) {
      final question = widget.controller.quizQuestions[i];
      if (question.correctOptionIndex == -1) {
        // Show a snackbar and scroll to the question
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${AppHelper.translate('question').toSentenceCase()} ${i + 1}: ${AppHelper.translate('please_select_correct_answer').toSentenceCase()}')),
        );
        // Scroll to the question
        if (_questionKeys[i].currentContext != null) {
          Scrollable.ensureVisible(
            _questionKeys[i].currentContext!,
            duration: Duration(milliseconds: 300),
            curve: Curves.easeInOut,
          );
        }
        return false;
      }
      if (question.question.trim().isEmpty || question.options.any((option) => option.trim().isEmpty)) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${AppHelper.translate('question').toSentenceCase()} ${i + 1}: ${AppHelper.translate('please_fill_all_fields').toSentenceCase()}')),
        );
        if (_questionKeys[i].currentContext != null) {
          Scrollable.ensureVisible(
            _questionKeys[i].currentContext!,
            duration: Duration(milliseconds: 300),
            curve: Curves.easeInOut,
          );
        }
        return false;
      }
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Remix.close_line),
        ),
        title: Text(
          AppHelper.translate('create_quiz').toSentenceCase(),
          style: Theme.of(context).textTheme.bodySmall!.copyWith(fontSize: 15, fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.symmetric(vertical: kSpacing, horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing),
        controller: _scrollController,
        child: Container(
          padding: EdgeInsets.all(ResponsiveBuilder.isDesktop(context) ? kSpacing * 2 : kSpacing),
          decoration: BoxDecoration(color: Theme.of(context).cardColor, borderRadius: BorderRadius.circular(kBorderRadius)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Quiz Title
              FormBuilderTextField(
                name: 'quiz_title',
                controller: widget.controller.quizTitleController,
                style: AppDecoration.inputTextStyle(context),
                decoration: AppDecoration.customInputDecoration(context, hintText: AppHelper.translate('quiz_title').toSentenceCase()),
              ),
              SizedBox(height: 16),
              GestureDetector(
                onTap: () => _pickDateTimeRange(context),
                child: Container(
                  padding: EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _startDateTime == null || _dueDateTime == null ? AppHelper.translate('select_start_and_due_date').toSentenceCase() : '${DateFormat('dd/MM/yyyy HH:mm').format(_startDateTime!)} - ${DateFormat('dd/MM/yyyy HH:mm').format(_dueDateTime!)}',
                        style: Theme.of(context).textTheme.bodySmall!.copyWith(
                          color: _startDateTime == null ? Theme.of(context).colorScheme.onSurface.withOpacity(0.5) : Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                      Icon(Remix.calendar_line, size: 20),
                    ],
                  ),
                ),
              ),
              SizedBox(height: 24),

              // Questions
              Obx(
                () => Column(
                  children: widget.controller.quizQuestions.asMap().entries.map((entry) {
                    final index = entry.key;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 16.0),
                      child: Container(
                        key: _questionKeys[index],
                        padding: EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Question Input
                            Text(
                              '${AppHelper.translate('question').toSentenceCase()} ${index + 1}',
                              style: Theme.of(context).textTheme.bodySmall!.copyWith(fontWeight: FontWeight.w600),
                            ),
                            SizedBox(height: 8),
                            FormBuilderTextField(
                              name: 'question_$index',
                              controller: _questionControllers[index],
                              style: AppDecoration.inputTextStyle(context),
                              maxLines: 3,
                              decoration: AppDecoration.customInputDecoration(context, hintText: AppHelper.translate('enter_question').toSentenceCase()),
                              onChanged: (value) {
                                _updateQuizQuestions();
                              },
                            ),
                            SizedBox(height: 16),

                            // Options
                            Text(
                              AppHelper.translate('options').toSentenceCase(),
                              style: Theme.of(context).textTheme.bodySmall!.copyWith(fontWeight: FontWeight.w600),
                            ),
                            SizedBox(height: 8),
                            Column(
                              children: widget.controller.quizQuestions[index].options.asMap().entries.map((optionEntry) {
                                final optionIndex = optionEntry.key;
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 8.0),
                                  child: Row(
                                    children: [
                                      // Radio Button for Correct Answer
                                      Radio<int>(
                                        value: optionIndex,
                                        groupValue: widget.controller.quizQuestions[index].correctOptionIndex,
                                        onChanged: (value) {
                                          if (value == null) return;
                                          setState(() {
                                            widget.controller.quizQuestions[index] = QuizQuestion(
                                              question: widget.controller.quizQuestions[index].question,
                                              options: widget.controller.quizQuestions[index].options,
                                              correctOptionIndex: value,
                                            );
                                          });
                                        },
                                        activeColor: Theme.of(context).colorScheme.primary,
                                      ),
                                      SizedBox(width: 8),
                                      // Option Input
                                      Expanded(
                                        child: FormBuilderTextField(
                                          name: 'option_${index}_$optionIndex',
                                          controller: _optionControllers[index][optionIndex],
                                          style: AppDecoration.inputTextStyle(context),
                                          decoration: AppDecoration.customInputDecoration(context, hintText: '${AppHelper.translate('option').toSentenceCase()} ${optionIndex + 1}'),
                                        ),
                                      ),
                                      // Remove Option Button
                                      if (widget.controller.quizQuestions[index].options.length > 2)
                                        IconButton(
                                          icon: Icon(Remix.delete_bin_line, color: Colors.red, size: 20),
                                          onPressed: () {
                                            _updateQuizQuestions(); // Save current input
                                            final updatedOptions = List<String>.from(widget.controller.quizQuestions[index].options);
                                            updatedOptions.removeAt(optionIndex);
                                            int newCorrectIndex = widget.controller.quizQuestions[index].correctOptionIndex;
                                            if (newCorrectIndex == optionIndex) {
                                              newCorrectIndex = -1;
                                            } else if (newCorrectIndex > optionIndex) {
                                              newCorrectIndex--;
                                            }
                                            setState(() {
                                              widget.controller.quizQuestions[index] = QuizQuestion(
                                                question: widget.controller.quizQuestions[index].question,
                                                options: updatedOptions,
                                                correctOptionIndex: newCorrectIndex,
                                              );
                                              _optionControllers[index][optionIndex].dispose();
                                              _optionControllers[index].removeAt(optionIndex);
                                            });
                                          },
                                        ),
                                    ],
                                  ),
                                );
                              }).toList(),
                            ),

                            // Add Option Button
                            TextButton.icon(
                              onPressed: () {
                                _updateQuizQuestions(); // Save current input
                                final updatedOptions = List<String>.from(widget.controller.quizQuestions[index].options);
                                updatedOptions.add('');
                                setState(() {
                                  widget.controller.quizQuestions[index] = QuizQuestion(
                                    question: widget.controller.quizQuestions[index].question,
                                    options: updatedOptions,
                                    correctOptionIndex: widget.controller.quizQuestions[index].correctOptionIndex,
                                  );
                                  _optionControllers[index].add(TextEditingController());
                                });
                              },
                              icon: Icon(Remix.add_line, color: Theme.of(context).colorScheme.primary),
                              label: Text(
                                AppHelper.translate('add_option').toSentenceCase(),
                                style: Theme.of(context).textTheme.bodySmall!.copyWith(color: Theme.of(context).colorScheme.primary),
                              ),
                            ),

                            // Remove Question Button
                            if (widget.controller.quizQuestions.length > 1)
                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton.icon(
                                  onPressed: () {
                                    _updateQuizQuestions(); // Save current input
                                    setState(() {
                                      widget.controller.quizQuestions.removeAt(index);
                                      _questionControllers[index].dispose();
                                      _questionControllers.removeAt(index);
                                      for (var controller in _optionControllers[index]) {
                                        controller.dispose();
                                      }
                                      _optionControllers.removeAt(index);
                                      _questionKeys.removeAt(index);
                                    });
                                  },
                                  icon: Icon(Remix.delete_bin_line, color: Colors.red),
                                  label: Text(
                                    AppHelper.translate('remove_question').toSentenceCase(),
                                    style: Theme.of(context).textTheme.bodySmall!.copyWith(color: Colors.red),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),

              // Add Question Button
              DynamicButton(
                onTap: () {
                  _updateQuizQuestions(); // Save current input
                  setState(() {
                    widget.controller.quizQuestions.add(
                      QuizQuestion(
                        question: '',
                        options: ['', ''],
                        correctOptionIndex: -1,
                      ),
                    );
                    _questionControllers.add(TextEditingController());
                    _optionControllers.add([TextEditingController(), TextEditingController()]);
                    _questionKeys.add(GlobalKey());
                  });
                },
                builder: (isHovered) => Text(
                  AppHelper.translate('add_question').toSentenceCase(),
                  style: Theme.of(context).textTheme.bodySmall!.copyWith(fontSize: 13, color: Colors.white),
                ),
                backgroundColor: Theme.of(context).colorScheme.primary,
                hoverColor: Theme.of(context).colorScheme.primary.withOpacity(0.8),
              ),
              SizedBox(height: 24),

              // Create Quiz Button
              Align(
                alignment: Alignment.topRight,
                child: DynamicButton(
                  onTap: () async {
                    if (_startDateTime == null || _dueDateTime == null) {
                      AppSnackbar.error(context, AppHelper.translate('please_select_date_range').toSentenceCase());
                      return;
                    }
                    if (!_validateQuizQuestions()) {
                      return; // Stop submission if validation fails
                    }
                    await widget.controller.createQuiz(
                      context,
                      startDate: Timestamp.fromDate(_startDateTime!),
                      dueDate: Timestamp.fromDate(_dueDateTime!),
                    );
                    Navigator.pop(context);
                  },
                  builder: (isHovered) => Text(
                    AppHelper.translate('create_quiz').toSentenceCase(),
                    style: Theme.of(context).textTheme.bodySmall!.copyWith(fontSize: 13, color: Colors.white),
                  ),
                  backgroundColor: Theme.of(context).colorScheme.primary,
                  hoverColor: Theme.of(context).colorScheme.primary.withOpacity(0.8),
                ),
              ),
              SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}
