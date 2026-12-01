import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_theme.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/teracher/teaching_assignment_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/user_service.dart';

class _ClassStatSnapshot {
  final bool isLoading;
  final int studentCount;
  final int teacherCount;
  final int subjectCount;
  final int materialCount;
  final int totalActivities;
  final int finishedActivities;
  final int lessonCount;
  final int quizCount;
  final int taskCount;

  const _ClassStatSnapshot({
    this.isLoading = true,
    this.studentCount = 0,
    this.teacherCount = 0,
    this.subjectCount = 0,
    this.materialCount = 0,
    this.totalActivities = 0,
    this.finishedActivities = 0,
    this.lessonCount = 0,
    this.quizCount = 0,
    this.taskCount = 0,
  });
}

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
  final ValueNotifier<_ClassStatSnapshot> _stats = ValueNotifier(const _ClassStatSnapshot());

  // Clear, Distinct, Soft-Pastel Semantic Palette (Easy to Read at a Glance)
  static const Color _completionEmerald = Color(0xFF10B981); // Overall Completion
  static const Color _lessonBlue = Color(0xFF3B82F6); // Lessons / Materi
  static const Color _quizAmber = Color(0xFFF59E0B); // Quizzes / Kuis
  static const Color _taskTeal = Color(0xFF14B8A6); // Tasks / Tugas
  static const Color _softIndigo = Color(0xFF6366F1); // Students
  static const Color _softViolet = Color(0xFF8B5CF6); // Modules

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

  @override
  void dispose() {
    _stats.dispose();
    super.dispose();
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
      if (mounted) _stats.value = const _ClassStatSnapshot(isLoading: false);
      return;
    }

    if (mounted) _stats.value = const _ClassStatSnapshot(isLoading: true);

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
        _stats.value = _ClassStatSnapshot(
          isLoading: false,
          studentCount: students.length,
          teacherCount: teacherIds.length,
          subjectCount: subjectIds.length,
          materialCount: spSnap.docs.length,
          totalActivities: totalAct,
          finishedActivities: finishedAct,
          lessonCount: lessonCnt,
          quizCount: quizCnt,
          taskCount: taskCnt,
        );
      }
    } catch (e) {
      debugPrint('Error fetching classroom statistics: $e');
      if (mounted) _stats.value = const _ClassStatSnapshot(isLoading: false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = AppTheme.isDark(context);
    final Color cardBg = AppTheme.cardBg(context);
    final Color subtleBg = AppTheme.subtleBg(context);
    final Color borderColor = AppTheme.borderColor(context);
    final Color textMain = AppTheme.textMain(context);
    final Color textSub = AppTheme.textSub(context);

    return ValueListenableBuilder<_ClassStatSnapshot>(
      valueListenable: _stats,
      builder: (context, s, _) {
        final double progressRatio = s.totalActivities > 0 ? (s.finishedActivities / s.totalActivities).clamp(0.0, 1.0) : 0.0;
        final int progressPct = (progressRatio * 100.0).round();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ── 1. Catchy, Easy-to-Understand Class Progress Graph Card ────────
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: borderColor, width: 0.85),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header Row: Title + Big Percentage Pill
                  Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: _completionEmerald.withOpacity(isDark ? 0.22 : 0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Remix.line_chart_line,
                          size: 18,
                          color: _completionEmerald,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppHelper.translate('overall_progress').toTitleCase(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: textMain,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${s.finishedActivities} / ${s.totalActivities} ${AppHelper.translate('completed').toTitleCase()}',
                              style: TextStyle(
                                fontSize: 11,
                                color: textSub,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                        decoration: BoxDecoration(
                          color: _completionEmerald.withOpacity(isDark ? 0.22 : 0.12),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: _completionEmerald.withOpacity(0.30),
                            width: 0.8,
                          ),
                        ),
                        child: Text(
                          '$progressPct%',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: _completionEmerald,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 13),

                  // Clear Overall Completion Track (Emerald = Done, Soft Track = Remaining)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(
                      value: progressRatio,
                      minHeight: 8,
                      backgroundColor: isDark ? Colors.white.withOpacity(0.08) : const Color(0xFFE2E8F0),
                      valueColor: const AlwaysStoppedAnimation<Color>(_completionEmerald),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Catchy Visual Activity Breakdown Bars (3 Distinct Soft Colors: Blue, Amber, Teal)
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: subtleBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: borderColor, width: 0.8),
                    ),
                    child: Column(
                      children: [
                        _buildActivityBarRow(
                          context,
                          icon: Remix.book_open_line,
                          label: AppHelper.translate('lesson').toTitleCase(),
                          count: s.lessonCount,
                          total: s.totalActivities,
                          color: _lessonBlue,
                        ),
                        const SizedBox(height: 9),
                        _buildActivityBarRow(
                          context,
                          icon: Remix.question_answer_line,
                          label: AppHelper.translate('quizzes').toTitleCase(),
                          count: s.quizCount,
                          total: s.totalActivities,
                          color: _quizAmber,
                        ),
                        const SizedBox(height: 9),
                        _buildActivityBarRow(
                          context,
                          icon: Remix.task_line,
                          label: AppHelper.translate('tasks').toTitleCase(),
                          count: s.taskCount,
                          total: s.totalActivities,
                          color: _taskTeal,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 10),

            // ── 2. Proportional 4-Stat Soft Colorful Cards (2x2 Mobile, 4-Col Desktop) ──
            LayoutBuilder(
              builder: (context, constraints) {
                final bool isCompact = constraints.maxWidth < 600;
                final cards = [
                  _buildSoftStatCard(
                    context,
                    label: AppHelper.translate('students').toTitleCase(),
                    count: s.studentCount,
                    isLoading: s.isLoading,
                    icon: Remix.user_smile_line,
                    color: _softIndigo,
                    onTap: widget.onTapStudents,
                  ),
                  _buildSoftStatCard(
                    context,
                    label: AppHelper.translate('teachers').toTitleCase(),
                    count: s.teacherCount,
                    isLoading: s.isLoading,
                    icon: Remix.user_star_line,
                    color: _completionEmerald,
                    onTap: widget.onTapTeachers,
                  ),
                  _buildSoftStatCard(
                    context,
                    label: AppHelper.translate('subject').toTitleCase(),
                    count: s.subjectCount,
                    isLoading: s.isLoading,
                    icon: Remix.book_open_line,
                    color: _quizAmber,
                    onTap: widget.onTapSubjects,
                  ),
                  _buildSoftStatCard(
                    context,
                    label: AppHelper.translate('modules').toTitleCase(),
                    count: s.materialCount,
                    isLoading: s.isLoading,
                    icon: Remix.folder_open_line,
                    color: _softViolet,
                    onTap: widget.onTapMaterials,
                  ),
                ];

                if (isCompact) {
                  return Column(
                    children: [
                      Row(
                        children: [
                          Expanded(child: cards[0]),
                          const SizedBox(width: 8),
                          Expanded(child: cards[1]),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(child: cards[2]),
                          const SizedBox(width: 8),
                          Expanded(child: cards[3]),
                        ],
                      ),
                    ],
                  );
                }

                return Row(
                  children: [
                    Expanded(child: cards[0]),
                    const SizedBox(width: 9),
                    Expanded(child: cards[1]),
                    const SizedBox(width: 9),
                    Expanded(child: cards[2]),
                    const SizedBox(width: 9),
                    Expanded(child: cards[3]),
                  ],
                );
              },
            ),
          ],
        );
      },
    );
  }

  Widget _buildActivityBarRow(
    BuildContext context, {
    required IconData icon,
    required String label,
    required int count,
    required int total,
    required Color color,
  }) {
    final bool isDark = AppTheme.isDark(context);
    final Color textMain = AppTheme.textMain(context);
    final Color textSub = AppTheme.textSub(context);
    final double ratio = total > 0 ? (count / total).clamp(0.0, 1.0) : 0.0;
    final int sharePct = (ratio * 100).round();

    return Row(
      children: [
        Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            color: color.withOpacity(isDark ? 0.20 : 0.12),
            borderRadius: BorderRadius.circular(7),
          ),
          child: Icon(icon, size: 13.5, color: color),
        ),
        const SizedBox(width: 9),
        SizedBox(
          width: 74,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
              color: textMain,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 6,
              backgroundColor: color.withOpacity(isDark ? 0.14 : 0.12),
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 56,
          child: Text(
            '$count ($sharePct%)',
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: textSub,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSoftStatCard(
    BuildContext context, {
    required String label,
    required int count,
    required bool isLoading,
    required IconData icon,
    required Color color,
    VoidCallback? onTap,
  }) {
    final bool isDark = AppTheme.isDark(context);
    final Color cardBg = AppTheme.cardBg(context);
    final Color textMain = AppTheme.textMain(context);
    final Color textSub = AppTheme.textSub(context);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          constraints: const BoxConstraints(minHeight: 82),
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppTheme.borderColor(context), width: 0.85),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: textSub,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: color.withOpacity(isDark ? 0.22 : 0.12),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Icon(icon, size: 15, color: color),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              isLoading
                  ? Container(
                      width: 28,
                      height: 18,
                      decoration: BoxDecoration(
                        color: color.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(5),
                      ),
                    )
                  : Text(
                      '$count',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: textMain,
                        letterSpacing: -0.3,
                        height: 1.1,
                      ),
                    ),
            ],
          ),
        ),
      ),
    );
  }
}
