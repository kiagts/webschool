import 'dart:math';

import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:screenshot/screenshot.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/activity/assignment_grader_submission_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import '../components/submission_sheet.dart';
import '../controllers/assignment_grader_management_controller.dart';

class AssignmentGraderManagementScreen extends StatefulWidget {
  final Activity activity;
  final String classroomId;
  final String programId;
  const AssignmentGraderManagementScreen({
    super.key,
    required this.activity,
    required this.classroomId,
    required this.programId,
  });

  @override
  State<AssignmentGraderManagementScreen> createState() => _AssignmentGraderManagementScreenState();
}

class _AssignmentGraderManagementScreenState extends State<AssignmentGraderManagementScreen> {
  late final AssignmentGraderManagementController controller;
  final ScrollController _scrollController = ScrollController();
  final ValueNotifier<bool> _isScrolled = ValueNotifier<bool>(false);

  // --- Colors ---
  static const Color _gradientStart = Color(0xFF6A82FB);
  static const Color _gradientEnd = Color(0xFFFC5C7D);
  static const Color _statGreen = Color(0xFF00C853);
  static const Color _statOrange = Color(0xFFFFAB00);

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      AssignmentGraderManagementController(activity: widget.activity, classroomId: widget.classroomId, programId: widget.programId),
      tag: widget.activity.id,
    );
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    // Detect scroll to toggle app bar visibility
    final isScrolled = _scrollController.offset > 50;
    if (_isScrolled.value != isScrolled) {
      _isScrolled.value = isScrolled;
    }
  }

  @override
  void dispose() {
    Get.delete<AssignmentGraderManagementController>(tag: widget.activity.id);
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _isScrolled.dispose();
    super.dispose();
  }

  // --- HELPER DIALOGS ---
  void _showAssignDialog() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        final theme = Theme.of(context);
        return Dialog(
          insetPadding: const EdgeInsets.all(20),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          child: Obx(
            () => Container(
              width: 400,
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Icon(Remix.qr_code_line, color: theme.colorScheme.primary),
                          const SizedBox(width: 12),
                          Text(
                            AppHelper.translate('assign_grader').toTitleCase(),
                            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      IconButton(
                        icon: const Icon(EvaIcons.close),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: controller.allowSubmission.value ? Colors.green.withOpacity(0.1) : theme.dividerColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: controller.allowSubmission.value ? Colors.green.withOpacity(0.3) : theme.dividerColor.withOpacity(0.2)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              controller.allowSubmission.value ? "Accepting Submissions" : "Submissions Closed",
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                            Text(
                              controller.allowSubmission.value ? "Students can scan QR" : "QR code is hidden",
                              style: TextStyle(fontSize: 12, color: theme.textTheme.bodySmall?.color),
                            ),
                          ],
                        ),
                        Switch(
                          value: controller.allowSubmission.value,
                          onChanged: (value) => controller.updateSubmissionStatus(value, context),
                          activeColor: Colors.white,
                          activeTrackColor: Colors.green,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  if (controller.allowSubmission.value) ...[
                    Screenshot(
                      controller: controller.screenshotController,
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 10, offset: const Offset(0, 4)),
                          ],
                        ),
                        child: QrImageView(
                          data: controller.getAssignmentUrl(),
                          version: QrVersions.auto,
                          size: 200.0,
                          backgroundColor: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _buildCircularButton(
                          onTap: () => controller.copyLinkToClipboard(context),
                          title: 'Copy Link',
                          icon: Remix.file_copy_2_line,
                        ),
                        const SizedBox(width: 24),
                        _buildCircularButton(
                          onTap: () => controller.saveQrAsPng(context),
                          title: 'Save QR',
                          icon: Remix.download_2_line,
                        ),
                      ],
                    ),
                  ] else
                    Padding(
                      padding: const EdgeInsets.all(20.0),
                      child: Column(
                        children: [
                          Icon(EvaIcons.lockOutline, size: 48, color: theme.dividerColor),
                          const SizedBox(height: 8),
                          Text("Enable submissions to see QR", style: TextStyle(color: theme.dividerColor)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildCircularButton({required VoidCallback onTap, required String title, required IconData icon}) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              shape: BoxShape.circle,
              border: Border.all(color: theme.dividerColor),
            ),
            child: Icon(icon, color: theme.colorScheme.onSurface),
          ),
          const SizedBox(height: 8),
          Text(title, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  void _showDeleteSubmissionDialog(AssignmentGraderSubmissionModel submission) {
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        backgroundColor: Theme.of(context).cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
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
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Submission deleted')));
              }
            },
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDesktop = ResponsiveBuilder.isDesktop(context);
    final padding = EdgeInsets.symmetric(
      horizontal: isDesktop ? desktopContentPadding : kSpacing,
      vertical: kSpacing,
    );

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: Obx(() {
        final submissions = controller.submissions;
        final totalStudents = controller.students.length;
        final submittedCount = submissions.length;
        final notSubmittedCount = totalStudents - submittedCount;

        // Calculate Statistics
        double averageGrade = 0;
        if (submissions.isNotEmpty) {
          final gradedSubmissions = submissions.where((s) => s.grade != null).toList();
          if (gradedSubmissions.isNotEmpty) {
            final totalScore = gradedSubmissions.fold(0.0, (sum, s) => sum + s.grade!);
            averageGrade = totalScore / gradedSubmissions.length;
          }
        }

        return CustomScrollView(
          controller: _scrollController,
          slivers: [
            // --- 1. Transparent AppBar ---
            ValueListenableBuilder<bool>(
              valueListenable: _isScrolled,
              builder: (context, scrolled, _) {
                return SliverAppBar(
                  pinned: true,
                  floating: false,
                  elevation: scrolled ? 0.5 : 0,
                  backgroundColor: scrolled ? theme.cardColor : Colors.transparent,
                  surfaceTintColor: Colors.transparent,
                  leading: Container(
                    margin: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: scrolled ? Colors.transparent : theme.cardColor.withOpacity(0.5),
                      shape: BoxShape.circle,
                    ),
                    child: IconButton(
                      onPressed: () => AppRoutes.goBack(context: context),
                      icon: Icon(
                        EvaIcons.arrowBack,
                        color: theme.colorScheme.onSurface,
                        size: 20,
                      ),
                    ),
                  ),
                  centerTitle: true,
                  title: AnimatedOpacity(
                    duration: const Duration(milliseconds: 200),
                    opacity: scrolled ? 1.0 : 0.0,
                    child: Text(
                      widget.activity.title,
                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                    ),
                  ),
                );
              },
            ),

            // --- 2. Body Content ---
            SliverToBoxAdapter(
              child: Padding(
                // Add top padding so content is not hidden behind AppBar initially
                padding: padding,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Title
                    Text(
                      widget.activity.title,
                      style: theme.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 24),

                    // Management Card (Gradient)
                    _buildManagementCard(context),

                    const SizedBox(height: 24),

                    // Statistics Section
                    if (totalStudents > 0) _buildStatisticsCard(context, submittedCount, notSubmittedCount, averageGrade),

                    const SizedBox(height: 24),

                    // Info Accordion (Description, Details, Rubric)
                    _buildInfoSection(context),

                    const SizedBox(height: 32),

                    // List Header
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Student Submissions',
                          style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Bulk Actions
                    if (submissions.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Row(
                          children: [
                            DynamicButton(
                              onTap: () => controller.downloadAllSubmissions(context),
                              builder: (isHovered) => Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Remix.download_2_line, size: 16, color: theme.colorScheme.onSurface),
                                  const SizedBox(width: 8),
                                  Text("Download CSV", style: theme.textTheme.bodySmall),
                                ],
                              ),
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              backgroundColor: theme.cardColor,
                              strokeColor: theme.dividerColor,
                            ),
                            const Spacer(),
                            if (controller.isTeacherOrAdmin())
                              TextButton.icon(
                                onPressed: () async {
                                  await controller.deleteAllSubmissions(context);
                                },
                                icon: const Icon(EvaIcons.trash2Outline, size: 16, color: Colors.red),
                                label: const Text("Delete All", style: TextStyle(color: Colors.red)),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),

            // --- 3. Student List ---
            SliverPadding(
              padding: padding.copyWith(top: 0, bottom: 50),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final student = controller.students[index];
                    final submission = controller.submissions.firstWhereOrNull((e) => e.userId == student.id);
                    return _buildStudentCard(context, student, submission);
                  },
                  childCount: controller.students.length,
                ),
              ),
            ),
          ],
        );
      }),
    );
  }

  // --- Widget Components ---

  Widget _buildManagementCard(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [_gradientStart, _gradientEnd],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: _gradientStart.withOpacity(0.3),
            blurRadius: 15,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Remix.robot_line, color: Colors.white, size: 24),
              ),
              const SizedBox(width: 16),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "AI Grader Status",
                      style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                    SizedBox(height: 4),
                    Text(
                      "Manage & Grade",
                      style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
              ElevatedButton.icon(
                onPressed: _showAssignDialog,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: _gradientStart,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                ),
                icon: const Icon(Remix.qr_code_line, size: 18),
                label: const Text("Show QR", style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ],
          ),
          const SizedBox(height: 16),
          // Mini status text
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.black.withOpacity(0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  controller.allowSubmission.value ? EvaIcons.checkmarkCircle2 : EvaIcons.slash,
                  color: Colors.white,
                  size: 14,
                ),
                const SizedBox(width: 6),
                Text(
                  controller.allowSubmission.value ? "Accepting Submissions" : "Submissions Paused",
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatisticsCard(BuildContext context, int submitted, int notSubmitted, double averageGrade) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: theme.dividerColor.withOpacity(0.1)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "Class Performance",
            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              // 1. Pie Chart
              Expanded(
                flex: 4,
                child: Row(
                  children: [
                    SizedBox(
                      height: 80,
                      width: 80,
                      child: CustomPaint(
                        painter: _PieChartPainter(
                          values: [submitted.toDouble(), notSubmitted.toDouble()],
                          colors: [_statGreen, theme.dividerColor.withOpacity(0.2)],
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildLegendItem(theme, color: _statGreen, label: "Submitted", value: submitted.toString()),
                        const SizedBox(height: 6),
                        _buildLegendItem(theme, color: theme.dividerColor, label: "Missing", value: notSubmitted.toString()),
                      ],
                    ),
                  ],
                ),
              ),

              Container(width: 1, height: 60, color: theme.dividerColor.withOpacity(0.2)),

              // 2. Average Grade
              Expanded(
                flex: 3,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      "Average Score",
                      style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      averageGrade > 0 ? averageGrade.toStringAsFixed(1) : "-",
                      style: theme.textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: _statOrange,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLegendItem(ThemeData theme, {required Color color, required String label, required String value}) {
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Text(value, style: const TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(width: 4),
        Text(label, style: theme.textTheme.bodySmall),
      ],
    );
  }

  Widget _buildInfoSection(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      elevation: 0,
      color: theme.cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: theme.dividerColor.withOpacity(0.1)),
      ),
      child: Theme(
        data: theme.copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: false,
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          tilePadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          leading: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.amber.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(EvaIcons.bookOpenOutline, color: Colors.amber, size: 20),
          ),
          title: const Text("Assignment Details", style: TextStyle(fontWeight: FontWeight.bold)),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Divider(color: theme.dividerColor.withOpacity(0.1)),
                  const SizedBox(height: 12),

                  _buildSectionTitle(context, "Overview"),
                  Text(
                    widget.activity.briefDescription ?? 'No overview available.',
                    style: theme.textTheme.bodyMedium?.copyWith(height: 1.5),
                  ),
                  const SizedBox(height: 20),

                  _buildSectionTitle(context, "Details"),
                  Text(
                    widget.activity.aiAssignmentGraderDetails ?? 'No details provided.',
                    style: theme.textTheme.bodyMedium?.copyWith(height: 1.5),
                  ),
                  const SizedBox(height: 20),

                  _buildSectionTitle(context, "Instructions"),
                  Text(
                    widget.activity.aiAssignmentGraderInstructions ?? 'No instructions provided.',
                    style: theme.textTheme.bodyMedium?.copyWith(height: 1.5),
                  ),
                  const SizedBox(height: 20),

                  if ((widget.activity.aiRubricItems ?? []).isNotEmpty) ...[
                    _buildSectionTitle(context, "Rubric"),
                    Container(
                      decoration: BoxDecoration(
                        border: Border.all(color: theme.dividerColor.withOpacity(0.2)),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Column(
                        children: widget.activity.aiRubricItems!.map((item) {
                          return Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              border: Border(bottom: BorderSide(color: theme.dividerColor.withOpacity(0.1))),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  flex: 2,
                                  child: Text(item.content ?? '', style: const TextStyle(fontWeight: FontWeight.bold)),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  flex: 3,
                                  child: Text(item.description ?? '', style: TextStyle(color: theme.textTheme.bodySmall?.color)),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: theme.scaffoldBackgroundColor,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text("${item.score} pts", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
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
    );
  }

  Widget _buildSectionTitle(BuildContext context, String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        title.toUpperCase(),
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.bold,
          letterSpacing: 1.0,
          color: Theme.of(context).primaryColor,
        ),
      ),
    );
  }

  Widget _buildStudentCard(BuildContext context, dynamic student, AssignmentGraderSubmissionModel? submission) {
    final theme = Theme.of(context);
    final hasSubmission = submission != null;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.dividerColor.withOpacity(0.1)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        onTap: hasSubmission ? () => SubmissionSheet.show(context, controller, submission) : null,
        leading: ImageWidget(
          width: 42,
          height: 42,
          borderRadius: 21,
          imageUrl: student.image,
          bgColor: AppHelper.getBgImageColor(student.id),
          initial: AppHelper.getInitials(student.name),
        ),
        title: Text(
          student.name ?? 'Unknown',
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 8.0),
          child: Row(
            children: [
              // STATUS PILL (Replaces text status)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: hasSubmission ? _statGreen.withOpacity(0.15) : Colors.orange.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: hasSubmission ? _statGreen : Colors.orange,
                    width: 1,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      hasSubmission ? EvaIcons.checkmarkCircle2 : EvaIcons.clockOutline,
                      size: 12,
                      color: hasSubmission ? _statGreen : Colors.orange,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      hasSubmission ? "Submitted" : "Pending",
                      style: TextStyle(
                        color: hasSubmission ? _statGreen : Colors.orange,
                        fontWeight: FontWeight.bold,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Grade Display (If graded)
            if (hasSubmission && submission.grade != null)
              Container(
                margin: const EdgeInsets.only(right: 8),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: _gradientStart.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  "${submission.grade?.toStringAsFixed(1)}",
                  style: const TextStyle(color: _gradientStart, fontWeight: FontWeight.bold),
                ),
              ),

            // Context Menu (Only if submitted)
            if (hasSubmission)
              PopupMenuButton<String>(
                splashRadius: 20,
                icon: Icon(EvaIcons.moreVertical, color: theme.hintColor, size: 18),
                onSelected: (value) {
                  if (value == 'view') {
                    SubmissionSheet.show(context, controller, submission);
                  } else if (value == 'delete') {
                    _showDeleteSubmissionDialog(submission);
                  }
                },
                itemBuilder: (context) => [
                  const PopupMenuItem(
                    value: 'view',
                    child: Row(
                      children: [
                        Icon(EvaIcons.eyeOutline, size: 18),
                        SizedBox(width: 8),
                        Text("View Response"),
                      ],
                    ),
                  ),
                  if (controller.isTeacherOrAdmin())
                    const PopupMenuItem(
                      value: 'delete',
                      child: Row(
                        children: [
                          Icon(EvaIcons.trash2Outline, size: 18, color: Colors.red),
                          SizedBox(width: 8),
                          Text("Delete", style: TextStyle(color: Colors.red)),
                        ],
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

// --- Pie Chart Painter ---
class _PieChartPainter extends CustomPainter {
  final List<double> values;
  final List<Color> colors;

  _PieChartPainter({required this.values, required this.colors});

  @override
  void paint(Canvas canvas, Size size) {
    double total = values.fold(0, (sum, item) => sum + item);
    if (total == 0) return;

    double startAngle = -pi / 2;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = min(size.width / 2, size.height / 2);

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10;

    for (int i = 0; i < values.length; i++) {
      final sweepAngle = (values[i] / total) * 2 * pi;
      paint.color = colors[i % colors.length];
      paint.strokeCap = StrokeCap.round;

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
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
