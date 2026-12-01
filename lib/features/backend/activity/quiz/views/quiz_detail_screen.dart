import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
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

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _scaffoldBg => Theme.of(context).scaffoldBackgroundColor;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.08) : Theme.of(context).dividerColor.withOpacity(0.1);
  Color get _textMain => Theme.of(context).colorScheme.onSurface;
  Color get _textSub => Theme.of(context).colorScheme.onSurface.withOpacity(0.55);

  Color get _indigo => const Color(0xFF6366F1);
  Color get _emerald => const Color(0xFF10B981);
  Color get _rose => const Color(0xFFF43F5E);
  Color get _amber => const Color(0xFFF59E0B);
  Color get _blue => const Color(0xFF3B82F6);
  Color get _slate => const Color(0xFF94A3B8);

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
  }

  @override
  void dispose() {
    Get.delete<QuizDetailController>(tag: widget.activity.id);
    super.dispose();
  }

  String _formatTimestamp(
    Timestamp? timestamp, {
    String pattern = 'dd MMM yyyy, HH:mm',
  }) {
    if (timestamp == null) return '-';
    return DateFormat(pattern).format(timestamp.toDate());
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = ResponsiveBuilder.isDesktop(context);
    final double hPadding = isDesktop ? 32.0 : 18.0;

    return Scaffold(
      backgroundColor: _scaffoldBg,
      // No AppBar or Back Button — handled seamlessly by ActivityDetailWrapper
      body: Obx(() {
        if (controller.isFetchingQuizResults.value && controller.quizResults.isEmpty) {
          return const Center(child: LoadingAnimationWidget());
        }

        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960),
            child: Container(
              height: double.infinity,
              margin: EdgeInsets.fromLTRB(
                isDesktop ? 24 : 0,
                isDesktop ? 16 : 0,
                isDesktop ? 24 : 0,
                0,
              ),
              decoration: BoxDecoration(
                color: _cardBg,
                borderRadius: isDesktop ? const BorderRadius.vertical(top: Radius.circular(24)) : BorderRadius.zero,
                border: Border.all(color: _borderColor, width: 1),
              ),
              child: ClipRRect(
                borderRadius: isDesktop ? const BorderRadius.vertical(top: Radius.circular(24)) : BorderRadius.zero,
                child: CustomScrollView(
                  physics: const BouncingScrollPhysics(),
                  slivers: [
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(
                        hPadding,
                        20,
                        hPadding,
                        90,
                      ),
                      sliver: SliverList(
                        delegate: SliverChildListDelegate([
                          _buildQuizOverviewCard(isDesktop),
                          const SizedBox(height: 14),
                          if (controller.isStudent) _buildStudentPerformanceGraphCard() else if (controller.isTeacherOrAdmin) _buildTeacherClassSnapshotGraphCard(),
                          if (widget.activity.quizInstruction != null && widget.activity.quizInstruction!.trim().isNotEmpty) ...[
                            const SizedBox(height: 14),
                            _buildInstructionsCard(),
                          ],
                          const SizedBox(height: 18),
                          if (controller.isStudent) ...[
                            _buildStudentPrimaryAction(),
                            if (controller.quizResults.isNotEmpty) ...[
                              const SizedBox(height: 22),
                              _buildStudentAttemptHistoryList(),
                            ],
                          ] else if (controller.isTeacherOrAdmin) ...[
                            _buildTeacherManageButton(),
                          ],
                        ]),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }),
    );
  }

  Widget _buildQuizOverviewCard(bool isDesktop) {
    final startTs = widget.activity.classSchedules?[widget.classroomId]?['startTime'] as Timestamp?;
    final endTs = widget.activity.classSchedules?[widget.classroomId]?['endTime'] as Timestamp?;

    final durationMins = widget.activity.quizDuration ?? 0;
    final questionCount = widget.activity.quizNumberOfQuestion ?? 0;
    final passingGrade = widget.activity.quizPassingGrade ?? 0;
    final maxAttempts = widget.activity.quizNumberOfAttempt ?? 1;
    final isRandom = widget.activity.quizRandomQuestion ?? false;

    String scheduleLabel = AppHelper.translate('scheduled');
    Color scheduleColor = _slate;

    if (controller.isScheduleActive) {
      scheduleLabel = AppHelper.translate('ongoing');
      scheduleColor = _emerald;
    } else if (controller.isScheduleUpcoming) {
      scheduleLabel = AppHelper.translate('upcoming');
      scheduleColor = _amber;
    } else if (controller.isScheduleEnded) {
      scheduleLabel = AppHelper.translate('ended');
      scheduleColor = _rose;
    }

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _isDark ? const Color(0xFF1E293B) : _scaffoldBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top Status & Random Question Badges
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: scheduleColor.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: scheduleColor.withOpacity(0.3)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: scheduleColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      scheduleLabel,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: scheduleColor,
                      ),
                    ),
                  ],
                ),
              ),
              if (isRandom)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: _cardBg,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: _borderColor),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Remix.shuffle_line, size: 11, color: _textSub),
                      const SizedBox(width: 4),
                      Text(
                        AppHelper.translate('random_questions'),
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: _textSub,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: _indigo.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(Remix.questionnaire_line, size: 18, color: _indigo),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.activity.title,
                      style: TextStyle(
                        fontSize: isDesktop ? 18 : 16,
                        fontWeight: FontWeight.w800,
                        color: _textMain,
                        height: 1.25,
                      ),
                    ),
                    if (widget.activity.briefDescription != null && widget.activity.briefDescription!.trim().isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        widget.activity.briefDescription!.trim(),
                        style: TextStyle(
                          fontSize: 12,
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
          const SizedBox(height: 16),
          Divider(height: 1, color: _borderColor),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _buildScheduleColumn(
                  icon: Remix.calendar_check_line,
                  label: AppHelper.translate('start_date'),
                  value: _formatTimestamp(startTs),
                  color: _blue,
                ),
              ),
              Container(
                width: 1,
                height: 30,
                margin: const EdgeInsets.symmetric(horizontal: 12),
                color: _borderColor,
              ),
              Expanded(
                child: _buildScheduleColumn(
                  icon: Remix.calendar_close_line,
                  label: AppHelper.translate('end_date'),
                  value: _formatTimestamp(endTs),
                  color: _rose,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color: _cardBg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: _borderColor),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _buildSpecCol(
                    AppHelper.translate('duration'),
                    '$durationMins ${AppHelper.translate("min_short")}',
                    Remix.timer_line,
                  ),
                ),
                Container(width: 1, height: 26, color: _borderColor),
                Expanded(
                  child: _buildSpecCol(
                    AppHelper.translate('questions'),
                    '$questionCount ${AppHelper.translate("items_short")}',
                    Remix.file_list_3_line,
                  ),
                ),
                Container(width: 1, height: 26, color: _borderColor),
                Expanded(
                  child: _buildSpecCol(
                    AppHelper.translate('passing_grade_short'),
                    '$passingGrade%',
                    Remix.award_line,
                  ),
                ),
                Container(width: 1, height: 26, color: _borderColor),
                Expanded(
                  child: _buildSpecCol(
                    AppHelper.translate('attempts'),
                    '${maxAttempts}x',
                    Remix.refresh_line,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildScheduleColumn({
    required IconData icon,
    required String label,
    required String value,
    required Color color,
  }) {
    return Row(
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w500,
                  color: _textSub,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: _textMain,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSpecCol(String label, String value, IconData icon) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 12, color: _indigo),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: _textMain,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 10, color: _textSub),
        ),
      ],
    );
  }

  Widget _buildStudentPerformanceGraphCard() {
    final results = controller.quizResults;
    final maxAttempts = math.max(1, widget.activity.quizNumberOfAttempt ?? 1);
    final usedAttempts = results.length;
    final passingGrade = (widget.activity.quizPassingGrade ?? 0).toDouble();

    final validatedFinished = results
        .where(
          (r) => r.status == QuizResultStatus.finish && (r.isValidated ?? false),
        )
        .toList();

    double bestScore = 0.0;
    double avgScore = 0.0;
    if (validatedFinished.isNotEmpty) {
      final scList = validatedFinished.map((r) => r.markPercentage ?? 0.0).toList();
      bestScore = scList.reduce(math.max);
      avgScore = scList.reduce((a, b) => a + b) / scList.length;
    } else if (results.isNotEmpty) {
      bestScore = results.last.markPercentage ?? 0.0;
    }

    final isPassed = bestScore >= passingGrade && validatedFinished.isNotEmpty;
    final ringColor = results.isEmpty ? _slate : (validatedFinished.isEmpty ? _amber : (isPassed ? _emerald : _rose));

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _isDark ? const Color(0xFF1E293B) : _scaffoldBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Remix.bar_chart_box_line, size: 16, color: _indigo),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  AppHelper.translate('your_achievement_and_progress'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: _textMain,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: _indigo.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '$usedAttempts/$maxAttempts ${AppHelper.translate("attempts")}',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: _indigo,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              SizedBox(
                width: 80,
                height: 80,
                child: CustomPaint(
                  painter: _DetailDonutPainter(
                    segments: [
                      MapEntry(
                        (bestScore / 100.0).clamp(0.0, 1.0),
                        ringColor,
                      ),
                    ],
                    bgTrackColor: _borderColor.withOpacity(0.55),
                  ),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          results.isEmpty ? '-' : '${bestScore.toStringAsFixed(0)}%',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: _textMain,
                            height: 1.1,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          AppHelper.translate('best_score'),
                          style: TextStyle(fontSize: 9, color: _textSub),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: results.isEmpty
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppHelper.translate('no_attempt_history_yet'),
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: _textMain,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${AppHelper.translate("you_have_attempts_hint")} (${maxAttempts}x).',
                            style: TextStyle(
                              fontSize: 11,
                              color: _textSub,
                              height: 1.4,
                            ),
                          ),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ...List.generate(results.length, (i) {
                            final r = results[i];
                            final isPending = r.status == QuizResultStatus.pending || r.status == QuizResultStatus.progress;
                            final isVal = r.isValidated ?? false;
                            final totalQ = r.questions?.length ?? (widget.activity.quizNumberOfQuestion ?? 1);
                            final ansQ = r.answers?.length ?? 0;

                            final double ratio = isPending ? (totalQ > 0 ? (ansQ / totalQ).clamp(0.0, 1.0) : 0.0) : ((r.markPercentage ?? 0.0) / 100.0).clamp(0.0, 1.0);

                            final Color barColor = isPending ? _blue : (!isVal ? _amber : ((r.passingStatus == QuizResultPassingStatus.passed) ? _emerald : _rose));

                            final String rightText = isPending ? '$ansQ/$totalQ' : (isVal ? '${(r.markPercentage ?? 0).toStringAsFixed(0)}%' : AppHelper.translate('reviewing'));

                            return Padding(
                              padding: const EdgeInsets.only(bottom: 7),
                              child: Row(
                                children: [
                                  SizedBox(
                                    width: 34,
                                    child: Text(
                                      '#${i + 1}',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: _textSub,
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(4),
                                      child: LinearProgressIndicator(
                                        value: ratio,
                                        minHeight: 6,
                                        backgroundColor: _borderColor.withOpacity(0.5),
                                        valueColor: AlwaysStoppedAnimation<Color>(
                                          barColor,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  SizedBox(
                                    width: 56,
                                    child: Text(
                                      rightText,
                                      textAlign: TextAlign.right,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: barColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }),
                          if (validatedFinished.length > 1)
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Text(
                                '${AppHelper.translate("average_score")}: ${avgScore.toStringAsFixed(1)}%',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  color: _textSub,
                                ),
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

  Widget _buildTeacherClassSnapshotGraphCard() {
    final results = controller.quizResults;
    final totalAttempts = results.length;
    final uniqueStudents = results.map((r) => r.userId).whereType<String>().toSet().length;

    int passed = 0;
    int failed = 0;
    int needValidate = 0;
    int working = 0;
    final scores = <double>[];

    for (final r in results) {
      if (r.status == QuizResultStatus.finish) {
        scores.add(r.markPercentage ?? 0.0);
        if (r.isValidated ?? false) {
          if (r.passingStatus == QuizResultPassingStatus.passed) {
            passed++;
          } else {
            failed++;
          }
        } else {
          needValidate++;
        }
      } else {
        working++;
      }
    }

    final avgScore = scores.isNotEmpty ? scores.reduce((a, b) => a + b) / scores.length : 0.0;
    final maxScore = scores.isNotEmpty ? scores.reduce(math.max) : 0.0;
    final passRate = (passed + failed) > 0 ? (passed / (passed + failed)) * 100.0 : 0.0;
    final safeTotal = math.max(1, totalAttempts);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _isDark ? const Color(0xFF1E293B) : _scaffoldBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Remix.donut_chart_line, size: 16, color: _indigo),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  AppHelper.translate('class_participation_and_achievement'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: _textMain,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: _indigo.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '$uniqueStudents ${AppHelper.translate("students")}',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: _indigo,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              SizedBox(
                width: 80,
                height: 80,
                child: CustomPaint(
                  painter: _DetailDonutPainter(
                    segments: [
                      MapEntry(passed / safeTotal, _emerald),
                      MapEntry(failed / safeTotal, _rose),
                      MapEntry(needValidate / safeTotal, _amber),
                      MapEntry(working / safeTotal, _blue),
                    ],
                    bgTrackColor: _borderColor.withOpacity(0.55),
                  ),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${avgScore.toStringAsFixed(0)}%',
                          style: TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w700,
                            color: _textMain,
                            height: 1.1,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          AppHelper.translate('average_short'),
                          style: TextStyle(
                            fontSize: 9,
                            color: _textSub,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Text(
                            '${AppHelper.translate("pass_rate")} ${passRate.toStringAsFixed(0)}%',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: _textMain,
                            ),
                          ),
                        ),
                        Text(
                          '$totalAttempts ${AppHelper.translate("attempts")}',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: _textSub,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: SizedBox(
                        height: 7,
                        child: Row(
                          children: [
                            if (passed > 0)
                              Expanded(
                                flex: passed,
                                child: Container(color: _emerald),
                              ),
                            if (needValidate > 0)
                              Expanded(
                                flex: needValidate,
                                child: Container(color: _amber),
                              ),
                            if (failed > 0)
                              Expanded(
                                flex: failed,
                                child: Container(color: _rose),
                              ),
                            if (working > 0)
                              Expanded(
                                flex: working,
                                child: Container(color: _blue),
                              ),
                            if (totalAttempts == 0)
                              Expanded(
                                child: Container(
                                  color: _borderColor.withOpacity(0.7),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${AppHelper.translate("highest_score")}: ${maxScore.toStringAsFixed(0)}%  •  ${AppHelper.translate("passing_grade_short")}: ${widget.activity.quizPassingGrade ?? 0}%',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        color: _textSub,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color: _cardBg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: _borderColor),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _buildStatusMetricCol(
                    AppHelper.translate('passed'),
                    '$passed',
                    _emerald,
                  ),
                ),
                Container(width: 1, height: 26, color: _borderColor),
                Expanded(
                  child: _buildStatusMetricCol(
                    AppHelper.translate('failed'),
                    '$failed',
                    _rose,
                  ),
                ),
                Container(width: 1, height: 26, color: _borderColor),
                Expanded(
                  child: _buildStatusMetricCol(
                    AppHelper.translate('reviewing'),
                    '$needValidate',
                    _amber,
                  ),
                ),
                Container(width: 1, height: 26, color: _borderColor),
                Expanded(
                  child: _buildStatusMetricCol(
                    AppHelper.translate('active_status'),
                    '$working',
                    _blue,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusMetricCol(String label, String value, Color color) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 5),
            Text(
              value,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: _textMain,
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 10, color: _textSub),
        ),
      ],
    );
  }

  Widget _buildInstructionsCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _isDark ? const Color(0xFF1E293B) : _scaffoldBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Remix.file_text_line, size: 15, color: _indigo),
              const SizedBox(width: 7),
              Text(
                AppHelper.translate('instructions').toTitleCase(),
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 12.5,
                  color: _textMain,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            widget.activity.quizInstruction!.trim(),
            style: TextStyle(
              height: 1.55,
              fontSize: 12,
              color: _textSub,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStudentPrimaryAction() {
    final active = controller.activeAttempt;

    if (active != null && active.id != null) {
      final totalQ = active.questions?.length ?? (widget.activity.quizNumberOfQuestion ?? 0);
      final ansQ = active.answers?.length ?? 0;

      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: _indigo.withOpacity(0.06),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _indigo.withOpacity(0.3)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: _indigo.withOpacity(0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(Remix.play_circle_line, color: _indigo, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppHelper.translate('quiz_session_in_progress'),
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: _textMain,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${AppHelper.translate("current_progress")}: $ansQ / $totalQ ${AppHelper.translate("questions_answered")}',
                    style: TextStyle(fontSize: 11.5, color: _textSub),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            ElevatedButton.icon(
              onPressed: controller.isLoading.value ? null : () => controller.triggerResumeQuiz(active.id!),
              icon: const Icon(
                Remix.arrow_right_line,
                size: 15,
                color: Colors.white,
              ),
              label: Text(
                AppHelper.translate('continue_quiz'),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: _indigo,
                elevation: 0,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 11,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (controller.canStartQuiz.value) {
      return SizedBox(
        width: double.infinity,
        height: 46,
        child: ElevatedButton.icon(
          onPressed: controller.isLoading.value ? null : () => controller.triggerStartQuiz(),
          icon: controller.isLoading.value
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(
                  Remix.send_plane_fill,
                  size: 16,
                  color: Colors.white,
                ),
          label: Text(
            AppHelper.translate('start_quiz').toUpperCase(),
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w600,
              fontSize: 12.5,
              letterSpacing: 0.6,
            ),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: _indigo,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
      );
    }

    final reachedMax = controller.quizResults.length >= (widget.activity.quizNumberOfAttempt ?? 1);
    final reasonText = reachedMax ? AppHelper.translate('max_quiz_attempts_reached') : AppHelper.translate('quiz_currently_unavailable');

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: _isDark ? const Color(0xFF1E293B) : _scaffoldBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      child: Row(
        children: [
          Icon(Remix.information_line, size: 16, color: _amber),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              reasonText,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: _textSub,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStudentAttemptHistoryList() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppHelper.translate('your_attempts').toTitleCase(),
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: _textMain,
          ),
        ),
        const SizedBox(height: 10),
        ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          itemCount: controller.quizResults.length,
          separatorBuilder: (_, __) => const SizedBox(height: 8),
          itemBuilder: (context, index) {
            final result = controller.quizResults[index];
            return _buildMinimalAttemptCard(result, index + 1);
          },
        ),
      ],
    );
  }

  Widget _buildMinimalAttemptCard(QuizResultModel result, int attemptNumber) {
    final isPending = result.status == QuizResultStatus.pending || result.status == QuizResultStatus.progress;
    final isFinished = result.status == QuizResultStatus.finish;
    final isValidated = result.isValidated ?? false;
    final isPassed = result.passingStatus == QuizResultPassingStatus.passed;

    String statusLabel = AppHelper.translate('in_progress');
    Color statusColor = _blue;
    if (isFinished) {
      if (isValidated) {
        statusLabel = isPassed ? AppHelper.translate('passed') : AppHelper.translate('failed');
        statusColor = isPassed ? _emerald : _rose;
      } else {
        statusLabel = AppHelper.translate('reviewing');
        statusColor = _amber;
      }
    }

    final totalQ = result.questions?.length ?? (widget.activity.quizNumberOfQuestion ?? 0);
    final ansQ = result.answers?.length ?? 0;
    final progressRatio = totalQ > 0 ? (ansQ / totalQ).clamp(0.0, 1.0) : 0.0;

    return InkWell(
      onTap: isFinished ? () => _showResultDetails(context, result, attemptNumber) : (result.id != null ? () => controller.triggerResumeQuiz(result.id!) : null),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: _isDark ? const Color(0xFF1E293B) : _scaffoldBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _borderColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: _cardBg,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: _borderColor),
                  ),
                  child: Text(
                    '#$attemptNumber',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: _textMain,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              AppHelper.translate(
                                'attempt_number',
                                args: [attemptNumber.toString()],
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: _textMain,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: statusColor,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            statusLabel,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: statusColor,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${_formatTimestamp(result.startAt)}  •  $ansQ/$totalQ ${AppHelper.translate("questions_short")}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11, color: _textSub),
                      ),
                    ],
                  ),
                ),
                if (isFinished && isValidated) ...[
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '${(result.markPercentage ?? 0).toStringAsFixed(0)}%',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: statusColor,
                        ),
                      ),
                      Text(
                        '${(result.totalMark ?? 0).toStringAsFixed(1)}/${(result.maxMark ?? 0).toStringAsFixed(0)}',
                        style: TextStyle(fontSize: 10, color: _textSub),
                      ),
                    ],
                  ),
                  const SizedBox(width: 6),
                  Icon(Remix.arrow_right_s_line, size: 16, color: _textSub),
                ] else if (isPending) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: _indigo.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      AppHelper.translate('continue_quiz'),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: _indigo,
                      ),
                    ),
                  ),
                ] else
                  Icon(Remix.arrow_right_s_line, size: 16, color: _textSub),
              ],
            ),
            if (isPending && totalQ > 0) ...[
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: LinearProgressIndicator(
                  value: progressRatio,
                  minHeight: 3.5,
                  backgroundColor: _borderColor.withOpacity(0.5),
                  valueColor: AlwaysStoppedAnimation<Color>(_blue),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildTeacherManageButton() {
    return SizedBox(
      width: double.infinity,
      height: 46,
      child: ElevatedButton.icon(
        onPressed: () => AppRoutes.pushGlobalScreen(
          child: QuizManagementScreen(
            activityId: widget.activity.id,
            classroomId: widget.classroomId,
            programId: widget.programId,
          ),
        ),
        icon: const Icon(
          Remix.dashboard_line,
          size: 16,
          color: Colors.white,
        ),
        label: Text(
          AppHelper.translate('manage_quiz_result').toTitleCase(),
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w600,
            fontSize: 13,
          ),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: _indigo,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }

  void _showResultDetails(
    BuildContext context,
    QuizResultModel result,
    int attemptNumber,
  ) {
    final isValidated = result.isValidated ?? false;
    final isPassed = result.passingStatus == QuizResultPassingStatus.passed;
    final statusColor = !isValidated ? _amber : (isPassed ? _emerald : _rose);

    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => Container(
        constraints: const BoxConstraints(maxWidth: 440),
        decoration: BoxDecoration(
          color: _cardBg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          border: Border.all(color: _borderColor),
        ),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: _borderColor,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '${AppHelper.translate("attempt_details")} #$attemptNumber',
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: _textMain,
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(sheetCtx),
                    icon: Icon(Remix.close_line, size: 18, color: _textSub),
                  ),
                ],
              ),
              if (isValidated) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: _scaffoldBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: _borderColor),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppHelper.translate('total_score'),
                            style: TextStyle(fontSize: 11, color: _textSub),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${(result.totalMark ?? 0).toStringAsFixed(1)} / ${(result.maxMark ?? 0).toStringAsFixed(1)} ${AppHelper.translate("points_label")}',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: _textMain,
                            ),
                          ),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: statusColor.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Text(
                          '${(result.markPercentage ?? 0).toStringAsFixed(0)}%',
                          style: TextStyle(
                            color: statusColor,
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 16),
              _buildDetailRow(
                Remix.calendar_line,
                AppHelper.translate('started'),
                _formatTimestamp(result.startAt),
              ),
              Divider(height: 20, color: _borderColor),
              _buildDetailRow(
                Remix.checkbox_circle_line,
                AppHelper.translate('finished'),
                result.finishAt != null ? _formatTimestamp(result.finishAt) : AppHelper.translate('in_progress'),
              ),
              Divider(height: 20, color: _borderColor),
              _buildDetailRow(
                Remix.timer_line,
                AppHelper.translate('duration'),
                AppHelper.formatCountDown(result.timeSpent ?? 0),
              ),
              Divider(height: 20, color: _borderColor),
              _buildDetailRow(
                Remix.flag_line,
                AppHelper.translate('status'),
                (result.status?.name ?? AppHelper.translate('unknown')).toUpperCase(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDetailRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 16, color: _textSub),
        const SizedBox(width: 10),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: _textSub,
          ),
        ),
        const Spacer(),
        Text(
          value,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: _textMain,
          ),
        ),
      ],
    );
  }
}

class _DetailDonutPainter extends CustomPainter {
  final List<MapEntry<double, Color>> segments;
  final Color bgTrackColor;

  _DetailDonutPainter({
    required this.segments,
    required this.bgTrackColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 4;
    const strokeW = 6.5;

    final trackPaint = Paint()
      ..color = bgTrackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeW;
    canvas.drawCircle(center, radius, trackPaint);

    double startAngle = -math.pi / 2;
    for (final seg in segments) {
      if (seg.key <= 0.001) continue;
      final sweep = seg.key.clamp(0.0, 1.0) * 2 * math.pi;
      final paint = Paint()
        ..color = seg.value
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeW
        ..strokeCap = StrokeCap.butt;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startAngle,
        sweep,
        false,
        paint,
      );
      startAngle += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DetailDonutPainter oldDelegate) => true;
}
