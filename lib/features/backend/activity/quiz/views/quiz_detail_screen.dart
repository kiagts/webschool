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
import 'package:skulhub/utils/helpers/app_helper.dart';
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
          color: Theme.of(context).cardColor,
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
                color: Theme.of(context).dividerColor,
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            const SizedBox(height: 24),

            Text(
              'Attempt Details',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 24),

            // Score Summary Card
            if (result.isValidated ?? false)
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Theme.of(context).scaffoldBackgroundColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Theme.of(context).dividerColor),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Total Score', style: TextStyle(color: Colors.grey)),
                        const SizedBox(height: 4),
                        Text(
                          '${result.totalMark?.toStringAsFixed(1) ?? 0} / ${result.maxMark?.toStringAsFixed(1) ?? 0}',
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        color: (isPassed ? AppTheme.green : AppTheme.red).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(30),
                      ),
                      child: Text(
                        '${result.markPercentage?.toStringAsFixed(0)}%',
                        style: TextStyle(
                          color: isPassed ? AppTheme.green : AppTheme.red,
                          fontWeight: FontWeight.bold,
                          fontSize: 20,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 24),

            // Details List
            _buildDetailRow(context, EvaIcons.calendarOutline, 'Started', _formatTimestamp(result.startAt)),
            Divider(height: 30, color: Theme.of(context).dividerColor),
            _buildDetailRow(context, EvaIcons.flagOutline, 'Finished', result.finishAt != null ? _formatTimestamp(result.finishAt) : 'In Progress'),
            Divider(height: 30, color: Theme.of(context).dividerColor),
            _buildDetailRow(context, EvaIcons.clockOutline, 'Status', (result.status?.name ?? 'Unknown').toUpperCase()),

            const SizedBox(height: 32),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => context.pop(),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  backgroundColor: Theme.of(context).colorScheme.primary,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  elevation: 0,
                ),
                child: const Text(
                  'Close',
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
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
        Icon(icon, size: 20, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
        const SizedBox(width: 16),
        Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
        const Spacer(),
        Text(value, style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7))),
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDesktop = ResponsiveBuilder.isDesktop(context);
    final backgroundColor = theme.scaffoldBackgroundColor;

    return Scaffold(
      backgroundColor: backgroundColor,
      body: CustomScrollView(
        controller: _scrollController,
        slivers: [
          // --- App Bar ---
          SliverAppBar(
            pinned: true,
            centerTitle: true,
            elevation: 0,
            backgroundColor: backgroundColor,
            surfaceTintColor: Colors.transparent,
            leading: Padding(
              padding: const EdgeInsets.all(8.0),
              child: CircleAvatar(
                backgroundColor: theme.cardColor,
                child: BackButton(color: theme.colorScheme.onSurface),
              ),
            ),
            title: ValueListenableBuilder<bool>(
              valueListenable: _showTitleInAppBar,
              builder: (context, showTitle, _) {
                return AnimatedOpacity(
                  opacity: showTitle ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 200),
                  child: Text(
                    widget.activity.title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                );
              },
            ),
          ),

          // --- Body ---
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: isDesktop ? desktopContentPadding : kSpacing,
                vertical: kSpacing,
              ),
              child: Obx(() {
                if (controller.isLoading.value && controller.isFetchingQuizResults.value) {
                  return SizedBox(height: 300, child: LoadingAnimationWidget());
                }

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 1. Header Section
                    _buildHeaderSection(context),
                    const SizedBox(height: kSpacing * 3),

                    // 2. Timeline (Dates)
                    _buildTimelineSection(context),
                    const SizedBox(height: kSpacing * 2),

                    // 3. Stats Grid
                    _buildStatsGrid(context),
                    const SizedBox(height: kSpacing * 2),

                    // 4. Instructions
                    if (widget.activity.quizInstruction != null && widget.activity.quizInstruction!.isNotEmpty) _buildInstructionsSection(context),

                    const SizedBox(height: kSpacing * 4),

                    // 5. Action Buttons & History
                    if (controller.user.value?.role == 'student') ...[
                      _buildStudentStartButton(context),
                      const SizedBox(height: kSpacing * 4),
                      _buildQuizHistory(context),
                    ] else if (controller.user.value?.role == 'admin' || controller.user.value?.role == 'teacher')
                      _buildTeacherActions(context),

                    const SizedBox(height: kSpacing * 4),
                  ],
                );
              }),
            ),
          ),
        ],
      ),
    );
  }

  // --- WIDGET HELPERS ---

  Widget _buildSoftCard({
    required BuildContext context,
    required Widget child,
    EdgeInsetsGeometry? padding,
    Color? color,
  }) {
    return Container(
      padding: padding ?? const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: color ?? Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 20,
            offset: const Offset(0, 10),
            spreadRadius: 0,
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
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: AppTheme.blue.withOpacity(0.1),
            borderRadius: BorderRadius.circular(30),
          ),
          child: Text(
            'QUIZ ACTIVITY',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: AppTheme.blue,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.5,
            ),
          ),
        ),
        const SizedBox(height: kSpacing * 1.5),
        Text(
          widget.activity.title,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.w800,
            color: Theme.of(context).colorScheme.onSurface,
            letterSpacing: -0.5,
            height: 1.2,
          ),
        ),
        if (widget.activity.briefDescription != null && widget.activity.briefDescription!.isNotEmpty) ...[
          const SizedBox(height: kSpacing),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: kSpacing),
            child: Text(
              widget.activity.briefDescription!,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                height: 1.6,
                fontSize: 15,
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
            height: 40,
            width: 1,
            color: Theme.of(context).dividerColor,
            margin: const EdgeInsets.symmetric(horizontal: kSpacing),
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
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: color.withOpacity(0.08),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Icon(icon, color: color, size: 24),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                  fontSize: 10,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                dateParts[0],
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                ),
              ),
              if (dateParts.length > 1)
                Text(
                  dateParts[1].trim(),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                    fontSize: 13,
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
        final double itemWidth = (constraints.maxWidth - kSpacing) / 2;
        return Wrap(
          spacing: kSpacing,
          runSpacing: kSpacing,
          children: [
            SizedBox(
              width: itemWidth,
              child: _buildStatPill(
                context,
                AppHelper.translate('duration'),
                '${widget.activity.quizDuration ?? 0} Mins',
                EvaIcons.clockOutline,
                AppTheme.orange,
              ),
            ),
            SizedBox(
              width: itemWidth,
              child: _buildStatPill(
                context,
                AppHelper.translate('questions'),
                '${widget.activity.quizNumberOfQuestion ?? 0} Items',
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
                '${widget.activity.quizNumberOfAttempt ?? 1} Max',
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
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  label.toUpperCase(),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                    fontSize: 11,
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(EvaIcons.fileTextOutline, size: 22, color: Theme.of(context).colorScheme.primary),
              const SizedBox(width: 10),
              Text(
                AppHelper.translate('instructions').toTitleCase(),
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            widget.activity.quizInstruction!,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              height: 1.8,
              fontSize: 15,
              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8),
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
              borderRadius: BorderRadius.circular(40),
              boxShadow: [
                BoxShadow(
                  color: AppTheme.primaryGradient.colors.first.withOpacity(0.4),
                  blurRadius: 20,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: controller.isLoading.value ? null : () => controller.triggerStartQuiz(),
                borderRadius: BorderRadius.circular(40),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  child: Center(
                    child: controller.isLoading.value
                        ? const SizedBox(
                            height: 24,
                            width: 24,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2.5,
                            ),
                          )
                        : Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(EvaIcons.paperPlane, color: Colors.white),
                              const SizedBox(width: 12),
                              Text(
                                AppHelper.translate('start_quiz').toUpperCase(),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.2,
                                  fontSize: 16,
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
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.error.withOpacity(0.05),
              borderRadius: BorderRadius.circular(30),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(EvaIcons.alertTriangleOutline, size: 18, color: Theme.of(context).colorScheme.error.withOpacity(0.6)),
                const SizedBox(width: 8),
                Text(
                  controller.quizResults.length >= (widget.activity.quizNumberOfAttempt ?? 1) ? 'Maximum attempts reached' : 'Quiz is currently unavailable',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: Theme.of(context).colorScheme.error.withOpacity(0.8),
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
            padding: const EdgeInsets.only(left: 4, bottom: 16),
            child: Text(
              AppHelper.translate('your_attempts').toTitleCase(),
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8),
              ),
            ),
          ),
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.zero,
            itemCount: controller.quizResults.length,
            separatorBuilder: (_, __) => const SizedBox(height: 16),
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
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 15,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          onTap: isFinished ? () => _showResultDetails(context, result) : null,
          borderRadius: BorderRadius.circular(20),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: IntrinsicHeight(
              child: Row(
                children: [
                  // Colored strip
                  Container(width: 6, color: statusColor.withOpacity(0.8)),

                  // Main Content
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Row(
                            children: [
                              Text(
                                'Attempt #$attemptNumber',
                                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(width: 8),

                              // --- STATUS BADGES ---
                              if (isPending)
                                _buildStatusBadge(context, 'IN PROGRESS', Colors.amber)
                              else if (isFinished)
                                // Show "REVIEWING" if not validated, otherwise "PASSED"/"FAILED"
                                isValidated ? _buildStatusBadge(context, isPassed ? 'PASSED' : 'FAILED', isPassed ? AppTheme.green : AppTheme.red) : _buildStatusBadge(context, 'REVIEWING', Colors.blue),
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
                      padding: const EdgeInsets.only(right: 24, left: 12),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          // Big Percentage
                          Text(
                            '${result.markPercentage?.toStringAsFixed(0)}%',
                            style: TextStyle(
                              fontSize: 34,
                              fontWeight: FontWeight.w900,
                              color: statusColor,
                              letterSpacing: -1.5,
                              height: 1.0,
                            ),
                          ),
                          const SizedBox(height: 4),
                          // Raw Score (Total/Max) - Restored!
                          Text(
                            '${result.totalMark?.toStringAsFixed(1) ?? 0} / ${result.maxMark?.toStringAsFixed(1) ?? 0}',
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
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
                            height: 48,
                            width: 48,
                            decoration: BoxDecoration(
                              color: Colors.amber.shade100,
                              shape: BoxShape.circle,
                            ),
                            alignment: Alignment.center,
                            child: controller.isLoading.value
                                ? SizedBox(
                                    height: 20,
                                    width: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.amber.shade900,
                                    ),
                                  )
                                : Icon(EvaIcons.playCircleOutline, color: Colors.amber.shade900, size: 28),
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
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildSmallDetail(BuildContext context, IconData icon, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
        const SizedBox(width: 6),
        Text(
          text,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
            fontSize: 12,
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
        elevation: 4,
        shadowColor: Theme.of(context).colorScheme.primary.withOpacity(0.4),
        child: InkWell(
          onTap: () => AppRoutes.pushGlobalScreen(
            child: QuizManagementScreen(activityId: widget.activity.id, classroomId: widget.classroomId, programId: widget.programId),
          ),
          borderRadius: BorderRadius.circular(30),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(EvaIcons.gridOutline, color: Colors.white),
                const SizedBox(width: 10),
                Text(
                  AppHelper.translate('manage_quiz_result').toTitleCase(),
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
