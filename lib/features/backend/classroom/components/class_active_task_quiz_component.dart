import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/activity/quiz_result_model.dart';
import 'package:skulhub/models/activity/task_submission_model.dart';
import 'package:skulhub/models/curriculum/study_program.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/helpers/enum_helper.dart';
import 'package:skulhub/utils/services/app_service.dart';
import 'package:skulhub/utils/services/firebase_service.dart';
import 'package:skulhub/utils/services/user_service.dart';

// =============================================================================
// DATA MODELS (LOCAL VIEW MODELS)
// =============================================================================

class ActivityMainData {
  final Activity activity;
  final DateTime dueDate;
  final ActivityDueStatus dueStatus;
  final String programName;
  final String studyProgramId;
  final String teacherId;
  final String subjectId;

  ActivityMainData({
    required this.activity,
    required this.dueDate,
    required this.dueStatus,
    required this.programName,
    required this.studyProgramId,
    required this.teacherId,
    required this.subjectId,
  });
}

class ActivitySecondaryDetails {
  final String subjectName;
  final String teacherName;
  final String? teacherAvatarUrl;
  final int submittedCount;
  final int totalStudents;

  final bool isSubmitted;
  final bool isGraded;
  final double? obtainedScore;
  final double maxScore;
  final bool? isPassed;

  final int questionCount;
  final String durationString;
  final bool isGroupTask;
  final int attemptCount;

  ActivitySecondaryDetails({
    this.subjectName = '...',
    this.teacherName = '...',
    this.teacherAvatarUrl,
    this.submittedCount = 0,
    this.totalStudents = 0,
    this.isSubmitted = false,
    this.isGraded = false,
    this.obtainedScore,
    this.maxScore = 100.0,
    this.isPassed,
    this.questionCount = 0,
    this.durationString = '',
    this.isGroupTask = false,
    this.attemptCount = 0,
  });

  ActivitySecondaryDetails copyWith({
    String? subjectName,
    String? teacherName,
    String? teacherAvatarUrl,
    int? submittedCount,
    int? totalStudents,
    bool? isSubmitted,
    bool? isGraded,
    double? obtainedScore,
    double? maxScore,
    bool? isPassed,
    int? questionCount,
    String? durationString,
    bool? isGroupTask,
    int? attemptCount,
  }) {
    return ActivitySecondaryDetails(
      subjectName: subjectName ?? this.subjectName,
      teacherName: teacherName ?? this.teacherName,
      teacherAvatarUrl: teacherAvatarUrl ?? this.teacherAvatarUrl,
      submittedCount: submittedCount ?? this.submittedCount,
      totalStudents: totalStudents ?? this.totalStudents,
      isSubmitted: isSubmitted ?? this.isSubmitted,
      isGraded: isGraded ?? this.isGraded,
      obtainedScore: obtainedScore ?? this.obtainedScore,
      maxScore: maxScore ?? this.maxScore,
      isPassed: isPassed ?? this.isPassed,
      questionCount: questionCount ?? this.questionCount,
      durationString: durationString ?? this.durationString,
      isGroupTask: isGroupTask ?? this.isGroupTask,
      attemptCount: attemptCount ?? this.attemptCount,
    );
  }
}

enum ActivityDueStatus { passed, nearDue, dueToday, upcoming }

// =============================================================================
// CONTROLLER (PRESERVING EXACT PROJECT SERVICES & MODELS)
// =============================================================================

class ClassActiveTaskQuizController extends GetxController {
  final String classroomId;
  final UserModel? user;

  ClassActiveTaskQuizController(this.classroomId, this.user);

  final dbRefs = Get.find<FirestoreReferences>();
  final isInitialLoading = true.obs;

  // Filter: 'all' | 'pending' | 'quiz' | 'task'
  final RxString activeFilter = 'all'.obs;

  final RxList<ActivityMainData> quizList = <ActivityMainData>[].obs;
  final RxList<ActivityMainData> taskList = <ActivityMainData>[].obs;
  final RxMap<String, ActivitySecondaryDetails> detailsCache = <String, ActivitySecondaryDetails>{}.obs;

  int? _totalStudentsInClass;
  final InstitutionSettingController _settingController = Get.find<InstitutionSettingController>();
  Duration _timeOffset = Duration.zero;

  int get _schoolGmtOffset => _settingController.schoolSetting.value?.gmtOffset ?? 7;
  DateTime get _trueNowUtc => DateTime.now().toUtc().add(_timeOffset);

  bool get isStudentView {
    final role = user?.role ?? 'student';
    return role == 'student' || role == 'parent';
  }

  DateTime get trueSchoolTime {
    final utc = _trueNowUtc;
    final shifted = utc.add(Duration(hours: _schoolGmtOffset));
    return DateTime(
      shifted.year,
      shifted.month,
      shifted.day,
      shifted.hour,
      shifted.minute,
      shifted.second,
    );
  }

  DateTime _convertTimestampToSchoolTime(Timestamp ts) {
    final utc = ts.toDate().toUtc();
    final shifted = utc.add(Duration(hours: _schoolGmtOffset));
    return DateTime(
      shifted.year,
      shifted.month,
      shifted.day,
      shifted.hour,
      shifted.minute,
      shifted.second,
    );
  }

  List<ActivityMainData> get allActivitiesSorted {
    final combined = [...quizList, ...taskList];
    combined.sort((a, b) => a.dueDate.compareTo(b.dueDate));
    return combined;
  }

  int get pendingCount {
    if (!isStudentView) return 0;
    return allActivitiesSorted.where((item) {
      final d = detailsCache[item.activity.id];
      return d != null && !d.isSubmitted;
    }).length;
  }

  List<ActivityMainData> get filteredItems {
    final filter = activeFilter.value;
    if (filter == 'quiz') return quizList;
    if (filter == 'task') return taskList;
    if (filter == 'pending' && isStudentView) {
      return allActivitiesSorted.where((item) {
        final d = detailsCache[item.activity.id];
        return d == null || !d.isSubmitted;
      }).toList();
    }
    return allActivitiesSorted;
  }

  @override
  void onInit() {
    super.onInit();
    fetchData();
  }

  Future<void> _syncTimeOffset() async {
    try {
      final internetTimeUtc = await AppService.getInternetTime(returnUtc: true);
      if (internetTimeUtc != null) {
        _timeOffset = internetTimeUtc.difference(DateTime.now().toUtc());
      }
    } catch (e) {
      debugPrint("Gagal sync waktu internet: $e");
    }
  }

  Future<void> fetchData() async {
    isInitialLoading.value = true;
    try {
      if (user == null) {
        isInitialLoading.value = false;
        return;
      }
      await _syncTimeOffset();

      final String currentUserId = user?.id ?? '';
      final String userRole = user?.role ?? 'student';

      final snapshot = await dbRefs.activityRef.where('assignedClassIds', arrayContains: classroomId).where('type', whereIn: ['quiz', 'task']).get();
      final List<Activity> allActivities = snapshot.docs.map((doc) => Activity.fromFirebase(doc)).toList();

      final now = trueSchoolTime;
      final today = DateTime(now.year, now.month, now.day);
      final List<Activity> relevantActivities = [];
      final Set<String> studyProgramIds = {};

      for (var activity in allActivities) {
        final scheduleMap = activity.classSchedules?[classroomId];
        if (scheduleMap == null) continue;

        final dueDateTimestamp = scheduleMap['endTime'];
        if (dueDateTimestamp is! Timestamp) continue;

        final dueDate = _convertTimestampToSchoolTime(dueDateTimestamp);
        final dueDateTime = DateTime(dueDate.year, dueDate.month, dueDate.day);

        if (dueDateTime.isBefore(today.subtract(const Duration(days: 14)))) {
          continue;
        }

        relevantActivities.add(activity);
        studyProgramIds.add(activity.studyProgramId);
      }

      if (relevantActivities.isEmpty) {
        quizList.clear();
        taskList.clear();
        isInitialLoading.value = false;
        return;
      }

      final studyPrograms = await FirebaseService.getItemsByListId<StudyProgram>(
        collectionRef: dbRefs.studyProgramRef,
        listIds: studyProgramIds.toList(),
        fromFirestore: StudyProgram.fromFirestore,
      );
      final studyProgramMap = {for (var sp in studyPrograms) sp.id: sp};

      final List<ActivityMainData> tempQuizzes = [];
      final List<ActivityMainData> tempTasks = [];

      for (var activity in relevantActivities) {
        final program = studyProgramMap[activity.studyProgramId];
        if (program == null) continue;
        if (userRole == 'teacher' && program.userId != currentUserId) continue;

        final scheduleMap = activity.classSchedules?[classroomId];
        final dueDate = _convertTimestampToSchoolTime(
          scheduleMap?['endTime'] as Timestamp,
        );
        final dueDateTime = DateTime(dueDate.year, dueDate.month, dueDate.day);

        ActivityDueStatus status;
        if (dueDateTime.isAtSameMomentAs(today)) {
          status = ActivityDueStatus.dueToday;
        } else if (dueDateTime.difference(today).inDays <= 2 && dueDateTime.isAfter(today)) {
          status = ActivityDueStatus.nearDue;
        } else if (dueDateTime.isBefore(today) || dueDate.isBefore(now)) {
          status = ActivityDueStatus.passed;
        } else {
          status = ActivityDueStatus.upcoming;
        }

        final data = ActivityMainData(
          activity: activity,
          dueDate: dueDate,
          dueStatus: status,
          programName: program.name,
          studyProgramId: program.id,
          subjectId: program.subjectId,
          teacherId: program.userId,
        );

        int qCount = 0;
        String durStr = "";
        bool groupTask = false;

        if (activity.type == ActivityType.quiz) {
          tempQuizzes.add(data);
          if (activity.quizQuestions != null) {
            qCount = activity.quizQuestions!.length;
          }
          final durationVal = activity.quizDuration;
          if (durationVal is int && durationVal > 0) {
            durStr = "$durationVal ${AppHelper.translate('mins')}";
          } else {
            durStr = "-";
          }
        } else {
          tempTasks.add(data);
          if ((activity.taskIsGroupTask?[classroomId] ?? false) == true) {
            groupTask = true;
          }
        }

        detailsCache[activity.id] = ActivitySecondaryDetails(
          questionCount: qCount,
          durationString: durStr,
          isGroupTask: groupTask,
        );
      }

      tempQuizzes.sort((a, b) => a.dueDate.compareTo(b.dueDate));
      tempTasks.sort((a, b) => a.dueDate.compareTo(b.dueDate));

      quizList.value = tempQuizzes;
      taskList.value = tempTasks;
      isInitialLoading.value = false;

      final allItems = [...tempQuizzes, ...tempTasks];
      if (allItems.isEmpty) return;

      final Set<String> subjectIds = allItems.map((e) => e.subjectId).toSet();
      final Set<String> teacherIds = allItems.map((e) => e.teacherId).toSet();

      final bool needClassSize = !isStudentView && _totalStudentsInClass == null;

      final results = await Future.wait([
        FirebaseService.getItemsByListId<SubjectModel>(
          collectionRef: dbRefs.subjectRef,
          listIds: subjectIds.toList(),
          fromFirestore: SubjectModel.fromFirestore,
        ),
        FirebaseService.getItemsByListId<UserModel>(
          collectionRef: dbRefs.userRef,
          listIds: teacherIds.toList(),
          fromFirestore: UserModel.fromFirestore,
        ),
        if (needClassSize) UserService.getStudentByClass(classroomId),
      ]);

      final subjectMap = {
        for (var s in (results[0] as List<SubjectModel>)) s.id: s.name,
      };
      final teacherMap = {
        for (var t in (results[1] as List<UserModel>)) t.id: t,
      };
      if (needClassSize && results.length > 2) {
        _totalStudentsInClass = (results[2] as List).length;
      }

      for (var item in allItems) {
        final teacherUser = teacherMap[item.teacherId];
        final currentDetails = detailsCache[item.activity.id]!;
        detailsCache[item.activity.id] = currentDetails.copyWith(
          subjectName: subjectMap[item.subjectId] ?? AppHelper.translate('subject'),
          teacherName: teacherUser?.name ?? AppHelper.translate('teacher'),
          teacherAvatarUrl: teacherUser?.image,
        );
      }

      await Future.wait(
        allItems.map(
          (item) => _loadStatsForItem(item.activity, currentUserId, userRole),
        ),
      );
      detailsCache.refresh();
    } catch (e) {
      debugPrint("Error fetching class activities: $e");
      isInitialLoading.value = false;
    }
  }

  Future<void> _loadStatsForItem(
    Activity activity,
    String userId,
    String userRole,
  ) async {
    if (isStudentView) {
      final result = await _checkStudentStatus(activity, userId);
      if (detailsCache.containsKey(activity.id)) {
        final currentDetails = detailsCache[activity.id]!;
        detailsCache[activity.id] = currentDetails.copyWith(
          isSubmitted: result['isSubmitted'],
          isGraded: result['isGraded'],
          obtainedScore: result['score'],
          maxScore: result['maxScore'],
          isPassed: result['isPassed'],
          attemptCount: result['attempts'],
        );
      }
    } else {
      final submittedCount = await _fetchSubmissionCount(
        activity.type,
        activity.id,
        classroomId,
      );
      if (detailsCache.containsKey(activity.id)) {
        final currentDetails = detailsCache[activity.id]!;
        detailsCache[activity.id] = currentDetails.copyWith(
          submittedCount: submittedCount,
          totalStudents: _totalStudentsInClass ?? 0,
        );
      }
    }
  }

  Future<Map<String, dynamic>> _checkStudentStatus(
    Activity activity,
    String studentId,
  ) async {
    try {
      if (activity.type == ActivityType.quiz) {
        final qSnap = await dbRefs.quizResultRef.where('activityId', isEqualTo: activity.id).where('userId', isEqualTo: studentId).get();
        if (qSnap.docs.isNotEmpty) {
          double highestScore = 0.0;
          double maxScore = 100.0;
          int attempts = activity.quizNumberOfAttempt ?? 1;
          bool? finalPassedStatus;

          for (var doc in qSnap.docs) {
            final result = QuizResultModel.fromFirestore(doc);
            final double currentScore = result.markPercentage ?? result.totalMark ?? 0.0;
            if (currentScore >= highestScore) {
              highestScore = currentScore;
              if (result.passingStatus == QuizResultPassingStatus.passed) {
                finalPassedStatus = true;
              } else if (result.passingStatus == QuizResultPassingStatus.failed) {
                finalPassedStatus = false;
              }
            }
          }
          if (highestScore > maxScore) maxScore = 100.0;
          return {
            'isSubmitted': true,
            'isGraded': true,
            'score': highestScore,
            'maxScore': maxScore,
            'isPassed': finalPassedStatus,
            'attempts': attempts,
          };
        }
      } else {
        final results = await Future.wait([
          dbRefs.taskSubmissionsRef.where('activityId', isEqualTo: activity.id).where('submittedBy', isEqualTo: studentId).limit(1).get(),
          dbRefs.taskSubmissionsRef.where('activityId', isEqualTo: activity.id).where('studentIds', arrayContains: studentId).limit(1).get(),
        ]);

        final tSnap = results[0] as QuerySnapshot;
        final groupSnap = results[1] as QuerySnapshot;

        DocumentSnapshot? submissionDoc;
        if (tSnap.docs.isNotEmpty) {
          submissionDoc = tSnap.docs.first;
        } else if (groupSnap.docs.isNotEmpty) {
          submissionDoc = groupSnap.docs.first;
        }

        if (submissionDoc != null) {
          final task = TaskSubmission.fromFirestore(submissionDoc);
          bool? taskPassed;
          if (task.grade != null) {
            int kkm = 70;
            try {
              if ((activity as dynamic).taskPassingGrade != null) {
                kkm = (activity as dynamic).taskPassingGrade;
              }
            } catch (_) {}
            taskPassed = task.grade! >= kkm;
          }
          return {
            'isSubmitted': true,
            'isGraded': task.grade != null,
            'score': task.grade?.toDouble(),
            'maxScore': 100.0,
            'isPassed': taskPassed,
            'attempts': activity.quizNumberOfAttempt,
          };
        }
      }
    } catch (e) {
      debugPrint("Error checking student status: $e");
    }
    return {
      'isSubmitted': false,
      'isGraded': false,
      'score': null,
      'maxScore': 100.0,
      'isPassed': null,
      'attempts': activity.quizNumberOfAttempt,
    };
  }

  Future<int> _fetchSubmissionCount(
    ActivityType type,
    String activityId,
    String classroomId,
  ) async {
    try {
      if (type == ActivityType.quiz) {
        final s = await dbRefs.quizResultRef.where('activityId', isEqualTo: activityId).where('classroomId', isEqualTo: classroomId).get();
        return s.docs.map((d) => d['userId']).toSet().length;
      } else {
        final s = await dbRefs.taskSubmissionsRef.where('activityId', isEqualTo: activityId).where('classroomId', isEqualTo: classroomId).get();
        return s.docs.length;
      }
    } catch (e) {
      return 0;
    }
  }
}

// =============================================================================
// UI COMPONENT (MODERN MINIMALIST & ULTRA-SOFT BORDERS)
// =============================================================================

class ClassActiveTaskQuizComponent extends StatefulWidget {
  final String classroomId;
  final UserModel? user;

  const ClassActiveTaskQuizComponent({
    super.key,
    required this.classroomId,
    this.user,
  });

  @override
  State<ClassActiveTaskQuizComponent> createState() => _ClassActiveTaskQuizComponentState();
}

class _ClassActiveTaskQuizComponentState extends State<ClassActiveTaskQuizComponent> {
  late final ClassActiveTaskQuizController controller;

  final Color _quizAccent = const Color(0xFF6366F1);
  final Color _taskAccent = const Color(0xFF0EA5E9);

  String get _tag => 'active_task_${widget.classroomId}_${widget.user?.id ?? "anon"}';

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _subtleBorder => _isDark ? Colors.white.withOpacity(0.06) : Theme.of(context).dividerColor.withOpacity(0.06);
  Color get _textMain => Theme.of(context).colorScheme.onSurface;
  Color get _textSub => Theme.of(context).hintColor;

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      ClassActiveTaskQuizController(widget.classroomId, widget.user),
      tag: _tag,
    );
  }

  @override
  void dispose() {
    if (Get.isRegistered<ClassActiveTaskQuizController>(tag: _tag)) {
      Get.delete<ClassActiveTaskQuizController>(tag: _tag);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      if (controller.isInitialLoading.value) {
        return Container(
          height: 140,
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _subtleBorder),
          ),
          child: const Center(child: LoadingAnimationWidget()),
        );
      }

      final hasQuizzes = controller.quizList.isNotEmpty;
      final hasTasks = controller.taskList.isNotEmpty;

      if (!hasQuizzes && !hasTasks) return _buildGlobalEmptyState();

      final items = controller.filteredItems;
      final totalCount = controller.quizList.length + controller.taskList.length;
      final pending = controller.pendingCount;

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── 1. Clean Minimalist Section Header ────────────────────────────
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        AppHelper.translate('active_quizzes_tasks').toTitleCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: _textMain,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Theme.of(context).dividerColor.withOpacity(0.05),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '$totalCount',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: _textSub,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (controller.isStudentView && pending > 0)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF59E0B).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    '$pending ${AppHelper.translate('pending').toTitleCase()}',
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFFD97706),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),

          // ── 2. Soft Filter Pills ──────────────────────────────────────────
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: [
                _buildMinimalFilterTab(
                  id: 'all',
                  label: AppHelper.translate('all').toTitleCase(),
                  count: totalCount,
                ),
                if (controller.isStudentView) ...[
                  const SizedBox(width: 6),
                  _buildMinimalFilterTab(
                    id: 'pending',
                    label: AppHelper.translate('pending').toTitleCase(),
                    count: pending,
                  ),
                ],
                const SizedBox(width: 6),
                _buildMinimalFilterTab(
                  id: 'quiz',
                  label: AppHelper.translate('quizzes').toTitleCase(),
                  count: controller.quizList.length,
                ),
                const SizedBox(width: 6),
                _buildMinimalFilterTab(
                  id: 'task',
                  label: AppHelper.translate('tasks').toTitleCase(),
                  count: controller.taskList.length,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // ── 3. Horizontal Activity Cards ──────────────────────────────────
          if (items.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 16),
              decoration: BoxDecoration(
                color: _cardBg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _subtleBorder),
              ),
              child: Center(
                child: Text(
                  AppHelper.translate('no_active_activities'),
                  style: TextStyle(fontSize: 12, color: _textSub),
                ),
              ),
            )
          else
            SizedBox(
              height: 158,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(vertical: 2),
                itemCount: items.length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (_, i) {
                  final item = items[i];
                  return _buildMinimalistActivityCard(
                    item,
                    isQuiz: item.activity.type == ActivityType.quiz,
                  );
                },
              ),
            ),
        ],
      );
    });
  }

  Widget _buildMinimalFilterTab({
    required String id,
    required String label,
    required int count,
  }) {
    final theme = Theme.of(context);
    final isSelected = controller.activeFilter.value == id;
    final activeColor = theme.primaryColor;

    return InkWell(
      onTap: () => controller.activeFilter.value = id,
      borderRadius: BorderRadius.circular(9),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5.5),
        decoration: BoxDecoration(
          color: isSelected ? activeColor.withOpacity(0.1) : _cardBg,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color: isSelected ? activeColor.withOpacity(0.28) : _subtleBorder,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                color: isSelected ? activeColor : _textSub,
              ),
            ),
            const SizedBox(width: 5),
            Text(
              '$count',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: isSelected ? activeColor.withOpacity(0.85) : _textSub.withOpacity(0.75),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMinimalistActivityCard(
    ActivityMainData mainData, {
    required bool isQuiz,
  }) {
    final activity = mainData.activity;
    final accentColor = isQuiz ? _quizAccent : _taskAccent;
    final double cardWidth = ResponsiveBuilder.isMobile(context) ? 258.0 : 276.0;

    return Obx(() {
      final details = controller.detailsCache[activity.id];
      if (details == null) return const SizedBox.shrink();

      final bool isMissedByStudent = controller.isStudentView && !details.isSubmitted && mainData.dueStatus == ActivityDueStatus.passed;

      final String metaSpec = isQuiz ? '${details.questionCount} ${AppHelper.translate('questions').toTitleCase()} • ${details.durationString}' : (details.isGroupTask ? AppHelper.translate('group').toTitleCase() : AppHelper.translate('individual').toTitleCase());

      return Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => context.push(
            '${AppUrl.classroom}/${widget.classroomId}/study-program/${activity.studyProgramId}?activity=${activity.id}',
          ),
          borderRadius: BorderRadius.circular(14),
          child: Container(
            width: cardWidth,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: _cardBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: _subtleBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. Top Row: Dot + Subject Name + Clean Type Tag
                Row(
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: accentColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        details.subjectName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: _textSub,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      isQuiz ? AppHelper.translate('quiz').toTitleCase() : AppHelper.translate('task').toTitleCase(),
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: accentColor,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),

                // 2. Title
                Text(
                  activity.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                    color: _textMain,
                  ),
                ),
                const SizedBox(height: 5),

                // 3. Single Unified Metadata Line
                Row(
                  children: [
                    Flexible(
                      child: _buildDeadlineInfo(mainData, details.isSubmitted),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      child: Text(
                        '•',
                        style: TextStyle(fontSize: 10, color: _textSub),
                      ),
                    ),
                    Text(
                      metaSpec,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w500,
                        color: _textSub,
                      ),
                    ),
                  ],
                ),

                const Spacer(),
                Divider(height: 14, color: _subtleBorder),

                // 4. Footer: Teacher & Student Action / Submission Ratio
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          ImageWidget(
                            width: 20,
                            height: 20,
                            borderRadius: 10,
                            imageUrl: details.teacherAvatarUrl,
                            initial: AppHelper.getInitials(details.teacherName),
                            bgColor: AppHelper.getBgImageColor(
                              mainData.teacherId,
                            ),
                            initialFontSize: 8.5,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              details.teacherName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                color: _textSub,
                                fontWeight: FontWeight.w400,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (controller.isStudentView)
                      _buildStudentAction(
                        details,
                        isQuiz,
                        accentColor,
                        isMissedByStudent,
                      )
                    else
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: accentColor.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Remix.user_follow_line,
                              size: 11,
                              color: accentColor,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '${details.submittedCount}/${details.totalStudents}',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: accentColor,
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
        ),
      );
    });
  }

  Widget _buildDeadlineInfo(ActivityMainData mainData, bool isSubmitted) {
    final now = controller.trueSchoolTime;
    final diff = mainData.dueDate.difference(now);

    final bool isUrgent = !isSubmitted && (mainData.dueStatus == ActivityDueStatus.dueToday || (diff.inHours < 24 && !diff.isNegative));
    Color color = isUrgent ? const Color(0xFFD97706) : _textSub;

    String dateText;
    if (mainData.dueStatus == ActivityDueStatus.passed) {
      dateText = DateFormat('d MMM, HH:mm').format(mainData.dueDate);
      if (!isSubmitted && controller.isStudentView) {
        color = const Color(0xFFE11D48);
      }
    } else if (isUrgent) {
      if (diff.isNegative) {
        final hoursAgo = diff.inHours.abs();
        dateText = AppHelper.translate(
          'ended_hours_ago',
          args: [hoursAgo.toString()],
        );
      } else {
        dateText = AppHelper.translate(
          'hours_left',
          args: [diff.inHours.toString()],
        );
      }
    } else {
      dateText = DateFormat('d MMM, HH:mm').format(mainData.dueDate);
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          isUrgent ? EvaIcons.alertCircleOutline : EvaIcons.calendarOutline,
          size: 11,
          color: color,
        ),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            dateText,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10.5,
              color: color,
              fontWeight: isUrgent ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStudentAction(
    ActivitySecondaryDetails details,
    bool isQuiz,
    Color accentColor,
    bool isMissed,
  ) {
    if (details.isGraded && details.obtainedScore != null) {
      final double score = details.obtainedScore!;
      final double max = details.maxScore > 0 ? details.maxScore : 100.0;

      final bool isSuccess = details.isPassed ?? ((score / max * 100) >= 70);
      final Color statusColor = isSuccess ? const Color(0xFF10B981) : const Color(0xFFE11D48);

      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: statusColor.withOpacity(0.08),
          borderRadius: BorderRadius.circular(6),
        ),
        child: RichText(
          text: TextSpan(
            style: TextStyle(fontFamily: 'PlusJakartaSans', color: statusColor),
            children: [
              TextSpan(
                text: score % 1 == 0 ? score.toInt().toString() : score.toStringAsFixed(1),
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 11.5,
                ),
              ),
              TextSpan(
                text: '/${max.toInt()}',
                style: TextStyle(
                  fontSize: 9.5,
                  color: statusColor.withOpacity(0.75),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (details.isSubmitted) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: BoxDecoration(
          color: const Color(0xFFF59E0B).withOpacity(0.1),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              EvaIcons.clockOutline,
              size: 11,
              color: Color(0xFFD97706),
            ),
            const SizedBox(width: 4),
            Text(
              AppHelper.translate('waiting_for_grade'),
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w500,
                color: Color(0xFFD97706),
              ),
            ),
          ],
        ),
      );
    }

    if (isMissed) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: BoxDecoration(
          color: const Color(0xFFE11D48).withOpacity(0.08),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          AppHelper.translate('missing').toTitleCase(),
          style: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: Color(0xFFE11D48),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: accentColor.withOpacity(0.1),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            (isQuiz ? AppHelper.translate('start') : AppHelper.translate('do_it')).toTitleCase(),
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: accentColor,
            ),
          ),
          const SizedBox(width: 2),
          Icon(Remix.arrow_right_s_line, size: 12, color: accentColor),
        ],
      ),
    );
  }

  Widget _buildGlobalEmptyState() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 16),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _subtleBorder),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: const Color(0xFF10B981).withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              EvaIcons.doneAllOutline,
              size: 18,
              color: Color(0xFF10B981),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppHelper.translate('yay_no_pending_work'),
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: _textMain,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  AppHelper.translate('no_active_quiz_or_task'),
                  style: TextStyle(
                    fontSize: 11.5,
                    color: _textSub,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
