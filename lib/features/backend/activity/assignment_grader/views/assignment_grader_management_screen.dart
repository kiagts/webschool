import 'dart:math';

import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';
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

  // 'all', 'submitted', 'pending'
  final RxString _studentFilter = 'all'.obs;

  // Futuristic Palette
  final Color _primarySoft = const Color(0xFF5B8DEF);
  final Color _emeraldSoft = const Color(0xFF10B981);
  final Color _orangeSoft = const Color(0xFFF59E0B);
  final Color _roseSoft = const Color(0xFFF43F5E);

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _scaffoldBg => Theme.of(context).scaffoldBackgroundColor;
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.07) : Theme.of(context).dividerColor.withOpacity(0.09);
  Color get _textMain => Theme.of(context).colorScheme.onSurface;
  Color get _textSub => Theme.of(context).colorScheme.onSurface.withOpacity(0.55);

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      AssignmentGraderManagementController(
        activity: widget.activity,
        classroomId: widget.classroomId,
        programId: widget.programId,
      ),
      tag: widget.activity.id,
    );
  }

  @override
  void dispose() {
    Get.delete<AssignmentGraderManagementController>(tag: widget.activity.id);
    super.dispose();
  }

  // --- QR & SUBMISSION ACCESS DIALOG ---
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
                          Icon(
                            Remix.qr_code_line,
                            color: _primarySoft,
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Text(
                            AppHelper.translate('assign_grader').toTitleCase(),
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                              color: _textMain,
                            ),
                          ),
                        ],
                      ),
                      IconButton(
                        icon: Icon(EvaIcons.close, size: 20, color: _textSub),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: controller.allowSubmission.value ? _emeraldSoft.withOpacity(0.06) : _scaffoldBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: controller.allowSubmission.value ? _emeraldSoft.withOpacity(0.3) : _borderColor,
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                controller.allowSubmission.value
                                    ? AppHelper.translate(
                                        'accepting_submissions',
                                      )
                                    : AppHelper.translate('submissions_closed'),
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12.5,
                                  color: _textMain,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                controller.allowSubmission.value
                                    ? AppHelper.translate(
                                        'students_can_scan_qr',
                                      )
                                    : AppHelper.translate('qr_code_hidden'),
                                style: TextStyle(fontSize: 11, color: _textSub),
                              ),
                            ],
                          ),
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
                  const SizedBox(height: 20),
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
                          size: 190.0,
                          backgroundColor: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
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
                          Icon(
                            EvaIcons.lockOutline,
                            size: 38,
                            color: _textSub.withOpacity(0.5),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            AppHelper.translate('enable_submissions_qr'),
                            style: TextStyle(color: _textSub, fontSize: 12),
                            textAlign: TextAlign.center,
                          ),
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

  Widget _buildCircularButton({
    required VoidCallback onTap,
    required String title,
    required IconData icon,
  }) {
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
          const SizedBox(height: 6),
          Text(
            title,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: _textSub,
            ),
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
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: _textMain,
          ),
        ),
        content: Text(
          AppHelper.translate('confirm_delete_submission'),
          style: TextStyle(fontSize: 12, color: _textSub),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(
              AppHelper.translate('cancel'),
              style: TextStyle(color: _textSub, fontSize: 12),
            ),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(dialogContext);
              await controller.deleteSubmission(submission, context);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(AppHelper.translate('submission_deleted')),
                  ),
                );
              }
            },
            child: Text(
              AppHelper.translate('delete'),
              style: const TextStyle(color: Colors.redAccent, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);

    // Zero individual AppBar — integrates 100% seamlessly into ActivityDetailWrapper
    return Obx(() {
      final submissions = controller.submissions;
      final totalStudents = controller.students.length;
      final submittedCount = submissions.length;
      final notSubmittedCount = (totalStudents - submittedCount).clamp(
        0,
        totalStudents,
      );

      double averageGrade = 0;
      if (submissions.isNotEmpty) {
        final gradedSubmissions = submissions.where((s) => s.grade != null).toList();
        if (gradedSubmissions.isNotEmpty) {
          final totalScore = gradedSubmissions.fold(0.0, (sum, s) => sum + s.grade!);
          averageGrade = totalScore / gradedSubmissions.length;
        }
      }

      final filteredStudents = controller.students.where((student) {
        final hasSub = submissions.any((e) => e.userId == student.id);
        if (_studentFilter.value == 'submitted') return hasSub;
        if (_studentFilter.value == 'pending') return !hasSub;
        return true;
      }).toList();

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
                      color: _primarySoft.withOpacity(0.06),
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
                  physics: const BouncingScrollPhysics(),
                  slivers: [
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          isDesktop ? 28 : 16,
                          18,
                          isDesktop ? 28 : 16,
                          16,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // 1. Top Control Strip: AI Grader Engine + Student Preview Switch
                            _buildAiGraderHeroControlCard(),
                            const SizedBox(height: 16),

                            // 2. Executive Class Performance Bento Card
                            if (totalStudents > 0) ...[
                              _buildExecutiveStatsBento(
                                submittedCount,
                                notSubmittedCount,
                                totalStudents,
                                averageGrade,
                              ),
                              const SizedBox(height: 16),
                            ],

                            // 3. Collapsible Assignment Blueprint & Rubric Card
                            _buildInfoSection(),
                            const SizedBox(height: 22),

                            // 4. Student Submissions Header, Filter Pills & Bulk Actions
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    AppHelper.translate('student_submissions'),
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                      color: _textMain,
                                    ),
                                  ),
                                ),
                                if (submissions.isNotEmpty)
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      DynamicButton(
                                        onTap: () => controller.downloadAllSubmissions(context),
                                        builder: (isHovered) => Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              Remix.download_2_line,
                                              size: 13.5,
                                              color: _textMain,
                                            ),
                                            const SizedBox(width: 5),
                                            Text(
                                              'CSV',
                                              style: TextStyle(
                                                fontSize: 11,
                                                color: _textMain,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ],
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 6,
                                        ),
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
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 6,
                                            ),
                                            decoration: BoxDecoration(
                                              color: _roseSoft.withOpacity(0.08),
                                              border: Border.all(
                                                color: _roseSoft.withOpacity(0.25),
                                              ),
                                              borderRadius: BorderRadius.circular(8),
                                            ),
                                            child: Icon(
                                              Remix.delete_bin_line,
                                              size: 14,
                                              color: _roseSoft,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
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
                                    label: '${AppHelper.translate("all")} ($totalStudents)',
                                  ),
                                  const SizedBox(width: 6),
                                  _buildFilterChip(
                                    keyVal: 'submitted',
                                    label: '${AppHelper.translate("submitted")} ($submittedCount)',
                                    activeColor: _emeraldSoft,
                                  ),
                                  const SizedBox(width: 6),
                                  _buildFilterChip(
                                    keyVal: 'pending',
                                    label: '${AppHelper.translate("pending")} ($notSubmittedCount)',
                                    activeColor: _orangeSoft,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    // --- Student Submissions List ---
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(
                        isDesktop ? 28 : 16,
                        0,
                        isDesktop ? 28 : 16,
                        80,
                      ),
                      sliver: filteredStudents.isEmpty
                          ? SliverToBoxAdapter(
                              child: Padding(
                                padding: const EdgeInsets.all(28),
                                child: Center(
                                  child: Text(
                                    AppHelper.translate('data_not_found'),
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: _textSub,
                                    ),
                                  ),
                                ),
                              ),
                            )
                          : SliverList(
                              delegate: SliverChildBuilderDelegate(
                                (context, index) {
                                  final student = filteredStudents[index];
                                  final submission = controller.submissions.firstWhereOrNull(
                                    (e) => e.userId == student.id,
                                  );
                                  return _buildStudentCard(student, submission);
                                },
                                childCount: filteredStudents.length,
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
    final isSelected = _studentFilter.value == keyVal;
    final c = activeColor ?? _primarySoft;
    return InkWell(
      onTap: () => _studentFilter.value = keyVal,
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

  // =====================================================================
  // 1. AI GRADER CONTROL & STATUS HERO CARD
  // =====================================================================
  Widget _buildAiGraderHeroControlCard() {
    final isAccepting = controller.allowSubmission.value;
    final statusColor = isAccepting ? _emeraldSoft : _orangeSoft;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: _isDark
              ? [
                  const Color(0xFF1A2234),
                  Color.alphaBlend(
                    _primarySoft.withOpacity(0.1),
                    const Color(0xFF131926),
                  ),
                ]
              : [
                  _cardBg,
                  Color.alphaBlend(_primarySoft.withOpacity(0.05), _scaffoldBg),
                ],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: _primarySoft.withOpacity(_isDark ? 0.35 : 0.22),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: _primarySoft.withOpacity(0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Remix.ri_robot_2_line, color: _primarySoft, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: statusColor.withOpacity(0.14),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                isAccepting ? Remix.checkbox_circle_fill : Remix.pause_circle_fill,
                                size: 10,
                                color: statusColor,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                (isAccepting
                                        ? AppHelper.translate(
                                            'accepting_submissions',
                                          )
                                        : AppHelper.translate(
                                            'submissions_paused',
                                          ))
                                    .toUpperCase(),
                                style: TextStyle(
                                  fontSize: 8.5,
                                  fontWeight: FontWeight.w800,
                                  color: statusColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      widget.activity.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: _textMain,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Divider(height: 1, color: _borderColor),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    height: 28,
                    child: Switch(
                      value: isAccepting,
                      onChanged: (val) => controller.updateSubmissionStatus(val, context),
                      activeColor: Colors.white,
                      activeTrackColor: _emeraldSoft,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    AppHelper.translate('auto_evaluation'),
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: _textSub,
                    ),
                  ),
                ],
              ),
              DynamicButton(
                onTap: _showAssignDialog,
                builder: (isHovered) => Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Remix.qr_code_line,
                      size: 14,
                      color: Colors.white,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      AppHelper.translate('qr_code'),
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 11,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                backgroundColor: _primarySoft,
                borderRadius: BorderRadius.circular(10),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // =====================================================================
  // 2. EXECUTIVE CLASS PERFORMANCE BENTO CARD
  // =====================================================================
  Widget _buildExecutiveStatsBento(
    int submitted,
    int notSubmitted,
    int totalStudents,
    double averageGrade,
  ) {
    final completionRate = totalStudents > 0 ? ((submitted / totalStudents) * 100).toInt() : 0;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _isDark ? const Color(0xFF161C2A) : _cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Remix.pie_chart_2_line, size: 15, color: _primarySoft),
              const SizedBox(width: 7),
              Text(
                AppHelper.translate('class_performance'),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: _textMain,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: _emeraldSoft.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '$completionRate% ${AppHelper.translate("done")}',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: _emeraldSoft,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              SizedBox(
                height: 62,
                width: 62,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CustomPaint(
                      size: const Size(62, 62),
                      painter: _PieChartPainter(
                        values: [
                          submitted.toDouble(),
                          notSubmitted.toDouble(),
                        ],
                        colors: [_emeraldSoft, _borderColor],
                      ),
                    ),
                    Text(
                      '$submitted/$totalStudents',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: _textMain,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                flex: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildLegendItem(
                      color: _emeraldSoft,
                      label: AppHelper.translate('submitted'),
                      value: submitted.toString(),
                    ),
                    const SizedBox(height: 8),
                    _buildLegendItem(
                      color: _orangeSoft,
                      label: AppHelper.translate('missing'),
                      value: notSubmitted.toString(),
                    ),
                  ],
                ),
              ),
              Container(width: 1, height: 48, color: _borderColor),
              Expanded(
                flex: 3,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      AppHelper.translate('average_score'),
                      style: TextStyle(fontSize: 10, color: _textSub),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      averageGrade > 0 ? averageGrade.toStringAsFixed(1) : '-',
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

  Widget _buildLegendItem({
    required Color color,
    required String label,
    required String value,
  }) {
    return Row(
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Text(
          value,
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 11.5,
            color: _textMain,
          ),
        ),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11, color: _textSub),
          ),
        ),
      ],
    );
  }

  // =====================================================================
  // 3. ASSIGNMENT BLUEPRINT & RUBRIC ACCORDION
  // =====================================================================
  Widget _buildInfoSection() {
    final rubricItems = widget.activity.aiRubricItems ?? [];
    return Container(
      decoration: BoxDecoration(
        color: _isDark ? const Color(0xFF161C2A) : _cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: false,
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          leading: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.amber.withOpacity(0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              EvaIcons.bookOpenOutline,
              color: Colors.amber,
              size: 16,
            ),
          ),
          title: Text(
            AppHelper.translate('details_and_rubric'),
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 13,
              color: _textMain,
            ),
          ),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Divider(color: _borderColor, height: 1),
                  const SizedBox(height: 14),
                  _buildSectionTitle(AppHelper.translate('overview')),
                  Text(
                    widget.activity.briefDescription ?? AppHelper.translate('no_overview_available'),
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.5,
                      color: _textSub,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildSectionTitle(AppHelper.translate('details')),
                  Text(
                    widget.activity.aiAssignmentGraderDetails ?? AppHelper.translate('no_details_provided'),
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.5,
                      color: _textSub,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildSectionTitle(AppHelper.translate('instructions')),
                  Text(
                    widget.activity.aiAssignmentGraderInstructions ?? AppHelper.translate('no_instructions_provided'),
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.5,
                      color: _textSub,
                    ),
                  ),
                  if (rubricItems.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    _buildSectionTitle(AppHelper.translate('rubric')),
                    Container(
                      decoration: BoxDecoration(
                        border: Border.all(color: _borderColor),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Column(
                        children: rubricItems.asMap().entries.map((entry) {
                          final item = entry.value;
                          final isLast = entry.key == rubricItems.length - 1;
                          return Container(
                            padding: const EdgeInsets.all(11),
                            decoration: BoxDecoration(
                              border: isLast
                                  ? null
                                  : Border(
                                      bottom: BorderSide(color: _borderColor),
                                    ),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  flex: 2,
                                  child: Text(
                                    item.content ?? '',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 11,
                                      color: _textMain,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  flex: 3,
                                  child: Text(
                                    item.description ?? '',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: _textSub,
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _scaffoldBg,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    '${item.score} ${AppHelper.translate("pts")}',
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
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        title.toUpperCase(),
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.8,
          color: _primarySoft,
        ),
      ),
    );
  }

  // =====================================================================
  // 4. STUDENT SUBMISSION CARD
  // =====================================================================
  Widget _buildStudentCard(
    dynamic student,
    AssignmentGraderSubmissionModel? submission,
  ) {
    final hasSubmission = submission != null;

    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      decoration: BoxDecoration(
        color: _isDark ? const Color(0xFF161C2A) : _cardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: hasSubmission ? _emeraldSoft.withOpacity(0.25) : _borderColor,
        ),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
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
          student.name ?? AppHelper.translate('unknown'),
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 12.5,
            color: _textMain,
          ),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 5.0),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                decoration: BoxDecoration(
                  color: hasSubmission ? _emeraldSoft.withOpacity(0.12) : _orangeSoft.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      hasSubmission ? Remix.check_line : Remix.time_line,
                      size: 10,
                      color: hasSubmission ? _emeraldSoft : _orangeSoft,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      hasSubmission ? AppHelper.translate('submitted').toUpperCase() : AppHelper.translate('pending').toUpperCase(),
                      style: TextStyle(
                        color: hasSubmission ? _emeraldSoft : _orangeSoft,
                        fontWeight: FontWeight.w800,
                        fontSize: 8.5,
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
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: _primarySoft.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Text(
                  '${submission.grade?.toStringAsFixed(1)}',
                  style: TextStyle(
                    color: _primarySoft,
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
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
                        Text(
                          AppHelper.translate('view_response'),
                          style: TextStyle(fontSize: 11, color: _textMain),
                        ),
                      ],
                    ),
                  ),
                  if (controller.isTeacherOrAdmin())
                    PopupMenuItem(
                      value: 'delete',
                      height: 36,
                      child: Row(
                        children: [
                          const Icon(
                            Remix.delete_bin_line,
                            size: 14,
                            color: Colors.redAccent,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            AppHelper.translate('delete'),
                            style: const TextStyle(
                              color: Colors.redAccent,
                              fontSize: 11,
                            ),
                          ),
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
    final radius = min(size.width / 2, size.height / 2) - 3;

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6.5;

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
