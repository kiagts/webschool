import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/activity/task_submission_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/custom_content_widget.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../controllers/task_management_controller.dart';
import 'task_review_screen.dart';

class TaskManagementScreen extends StatefulWidget {
  final Activity activity;
  final String classroomId;
  final String programId;

  const TaskManagementScreen({
    super.key,
    required this.activity,
    required this.classroomId,
    required this.programId,
  });

  @override
  State<TaskManagementScreen> createState() => _TaskManagementScreenState();
}

class _TaskManagementScreenState extends State<TaskManagementScreen> {
  late final TaskManagementController controller;
  final ScrollController _scrollController = ScrollController();

  // 'all', 'accepted', 'pending', 'rejected', 'missing'
  final RxString _statusFilter = 'all'.obs;

  // --- Design Variables ---
  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _scaffoldBg => Theme.of(context).scaffoldBackgroundColor;
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.07) : Theme.of(context).dividerColor.withOpacity(0.09);
  Color get _textMain => Theme.of(context).colorScheme.onSurface;
  Color get _textSub => Theme.of(context).colorScheme.onSurface.withOpacity(0.55);

  // --- Muted Vibrant Colors (Modern Futuristic) ---
  final Color _tealAccent = const Color(0xFF14B8A6);
  final Color _solidGreen = const Color(0xFF10B981);
  final Color _solidRed = const Color(0xFFEF4444);
  final Color _solidOrange = const Color(0xFFF59E0B);
  final Color _solidMissing = const Color(0xFF94A3B8);

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      TaskManagementController(
        activity: widget.activity,
        classroomId: widget.classroomId,
        programId: widget.programId,
      ),
      tag: widget.activity.id,
    );
  }

  // --- LOGIC HELPERS ---
  void _showDeleteSubmissionDialog(TaskSubmission submission) {
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        backgroundColor: _cardBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          AppHelper.translate('confirm_deletion'),
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: _textMain,
          ),
        ),
        content: Text(
          AppHelper.translate('confirm_delete_submission_desc'),
          style: TextStyle(fontSize: 13, color: _textSub),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(
              AppHelper.translate('cancel'),
              style: TextStyle(color: _textSub),
            ),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(dialogContext);
              await controller.deleteSubmission(submission, context);
            },
            child: Text(
              AppHelper.translate('delete'),
              style: const TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
    );
  }

  void _showSubmissionDetailDialog(
    UserModel? user,
    dynamic group,
    TaskSubmission? submission,
    int maxScore,
  ) {
    int currentScore = _calculateSubmissionScore(submission);
    final passingGrade = widget.activity.taskPassingGrade ?? 0;
    double percentage = maxScore > 0 ? (currentScore / maxScore * 100) : 0;
    bool isPassed = percentage >= passingGrade;
    bool hasScore = submission != null && submission.rubrics != null && submission.rubrics!.isNotEmpty;

    String titleName = user?.name ?? AppHelper.translate('group', args: [group?.toString() ?? '']);
    if (group != null && group is! String) {
      titleName = AppHelper.translate('group_submission');
    }

    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: _cardBg,
        insetPadding: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: _borderColor),
        ),
        child: Container(
          width: 500,
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.85,
          ),
          child: Column(
            children: [
              // Header
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            titleName,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: _textMain,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              _buildStatusBadge(
                                submission?.status ?? 'not_submitted',
                              ),
                              if (hasScore) ...[
                                _buildPassingBadge(isPassed),
                                Text(
                                  '$currentScore/$maxScore ${AppHelper.translate("pts")}',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12,
                                    color: _textMain,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: Icon(EvaIcons.close, color: _textSub, size: 20),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: _borderColor),

              // Content
              Expanded(
                child: submission == null
                    ? Center(
                        child: Text(
                          AppHelper.translate('no_submission_record'),
                          style: TextStyle(color: _textSub, fontSize: 12),
                        ),
                      )
                    : SingleChildScrollView(
                        padding: const EdgeInsets.all(20),
                        physics: const BouncingScrollPhysics(),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (submission.feedback != null && submission.feedback!.isNotEmpty) ...[
                              _buildSectionTitle(
                                AppHelper.translate('teacher_feedback'),
                                EvaIcons.messageCircleOutline,
                              ),
                              const SizedBox(height: 8),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: _tealAccent.withOpacity(0.06),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: _tealAccent.withOpacity(0.2),
                                  ),
                                ),
                                child: Text(
                                  submission.feedback!,
                                  style: TextStyle(
                                    height: 1.5,
                                    fontSize: 12,
                                    color: _textMain,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 20),
                            ],
                            if (submission.rubrics != null && submission.rubrics!.isNotEmpty) ...[
                              _buildSectionTitle(
                                AppHelper.translate('rubric_score'),
                                EvaIcons.listOutline,
                              ),
                              const SizedBox(height: 8),
                              ...submission.rubrics!.map((item) {
                                return Container(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _scaffoldBg,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: _borderColor),
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          item['description'] ?? AppHelper.translate('criteria'),
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: _textMain,
                                          ),
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: _cardBg,
                                          borderRadius: BorderRadius.circular(6),
                                          border: Border.all(color: _borderColor),
                                        ),
                                        child: Text(
                                          '${item['score']} ${AppHelper.translate("pts")}',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 11,
                                            color: _textMain,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }),
                              const SizedBox(height: 20),
                            ],
                            _buildSectionTitle(
                              AppHelper.translate('submission_history'),
                              EvaIcons.clockOutline,
                            ),
                            const SizedBox(height: 12),
                            if (submission.submissionLog != null && submission.submissionLog!.isNotEmpty)
                              Builder(
                                builder: (context) {
                                  var logs = List<SubmissionLog>.from(
                                    submission.submissionLog!,
                                  );
                                  logs.sort(
                                    (a, b) => b.timestamp.compareTo(a.timestamp),
                                  );
                                  return ListView.builder(
                                    shrinkWrap: true,
                                    physics: const NeverScrollableScrollPhysics(),
                                    padding: EdgeInsets.zero,
                                    itemCount: logs.length,
                                    itemBuilder: (context, index) {
                                      final log = logs[index];
                                      return _buildTimelineItem(
                                        log,
                                        index == logs.length - 1,
                                      );
                                    },
                                  );
                                },
                              )
                            else
                              Text(
                                AppHelper.translate('no_history_logs'),
                                style: TextStyle(
                                  color: _textSub,
                                  fontStyle: FontStyle.italic,
                                  fontSize: 12,
                                ),
                              ),
                          ],
                        ),
                      ),
              ),

              // Bottom Action Bar
              Divider(height: 1, color: _borderColor),
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (submission != null)
                      TextButton.icon(
                        onPressed: () {
                          Navigator.pop(context);
                          _showDeleteSubmissionDialog(submission);
                        },
                        icon: const Icon(EvaIcons.trash2Outline, size: 16),
                        style: TextButton.styleFrom(foregroundColor: _solidRed),
                        label: Text(
                          AppHelper.translate('delete'),
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    const SizedBox(width: 8),
                    ElevatedButton.icon(
                      onPressed: submission == null
                          ? null
                          : () {
                              Navigator.pop(context);
                              _navigateToReviewScreen(submission);
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _tealAccent,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      icon: const Icon(EvaIcons.editOutline, size: 16),
                      label: Text(
                        AppHelper.translate('review'),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _navigateToReviewScreen(TaskSubmission submission) {
    AppRoutes.pushScreen(
      context: context,
      child: TaskReviewScreen(
        activity: widget.activity,
        classroomId: widget.classroomId,
        programId: widget.programId,
        submission: submission,
        onSubmissionUpdated: (updatedSubmission) {
          final index = controller.submissions.indexWhere((s) => s.id == updatedSubmission.id);
          if (index != -1) {
            controller.submissions[index] = updatedSubmission;
            controller.submissions.refresh();
          }
        },
      ),
    );
  }

  UserModel? _getStudent(String userId) {
    return controller.students.firstWhereOrNull((s) => s.id == userId);
  }

  String _formatDate(Timestamp? timestamp) {
    if (timestamp == null) return AppHelper.translate('na');
    return DateFormat('MMM d, h:mm a').format(timestamp.toDate());
  }

  int _calculateTotalRubricScore() {
    return widget.activity.taskRubric?.fold<int>(
          0,
          (sum, item) => sum + (item['score'] as int? ?? 0),
        ) ??
        100;
  }

  int _calculateSubmissionScore(TaskSubmission? submission) {
    if (submission == null || submission.rubrics == null) return 0;
    return submission.rubrics!.fold<int>(
      0,
      (sum, item) => sum + (item['score'] as int? ?? 0),
    );
  }

  Map<String, dynamic> _calculateStats() {
    final submissions = controller.submissions;
    int acceptedCount = 0, rejectedCount = 0, pendingCount = 0;

    for (var sub in submissions) {
      final s = sub.status?.toLowerCase() ?? '';
      if (s == 'accepted' || s == 'reviewed_accepted') {
        acceptedCount++;
      } else if (s == 'rejected' || s == 'reviewed_rejected') {
        rejectedCount++;
      } else {
        pendingCount++;
      }
    }

    int totalExpected = widget.activity.taskIsGroupTask?[widget.classroomId] == true ? (widget.activity.taskGroups?[widget.classroomId]?.length ?? 0) : controller.students.length;

    int submittedTotal = submissions.length;
    int missingCount = (totalExpected - submittedTotal).clamp(0, totalExpected);

    return {
      'submitted': submittedTotal,
      'total': totalExpected,
      'accepted': acceptedCount,
      'rejected': rejectedCount,
      'pending': pendingCount,
      'missing': missingCount,
      'maxScore': _calculateTotalRubricScore(),
    };
  }

  @override
  void dispose() {
    Get.delete<TaskManagementController>(tag: widget.activity.id);
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = ResponsiveBuilder.isDesktop(context);
    final bool isGroupTask = widget.activity.taskIsGroupTask?[widget.classroomId] == true;

    // Zero individual AppBar — integrates 100% seamlessly into ActivityDetailWrapper
    return Obx(() {
      final stats = _calculateStats();

      return Scaffold(
        backgroundColor: _scaffoldBg,
        body: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960),
            child: Container(
              height: double.infinity,
              margin: EdgeInsets.symmetric(horizontal: isDesktop ? 24 : 0),
              decoration: BoxDecoration(
                color: _cardBg,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
                boxShadow: [
                  if (isDesktop && !_isDark)
                    BoxShadow(
                      color: _tealAccent.withOpacity(0.06),
                      blurRadius: 32,
                      spreadRadius: -4,
                      offset: const Offset(0, 8),
                    ),
                ],
                border: Border.all(color: _borderColor, width: 1),
              ),
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
                child: CustomScrollView(
                  controller: _scrollController,
                  physics: const BouncingScrollPhysics(),
                  slivers: [
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          isDesktop ? 28.0 : 16.0,
                          18,
                          isDesktop ? 28.0 : 16.0,
                          80,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // 1. HEADER + STUDENT PREVIEW SWITCH
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: _tealAccent.withOpacity(0.12),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: _tealAccent.withOpacity(0.3),
                                    ),
                                  ),
                                  child: Icon(
                                    Remix.task_line,
                                    color: _tealAccent,
                                    size: 20,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        widget.activity.title,
                                        style: TextStyle(
                                          fontSize: 15.5,
                                          fontWeight: FontWeight.w800,
                                          color: _textMain,
                                          letterSpacing: -0.2,
                                        ),
                                      ),
                                      if ((widget.activity.briefDescription ?? '').isNotEmpty) ...[
                                        const SizedBox(height: 3),
                                        Text(
                                          widget.activity.briefDescription!,
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            color: _textSub,
                                            height: 1.4,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ],
                            ),

                            const SizedBox(height: 18),

                            // 2. EXECUTIVE TASK ANALYTICS & DONUT CARD
                            _buildGradientStatsSection(stats),
                            const SizedBox(height: 18),

                            // 3. INSTRUCTIONS & RUBRIC (Collapsible)
                            Container(
                              decoration: BoxDecoration(
                                color: _isDark ? const Color(0xFF161C2A) : _scaffoldBg.withOpacity(0.55),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: _borderColor),
                              ),
                              child: Theme(
                                data: Theme.of(context).copyWith(
                                  dividerColor: Colors.transparent,
                                ),
                                child: ExpansionTile(
                                  initiallyExpanded: false,
                                  tilePadding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 4,
                                  ),
                                  leading: Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: Colors.amber.withOpacity(0.14),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: const Icon(
                                      EvaIcons.bulbOutline,
                                      color: Colors.amber,
                                      size: 16,
                                    ),
                                  ),
                                  title: Text(
                                    AppHelper.translate('instruction_rubric'),
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13,
                                      color: _textMain,
                                    ),
                                  ),
                                  subtitle: Text(
                                    AppHelper.translate(
                                      'due',
                                      args: [
                                        _formatDate(
                                          widget.activity.classSchedules?[widget.classroomId]?['endTime'] as Timestamp?,
                                        ),
                                      ],
                                    ),
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: _textSub,
                                    ),
                                  ),
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.fromLTRB(
                                        16,
                                        0,
                                        16,
                                        16,
                                      ),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Divider(
                                            height: 16,
                                            color: _borderColor,
                                          ),
                                          if (widget.activity.taskContent != null)
                                            ...widget.activity.taskContent!.map(
                                              (c) => CustomContentWidget(
                                                data: c,
                                                fontSize: 12,
                                              ),
                                            ),
                                          if ((widget.activity.taskRubric ?? []).isNotEmpty) ...[
                                            const SizedBox(height: 16),
                                            Text(
                                              AppHelper.translate(
                                                'grading_rubric',
                                              ),
                                              style: TextStyle(
                                                fontWeight: FontWeight.w700,
                                                fontSize: 12,
                                                color: _textMain,
                                              ),
                                            ),
                                            const SizedBox(height: 8),
                                            Container(
                                              decoration: BoxDecoration(
                                                border: Border.all(
                                                  color: _borderColor,
                                                ),
                                                borderRadius: BorderRadius.circular(10),
                                              ),
                                              child: Column(
                                                children: widget.activity.taskRubric!.map((item) {
                                                  return Container(
                                                    padding: const EdgeInsets.all(
                                                      10,
                                                    ),
                                                    decoration: BoxDecoration(
                                                      border: Border(
                                                        bottom: BorderSide(
                                                          color: _borderColor,
                                                        ),
                                                      ),
                                                    ),
                                                    child: Row(
                                                      children: [
                                                        Expanded(
                                                          child: Text(
                                                            item['description'] ?? '',
                                                            style: TextStyle(
                                                              fontSize: 11,
                                                              color: _textSub,
                                                            ),
                                                          ),
                                                        ),
                                                        const SizedBox(
                                                          width: 8,
                                                        ),
                                                        Container(
                                                          padding: const EdgeInsets.symmetric(
                                                            horizontal: 8,
                                                            vertical: 3,
                                                          ),
                                                          decoration: BoxDecoration(
                                                            color: _cardBg,
                                                            borderRadius: BorderRadius.circular(
                                                              6,
                                                            ),
                                                            border: Border.all(
                                                              color: _borderColor,
                                                            ),
                                                          ),
                                                          child: Text(
                                                            '${item['score']} ${AppHelper.translate("pts")}',
                                                            style: TextStyle(
                                                              fontWeight: FontWeight.w700,
                                                              fontSize: 10,
                                                              color: _textMain,
                                                            ),
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  );
                                                }).toList(),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 22),

                            // 4. LIST HEADER & QUICK FILTERS
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  isGroupTask ? AppHelper.translate('group_list') : AppHelper.translate('student_list'),
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                    color: _textMain,
                                  ),
                                ),
                                Text(
                                  AppHelper.translate(
                                    'submitted_count',
                                    args: [
                                      stats['submitted'].toString(),
                                      stats['total'].toString(),
                                    ],
                                  ),
                                  style: TextStyle(
                                    color: _textSub,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              physics: const BouncingScrollPhysics(),
                              child: Row(
                                children: [
                                  _buildFilterChip(
                                    keyVal: 'all',
                                    label: '${AppHelper.translate("all")} (${stats["total"]})',
                                  ),
                                  const SizedBox(width: 6),
                                  _buildFilterChip(
                                    keyVal: 'accepted',
                                    label: '${AppHelper.translate("status_accepted")} (${stats["accepted"]})',
                                    activeColor: _solidGreen,
                                  ),
                                  const SizedBox(width: 6),
                                  _buildFilterChip(
                                    keyVal: 'pending',
                                    label: '${AppHelper.translate("status_pending")} (${stats["pending"]})',
                                    activeColor: _solidOrange,
                                  ),
                                  const SizedBox(width: 6),
                                  _buildFilterChip(
                                    keyVal: 'rejected',
                                    label: '${AppHelper.translate("status_rejected")} (${stats["rejected"]})',
                                    activeColor: _solidRed,
                                  ),
                                  const SizedBox(width: 6),
                                  _buildFilterChip(
                                    keyVal: 'missing',
                                    label: '${AppHelper.translate("status_missing")} (${stats["missing"]})',
                                    activeColor: _solidMissing,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),

                            // 5. SUBMISSIONS LIST
                            if (!controller.isStudentLoaded.value)
                              const Center(
                                child: Padding(
                                  padding: EdgeInsets.all(20),
                                  child: LoadingAnimationWidget(height: 30),
                                ),
                              )
                            else if (controller.students.isEmpty)
                              Center(
                                child: Padding(
                                  padding: const EdgeInsets.all(20),
                                  child: Text(
                                    AppHelper.translate('no_students_enrolled'),
                                    style: TextStyle(
                                      color: _textSub,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              )
                            else
                              _buildSubmissionList(
                                maxScore: stats['maxScore'],
                                isGroupTask: isGroupTask,
                              ),

                            const SizedBox(height: 28),

                            // 6. DELETE ALL BUTTON
                            if (controller.submissions.isNotEmpty)
                              Center(
                                child: TextButton.icon(
                                  onPressed: () => controller.deleteAllSubmissions(context),
                                  style: TextButton.styleFrom(
                                    foregroundColor: _solidRed,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 20,
                                      vertical: 12,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                      side: BorderSide(
                                        color: _solidRed.withOpacity(0.25),
                                      ),
                                    ),
                                  ),
                                  icon: const Icon(
                                    EvaIcons.trash2Outline,
                                    size: 16,
                                  ),
                                  label: Text(
                                    AppHelper.translate(
                                      'delete_all_submissions',
                                    ),
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    });
  }

  Widget _buildFilterChip({
    required String keyVal,
    required String label,
    Color? activeColor,
  }) {
    final isSelected = _statusFilter.value == keyVal;
    final c = activeColor ?? _tealAccent;
    return InkWell(
      onTap: () => _statusFilter.value = keyVal,
      borderRadius: BorderRadius.circular(16),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5.5),
        decoration: BoxDecoration(
          color: isSelected ? c.withOpacity(0.14) : _scaffoldBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? c.withOpacity(0.45) : _borderColor,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
            color: isSelected ? c : _textSub,
          ),
        ),
      ),
    );
  }

  bool _matchesStatusFilter(TaskSubmission? sub) {
    final f = _statusFilter.value;
    if (f == 'all') return true;
    final s = sub?.status?.toLowerCase() ?? 'not_submitted';
    if (f == 'missing') return sub == null || s == 'not_submitted';
    if (f == 'accepted') {
      return s == 'accepted' || s == 'reviewed_accepted';
    }
    if (f == 'rejected') {
      return s == 'rejected' || s == 'reviewed_rejected';
    }
    if (f == 'pending') {
      return sub != null && s != 'accepted' && s != 'reviewed_accepted' && s != 'rejected' && s != 'reviewed_rejected';
    }
    return true;
  }

  // --- STATS CARD ---
  Widget _buildGradientStatsSection(Map<String, dynamic> stats) {
    final List<Map<String, dynamic>> chartData = [
      {
        'value': stats['accepted'],
        'color': _solidGreen,
        'label': AppHelper.translate('status_accepted'),
      },
      {
        'value': stats['rejected'],
        'color': _solidRed,
        'label': AppHelper.translate('status_rejected'),
      },
      {
        'value': stats['pending'],
        'color': _solidOrange,
        'label': AppHelper.translate('status_pending'),
      },
      {
        'value': stats['missing'],
        'color': _solidMissing,
        'label': AppHelper.translate('status_missing'),
      },
    ];
    final activeData = chartData.where((e) => (e['value'] as int) > 0).toList();
    int percent = stats['total'] > 0 ? ((stats['submitted'] / stats['total']) * 100).toInt() : 0;

    final primary = Theme.of(context).primaryColor;
    final secondary = Color.alphaBlend(Colors.black.withOpacity(0.22), primary);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [primary, secondary],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          if (!_isDark)
            BoxShadow(
              color: primary.withOpacity(0.25),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
        ],
      ),
      child: Row(
        children: [
          SizedBox(
            width: 78,
            height: 78,
            child: Stack(
              alignment: Alignment.center,
              children: [
                activeData.isEmpty
                    ? Center(
                        child: Icon(
                          Icons.pie_chart,
                          size: 38,
                          color: Colors.white.withOpacity(0.4),
                        ),
                      )
                    : CustomPaint(
                        size: const Size(78, 78),
                        painter: _SimplePieChartPainter(
                          values: activeData.map((e) => (e['value'] as int).toDouble()).toList(),
                          colors: activeData.map((e) => e['color'] as Color).toList(),
                        ),
                      ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '$percent%',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                    Text(
                      AppHelper.translate('done'),
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 9,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 22),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppHelper.translate('task_overview'),
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  children: chartData.map((item) {
                    return Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: item['color'],
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 1),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '${item['value']} ${item['label']}',
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.white.withOpacity(0.92),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --- LIST BUILDERS ---
  Widget _buildSubmissionList({
    required int maxScore,
    required bool isGroupTask,
  }) {
    if (isGroupTask && widget.activity.taskGroups != null) {
      final allGroups = widget.activity.taskGroups![widget.classroomId] ?? [];
      final filteredGroups = allGroups.where((group) {
        final submission = controller.submissions.firstWhereOrNull((e) => e.groupId == group.groupId);
        return _matchesStatusFilter(submission);
      }).toList();

      return ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        itemCount: filteredGroups.length,
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          final group = filteredGroups[index];
          final submission = controller.submissions.firstWhereOrNull((e) => e.groupId == group.groupId);
          return _buildGroupTile(group, submission, index + 1, maxScore);
        },
      );
    } else {
      final filteredStudents = controller.students.where((student) {
        final submission = controller.submissions.firstWhereOrNull(
          (e) => (e.studentIds ?? []).contains(student.id),
        );
        return _matchesStatusFilter(submission);
      }).toList();

      return ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        itemCount: filteredStudents.length,
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          final student = filteredStudents[index];
          final submission = controller.submissions.firstWhereOrNull(
            (e) => (e.studentIds ?? []).contains(student.id),
          );
          return _buildStudentTile(student, submission, maxScore);
        },
      );
    }
  }

  Widget _buildStudentTile(
    UserModel student,
    TaskSubmission? submission,
    int maxScore,
  ) {
    String status = submission?.status ?? 'pending';
    if (submission == null) status = 'not_submitted';

    int currentScore = _calculateSubmissionScore(submission);
    final passingGrade = widget.activity.taskPassingGrade ?? 0;
    double percentage = maxScore > 0 ? (currentScore / maxScore * 100) : 0;
    bool isPassed = percentage >= passingGrade;
    bool hasScore = submission != null && submission.rubrics != null && submission.rubrics!.isNotEmpty;

    return Container(
      decoration: BoxDecoration(
        color: _isDark ? const Color(0xFF161C2A) : _scaffoldBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _showSubmissionDetailDialog(student, null, submission, maxScore),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: [
              ImageWidget(
                width: 36,
                height: 36,
                borderRadius: 18,
                imageUrl: student.image,
                bgColor: AppHelper.getBgImageColor(student.id),
                initial: AppHelper.getInitials(student.name),
                initialFontSize: 12,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      student.name ?? AppHelper.translate('unknown'),
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 12.5,
                        color: _textMain,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _buildStatusBadge(status),
                        if (hasScore) ...[
                          _buildPassingBadge(isPassed),
                          Text(
                            '$currentScore/$maxScore ${AppHelper.translate("pts")}',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: _textSub,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              Icon(EvaIcons.chevronRight, size: 16, color: _textSub),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGroupTile(
    dynamic group,
    TaskSubmission? submission,
    int groupIndex,
    int maxScore,
  ) {
    UserModel? leader = _getStudent(group.leaderId);
    String status = submission?.status ?? 'pending';
    if (submission == null) status = 'not_submitted';

    int currentScore = _calculateSubmissionScore(submission);
    final passingGrade = widget.activity.taskPassingGrade ?? 0;
    double percentage = maxScore > 0 ? (currentScore / maxScore * 100) : 0;
    bool isPassed = percentage >= passingGrade;
    bool hasScore = submission != null && submission.rubrics != null && submission.rubrics!.isNotEmpty;

    return Container(
      decoration: BoxDecoration(
        color: _isDark ? const Color(0xFF161C2A) : _scaffoldBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          leading: Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: _tealAccent.withOpacity(0.12),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Text(
              'G$groupIndex',
              style: TextStyle(
                color: _tealAccent,
                fontWeight: FontWeight.w800,
                fontSize: 11,
              ),
            ),
          ),
          title: Text(
            AppHelper.translate('group', args: [groupIndex.toString()]),
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 12.5,
              color: _textMain,
            ),
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppHelper.translate(
                  'ld',
                  args: [
                    leader?.name?.split(' ').first ?? AppHelper.translate('unknown'),
                  ],
                ),
                style: TextStyle(fontSize: 11, color: _textSub),
              ),
              const SizedBox(height: 4),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _buildStatusBadge(status),
                  if (hasScore) ...[
                    _buildPassingBadge(isPassed),
                    Text(
                      '$currentScore/$maxScore ${AppHelper.translate("pts")}',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: _textSub,
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppHelper.translate('members'),
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 11,
                      color: _textSub,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: (group.memberIds as List).map<Widget>((memberId) {
                      final member = _getStudent(memberId);
                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: _cardBg,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: _borderColor),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CircleAvatar(
                              radius: 8,
                              backgroundColor: _textSub,
                              backgroundImage: member?.image != null ? NetworkImage(member!.image!) : null,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              member?.name?.split(' ').first ?? AppHelper.translate('unknown'),
                              style: TextStyle(fontSize: 10, color: _textMain),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                  if (submission != null) ...[
                    const SizedBox(height: 12),
                    ElevatedButton.icon(
                      onPressed: () => _showSubmissionDetailDialog(
                        null,
                        group,
                        submission,
                        maxScore,
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _tealAccent,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      icon: const Icon(EvaIcons.eyeOutline, size: 16),
                      label: Text(
                        AppHelper.translate('details'),
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --- HELPERS ---
  Widget _buildSectionTitle(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, size: 16, color: _tealAccent),
        const SizedBox(width: 6),
        Text(
          title,
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 13,
            color: _textMain,
          ),
        ),
      ],
    );
  }

  Widget _buildTimelineItem(SubmissionLog log, bool isLast) {
    Color color;
    String s = log.status.toLowerCase();
    if (s.contains('accepted')) {
      color = _solidGreen;
    } else if (s.contains('rejected')) {
      color = _solidRed;
    } else {
      color = _solidOrange;
    }

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  border: Border.all(color: _cardBg, width: 2),
                ),
              ),
              if (!isLast) Expanded(child: Container(width: 1.5, color: _borderColor)),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    log.status.replaceAll('_', ' ').capitalizeFirst ?? log.status,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 11,
                      color: _textMain,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _formatDate(log.timestamp),
                    style: TextStyle(fontSize: 10, color: _textSub),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusBadge(String status) {
    Color color;
    String label;
    String s = status.toLowerCase();

    if (s == 'accepted' || s == 'reviewed_accepted') {
      color = _solidGreen;
      label = AppHelper.translate('status_accepted');
    } else if (s == 'rejected' || s == 'reviewed_rejected') {
      color = _solidRed;
      label = AppHelper.translate('status_rejected');
    } else if (s == 'not_submitted' || s == 'missing') {
      color = _textSub;
      label = AppHelper.translate('status_missing');
    } else if (s == 'initial_submit') {
      color = _solidOrange;
      label = AppHelper.translate('status_submitted');
    } else {
      color = _solidOrange;
      label = AppHelper.translate('status_pending');
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 9,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _buildPassingBadge(bool isPassed) {
    Color color = isPassed ? _solidGreen : _solidRed;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        isPassed ? AppHelper.translate('passed') : AppHelper.translate('failed'),
        style: TextStyle(
          color: color,
          fontSize: 8.5,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _SimplePieChartPainter extends CustomPainter {
  final List<double> values;
  final List<Color> colors;
  _SimplePieChartPainter({required this.values, required this.colors});

  @override
  void paint(Canvas canvas, Size size) {
    double total = values.fold(0, (sum, item) => sum + item);
    if (total == 0) return;

    double startAngle = -pi / 2;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = min(size.width / 2, size.height / 2);

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9.5;
    for (int i = 0; i < values.length; i++) {
      final sweepAngle = (values[i] / total) * 2 * pi;
      paint.color = colors[i];
      paint.strokeCap = StrokeCap.round;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius - 5),
        startAngle,
        sweepAngle,
        false,
        paint,
      );
      startAngle += sweepAngle;
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
