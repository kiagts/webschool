import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/themes/app_theme.dart';
import 'package:skulhub/constans/app_constants.dart';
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
  final ValueNotifier<bool> _isScrolled = ValueNotifier<bool>(false);

  // --- VIBRANT CUSTOM COLORS ---
  final Color _vibrantGreen = const Color(0xFF00C853); // Emerald
  final Color _vibrantRed = const Color(0xFFD50000); // Red
  final Color _vibrantOrange = const Color(0xFFFFAB00); // Amber
  final Color _vibrantMissing = const Color(0xFFCFD8DC); // Blue Grey

  // --- SUBTLE DIVIDER COLOR ---
  final Color _subtleDivider = Colors.grey.withOpacity(0.08);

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
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    _isScrolled.value = _scrollController.offset > 20;
  }

  // --- LOGIC HELPERS ---

  void _showDeleteSubmissionDialog(TaskSubmission submission) {
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        backgroundColor: Theme.of(context).cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Confirm Deletion'),
        content: const Text('Are you sure you want to delete this submission?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text('Cancel', style: TextStyle(color: Colors.grey.shade600)),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(dialogContext);
              await controller.deleteSubmission(submission, context);
            },
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  void _showSubmissionDetailDialog(UserModel? user, dynamic group, TaskSubmission? submission, int maxScore) {
    final cardColor = Theme.of(context).cardColor;

    int currentScore = _calculateSubmissionScore(submission);
    final passingGrade = widget.activity.taskPassingGrade ?? 0;
    double percentage = maxScore > 0 ? (currentScore / maxScore * 100) : 0;
    bool isPassed = percentage >= passingGrade;
    bool hasScore = submission != null && submission.rubrics != null && submission.rubrics!.isNotEmpty;

    String titleName = user?.name ?? "Group ${group?.toString() ?? ''}";
    if (group != null && group is! String) {
      titleName = "Group Submission";
    }

    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: cardColor,
        insetPadding: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Container(
          width: 500,
          constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.85),
          child: Column(
            children: [
              // Header
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(titleName, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              _buildStatusBadge(submission?.status ?? 'not_submitted'),
                              if (hasScore) ...[
                                _buildPassingBadge(isPassed),
                                Text(
                                  "$currentScore/$maxScore pts",
                                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Theme.of(context).textTheme.bodyLarge?.color),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(EvaIcons.close),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: _subtleDivider),

              // Content
              Expanded(
                child: submission == null
                    ? const Center(
                        child: Text("No submission record found.", style: TextStyle(color: Colors.grey)),
                      )
                    : SingleChildScrollView(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Feedback
                            if (submission.feedback != null && submission.feedback!.isNotEmpty) ...[
                              _buildSectionTitle(context, "Teacher Feedback", EvaIcons.messageCircleOutline),
                              const SizedBox(height: 8),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: Theme.of(context).primaryColor.withOpacity(0.05),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: Theme.of(context).primaryColor.withOpacity(0.1)),
                                ),
                                child: Text(submission.feedback!, style: const TextStyle(height: 1.5)),
                              ),
                              const SizedBox(height: 24),
                            ],

                            // Rubric
                            if (submission.rubrics != null && submission.rubrics!.isNotEmpty) ...[
                              _buildSectionTitle(context, "Rubric Score", EvaIcons.listOutline),
                              const SizedBox(height: 8),
                              ...submission.rubrics!.map((item) {
                                return Container(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                                  decoration: BoxDecoration(
                                    color: Theme.of(context).scaffoldBackgroundColor,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: _subtleDivider),
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(child: Text(item['description'] ?? 'Criteria')),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: Theme.of(context).cardColor,
                                          borderRadius: BorderRadius.circular(6),
                                          border: Border.all(color: _subtleDivider),
                                        ),
                                        child: Text("${item['score']} pts", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                                      ),
                                    ],
                                  ),
                                );
                              }),
                              const SizedBox(height: 24),
                            ],

                            // Timeline
                            _buildSectionTitle(context, "Submission History", EvaIcons.clockOutline),
                            const SizedBox(height: 16),
                            if (submission.submissionLog != null && submission.submissionLog!.isNotEmpty)
                              Builder(
                                builder: (context) {
                                  var logs = List<SubmissionLog>.from(submission.submissionLog!);
                                  logs.sort((a, b) => b.timestamp.compareTo(a.timestamp));
                                  return ListView.builder(
                                    shrinkWrap: true,
                                    physics: const NeverScrollableScrollPhysics(),
                                    padding: EdgeInsets.zero,
                                    itemCount: logs.length,
                                    itemBuilder: (context, index) {
                                      final log = logs[index];
                                      final isLast = index == logs.length - 1;
                                      return _buildTimelineItem(context, log, isLast);
                                    },
                                  );
                                },
                              )
                            else
                              const Text(
                                "No history logs available.",
                                style: TextStyle(color: Colors.grey, fontStyle: FontStyle.italic),
                              ),
                          ],
                        ),
                      ),
              ),

              // Bottom Action Bar
              Divider(height: 1, color: _subtleDivider),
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
                        style: TextButton.styleFrom(foregroundColor: _vibrantRed),
                        label: const Text("Delete"),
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
                        backgroundColor: Theme.of(context).primaryColor,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                        elevation: 0,
                      ),
                      icon: const Icon(EvaIcons.editOutline, size: 18),
                      label: const Text("Review Submission", style: TextStyle(fontSize: 13, color: Colors.white)),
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
    if (timestamp == null) return 'N/A';
    return DateFormat('MMM d, h:mm a').format(timestamp.toDate());
  }

  int _calculateTotalRubricScore() {
    return widget.activity.taskRubric?.fold<int>(0, (sum, item) => sum + (item['score'] as int? ?? 0)) ?? 100;
  }

  int _calculateSubmissionScore(TaskSubmission? submission) {
    if (submission == null || submission.rubrics == null) return 0;
    return submission.rubrics!.fold<int>(0, (sum, item) => sum + (item['score'] as int? ?? 0));
  }

  // --- STATS CALCULATION (Updated with Status Logic) ---
  Map<String, dynamic> _calculateStats() {
    final submissions = controller.submissions;

    int acceptedCount = 0;
    int rejectedCount = 0;
    int pendingCount = 0;

    for (var sub in submissions) {
      final s = sub.status?.toLowerCase() ?? '';

      if (s == 'accepted' || s == 'reviewed_accepted') {
        acceptedCount++;
      } else if (s == 'rejected' || s == 'reviewed_rejected') {
        rejectedCount++;
      } else {
        // Includes 'pending', 'initial_submit', 'reviewed_pending'
        pendingCount++;
      }
    }

    int totalExpected = 0;
    bool isGroup = widget.activity.taskIsGroupTask?[widget.classroomId] == true;
    if (isGroup) {
      totalExpected = widget.activity.taskGroups?[widget.classroomId]?.length ?? 0;
    } else {
      totalExpected = controller.students.length;
    }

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
    _isScrolled.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = ResponsiveBuilder.isDesktop(context);
    final padding = EdgeInsets.symmetric(horizontal: isDesktop ? desktopContentPadding : kSpacing);
    final cardColor = Theme.of(context).cardColor;
    final scaffoldColor = Theme.of(context).scaffoldBackgroundColor;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bool isGroupTask = widget.activity.taskIsGroupTask?[widget.classroomId] == true;

    return Scaffold(
      backgroundColor: scaffoldColor,
      body: Obx(() {
        final stats = _calculateStats();

        return CustomScrollView(
          controller: _scrollController,
          slivers: [
            // --- APP BAR ---
            SliverAppBar(
              pinned: true,
              backgroundColor: isDark ? cardColor : scaffoldColor,
              elevation: _isScrolled.value ? 1 : 0,
              surfaceTintColor: Colors.transparent,
              leading: IconButton(
                icon: const Icon(EvaIcons.arrowBack),
                onPressed: () => AppRoutes.goBack(context: context),
              ),
              centerTitle: true,
              title: ValueListenableBuilder<bool>(
                valueListenable: _isScrolled,
                builder: (context, scrolled, _) {
                  return AnimatedOpacity(
                    duration: const Duration(milliseconds: 200),
                    opacity: scrolled ? 1.0 : 0.0,
                    child: Text(
                      widget.activity.title,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  );
                },
              ),
            ),

            SliverToBoxAdapter(
              child: Padding(
                padding: padding,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 1. HEADER
                    Text(
                      widget.activity.title,
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800, height: 1.2),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      widget.activity.briefDescription ?? "Manage submissions, review work, and grade students.",
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Colors.grey.withOpacity(0.8),
                        height: 1.5,
                      ),
                    ),

                    const SizedBox(height: 24),

                    // 2. STATISTICS SECTION (GRADIENT CARD)
                    _buildGradientStatsSection(context, stats),

                    const SizedBox(height: 24),

                    // 3. INSTRUCTIONS (Collapsible)
                    Card(
                      elevation: 0,
                      color: cardColor,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(color: Colors.grey.withOpacity(isDark ? 0.1 : 0.2)),
                      ),
                      child: Theme(
                        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                        child: ExpansionTile(
                          tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          leading: CircleAvatar(
                            backgroundColor: Colors.amber.withOpacity(0.1),
                            child: const Icon(EvaIcons.bulbOutline, color: Colors.amber, size: 20),
                          ),
                          title: const Text("Instruction & Rubric", style: TextStyle(fontWeight: FontWeight.w600)),
                          subtitle: Text("Due: ${_formatDate(widget.activity.classSchedules?[widget.classroomId]?['endTime'])}", style: const TextStyle(fontSize: 12, color: Colors.grey)),
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Divider(height: 24, color: _subtleDivider),
                                  if (widget.activity.taskContent != null) ...widget.activity.taskContent!.map((c) => CustomContentWidget(data: c)),

                                  if ((widget.activity.taskRubric ?? []).isNotEmpty) ...[
                                    const SizedBox(height: 20),
                                    const Text("Grading Rubric", style: TextStyle(fontWeight: FontWeight.bold)),
                                    const SizedBox(height: 10),
                                    Container(
                                      decoration: BoxDecoration(
                                        border: Border.all(color: Colors.grey.withOpacity(0.15)),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Column(
                                        children: widget.activity.taskRubric!.map((item) {
                                          return Container(
                                            padding: const EdgeInsets.all(12),
                                            decoration: BoxDecoration(
                                              border: Border(bottom: BorderSide(color: Colors.grey.withOpacity(0.1))),
                                            ),
                                            child: Row(
                                              children: [
                                                Expanded(child: Text(item['description'] ?? '', style: const TextStyle(fontSize: 13))),
                                                const SizedBox(width: 8),
                                                Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                                  decoration: BoxDecoration(color: Theme.of(context).scaffoldBackgroundColor, borderRadius: BorderRadius.circular(4)),
                                                  child: Text("${item['score']} pts", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11)),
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

                    const SizedBox(height: 32),

                    // 4. LIST HEADER
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          isGroupTask ? "Group List" : "Student List",
                          style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        Text(
                          "${stats['submitted']} / ${stats['total']} Submitted",
                          style: TextStyle(color: Colors.grey.withOpacity(0.8), fontSize: 13, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // 5. LIST
                    if (!controller.isStudentLoaded.value)
                      Center(child: LoadingAnimationWidget())
                    else if (controller.students.isEmpty)
                      const Center(
                        child: Padding(padding: EdgeInsets.all(20), child: Text("No students enrolled.")),
                      )
                    else
                      _buildSubmissionList(context, stats['maxScore']),

                    const SizedBox(height: 50),

                    // 6. DELETE BUTTON
                    if (controller.submissions.isNotEmpty)
                      Center(
                        child: TextButton.icon(
                          onPressed: () => controller.deleteAllSubmissions(context),
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.red,
                            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                              side: BorderSide(color: Colors.red.withOpacity(0.3)),
                            ),
                          ),
                          icon: const Icon(EvaIcons.trash2Outline),
                          label: const Text("Delete All Submissions"),
                        ),
                      ),
                    const SizedBox(height: 50),
                  ],
                ),
              ),
            ),
          ],
        );
      }),
    );
  }

  // ================= STATISTICS SECTION (GRADIENT CARD) =================

  Widget _buildGradientStatsSection(BuildContext context, Map<String, dynamic> stats) {
    // Data for chart
    final List<Map<String, dynamic>> chartData = [
      {'value': stats['accepted'], 'color': _vibrantGreen, 'label': 'Accepted'},
      {'value': stats['rejected'], 'color': _vibrantRed, 'label': 'Rejected'},
      {'value': stats['pending'], 'color': _vibrantOrange, 'label': 'Pending'},
      {'value': stats['missing'], 'color': _vibrantMissing, 'label': 'Missing'},
    ];

    final activeData = chartData.where((e) => (e['value'] as int) > 0).toList();

    // Calculate Completion Percentage
    int submitted = stats['submitted'];
    int total = stats['total'];
    int percent = total > 0 ? ((submitted / total) * 100).toInt() : 0;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        // BEAUTIFUL DEEP GRADIENT
        gradient: AppTheme.primaryGradient,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF5B86E5).withOpacity(0.4),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          // PIE CHART with CENTER TEXT
          SizedBox(
            width: 110,
            height: 110,
            child: Stack(
              alignment: Alignment.center,
              children: [
                activeData.isEmpty
                    ? Center(child: Icon(Icons.pie_chart, size: 50, color: Colors.white.withOpacity(0.5)))
                    : CustomPaint(
                        size: const Size(110, 110),
                        painter: _SimplePieChartPainter(
                          values: activeData.map((e) => (e['value'] as int).toDouble()).toList(),
                          colors: activeData.map((e) => e['color'] as Color).toList(),
                        ),
                      ),
                // Center Percentage Text
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      "$percent%",
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        fontSize: 22,
                        shadows: [Shadow(color: Colors.black26, blurRadius: 4)],
                      ),
                    ),
                    const Text(
                      "Done",
                      style: TextStyle(color: Colors.white70, fontSize: 10, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 32),

          // LEGEND
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  "Task Overview",
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Colors.white),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 16,
                  runSpacing: 12,
                  children: chartData.map((item) {
                    return Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: item['color'],
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 1.5),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          "${item['value']} ${item['label']}",
                          style: TextStyle(fontSize: 13, color: Colors.white.withOpacity(0.9), fontWeight: FontWeight.w500),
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

  // ================= LIST BUILDERS =================

  Widget _buildSubmissionList(BuildContext context, int maxScore) {
    bool isGroupTask = widget.activity.taskIsGroupTask != null && widget.activity.taskIsGroupTask![widget.classroomId] == true;

    if (isGroupTask && widget.activity.taskGroups != null) {
      final groups = widget.activity.taskGroups![widget.classroomId] ?? [];
      return ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        itemCount: groups.length,
        separatorBuilder: (_, __) => SizedBox(
          height: 12,
          child: Center(
            child: Container(height: 1, width: double.infinity, color: _subtleDivider),
          ),
        ),
        itemBuilder: (context, index) {
          final group = groups[index];
          final submission = controller.submissions.firstWhereOrNull((e) => e.groupId == group.groupId);
          return _buildGroupTile(context, group, submission, index + 1, maxScore);
        },
      );
    } else {
      return ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        itemCount: controller.students.length,
        separatorBuilder: (_, __) => SizedBox(
          height: 12,
          child: Center(
            child: Container(height: 1, width: double.infinity, color: _subtleDivider),
          ),
        ),
        itemBuilder: (context, index) {
          final student = controller.students[index];
          final submission = controller.submissions.firstWhereOrNull((e) => (e.studentIds ?? []).contains(student.id));
          return _buildStudentTile(context, student, submission, maxScore);
        },
      );
    }
  }

  // --- STUDENT TILE ---
  Widget _buildStudentTile(BuildContext context, UserModel student, TaskSubmission? submission, int maxScore) {
    String status = submission?.status ?? 'pending';
    if (submission == null) status = 'not_submitted';

    final cardColor = Theme.of(context).cardColor;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    int currentScore = _calculateSubmissionScore(submission);
    final passingGrade = widget.activity.taskPassingGrade ?? 0;
    double percentage = maxScore > 0 ? (currentScore / maxScore * 100) : 0;
    bool isPassed = percentage >= passingGrade;
    bool hasScore = submission != null && submission.rubrics != null && submission.rubrics!.isNotEmpty;

    return Card(
      elevation: 0,
      color: cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.grey.withOpacity(isDark ? 0.05 : 0.2)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _showSubmissionDetailDialog(student, null, submission, maxScore),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              ImageWidget(
                width: 44,
                height: 44,
                borderRadius: 22,
                imageUrl: student.image,
                bgColor: AppHelper.getBgImageColor(student.id),
                initial: AppHelper.getInitials(student.name),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(student.name ?? "Unknown", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _buildStatusBadge(submission == null ? 'not_submitted' : status),
                        if (hasScore) ...[
                          _buildPassingBadge(isPassed),
                          Text(
                            "$currentScore/$maxScore pts",
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Theme.of(context).textTheme.bodyMedium?.color?.withOpacity(0.7)),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              Icon(EvaIcons.infoOutline, color: Theme.of(context).primaryColor.withOpacity(0.5)),
            ],
          ),
        ),
      ),
    );
  }

  // --- GROUP TILE ---
  Widget _buildGroupTile(BuildContext context, dynamic group, TaskSubmission? submission, int groupIndex, int maxScore) {
    UserModel? leader = _getStudent(group.leaderId);
    final cardColor = Theme.of(context).cardColor;
    final primaryColor = Theme.of(context).primaryColor;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    String status = submission?.status ?? 'pending';
    if (submission == null) status = 'not_submitted';
    int currentScore = _calculateSubmissionScore(submission);

    final passingGrade = widget.activity.taskPassingGrade ?? 0;
    double percentage = maxScore > 0 ? (currentScore / maxScore * 100) : 0;
    bool isPassed = percentage >= passingGrade;
    bool hasScore = submission != null && submission.rubrics != null && submission.rubrics!.isNotEmpty;

    return Card(
      elevation: 0,
      color: cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.grey.withOpacity(isDark ? 0.05 : 0.2)),
      ),
      child: ExpansionTile(
        shape: const Border(),
        tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: Container(
          width: 40,
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: primaryColor.withOpacity(0.1), borderRadius: BorderRadius.circular(10)),
          child: Text(
            "G$groupIndex",
            style: TextStyle(color: primaryColor, fontWeight: FontWeight.bold),
          ),
        ),
        title: Text("Group $groupIndex", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("Leader: ${leader?.name?.split(' ').first ?? 'Unknown'}", style: const TextStyle(fontSize: 12)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _buildStatusBadge(status),
                if (hasScore) ...[
                  _buildPassingBadge(isPassed),
                  Text(
                    "$currentScore/$maxScore pts",
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Theme.of(context).textTheme.bodyMedium?.color?.withOpacity(0.7)),
                  ),
                ],
              ],
            ),
          ],
        ),
        trailing: Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(color: Colors.grey.withOpacity(0.1), shape: BoxShape.circle),
          child: const Icon(EvaIcons.chevronDown, size: 20),
        ),
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text("Group Members:", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: (group.memberIds as List).map<Widget>((memberId) {
                    final member = _getStudent(memberId);
                    return Chip(
                      avatar: CircleAvatar(
                        radius: 10,
                        backgroundImage: member?.image != null ? NetworkImage(member!.image!) : null,
                        child: member?.image == null ? Text(AppHelper.getInitials(member?.name ?? ""), style: const TextStyle(fontSize: 8)) : null,
                      ),
                      label: Text(member?.name ?? "Unknown", style: const TextStyle(fontSize: 11)),
                      backgroundColor: Colors.grey.withOpacity(isDark ? 0.2 : 0.1),
                      side: BorderSide.none,
                    );
                  }).toList(),
                ),
                if (submission != null) ...[
                  const SizedBox(height: 20),
                  Center(
                    child: ElevatedButton.icon(
                      onPressed: () => _showSubmissionDetailDialog(null, group, submission, maxScore),

                      style: ElevatedButton.styleFrom(
                        backgroundColor: primaryColor,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                      ),
                      icon: const Icon(EvaIcons.eyeOutline, size: 18),
                      label: const Text("Submission Details", style: TextStyle(fontSize: 13, color: Colors.white)),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ================= HELPERS FOR BADGES =================

  Widget _buildSectionTitle(BuildContext context, String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, size: 18, color: Theme.of(context).primaryColor),
        const SizedBox(width: 8),
        Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
      ],
    );
  }

  Widget _buildTimelineItem(BuildContext context, SubmissionLog log, bool isLast) {
    // Dynamic Node Color based on Status String
    Color color;
    String s = log.status.toLowerCase();

    if (s.contains('accepted')) {
      color = _vibrantGreen;
    } else if (s.contains('rejected')) {
      color = _vibrantRed;
    } else {
      color = _vibrantOrange;
    }

    // Format Title
    String title = log.status.replaceAll('_', ' ').capitalizeFirst ?? log.status;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            children: [
              // COLORED NODE
              Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                ),
              ),
              if (!isLast) Expanded(child: Container(width: 2, color: Colors.grey.withOpacity(0.2))),
            ],
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 24.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  const SizedBox(height: 4),
                  Text(_formatDate(log.timestamp), style: const TextStyle(fontSize: 12, color: Colors.grey)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --- CLEAN SOLID BADGES ---
  Widget _buildStatusBadge(String status) {
    Color color;
    String label;
    String s = status.toLowerCase();

    // Updated Logic Mapping
    if (s == 'accepted' || s == 'reviewed_accepted') {
      color = _vibrantGreen;
      label = "Accepted";
    } else if (s == 'rejected' || s == 'reviewed_rejected') {
      color = _vibrantRed;
      label = "Rejected";
    } else if (s == 'not_submitted' || s == 'missing') {
      color = Colors.grey;
      label = "Missing";
    } else if (s == 'initial_submit') {
      color = _vibrantOrange;
      label = "Submitted";
    } else {
      // pending, reviewed_pending, etc
      color = _vibrantOrange;
      label = "Pending";
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.15),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color, width: 1.0),
      ),
      child: Text(
        label,
        style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.bold),
      ),
    );
  }

  // --- CLEAN PASSING BADGE ---
  Widget _buildPassingBadge(bool isPassed) {
    Color color = isPassed ? _vibrantGreen : _vibrantRed;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.15),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: color, width: 1),
      ),
      child: Text(
        isPassed ? "PASSED" : "FAILED",
        style: TextStyle(color: color, fontSize: 9, fontWeight: FontWeight.w900),
      ),
    );
  }
}

// ================= CHART PAINTER =================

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
      ..strokeWidth = 14;

    for (int i = 0; i < values.length; i++) {
      final sweepAngle = (values[i] / total) * 2 * pi;
      paint.color = colors[i];
      paint.strokeCap = StrokeCap.round;

      canvas.drawArc(Rect.fromCircle(center: center, radius: radius - 7), startAngle, sweepAngle, false, paint);
      startAngle += sweepAngle;
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
