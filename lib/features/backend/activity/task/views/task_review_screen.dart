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

  final RxInt _currentTotalScore = 0.obs;
  final RxInt _maxTotalScore = 0.obs;

  // --- Design Variables ---
  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _scaffoldBg => Theme.of(context).scaffoldBackgroundColor;
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.05) : Theme.of(context).dividerColor.withOpacity(0.08);
  Color get _textMain => Theme.of(context).colorScheme.onSurface;
  Color get _textSub => Theme.of(context).colorScheme.onSurface.withOpacity(0.6);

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

    _maxTotalScore.value = widget.activity.taskRubric?.fold<int>(0, (sum, item) => sum + (item['score'] as int)) ?? 100;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _updateTotalScore();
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
    List<Map<String, dynamic>> finalRubrics = [];
    final taskRubrics = widget.activity.taskRubric ?? [];

    for (int i = 0; i < controller.rubricScoreControllers.length; i++) {
      final scoreStr = controller.rubricScoreControllers[i].text;
      final score = int.tryParse(scoreStr) ?? 0;
      String description = 'Rubric ${i + 1}';
      if (i < taskRubrics.length) description = taskRubrics[i]['description'] ?? description;

      finalRubrics.add({'description': description, 'score': score});
    }

    final result = await controller.updateSubmission(context: context, feedback: controller.feedbackController.text, rubrics: finalRubrics);
    if (result != null && widget.onSubmissionUpdated != null) {
      widget.onSubmissionUpdated!(result);
    }
  }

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
      padding: const EdgeInsets.only(bottom: 10.0, top: 4.0),
      child: Text(
        title.toUpperCase(),
        style: TextStyle(color: _textSub, letterSpacing: 1.2, fontWeight: FontWeight.w600, fontSize: 11),
      ),
    );
  }

  Widget _buildMinimalCard({required Widget child, EdgeInsetsGeometry? padding}) {
    return Container(
      width: double.infinity,
      padding: padding ?? const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor, width: 1),
      ),
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = ResponsiveBuilder.isDesktop(context);

    return Scaffold(
      backgroundColor: _scaffoldBg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        iconTheme: IconThemeData(color: _textMain),
        leading: IconButton(
          onPressed: () => AppRoutes.goBack(context: context),
          icon: const Icon(EvaIcons.arrowBack, size: 22),
        ),
        title: Text(
          "REVIEW SUBMISSION",
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: _textSub, letterSpacing: 1.2),
        ),
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000),
          child: Container(
            height: double.infinity,
            margin: EdgeInsets.symmetric(horizontal: isDesktop ? 24 : 0),
            decoration: BoxDecoration(
              color: _cardBg,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              border: Border.all(color: _borderColor, width: 1),
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              child: Obx(() {
                if (controller.isLoading.value) return const Center(child: LoadingAnimationWidget(height: 30));

                return CustomScrollView(
                  controller: _scrollController,
                  physics: const BouncingScrollPhysics(),
                  slivers: [
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.symmetric(horizontal: isDesktop ? 32 : 16, vertical: 24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // --- TASK META ---
                            Text(
                              widget.activity.title,
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: _textMain, letterSpacing: -0.2),
                            ),
                            if (widget.activity.briefDescription != null) ...[
                              const SizedBox(height: 6),
                              Text(widget.activity.briefDescription!, style: TextStyle(fontSize: 12, color: _textSub)),
                            ],
                            const SizedBox(height: 24),

                            _buildStudentInfo(),
                            const SizedBox(height: 24),

                            // --- INSTRUCTIONS ---
                            _buildSectionHeader(AppHelper.translate('instruction')),
                            _buildMinimalCard(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: (widget.activity.taskContent ?? [])
                                    .map(
                                      (content) => Padding(
                                        padding: const EdgeInsets.only(bottom: 12),
                                        child: CustomContentWidget(data: content, fontSize: 12),
                                      ),
                                    )
                                    .toList(),
                              ),
                            ),
                            const SizedBox(height: 24),

                            _buildSubmissionContent(),
                            const SizedBox(height: 24),

                            _buildGradingSection(),
                            const SizedBox(height: 40),
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              }),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStudentInfo() {
    final student = controller.students.firstWhereOrNull((s) => s.id == widget.submission.submittedBy);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionHeader("Student Information"),
        _buildMinimalCard(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: AppHelper.getBgImageColor(student?.id ?? ''),
                backgroundImage: student?.image != null ? NetworkImage(student!.image!) : null,
                child: student?.image == null ? Text(AppHelper.getInitials(student?.name ?? 'S'), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)) : null,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      student?.name ?? 'Unknown Student',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _textMain),
                    ),
                    const SizedBox(height: 2),
                    Text("Submitted: ${DateFormat('dd MMM yy, hh:mm a').format(widget.submission.submittedAt?.toDate() ?? DateTime.now())}", style: TextStyle(fontSize: 10, color: _textSub)),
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
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Center(
                    child: Text("No text content provided.", style: TextStyle(color: _textSub, fontSize: 12)),
                  ),
                ),
              ...?widget.submission.submissionData?.map(
                (data) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: CustomContentWidget(data: data.toMap(), fontSize: 12),
                ),
              ),
            ],
          ),
        ),
        if (widget.submission.attachments?.isNotEmpty ?? false) ...[
          const SizedBox(height: 16),
          _buildSectionHeader("Attachments"),
          _buildMinimalCard(
            padding: const EdgeInsets.all(8),
            child: Column(
              children: widget.submission.attachments!.map((att) {
                return ListTile(
                  dense: true,
                  leading: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(color: Theme.of(context).primaryColor.withOpacity(0.1), borderRadius: BorderRadius.circular(6)),
                    child: Icon(EvaIcons.fileTextOutline, color: Theme.of(context).primaryColor, size: 16),
                  ),
                  title: Text(
                    "Attachment",
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: _textMain),
                  ),
                  trailing: IconButton(
                    icon: Icon(EvaIcons.downloadOutline, size: 18, color: _textSub),
                    onPressed: () {},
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
        // Solid Gradient background to prevent shadow clipping dirtiness
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [Theme.of(context).primaryColor, Color.alphaBlend(Colors.black.withOpacity(0.1), Theme.of(context).primaryColor)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(16),
            boxShadow: [if (!_isDark) BoxShadow(color: Theme.of(context).primaryColor.withOpacity(0.2), blurRadius: 10, offset: const Offset(0, 4))],
          ),
          child: Column(
            children: [
              Text(
                "TOTAL SCORE",
                style: TextStyle(color: Colors.white.withOpacity(0.9), fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 1.2),
              ),
              const SizedBox(height: 6),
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
                      style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w700, height: 1),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4, left: 4),
                      child: Text(
                        "/ $max",
                        style: TextStyle(color: Colors.white.withOpacity(0.8), fontSize: 14, fontWeight: FontWeight.w600),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(color: Colors.white.withOpacity(0.2), borderRadius: BorderRadius.circular(12)),
                      child: Text(
                        "$percentage%",
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 11),
                      ),
                    ),
                  ],
                );
              }),
            ],
          ),
        ),

        const SizedBox(height: 24),
        _buildSectionHeader("Rubric Evaluation"),
        if (controller.rubricScoreControllers.isNotEmpty)
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.zero,
            itemCount: controller.rubricScoreControllers.length,
            separatorBuilder: (c, i) => const SizedBox(height: 12),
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
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: _textMain),
                          ),
                        ),
                        Container(
                          decoration: BoxDecoration(
                            color: _scaffoldBg,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: _borderColor),
                          ),
                          width: 70,
                          child: Row(
                            children: [
                              Expanded(
                                child: TextFormField(
                                  controller: controller.rubricScoreControllers[index],
                                  keyboardType: TextInputType.number,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: _textMain),
                                  decoration: const InputDecoration(border: InputBorder.none, isDense: true, contentPadding: EdgeInsets.symmetric(vertical: 6)),
                                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                                  onChanged: (val) {
                                    if (val.isEmpty) return;
                                    int? inputVal = int.tryParse(val);
                                    if (inputVal != null && inputVal > maxScore) {
                                      controller.rubricScoreControllers[index].value = TextEditingValue(
                                        text: maxScore.toString(),
                                        selection: TextSelection.collapsed(offset: maxScore.toString().length),
                                      );
                                    }
                                  },
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.only(right: 6),
                                child: Text("/$maxScore", style: TextStyle(color: _textSub, fontSize: 10)),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (description != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 6.0),
                        child: Text(description, style: TextStyle(fontSize: 11, color: _textSub)),
                      ),
                  ],
                ),
              );
            },
          )
        else
          Center(
            child: Text("No grading criteria found.", style: TextStyle(color: _textSub, fontSize: 12)),
          ),

        const SizedBox(height: 24),
        _buildSectionHeader("Feedback & Status"),
        _buildMinimalCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: _generateFeedbackTemplate,
                  icon: Icon(Symbols.magic_button, size: 14, color: Theme.of(context).primaryColor),
                  label: Text(
                    "Generate Template",
                    style: TextStyle(color: Theme.of(context).primaryColor, fontSize: 11, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              TextField(
                controller: controller.feedbackController,
                maxLines: 4,
                style: TextStyle(fontSize: 12, color: _textMain),
                decoration: InputDecoration(
                  hintText: "Enter constructive feedback...",
                  hintStyle: TextStyle(color: _textSub, fontSize: 12),
                  filled: true,
                  fillColor: _scaffoldBg,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: _borderColor),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: _borderColor),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: Theme.of(context).primaryColor.withOpacity(0.5)),
                  ),
                  contentPadding: const EdgeInsets.all(12),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                "Decision",
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: _textMain),
              ),
              const SizedBox(height: 10),
              Obx(
                () => Row(
                  children: [
                    _buildStatusChip(label: "Accepted", value: "accepted", icon: EvaIcons.checkmarkCircle2, color: const Color(0xFF10B981)),
                    const SizedBox(width: 8),
                    _buildStatusChip(label: "Hold", value: "pending", icon: EvaIcons.pauseCircle, color: const Color(0xFFF59E0B)),
                    const SizedBox(width: 8),
                    _buildStatusChip(label: "Rejected", value: "rejected", icon: EvaIcons.closeCircle, color: const Color(0xFFEF4444)),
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
                      const Icon(EvaIcons.saveOutline, size: 16, color: Colors.white),
                      const SizedBox(width: 8),
                      Text(
                        AppHelper.translate('save_review').toTitleCase(),
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: Colors.white),
                      ),
                    ],
                  ),
                  backgroundColor: Theme.of(context).primaryColor,
                  hoverColor: Theme.of(context).primaryColor.withOpacity(0.9),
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
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: isSelected ? color.withOpacity(0.1) : _scaffoldBg,
            border: Border.all(color: isSelected ? color.withOpacity(0.5) : _borderColor, width: 1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 18, color: isSelected ? color : _textSub),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 11, color: isSelected ? color : _textSub),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
