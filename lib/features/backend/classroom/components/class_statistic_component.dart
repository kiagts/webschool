import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/teracher/teaching_assignment_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/user_service.dart';

class ClassStatisticComponent extends StatefulWidget {
  final String classroomId;
  final VoidCallback? onTapStudents;
  final VoidCallback? onTapTeachers;
  final VoidCallback? onTapSubjects;
  final VoidCallback? onTapMaterials;

  const ClassStatisticComponent({
    super.key,
    required this.classroomId,
    this.onTapStudents,
    this.onTapTeachers,
    this.onTapSubjects,
    this.onTapMaterials,
  });

  @override
  State<ClassStatisticComponent> createState() => _ClassStatisticComponentState();
}

class _ClassStatisticComponentState extends State<ClassStatisticComponent> {
  final FirestoreReferences _dbRefs = Get.find<FirestoreReferences>();

  bool _isLoading = true;
  int _studentCount = 0;
  int _teacherCount = 0;
  int _subjectCount = 0;
  int _materialCount = 0;

  int _totalActivities = 0;
  int _finishedActivities = 0;
  int _lessonCount = 0;
  int _quizCount = 0;
  int _taskCount = 0;

  // Cohesive Modern Tonal Palette (Soft Blue -> Indigo -> Cyan)
  static const Color _primaryBlue = Color(0xFF3B82F6);
  static const Color _softIndigo = Color(0xFF6366F1);
  static const Color _softCyan = Color(0xFF06B6D4);
  static const Color _softTeal = Color(0xFF10B981);

  @override
  void initState() {
    super.initState();
    _fetchClassStatistics();
  }

  @override
  void didUpdateWidget(covariant ClassStatisticComponent oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.classroomId != widget.classroomId) {
      _fetchClassStatistics();
    }
  }

  String get _runningYear {
    if (Get.isRegistered<InstitutionSettingController>()) {
      final yr = Get.find<InstitutionSettingController>().schoolSetting.value?.runningYear;
      if (yr != null && yr.isNotEmpty) return yr;
    }
    final now = DateTime.now();
    return now.month < 7 ? '${now.year - 1}-${now.year}' : '${now.year}-${now.year + 1}';
  }

  Future<void> _fetchClassStatistics() async {
    if (widget.classroomId.isEmpty) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }

    if (mounted) setState(() => _isLoading = true);

    try {
      final results = await Future.wait([
        UserService.getStudentByClass(widget.classroomId),
        _dbRefs.teachingAssignmentRef.where('classroom_id', isEqualTo: widget.classroomId).where('running_year', isEqualTo: _runningYear).get(),
        _dbRefs.studyProgramRef.where('assignedClassIds', arrayContains: widget.classroomId).get(),
        _dbRefs.activityRef.where('assignedClassIds', arrayContains: widget.classroomId).get(),
      ]);

      final students = results[0] as List;
      final taSnap = results[1] as dynamic;
      final spSnap = results[2] as dynamic;
      final actSnap = results[3] as dynamic;

      final teacherIds = <String>{};
      final subjectIds = <String>{};

      for (final doc in taSnap.docs) {
        final ta = TeachingAssignmentModel.fromFirestore(doc);
        if (ta.teacherId != null && ta.teacherId!.trim().isNotEmpty) {
          teacherIds.add(ta.teacherId!.trim());
        }
        if (ta.subjectId != null && ta.subjectId!.trim().isNotEmpty) {
          subjectIds.add(ta.subjectId!.trim());
        }
      }

      int totalAct = 0;
      int finishedAct = 0;
      int lessonCnt = 0;
      int quizCnt = 0;
      int taskCnt = 0;

      for (final doc in actSnap.docs) {
        final act = Activity.fromFirebase(doc);
        totalAct++;
        final settings = act.settingsByClass[widget.classroomId];
        if (settings != null && settings.status == 'finished') {
          finishedAct++;
        }
        final tName = act.type.toString().split('.').last.toLowerCase();
        if (tName.contains('quiz')) {
          quizCnt++;
        } else if (tName.contains('task') || tName.contains('assignment')) {
          taskCnt++;
        } else {
          lessonCnt++;
        }
      }

      if (mounted) {
        setState(() {
          _studentCount = students.length;
          _teacherCount = teacherIds.length;
          _subjectCount = subjectIds.length;
          _materialCount = spSnap.docs.length;
          _totalActivities = totalAct;
          _finishedActivities = finishedAct;
          _lessonCount = lessonCnt;
          _quizCount = quizCnt;
          _taskCount = taskCnt;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('Error fetching classroom statistics: $e');
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final subtleBorder = isDark ? Colors.white.withOpacity(0.06) : theme.dividerColor.withOpacity(0.06);

    final progressRatio = _totalActivities > 0 ? (_finishedActivities / _totalActivities).clamp(0.0, 1.0) : 0.0;
    final progressPct = progressRatio * 100.0;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: subtleBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── 1. Clean Modern Gradient Progress Ring & Activity Breakdown ──
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(
                width: 68,
                height: 68,
                child: CustomPaint(
                  painter: _ModernGradientRingPainter(
                    progress: progressRatio,
                    trackColor: _primaryBlue.withOpacity(isDark ? 0.14 : 0.08),
                  ),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _totalActivities > 0 ? '${progressPct.toStringAsFixed(0)}%' : '$_materialCount',
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: theme.colorScheme.onSurface,
                            height: 1.05,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _totalActivities > 0 ? AppHelper.translate('completed').toTitleCase() : AppHelper.translate('modules').toTitleCase(),
                          style: TextStyle(
                            fontSize: 8.5,
                            fontWeight: FontWeight.w500,
                            color: theme.hintColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Text(
                            AppHelper.translate('overall_progress').toTitleCase(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: theme.colorScheme.onSurface,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '$_finishedActivities/$_totalActivities ${AppHelper.translate('completed').toTitleCase()}',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: _primaryBlue,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 9),
                    // Smooth Gradient / Tonal Progress Bar
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: Container(
                        height: 6,
                        width: double.infinity,
                        color: _primaryBlue.withOpacity(isDark ? 0.14 : 0.08),
                        child: _totalActivities > 0
                            ? Row(
                                children: [
                                  if (_lessonCount > 0)
                                    Expanded(
                                      flex: _lessonCount,
                                      child: Container(color: _primaryBlue),
                                    ),
                                  if (_quizCount > 0)
                                    Expanded(
                                      flex: _quizCount,
                                      child: Container(color: _softIndigo),
                                    ),
                                  if (_taskCount > 0)
                                    Expanded(
                                      flex: _taskCount,
                                      child: Container(color: _softCyan),
                                    ),
                                ],
                              )
                            : const SizedBox.shrink(),
                      ),
                    ),
                    const SizedBox(height: 9),
                    Wrap(
                      spacing: 12,
                      runSpacing: 4,
                      children: [
                        _buildLegendItem(
                          context,
                          '$_lessonCount ${AppHelper.translate('lesson').toTitleCase()}',
                          _primaryBlue,
                        ),
                        _buildLegendItem(
                          context,
                          '$_quizCount ${AppHelper.translate('quizzes').toTitleCase()}',
                          _softIndigo,
                        ),
                        _buildLegendItem(
                          context,
                          '$_taskCount ${AppHelper.translate('tasks').toTitleCase()}',
                          _softCyan,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          // ── 2. Soft Borderless 4-Stat Strip ───────────────────────────────
          Container(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
            decoration: BoxDecoration(
              color: isDark ? Colors.white.withOpacity(0.03) : theme.scaffoldBackgroundColor.withOpacity(0.75),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _buildSoftStatItem(
                    context,
                    label: AppHelper.translate('students').toTitleCase(),
                    count: _studentCount,
                    icon: Remix.user_smile_line,
                    color: _primaryBlue,
                    onTap: widget.onTapStudents,
                  ),
                ),
                Expanded(
                  child: _buildSoftStatItem(
                    context,
                    label: AppHelper.translate('teachers').toTitleCase(),
                    count: _teacherCount,
                    icon: Remix.user_star_line,
                    color: _softTeal,
                    onTap: widget.onTapTeachers,
                  ),
                ),
                Expanded(
                  child: _buildSoftStatItem(
                    context,
                    label: AppHelper.translate('subject').toTitleCase(),
                    count: _subjectCount,
                    icon: Remix.book_open_line,
                    color: _softIndigo,
                    onTap: widget.onTapSubjects,
                  ),
                ),
                Expanded(
                  child: _buildSoftStatItem(
                    context,
                    label: AppHelper.translate('modules').toTitleCase(),
                    count: _materialCount,
                    icon: Remix.folder_open_line,
                    color: _softCyan,
                    onTap: widget.onTapMaterials,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLegendItem(BuildContext context, String label, Color color) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w500,
            color: theme.hintColor,
          ),
        ),
      ],
    );
  }

  Widget _buildSoftStatItem(
    BuildContext context, {
    required String label,
    required int count,
    required IconData icon,
    required Color color,
    VoidCallback? onTap,
  }) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 13, color: color),
                const SizedBox(width: 5),
                _isLoading
                    ? Container(
                        width: 18,
                        height: 13,
                        decoration: BoxDecoration(
                          color: theme.dividerColor.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      )
                    : Text(
                        '$count',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: theme.colorScheme.onSurface,
                          height: 1.1,
                        ),
                      ),
              ],
            ),
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w400,
                color: theme.hintColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ModernGradientRingPainter extends CustomPainter {
  final double progress;
  final Color trackColor;

  _ModernGradientRingPainter({
    required this.progress,
    required this.trackColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 4;
    const strokeW = 6.0;

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeW;
    canvas.drawCircle(center, radius, trackPaint);

    if (progress <= 0.005) return;

    final rect = Rect.fromCircle(center: center, radius: radius);
    final sweepAngle = progress.clamp(0.0, 1.0) * 2 * math.pi;

    final gradientPaint = Paint()
      ..shader = const SweepGradient(
        startAngle: -math.pi / 2,
        endAngle: 3 * math.pi / 2,
        colors: [
          Color(0xFF3B82F6),
          Color(0xFF6366F1),
          Color(0xFF06B6D4),
          Color(0xFF3B82F6),
        ],
        stops: [0.0, 0.45, 0.85, 1.0],
        transform: GradientRotation(-math.pi / 2),
      ).createShader(rect)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeW
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(
      rect,
      -math.pi / 2,
      sweepAngle,
      false,
      gradientPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _ModernGradientRingPainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.trackColor != trackColor;
  }
}
