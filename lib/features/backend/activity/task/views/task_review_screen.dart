import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/activity/task_submission_model.dart';
import 'package:skulhub/shared_components/backend/widget/custom_content_widget.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import '../controllers/task_review_controller.dart';

class TaskReviewScreen extends StatefulWidget {
  final Activity activity;
  final String classroomId;
  final String programId;
  final TaskSubmission submission;
  final Function(TaskSubmission)? onSubmissionUpdated;

  const TaskReviewScreen({
    super.key,
    required this.activity,
    required this.classroomId,
    required this.programId,
    required this.submission,
    this.onSubmissionUpdated,
  });

  @override
  State<TaskReviewScreen> createState() => _TaskReviewScreenState();
}

class _TaskReviewScreenState extends State<TaskReviewScreen> {
  late final TaskReviewController controller;
  final ScrollController _scrollController = ScrollController();

  // Local reactive state for live score updates
  final RxInt _currentTotalScore = 0.obs;
  final RxInt _maxTotalScore = 0.obs;

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      TaskReviewController(
        activity: widget.activity,
        classroomId: widget.classroomId,
        programId: widget.programId,
        submission: widget.submission,
      ),
      tag: 'review_${widget.submission.id}',
    );

    // Initialize Max Score from activity definition
    _maxTotalScore.value = widget.activity.taskRubric?.fold<int>(0, (sum, item) => sum + (item['score'] as int)) ?? 100;

    // Listen to controller's rubric text fields to update the live score badge
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _updateTotalScore();
      // Add listeners to existing controllers
      for (var ctrl in controller.rubricScoreControllers) {
        ctrl.addListener(_updateTotalScore);
      }
    });
  }

  void _updateTotalScore() {
    int total = 0;
    for (var ctrl in controller.rubricScoreControllers) {
      total += int.tryParse(ctrl.text) ?? 0;
    }
    _currentTotalScore.value = total;
  }

  @override
  void dispose() {
    for (var ctrl in controller.rubricScoreControllers) {
      ctrl.removeListener(_updateTotalScore);
    }
    Get.delete<TaskReviewController>(tag: 'review_${widget.submission.id}');
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _submitReview() async {
    // Reconstruct rubrics list from UI inputs for submission
    List<Map<String, dynamic>> finalRubrics = [];
    final taskRubrics = widget.activity.taskRubric ?? [];

    for (int i = 0; i < controller.rubricScoreControllers.length; i++) {
      final scoreStr = controller.rubricScoreControllers[i].text;
      final score = int.tryParse(scoreStr) ?? 0;

      String description = 'Rubric ${i + 1}';
      if (i < taskRubrics.length) {
        description = taskRubrics[i]['description'] ?? description;
      }

      finalRubrics.add({
        'description': description,
        'score': score,
      });
    }

    final result = await controller.updateSubmission(
      context: context,
      feedback: controller.feedbackController.text,
      rubrics: finalRubrics,
    );

    if (result != null && widget.onSubmissionUpdated != null) {
      widget.onSubmissionUpdated!(result);
    }
  }

  // --- TEMPLATE GENERATOR ---
  void _generateFeedbackTemplate() {
    final current = _currentTotalScore.value;
    final max = _maxTotalScore.value > 0 ? _maxTotalScore.value : 100;
    final percentage = (current / max) * 100;
    final studentName = controller.students.isNotEmpty ? controller.students.first.name?.split(' ').first ?? 'Student' : 'Student';

    String template = "";

    if (percentage >= 90) {
      template = "Excellent work, $studentName! You demonstrated a deep understanding of the task requirements. Your submission was thorough and well-structured. Keep up the fantastic effort!";
      controller.selectedStatus.value = 'accepted';
    } else if (percentage >= 75) {
      template = "Good job, $studentName. You met most of the requirements and showed good understanding. There are a few minor areas where you could improve for next time, but overall this is a solid submission.";
      controller.selectedStatus.value = 'accepted';
    } else if (percentage >= 60) {
      template = "Fair attempt, $studentName. You have covered the basics, but some key elements were missing or could be developed further. Please review the rubric criteria to understand how to improve your score.";
      controller.selectedStatus.value = 'pending';
    } else {
      template = "Hi $studentName, unfortunately this submission does not meet the passing criteria. Significant parts of the task requirements are missing or incorrect. Please review the material and instructions carefully.";
      controller.selectedStatus.value = 'rejected';
    }

    controller.feedbackController.text = template;
  }

  // --- UI HELPERS ---

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0, top: 4.0),
      child: Text(
        title.toUpperCase(),
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
          color: Theme.of(context).hintColor.withOpacity(0.6),
          letterSpacing: 1.2,
          fontWeight: FontWeight.bold,
          fontSize: 12,
        ),
      ),
    );
  }

  Widget _buildMinimalCard({required Widget child, EdgeInsetsGeometry? padding}) {
    return Container(
      width: double.infinity,
      padding: padding ?? const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Theme.of(context).dividerColor.withOpacity(0.08),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );
  }

  // --- MAIN BUILD ---

  @override
  Widget build(BuildContext context) {
    final isDesktop = ResponsiveBuilder.isDesktop(context);
    final horizontalPadding = isDesktop ? desktopContentPadding : kSpacing;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Theme.of(context).cardColor,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        leading: IconButton(
          icon: Icon(EvaIcons.arrowBack, color: Theme.of(context).iconTheme.color),
          onPressed: () => AppRoutes.goBack(context: context),
        ),
        title: Text(
          "Review Submission",
          style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
      ),
      body: Obx(() {
        if (controller.isLoading.value) {
          return const Center(child: LoadingAnimationWidget());
        }

        return SingleChildScrollView(
          controller: _scrollController,
          padding: EdgeInsets.symmetric(horizontal: horizontalPadding, vertical: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // --- TASK TITLE & META ---
              Text(
                widget.activity.title,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              if (widget.activity.briefDescription != null)
                Text(
                  widget.activity.briefDescription!,
                  style: TextStyle(color: Theme.of(context).hintColor),
                ),

              const SizedBox(height: 32),

              _buildStudentInfo(),
              const SizedBox(height: 32),

              // --- INSTRUCTIONS ---
              _buildSectionHeader(AppHelper.translate('instruction')),
              _buildMinimalCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: (widget.activity.taskContent ?? []).map((content) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: CustomContentWidget(data: content),
                    );
                  }).toList(),
                ),
              ),

              const SizedBox(height: 32),
              _buildSubmissionContent(),
              const SizedBox(height: 32),
              _buildGradingSection(),
              const SizedBox(height: 50),
            ],
          ),
        );
      }),
    );
  }

  // --- WIDGETS ---

  Widget _buildStudentInfo() {
    final student = controller.students.firstWhereOrNull((s) => s.id == widget.submission.submittedBy);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionHeader("Student Information"),
        _buildMinimalCard(
          child: Row(
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: AppHelper.getBgImageColor(student?.id ?? ''),
                backgroundImage: student?.image != null ? NetworkImage(student!.image!) : null,
                child: student?.image == null ? Text(AppHelper.getInitials(student?.name ?? 'S'), style: const TextStyle(fontWeight: FontWeight.bold)) : null,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      student?.name ?? 'Unknown Student',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      "Submitted: ${DateFormat('dd MMM yyyy, hh:mm a').format(widget.submission.submittedAt?.toDate() ?? DateTime.now())}",
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).hintColor),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSubmissionContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionHeader("Submission Content"),
        _buildMinimalCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (widget.submission.submissionData?.isEmpty ?? true)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: Center(
                    child: Text(
                      "No text content provided.",
                      style: TextStyle(color: Theme.of(context).hintColor),
                    ),
                  ),
                ),
              ...?widget.submission.submissionData?.map(
                (data) => Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: CustomContentWidget(data: data.toMap()),
                ),
              ),
            ],
          ),
        ),

        if (widget.submission.attachments?.isNotEmpty ?? false) ...[
          const SizedBox(height: 32),
          _buildSectionHeader("Attachments"),
          _buildMinimalCard(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: widget.submission.attachments!.map((att) {
                return ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(color: Theme.of(context).primaryColor.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
                    child: Icon(EvaIcons.fileTextOutline, color: Theme.of(context).primaryColor),
                  ),
                  title: const Text("Attachment", style: TextStyle(fontWeight: FontWeight.w600)),
                  trailing: IconButton(
                    icon: const Icon(EvaIcons.downloadOutline),
                    onPressed: () {
                      // Trigger download logic
                    },
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildGradingSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Total Score Display
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [Theme.of(context).primaryColor, Theme.of(context).primaryColor.withOpacity(0.8)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(color: Theme.of(context).primaryColor.withOpacity(0.3), blurRadius: 12, offset: const Offset(0, 6)),
            ],
          ),
          child: Column(
            children: [
              Text(
                "TOTAL SCORE",
                style: TextStyle(color: Colors.white.withOpacity(0.8), fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1.2),
              ),
              const SizedBox(height: 8),
              Obx(() {
                final current = _currentTotalScore.value;
                final max = _maxTotalScore.value > 0 ? _maxTotalScore.value : 100;
                int percentage = ((current / max) * 100).round();

                return Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      "$current",
                      style: const TextStyle(color: Colors.white, fontSize: 42, fontWeight: FontWeight.bold, height: 1),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6, left: 4),
                      child: Text(
                        "/ $max",
                        style: TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 20, fontWeight: FontWeight.w600),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        "$percentage%",
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                );
              }),
            ],
          ),
        ),

        const SizedBox(height: 32),
        _buildSectionHeader("Rubric Evaluation"),

        if (controller.rubricScoreControllers.isNotEmpty)
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.zero,
            itemCount: controller.rubricScoreControllers.length,
            separatorBuilder: (c, i) => const SizedBox(height: 16),
            itemBuilder: (context, index) {
              final taskRubrics = widget.activity.taskRubric ?? [];
              String title = 'Criteria ${index + 1}';
              String? description;
              int maxScore = 10;

              if (index < taskRubrics.length) {
                final r = taskRubrics[index];
                title = r['content'] ?? title;
                description = r['description'];
                maxScore = r['score'] as int? ?? 10;
              }

              return _buildMinimalCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                          ),
                        ),
                        Container(
                          decoration: BoxDecoration(
                            color: Theme.of(context).scaffoldBackgroundColor,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.2)),
                          ),
                          width: 80,
                          child: Row(
                            children: [
                              Expanded(
                                child: TextFormField(
                                  controller: controller.rubricScoreControllers[index],
                                  keyboardType: TextInputType.number,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(fontWeight: FontWeight.bold),
                                  decoration: const InputDecoration(
                                    border: InputBorder.none,
                                    isDense: true,
                                    contentPadding: EdgeInsets.symmetric(vertical: 8),
                                  ),
                                  // 1. Only allow digits (prevents negative signs)
                                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                                  onChanged: (val) {
                                    // 2. Real-time clamping logic
                                    if (val.isEmpty) return;

                                    int? inputVal = int.tryParse(val);
                                    if (inputVal != null) {
                                      if (inputVal > maxScore) {
                                        // Update controller without triggering loop (if needed) or simple reset
                                        // We use the controller to enforce the text immediately
                                        controller.rubricScoreControllers[index].value = TextEditingValue(
                                          text: maxScore.toString(),
                                          selection: TextSelection.collapsed(offset: maxScore.toString().length),
                                        );
                                      }
                                      // Negative values already blocked by inputFormatters,
                                      // but conceptually if inputVal < 0 set to 0.
                                    }
                                  },
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.only(right: 8),
                                child: Text("/$maxScore", style: TextStyle(color: Theme.of(context).hintColor, fontSize: 12)),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (description != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 8.0),
                        child: Text(
                          description,
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).hintColor),
                        ),
                      ),
                  ],
                ),
              );
            },
          )
        else
          const Center(child: Text("No grading criteria found.")),

        const SizedBox(height: 32),
        _buildSectionHeader("Feedback & Status"),

        _buildMinimalCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: _generateFeedbackTemplate,
                  icon: Icon(Symbols.magic_button, size: 16, color: Theme.of(context).primaryColor),
                  label: Text("Generate Template", style: TextStyle(color: Theme.of(context).primaryColor)),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: controller.feedbackController,
                maxLines: 4,
                decoration: InputDecoration(
                  hintText: "Enter constructive feedback...",
                  hintStyle: TextStyle(color: Theme.of(context).hintColor),
                  filled: true,
                  fillColor: Theme.of(context).scaffoldBackgroundColor,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                  contentPadding: const EdgeInsets.all(16),
                ),
              ),
              const SizedBox(height: 24),
              const Text("Decision", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              const SizedBox(height: 12),
              Obx(
                () => Row(
                  children: [
                    _buildStatusChip(label: "Accepted", value: "accepted", icon: EvaIcons.checkmarkCircle2, color: Colors.green),
                    const SizedBox(width: 8),
                    _buildStatusChip(label: "Hold", value: "pending", icon: EvaIcons.pauseCircle, color: Colors.orange),
                    const SizedBox(width: 8),
                    _buildStatusChip(label: "Rejected", value: "rejected", icon: EvaIcons.closeCircle, color: Colors.red),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: DynamicButton(
                  onTap: _submitReview,
                  builder: (isHovered) => Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(EvaIcons.saveOutline, size: 20, color: Colors.white),
                      const SizedBox(width: 10),
                      Text(
                        AppHelper.translate('save_review').toTitleCase(),
                        style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
                      ),
                    ],
                  ),
                  backgroundColor: Theme.of(context).primaryColor,
                  hoverColor: Theme.of(context).primaryColor.withOpacity(0.8),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStatusChip({required String label, required String value, required IconData icon, required Color color}) {
    final isSelected = controller.selectedStatus.value == value;
    return Expanded(
      child: GestureDetector(
        onTap: () => controller.selectedStatus.value = value,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: isSelected ? color.withOpacity(0.1) : Theme.of(context).scaffoldBackgroundColor,
            border: Border.all(
              color: isSelected ? color : Theme.of(context).dividerColor.withOpacity(0.2),
              width: isSelected ? 1.5 : 1,
            ),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 20, color: isSelected ? color : Theme.of(context).hintColor),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                  color: isSelected ? color : Theme.of(context).hintColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
