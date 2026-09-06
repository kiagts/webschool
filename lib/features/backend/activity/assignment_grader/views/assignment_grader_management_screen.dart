import 'dart:math';

import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:screenshot/screenshot.dart';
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

  // Colors Palette matching Curriculum Screen
  final Color _primarySoft = const Color(0xFF5B8DEF);
  final Color _emeraldSoft = const Color(0xFF10B981);
  final Color _orangeSoft = const Color(0xFFFFAB00);

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _scaffoldBg => Theme.of(context).scaffoldBackgroundColor;
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.05) : Theme.of(context).dividerColor.withOpacity(0.08);
  Color get _textMain => Theme.of(context).colorScheme.onSurface;
  Color get _textSub => Theme.of(context).colorScheme.onSurface.withOpacity(0.5);

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      AssignmentGraderManagementController(activity: widget.activity, classroomId: widget.classroomId, programId: widget.programId),
      tag: widget.activity.id,
    );
  }

  @override
  void dispose() {
    Get.delete<AssignmentGraderManagementController>(tag: widget.activity.id);
    super.dispose();
  }

  // --- HELPER DIALOGS ---
  void _showAssignDialog() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return Dialog(
          insetPadding: const EdgeInsets.all(20),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          child: Obx(
            () => Container(
              width: 400,
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: _cardBg,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: _borderColor),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Icon(Remix.qr_code_line, color: _primarySoft, size: 20),
                          const SizedBox(width: 10),
                          Text(
                            AppHelper.translate('assign_grader').toTitleCase(),
                            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: _textMain),
                          ),
                        ],
                      ),
                      IconButton(
                        icon: Icon(EvaIcons.close, size: 20, color: _textSub),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: controller.allowSubmission.value ? _emeraldSoft.withOpacity(0.05) : _scaffoldBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: controller.allowSubmission.value ? _emeraldSoft.withOpacity(0.3) : _borderColor),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              controller.allowSubmission.value ? AppHelper.translate("accepting_submissions") : AppHelper.translate("submissions_closed"),
                              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: _textMain),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              controller.allowSubmission.value ? AppHelper.translate("students_can_scan_qr") : AppHelper.translate("qr_code_hidden"),
                              style: TextStyle(fontSize: 11, color: _textSub),
                            ),
                          ],
                        ),
                        Switch(
                          value: controller.allowSubmission.value,
                          onChanged: (value) => controller.updateSubmissionStatus(value, context),
                          activeColor: Colors.white,
                          activeTrackColor: _emeraldSoft,
                          inactiveTrackColor: Theme.of(context).dividerColor.withOpacity(0.2),
                          inactiveThumbColor: _textSub,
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
                          border: Border.all(color: Colors.grey.shade200),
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
                          title: AppHelper.translate('copy_link'),
                          icon: Remix.file_copy_2_line,
                        ),
                        const SizedBox(width: 24),
                        _buildCircularButton(
                          onTap: () => controller.saveQrAsPng(context),
                          title: AppHelper.translate('save_qr'),
                          icon: Remix.download_2_line,
                        ),
                      ],
                    ),
                  ] else
                    Padding(
                      padding: const EdgeInsets.all(20.0),
                      child: Column(
                        children: [
                          Icon(EvaIcons.lockOutline, size: 40, color: _textSub.withOpacity(0.5)),
                          const SizedBox(height: 12),
                          Text(AppHelper.translate("enable_submissions_qr"), style: TextStyle(color: _textSub, fontSize: 12)),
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
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: _scaffoldBg,
              shape: BoxShape.circle,
              border: Border.all(color: _borderColor),
            ),
            child: Icon(icon, color: _textMain, size: 18),
          ),
          const SizedBox(height: 8),
          Text(
            title,
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: _textSub),
          ),
        ],
      ),
    );
  }

  void _showDeleteSubmissionDialog(AssignmentGraderSubmissionModel submission) {
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        backgroundColor: _cardBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          AppHelper.translate('confirm_deletion'),
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: _textMain),
        ),
        content: Text(AppHelper.translate('confirm_delete_submission'), style: TextStyle(fontSize: 12, color: _textSub)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(AppHelper.translate('cancel'), style: TextStyle(color: _textSub, fontSize: 12)),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(dialogContext);
              await controller.deleteSubmission(submission, context);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppHelper.translate('submission_deleted'))));
              }
            },
            child: Text(AppHelper.translate('delete'), style: const TextStyle(color: Colors.redAccent, fontSize: 12)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    bool isDesktop = ResponsiveBuilder.isDesktop(context);

    return Scaffold(
      backgroundColor: _scaffoldBg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(color: _textMain),
        centerTitle: true,
        title: Text(
          widget.activity.title.toUpperCase(),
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
              boxShadow: [
                if (isDesktop && !_isDark) BoxShadow(color: _primarySoft.withOpacity(0.1), blurRadius: 40, spreadRadius: -5, offset: const Offset(0, 10)),
              ],
              border: Border.all(color: _borderColor, width: 1),
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              child: Obx(() {
                final submissions = controller.submissions;
                final totalStudents = controller.students.length;
                final submittedCount = submissions.length;
                final notSubmittedCount = totalStudents - submittedCount;

                double averageGrade = 0;
                if (submissions.isNotEmpty) {
                  final gradedSubmissions = submissions.where((s) => s.grade != null).toList();
                  if (gradedSubmissions.isNotEmpty) {
                    final totalScore = gradedSubmissions.fold(0.0, (sum, s) => sum + s.grade!);
                    averageGrade = totalScore / gradedSubmissions.length;
                  }
                }

                return CustomScrollView(
                  physics: const BouncingScrollPhysics(),
                  slivers: [
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(isDesktop ? 32 : 16, 24, isDesktop ? 32 : 16, 24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Header Info
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(color: Colors.orange.withOpacity(0.1), borderRadius: BorderRadius.circular(12)),
                                  child: const Icon(Remix.draft_line, color: Colors.orange, size: 20),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        widget.activity.title.toTitleCase(),
                                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: _textMain),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(AppHelper.translate('management_dashboard'), style: TextStyle(fontSize: 12, color: _textSub)),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 32),

                            // Management Card
                            _buildManagementCard(),

                            const SizedBox(height: 24),

                            // Statistics Section
                            if (totalStudents > 0) _buildStatisticsCard(submittedCount, notSubmittedCount, averageGrade),

                            const SizedBox(height: 24),

                            // Info Accordion (Description, Details, Rubric)
                            _buildInfoSection(),

                            const SizedBox(height: 32),

                            // List Header & Actions
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  AppHelper.translate('student_submissions'),
                                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: _textMain),
                                ),
                                if (submissions.isNotEmpty)
                                  Row(
                                    children: [
                                      DynamicButton(
                                        onTap: () => controller.downloadAllSubmissions(context),
                                        builder: (isHovered) => Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(Remix.download_2_line, size: 14, color: _textSub),
                                            const SizedBox(width: 6),
                                            Text(
                                              "CSV",
                                              style: TextStyle(fontSize: 11, color: _textSub, fontWeight: FontWeight.w600),
                                            ),
                                          ],
                                        ),
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                        backgroundColor: _scaffoldBg,
                                        strokeColor: _borderColor,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      if (controller.isTeacherOrAdmin()) ...[
                                        const SizedBox(width: 8),
                                        InkWell(
                                          onTap: () async => await controller.deleteAllSubmissions(context),
                                          borderRadius: BorderRadius.circular(8),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                            decoration: BoxDecoration(
                                              color: Colors.redAccent.withOpacity(0.05),
                                              border: Border.all(color: Colors.redAccent.withOpacity(0.2)),
                                              borderRadius: BorderRadius.circular(8),
                                            ),
                                            child: const Icon(Remix.delete_bin_line, size: 14, color: Colors.redAccent),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                              ],
                            ),
                            const SizedBox(height: 16),
                          ],
                        ),
                      ),
                    ),

                    // --- Student List ---
                    SliverPadding(
                      padding: EdgeInsets.symmetric(horizontal: isDesktop ? 32 : 16).copyWith(bottom: 50),
                      sliver: SliverList(
                        delegate: SliverChildBuilderDelegate(
                          (context, index) {
                            final student = controller.students[index];
                            final submission = controller.submissions.firstWhereOrNull((e) => e.userId == student.id);
                            return _buildStudentCard(student, submission);
                          },
                          childCount: controller.students.length,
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

  // --- Widget Components ---

  Widget _buildManagementCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _primarySoft.withOpacity(0.05),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _primarySoft.withOpacity(0.2)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: _primarySoft.withOpacity(0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(Remix.robot_line, color: _primarySoft, size: 20),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppHelper.translate("ai_grader_engine"),
                      style: TextStyle(color: _textSub, fontSize: 11, fontWeight: FontWeight.w500),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      AppHelper.translate("auto_evaluation"),
                      style: TextStyle(color: _textMain, fontSize: 15, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
              DynamicButton(
                onTap: _showAssignDialog,
                builder: (isHovered) => Row(
                  children: [
                    const Icon(Remix.qr_code_line, size: 14, color: Colors.white),
                    const SizedBox(width: 6),
                    Text(
                      AppHelper.translate("qr_code"),
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 11, color: Colors.white),
                    ),
                  ],
                ),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                backgroundColor: _primarySoft,
                borderRadius: BorderRadius.circular(10),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: controller.allowSubmission.value ? _emeraldSoft.withOpacity(0.1) : _scaffoldBg,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: controller.allowSubmission.value ? _emeraldSoft.withOpacity(0.3) : _borderColor),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  controller.allowSubmission.value ? Remix.checkbox_circle_fill : Remix.prohibited_line,
                  color: controller.allowSubmission.value ? _emeraldSoft : _textSub,
                  size: 12,
                ),
                const SizedBox(width: 6),
                Text(
                  controller.allowSubmission.value ? AppHelper.translate("accepting_submissions") : AppHelper.translate("submissions_paused"),
                  style: TextStyle(color: controller.allowSubmission.value ? _emeraldSoft : _textSub, fontSize: 10, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatisticsCard(int submitted, int notSubmitted, double averageGrade) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _isDark ? const Color(0xFF1E1E1E) : _cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor),
        boxShadow: [
          if (!_isDark) BoxShadow(color: Colors.black.withOpacity(0.015), blurRadius: 10, offset: const Offset(0, 4)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppHelper.translate("class_performance"),
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: _textMain),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              // 1. Pie Chart
              Expanded(
                flex: 4,
                child: Row(
                  children: [
                    SizedBox(
                      height: 60,
                      width: 60,
                      child: CustomPaint(
                        painter: _PieChartPainter(
                          values: [submitted.toDouble(), notSubmitted.toDouble()],
                          colors: [_emeraldSoft, _borderColor],
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildLegendItem(color: _emeraldSoft, label: AppHelper.translate("submitted"), value: submitted.toString()),
                        const SizedBox(height: 8),
                        _buildLegendItem(color: _textSub.withOpacity(0.3), label: AppHelper.translate("missing"), value: notSubmitted.toString()),
                      ],
                    ),
                  ],
                ),
              ),

              Container(width: 1, height: 50, color: _borderColor),

              // 2. Average Grade
              Expanded(
                flex: 3,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      AppHelper.translate("average_score"),
                      style: TextStyle(fontSize: 10, color: _textSub),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      averageGrade > 0 ? averageGrade.toStringAsFixed(1) : "-",
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: _orangeSoft,
                        letterSpacing: -0.5,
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

  Widget _buildLegendItem({required Color color, required String label, required String value}) {
    return Row(
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Text(
          value,
          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 11, color: _textMain),
        ),
        const SizedBox(width: 4),
        Text(label, style: TextStyle(fontSize: 11, color: _textSub)),
      ],
    );
  }

  Widget _buildInfoSection() {
    return Container(
      decoration: BoxDecoration(
        color: _isDark ? const Color(0xFF1E1E1E) : _cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: true,
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          tilePadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
          leading: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.amber.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(EvaIcons.bookOpenOutline, color: Colors.amber, size: 16),
          ),
          title: Text(
            AppHelper.translate("details_and_rubric"),
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: _textMain),
          ),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Divider(color: _borderColor, height: 1),
                  const SizedBox(height: 16),

                  _buildSectionTitle(AppHelper.translate("overview")),
                  Text(
                    widget.activity.briefDescription ?? AppHelper.translate("no_overview_available"),
                    style: TextStyle(fontSize: 12, height: 1.5, color: _textSub),
                  ),
                  const SizedBox(height: 20),

                  _buildSectionTitle(AppHelper.translate("details")),
                  Text(
                    widget.activity.aiAssignmentGraderDetails ?? AppHelper.translate("no_details_provided"),
                    style: TextStyle(fontSize: 12, height: 1.5, color: _textSub),
                  ),
                  const SizedBox(height: 20),

                  _buildSectionTitle(AppHelper.translate("instructions")),
                  Text(
                    widget.activity.aiAssignmentGraderInstructions ?? AppHelper.translate("no_instructions_provided"),
                    style: TextStyle(fontSize: 12, height: 1.5, color: _textSub),
                  ),
                  const SizedBox(height: 20),

                  if ((widget.activity.aiRubricItems ?? []).isNotEmpty) ...[
                    _buildSectionTitle(AppHelper.translate("rubric")),
                    Container(
                      decoration: BoxDecoration(
                        border: Border.all(color: _borderColor),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Column(
                        children: widget.activity.aiRubricItems!.asMap().entries.map((entry) {
                          final item = entry.value;
                          final isLast = entry.key == widget.activity.aiRubricItems!.length - 1;
                          return Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              border: isLast ? null : Border(bottom: BorderSide(color: _borderColor)),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  flex: 2,
                                  child: Text(
                                    item.content ?? '',
                                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 11, color: _textMain),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  flex: 3,
                                  child: Text(item.description ?? '', style: TextStyle(fontSize: 11, color: _textSub)),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(color: _scaffoldBg, borderRadius: BorderRadius.circular(6)),
                                  child: Text(
                                    "${item.score} pts",
                                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 10, color: _textMain),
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
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        title.toUpperCase(),
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.0,
          color: _primarySoft,
        ),
      ),
    );
  }

  Widget _buildStudentCard(dynamic student, AssignmentGraderSubmissionModel? submission) {
    final hasSubmission = submission != null;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: _isDark ? const Color(0xFF1E1E1E) : _cardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
        boxShadow: [
          if (!_isDark) BoxShadow(color: Colors.black.withOpacity(0.015), blurRadius: 6, offset: const Offset(0, 2)),
        ],
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        onTap: hasSubmission ? () => SubmissionSheet.show(context, controller, submission) : null,
        leading: ImageWidget(
          width: 36,
          height: 36,
          borderRadius: 18,
          imageUrl: student.image,
          bgColor: AppHelper.getBgImageColor(student.id),
          initialFontSize: 12,
          initial: AppHelper.getInitials(student.name),
        ),
        title: Text(
          student.name ?? 'Unknown',
          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: _textMain),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 6.0),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: hasSubmission ? _emeraldSoft.withOpacity(0.1) : Colors.orange.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      hasSubmission ? Remix.check_line : Remix.time_line,
                      size: 10,
                      color: hasSubmission ? _emeraldSoft : Colors.orange,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      hasSubmission ? AppHelper.translate("submitted").toUpperCase() : AppHelper.translate("pending").toUpperCase(),
                      style: TextStyle(
                        color: hasSubmission ? _emeraldSoft : Colors.orange,
                        fontWeight: FontWeight.w700,
                        fontSize: 8,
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
            if (hasSubmission && submission.grade != null)
              Container(
                margin: const EdgeInsets.only(right: 4),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: _primarySoft.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  "${submission.grade?.toStringAsFixed(1)}",
                  style: TextStyle(color: _primarySoft, fontWeight: FontWeight.w700, fontSize: 12),
                ),
              ),
            if (hasSubmission)
              PopupMenuButton<String>(
                splashRadius: 20,
                icon: Icon(Remix.more_2_fill, color: _textSub, size: 16),
                color: _cardBg,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(color: _borderColor),
                ),
                onSelected: (value) {
                  if (value == 'view') {
                    SubmissionSheet.show(context, controller, submission);
                  } else if (value == 'delete') {
                    _showDeleteSubmissionDialog(submission);
                  }
                },
                itemBuilder: (context) => [
                  PopupMenuItem(
                    value: 'view',
                    height: 36,
                    child: Row(
                      children: [
                        Icon(Remix.eye_line, size: 14, color: _textSub),
                        const SizedBox(width: 8),
                        Text(AppHelper.translate("view_response"), style: TextStyle(fontSize: 11, color: _textMain)),
                      ],
                    ),
                  ),
                  if (controller.isTeacherOrAdmin())
                    PopupMenuItem(
                      value: 'delete',
                      height: 36,
                      child: Row(
                        children: [
                          const Icon(Remix.delete_bin_line, size: 14, color: Colors.redAccent),
                          const SizedBox(width: 8),
                          Text(AppHelper.translate("delete"), style: const TextStyle(color: Colors.redAccent, fontSize: 11)),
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
      ..strokeWidth = 6; // Thinner stroke for a cleaner look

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
