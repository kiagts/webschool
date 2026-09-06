import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/themes/app_theme.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/features/backend/activity/quiz/views/quiz_management_screen.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/activity/quiz_result_model.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart'; // Import app_helper.dart dipertahankan
import 'package:skulhub/utils/helpers/capitalize.dart';

import '../controllers/quiz_detail_controller.dart';

class QuizDetailScreen extends StatefulWidget {
  final Activity activity;
  final String classroomId;
  final String programId;

  const QuizDetailScreen({
    super.key,
    required this.activity,
    required this.classroomId,
    required this.programId,
  });

  @override
  State<QuizDetailScreen> createState() => _QuizDetailScreenState();
}

class _QuizDetailScreenState extends State<QuizDetailScreen> {
  late final QuizDetailController controller;
  final ScrollController _scrollController = ScrollController();
  final ValueNotifier<bool> _showTitleInAppBar = ValueNotifier<bool>(false);

  // --- Design Variables (Senada dengan StudyProgram) ---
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
      QuizDetailController(
        activity: widget.activity,
        classroomId: widget.classroomId,
        programId: widget.programId,
        context: context,
      ),
      tag: widget.activity.id,
    );
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    _showTitleInAppBar.value = _scrollController.offset > 50;
  }

  String _formatTimestamp(Timestamp? timestamp) {
    if (timestamp == null) return 'N/A';
    final dateTime = timestamp.toDate();
    return DateFormat('dd MMM yyyy, hh:mm a').format(dateTime);
  }

  // --- BOTTOM SHEET DETAILS ---
  void _showResultDetails(BuildContext context, QuizResultModel result) {
    bool isPassed = result.passingStatus == QuizResultPassingStatus.passed;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: BoxDecoration(
          color: _scaffoldBg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Handle Bar
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Theme.of(context).dividerColor.withOpacity(0.2),
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            const SizedBox(height: 24),

            Text(
              AppHelper.translate("attempt_details"),
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: _textMain),
            ),
            const SizedBox(height: 24),

            // Score Summary Card
            if (result.isValidated ?? false)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: _cardBg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: _borderColor),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(AppHelper.translate("total_score"), style: TextStyle(fontSize: 11, color: _textSub)),
                        const SizedBox(height: 4),
                        Text(
                          '${result.totalMark?.toStringAsFixed(1) ?? 0} / ${result.maxMark?.toStringAsFixed(1) ?? 0}',
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: _textMain),
                        ),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                      decoration: BoxDecoration(
                        color: (isPassed ? AppTheme.green : AppTheme.red).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(30),
                      ),
                      child: Text(
                        '${result.markPercentage?.toStringAsFixed(0)}%',
                        style: TextStyle(
                          color: isPassed ? AppTheme.green : AppTheme.red,
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 24),

            // Details List
            _buildDetailRow(context, EvaIcons.calendarOutline, AppHelper.translate("started"), _formatTimestamp(result.startAt)),
            Divider(height: 24, color: _borderColor),
            _buildDetailRow(context, EvaIcons.flagOutline, AppHelper.translate("finished"), result.finishAt != null ? _formatTimestamp(result.finishAt) : AppHelper.translate("in_progress")),
            Divider(height: 24, color: _borderColor),
            _buildDetailRow(context, EvaIcons.clockOutline, AppHelper.translate("status"), (result.status?.name ?? AppHelper.translate("unknown")).toUpperCase()),

            const SizedBox(height: 32),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => context.pop(),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  backgroundColor: Theme.of(context).colorScheme.primary,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  elevation: 0,
                ),
                child: Text(
                  AppHelper.translate("close"),
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow(BuildContext context, IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 18, color: _textSub),
        const SizedBox(width: 12),
        Text(
          label,
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _textMain),
        ),
        const Spacer(),
        Text(value, style: TextStyle(fontSize: 11, color: _textSub)),
      ],
    );
  }

  @override
  void dispose() {
    Get.delete<QuizDetailController>(tag: widget.activity.id);
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _showTitleInAppBar.dispose();
    super.dispose();
  }

  PreferredSizeWidget _buildCompactAppBar() {
    return AppBar(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      iconTheme: IconThemeData(color: _textMain),
      leading: IconButton(
        onPressed: () => context.pop(),
        icon: const Icon(EvaIcons.arrowBack, size: 22),
      ),
      title: ValueListenableBuilder<bool>(
        valueListenable: _showTitleInAppBar,
        builder: (context, showTitle, _) {
          return AnimatedOpacity(
            opacity: showTitle ? 1.0 : 0.0,
            duration: const Duration(milliseconds: 200),
            child: Text(
              widget.activity.title.toUpperCase(),
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: _textSub, letterSpacing: 1.2),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = ResponsiveBuilder.isDesktop(context);
    final double hPadding = isDesktop ? 32.0 : 16.0;

    return Scaffold(
      backgroundColor: _scaffoldBg,
      appBar: _buildCompactAppBar(),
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
                if (isDesktop && !_isDark)
                  BoxShadow(
                    color: Theme.of(context).primaryColor.withOpacity(0.08),
                    blurRadius: 40,
                    spreadRadius: -5,
                    offset: const Offset(0, 10),
                  ),
              ],
              border: Border.all(color: _borderColor, width: 1),
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              child: CustomScrollView(
                controller: _scrollController,
                physics: const BouncingScrollPhysics(),
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: hPadding,
                        vertical: 24,
                      ),
                      child: Obx(() {
                        if (controller.isLoading.value && controller.isFetchingQuizResults.value) {
                          return const SizedBox(height: 300, child: LoadingAnimationWidget());
                        }

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // 1. Header Section
                            _buildHeaderSection(context),
                            const SizedBox(height: 24),

                            // 2. Timeline (Dates)
                            _buildTimelineSection(context),
                            const SizedBox(height: 16),

                            // 3. Stats Grid
                            _buildStatsGrid(context),
                            const SizedBox(height: 16),

                            // 4. Instructions
                            if (widget.activity.quizInstruction != null && widget.activity.quizInstruction!.isNotEmpty) _buildInstructionsSection(context),

                            const SizedBox(height: 32),

                            // 5. Action Buttons & History
                            if (controller.user.value?.role == 'student') ...[
                              _buildStudentStartButton(context),
                              const SizedBox(height: 32),
                              _buildQuizHistory(context),
                            ] else if (controller.user.value?.role == 'admin' || controller.user.value?.role == 'teacher')
                              _buildTeacherActions(context),

                            const SizedBox(height: 40),
                          ],
                        );
                      }),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // --- WIDGET HELPERS ---

  Widget _buildSoftCard({
    required BuildContext context,
    required Widget child,
    EdgeInsetsGeometry? padding,
  }) {
    return Container(
      padding: padding ?? const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _isDark ? const Color(0xFF1E1E1E) : _cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor),
        boxShadow: [
          if (!_isDark)
            BoxShadow(
              color: Colors.black.withOpacity(0.02),
              blurRadius: 15,
              offset: const Offset(0, 4),
            ),
        ],
      ),
      child: child,
    );
  }

  Widget _buildHeaderSection(BuildContext context) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: AppTheme.blue.withOpacity(0.1),
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: AppTheme.blue.withOpacity(0.2)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(EvaIcons.edit2Outline, size: 12, color: AppTheme.blue),
              const SizedBox(width: 6),
              Text(
                AppHelper.translate("quiz_activity").toUpperCase(),
                style: TextStyle(
                  color: AppTheme.blue,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.2,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text(
          widget.activity.title,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 18,
            color: _textMain,
            letterSpacing: -0.2,
            height: 1.2,
          ),
        ),
        if (widget.activity.briefDescription != null && widget.activity.briefDescription!.isNotEmpty) ...[
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              widget.activity.briefDescription!,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: _textSub,
                height: 1.5,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildTimelineSection(BuildContext context) {
    final startTime = widget.activity.classSchedules?[widget.classroomId]?['startTime'];
    final endTime = widget.activity.classSchedules?[widget.classroomId]?['endTime'];

    return _buildSoftCard(
      context: context,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      child: Row(
        children: [
          Expanded(
            child: _buildDateItem(
              context,
              AppHelper.translate('start_date').toUpperCase(),
              startTime,
              EvaIcons.calendarOutline,
              AppTheme.blue,
            ),
          ),
          Container(
            height: 32,
            width: 1,
            color: _borderColor,
            margin: const EdgeInsets.symmetric(horizontal: 16),
          ),
          Expanded(
            child: _buildDateItem(
              context,
              AppHelper.translate('end_date').toUpperCase(),
              endTime,
              EvaIcons.flagOutline,
              AppTheme.red,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDateItem(BuildContext context, String label, Timestamp? timestamp, IconData icon, Color color) {
    final dateStr = _formatTimestamp(timestamp);
    final dateParts = dateStr.split(',');

    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: color.withOpacity(0.08),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: color, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: _textSub,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                  fontSize: 9,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                dateParts[0],
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  color: _textMain,
                ),
              ),
              if (dateParts.length > 1)
                Text(
                  dateParts[1].trim(),
                  style: TextStyle(
                    color: _textSub,
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStatsGrid(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double itemWidth = (constraints.maxWidth - 16) / 2;
        return Wrap(
          spacing: 16,
          runSpacing: 16,
          children: [
            SizedBox(
              width: itemWidth,
              child: _buildStatPill(
                context,
                AppHelper.translate('duration'),
                '${widget.activity.quizDuration ?? 0} ${AppHelper.translate("mins")}',
                EvaIcons.clockOutline,
                AppTheme.orange,
              ),
            ),
            SizedBox(
              width: itemWidth,
              child: _buildStatPill(
                context,
                AppHelper.translate('questions'),
                '${widget.activity.quizNumberOfQuestion ?? 0} ${AppHelper.translate("items")}',
                EvaIcons.listOutline,
                AppTheme.purple,
              ),
            ),
            SizedBox(
              width: itemWidth,
              child: _buildStatPill(
                context,
                AppHelper.translate('passing_grade'),
                '${widget.activity.quizPassingGrade ?? 0}',
                EvaIcons.awardOutline,
                AppTheme.green,
              ),
            ),
            SizedBox(
              width: itemWidth,
              child: _buildStatPill(
                context,
                AppHelper.translate('attempts_allowed'),
                '${widget.activity.quizNumberOfAttempt ?? 1} ${AppHelper.translate("max")}',
                EvaIcons.refreshOutline,
                AppTheme.blue,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildStatPill(BuildContext context, String label, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _isDark ? const Color(0xFF1E1E1E) : _cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, color: color, size: 16),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                    color: _textMain,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  label.toUpperCase(),
                  style: TextStyle(
                    color: _textSub,
                    fontSize: 9,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInstructionsSection(BuildContext context) {
    return _buildSoftCard(
      context: context,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(EvaIcons.fileTextOutline, size: 18, color: Theme.of(context).colorScheme.primary),
              const SizedBox(width: 8),
              Text(
                AppHelper.translate("instructions").toTitleCase(),
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                  color: _textMain,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            widget.activity.quizInstruction!,
            style: TextStyle(
              height: 1.6,
              fontSize: 12,
              color: _textSub,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStudentStartButton(BuildContext context) {
    return Obx(() {
      if (controller.isFetchingQuizResults.value) return const SizedBox.shrink();

      final hasActiveQuiz = controller.hasPendingOrInProgressQuiz();

      if (!hasActiveQuiz && controller.canStartQuiz.value) {
        return Center(
          child: Container(
            width: ResponsiveBuilder.isDesktop(context) ? 300 : double.infinity,
            decoration: BoxDecoration(
              gradient: AppTheme.primaryGradient,
              borderRadius: BorderRadius.circular(30),
              boxShadow: [
                BoxShadow(
                  color: AppTheme.primaryGradient.colors.first.withOpacity(0.3),
                  blurRadius: 15,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: controller.isLoading.value ? null : () => controller.triggerStartQuiz(),
                borderRadius: BorderRadius.circular(30),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Center(
                    child: controller.isLoading.value
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: LoadingAnimationWidget(),
                          )
                        : Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(EvaIcons.paperPlane, color: Colors.white, size: 18),
                              const SizedBox(width: 10),
                              Text(
                                AppHelper.translate("start_quiz").toUpperCase(),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.0,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
              ),
            ),
          ),
        );
      } else if (!hasActiveQuiz && !controller.canStartQuiz.value) {
        // Disabled State
        return Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.error.withOpacity(0.05),
              borderRadius: BorderRadius.circular(30),
              border: Border.all(color: Theme.of(context).colorScheme.error.withOpacity(0.2)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(EvaIcons.alertTriangleOutline, size: 16, color: Theme.of(context).colorScheme.error.withOpacity(0.8)),
                const SizedBox(width: 8),
                Text(
                  controller.quizResults.length >= (widget.activity.quizNumberOfAttempt ?? 1) ? AppHelper.translate("max_quiz_attempts_reached") : AppHelper.translate("quiz_currently_unavailable"),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Theme.of(context).colorScheme.error.withOpacity(0.9),
                  ),
                ),
              ],
            ),
          ),
        );
      }
      return const SizedBox.shrink();
    });
  }

  Widget _buildQuizHistory(BuildContext context) {
    return Obx(() {
      if (controller.quizResults.isEmpty) return const SizedBox.shrink();

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 12),
            child: Text(
              AppHelper.translate("your_attempts").toTitleCase(),
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: _textMain,
              ),
            ),
          ),
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.zero,
            itemCount: controller.quizResults.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final result = controller.quizResults[index];
              return _buildResultSoftCard(context, result, index + 1);
            },
          ),
        ],
      );
    });
  }

  Widget _buildResultSoftCard(BuildContext context, QuizResultModel result, int attemptNumber) {
    bool isPending = result.status == QuizResultStatus.pending || result.status == QuizResultStatus.progress;
    bool isFinished = result.status == QuizResultStatus.finish;
    bool isValidated = result.isValidated ?? false;
    bool isPassed = result.passingStatus == QuizResultPassingStatus.passed;

    Color statusColor = isPending
        ? Colors.amber
        : (isFinished && !isValidated)
        ? Colors.blue
        : isPassed
        ? AppTheme.green
        : AppTheme.red;

    return Container(
      decoration: BoxDecoration(
        color: _isDark ? const Color(0xFF1E1E1E) : _cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor),
        boxShadow: [
          if (!_isDark)
            BoxShadow(
              color: Colors.black.withOpacity(0.02),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: isFinished ? () => _showResultDetails(context, result) : null,
          borderRadius: BorderRadius.circular(16),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: IntrinsicHeight(
              child: Row(
                children: [
                  // Colored strip
                  Container(width: 4, color: statusColor.withOpacity(0.8)),

                  // Main Content
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Row(
                            children: [
                              Text(
                                AppHelper.translate("attempt_number", args: [attemptNumber.toString()]),
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: _textMain,
                                ),
                              ),
                              const SizedBox(width: 8),

                              // --- STATUS BADGES ---
                              if (isPending)
                                _buildStatusBadge(context, AppHelper.translate("in_progress_caps"), Colors.amber)
                              else if (isFinished)
                                isValidated ? _buildStatusBadge(context, isPassed ? AppHelper.translate("passed") : AppHelper.translate("failed"), isPassed ? AppTheme.green : AppTheme.red) : _buildStatusBadge(context, AppHelper.translate("reviewing"), Colors.blue),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              _buildSmallDetail(context, EvaIcons.calendarOutline, _formatTimestamp(result.startAt)),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Right Side: Action Button OR Big Score + Raw Score
                  if (isFinished && isValidated)
                    Padding(
                      padding: const EdgeInsets.only(right: 16, left: 12),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          // Big Percentage
                          Text(
                            '${result.markPercentage?.toStringAsFixed(0)}%',
                            style: TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                              color: statusColor,
                              letterSpacing: -1.0,
                              height: 1.0,
                            ),
                          ),
                          const SizedBox(height: 4),
                          // Raw Score (Total/Max)
                          Text(
                            '${result.totalMark?.toStringAsFixed(1) ?? 0} / ${result.maxMark?.toStringAsFixed(1) ?? 0}',
                            style: TextStyle(
                              fontSize: 10,
                              color: _textSub,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    )
                  else if (isPending)
                    Padding(
                      padding: const EdgeInsets.only(right: 16),
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: controller.isLoading.value ? null : () => controller.triggerResumeQuiz(result.id),
                          customBorder: const CircleBorder(),
                          child: Container(
                            height: 40,
                            width: 40,
                            decoration: BoxDecoration(
                              color: Colors.amber.shade100,
                              shape: BoxShape.circle,
                            ),
                            alignment: Alignment.center,
                            child: controller.isLoading.value
                                ? const SizedBox(
                                    height: 16,
                                    width: 16,
                                    child: LoadingAnimationWidget(),
                                  )
                                : Icon(EvaIcons.playCircleOutline, color: Colors.amber.shade900, size: 22),
                          ),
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
  }

  Widget _buildStatusBadge(BuildContext context, String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 9,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildSmallDetail(BuildContext context, IconData icon, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 12, color: _textSub),
        const SizedBox(width: 4),
        Text(
          text,
          style: TextStyle(
            color: _textSub,
            fontSize: 10,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _buildTeacherActions(BuildContext context) {
    return Center(
      child: Material(
        color: Theme.of(context).colorScheme.primary,
        borderRadius: BorderRadius.circular(30),
        elevation: 2,
        shadowColor: Theme.of(context).colorScheme.primary.withOpacity(0.2),
        child: InkWell(
          onTap: () => AppRoutes.pushGlobalScreen(
            child: QuizManagementScreen(activityId: widget.activity.id, classroomId: widget.classroomId, programId: widget.programId),
          ),
          borderRadius: BorderRadius.circular(30),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(EvaIcons.gridOutline, color: Colors.white, size: 18),
                const SizedBox(width: 8),
                Text(
                  AppHelper.translate("manage_quiz_result").toTitleCase(),
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
