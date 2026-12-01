import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';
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

  int get completedCount {
    final all = allActivitiesSorted;
    if (all.isEmpty) return 0;
    if (isStudentView) {
      return all.where((item) {
        final d = detailsCache[item.activity.id];
        return d != null && d.isSubmitted;
      }).length;
    } else {
      return all.where((item) {
        final d = detailsCache[item.activity.id];
        return d != null && d.totalStudents > 0 && d.submittedCount >= d.totalStudents;
      }).length;
    }
  }

  double get overallProgressRatio {
    final all = allActivitiesSorted;
    if (all.isEmpty) return 0.0;
    if (isStudentView) {
      return (completedCount / all.length).clamp(0.0, 1.0);
    } else {
      int totalSubmitted = 0;
      int totalExpected = 0;
      for (final item in all) {
        final d = detailsCache[item.activity.id];
        if (d != null && d.totalStudents > 0) {
          totalSubmitted += d.submittedCount.clamp(0, d.totalStudents);
          totalExpected += d.totalStudents;
        }
      }
      if (totalExpected <= 0) return 0.0;
      return (totalSubmitted / totalExpected).clamp(0.0, 1.0);
    }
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
// UI COMPONENT (CLEAN, MODERN, CALM SLATE & CATCHY MICRO-INTERACTIONS)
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

  // Palet Aksen Modern & Tenang (Selaras dengan ClassroomDetailScreen & ClassOrganizationComponent)
  static const Color _quizAccent = Color(0xFF6366F1); // Soft Indigo
  static const Color _taskAccent = Color(0xFF0EA5E9); // Clean Sky
  static const Color _emeraldAccent = Color(0xFF10B981); // Calm Emerald
  static const Color _amberAccent = Color(0xFFD97706); // Warm Amber
  static const Color _roseAccent = Color(0xFFE11D48); // Soft Rose

  String get _tag => 'active_task_${widget.classroomId}_${widget.user?.id ?? "anon"}';

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _surfaceSubtle => _isDark ? Colors.white.withOpacity(0.035) : const Color(0xFFF8FAFC);
  Color get _borderHairline => _isDark ? Colors.white.withOpacity(0.07) : const Color(0xFFE2E8F0).withOpacity(0.9);
  Color get _textMain => Theme.of(context).colorScheme.onSurface;
  Color get _textSub => Theme.of(context).colorScheme.onSurface.withOpacity(0.56);
  Color get _textMuted => Theme.of(context).colorScheme.onSurface.withOpacity(0.40);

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
    final bool isMobile = ResponsiveBuilder.isMobile(context);

    return Obx(() {
      if (controller.isInitialLoading.value) {
        return Container(
          height: 164,
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _borderHairline),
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
      final completed = controller.completedCount;
      final progressRatio = controller.overallProgressRatio;

      return Container(
        width: double.infinity,
        padding: EdgeInsets.all(isMobile ? 14 : 18),
        decoration: BoxDecoration(
          color: _cardBg,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: _borderHairline),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── 1. Clean Section Header & Overall Completion Strip ───────────
            _buildSectionHeader(
              isMobile: isMobile,
              totalCount: totalCount,
              pendingCount: pending,
              completedCount: completed,
              progressRatio: progressRatio,
            ),
            const SizedBox(height: 12),

            // ── 2. Segmented Filter Bar & Summary Progress Bar ───────────────
            _buildFilterAndProgressRow(
              isMobile: isMobile,
              totalCount: totalCount,
              pendingCount: pending,
              progressRatio: progressRatio,
            ),
            const SizedBox(height: 14),

            // ── 3. Horizontal Activity Cards ─────────────────────────────────
            if (items.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 26, horizontal: 16),
                decoration: BoxDecoration(
                  color: _surfaceSubtle,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: _borderHairline),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Remix.checkbox_circle_line,
                      size: 22,
                      color: _emeraldAccent.withOpacity(0.85),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      AppHelper.translate('no_active_activities'),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: _textSub,
                      ),
                    ),
                  ],
                ),
              )
            else
              SizedBox(
                height: 186,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 12),
                  itemBuilder: (_, i) {
                    final item = items[i];
                    return _buildModernActivityCard(
                      item,
                      isQuiz: item.activity.type == ActivityType.quiz,
                      isMobile: isMobile,
                    );
                  },
                ),
              ),
          ],
        ),
      );
    });
  }

  // ===========================================================================
  // 1. HEADER & PROGRESS SUMMARY
  // ===========================================================================
  Widget _buildSectionHeader({
    required bool isMobile,
    required int totalCount,
    required int pendingCount,
    required int completedCount,
    required double progressRatio,
  }) {
    final int pct = (progressRatio * 100).round();
    final Color progressColor = pct >= 80 ? _emeraldAccent : (pct >= 45 ? _taskAccent : _quizAccent);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // Subtle Icon Container dengan Micro-Dot
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: _quizAccent.withOpacity(_isDark ? 0.22 : 0.12),
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Icon(
            Remix.calendar_todo_line,
            size: 17,
            color: _quizAccent,
          ),
        ),
        const SizedBox(width: 11),

        // Title & Subtitle
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      AppHelper.translate('active_quizzes_tasks').toTitleCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: isMobile ? 13.5 : 14.5,
                        fontWeight: FontWeight.w600,
                        color: _textMain,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ),
                  const SizedBox(width: 7),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: _surfaceSubtle,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: _borderHairline),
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
              const SizedBox(height: 2),
              Text(
                controller.isStudentView ? '$completedCount/$totalCount ${AppHelper.translate('completed').toLowerCase()}' : '${controller.quizList.length} ${AppHelper.translate('quizzes').toLowerCase()} • ${controller.taskList.length} ${AppHelper.translate('tasks').toLowerCase()}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w400,
                  color: _textSub,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),

        // Status / Overall Completion Pill
        if (controller.isStudentView && pendingCount > 0)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4.5),
            decoration: BoxDecoration(
              color: _amberAccent.withOpacity(0.08),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: _amberAccent.withOpacity(0.22)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 5,
                  height: 5,
                  decoration: const BoxDecoration(
                    color: _amberAccent,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 5),
                Text(
                  '$pendingCount ${AppHelper.translate('pending').toTitleCase()}',
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: _amberAccent,
                  ),
                ),
              ],
            ),
          )
        else
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4.5),
            decoration: BoxDecoration(
              color: progressColor.withOpacity(0.08),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: progressColor.withOpacity(0.20)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  pct >= 100 ? Remix.checkbox_circle_fill : Remix.pie_chart_2_line,
                  size: 12,
                  color: progressColor,
                ),
                const SizedBox(width: 5),
                Text(
                  '$pct%',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: progressColor,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  // ===========================================================================
  // 2. FILTER PILLS & OVERALL COMPLETION BAR
  // ===========================================================================
  Widget _buildFilterAndProgressRow({
    required bool isMobile,
    required int totalCount,
    required int pendingCount,
    required double progressRatio,
  }) {
    final filterStrip = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Container(
        padding: const EdgeInsets.all(3.5),
        decoration: BoxDecoration(
          color: _surfaceSubtle,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: _borderHairline),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildSegmentedFilterTab(
              id: 'all',
              label: AppHelper.translate('all').toTitleCase(),
              count: totalCount,
            ),
            if (controller.isStudentView) ...[
              const SizedBox(width: 4),
              _buildSegmentedFilterTab(
                id: 'pending',
                label: AppHelper.translate('pending').toTitleCase(),
                count: pendingCount,
                dotColor: pendingCount > 0 ? _amberAccent : null,
              ),
            ],
            const SizedBox(width: 4),
            _buildSegmentedFilterTab(
              id: 'quiz',
              label: AppHelper.translate('quizzes').toTitleCase(),
              count: controller.quizList.length,
              dotColor: _quizAccent,
            ),
            const SizedBox(width: 4),
            _buildSegmentedFilterTab(
              id: 'task',
              label: AppHelper.translate('tasks').toTitleCase(),
              count: controller.taskList.length,
              dotColor: _taskAccent,
            ),
          ],
        ),
      ),
    );

    if (isMobile) {
      return filterStrip;
    }

    final int pct = (progressRatio * 100).round();
    return Row(
      children: [
        Expanded(child: filterStrip),
        const SizedBox(width: 14),
        Container(
          width: 190,
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          decoration: BoxDecoration(
            color: _surfaceSubtle,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: _borderHairline),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Text(
                      controller.isStudentView ? AppHelper.translate('your_progress').toTitleCase() : AppHelper.translate('submission_progress').toTitleCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w500,
                        color: _textSub,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '$pct%',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: _textMain,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              _buildCatchyProgressBar(
                ratio: progressRatio,
                primaryColor: _quizAccent,
                secondaryColor: _emeraldAccent,
                height: 4.5,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSegmentedFilterTab({
    required String id,
    required String label,
    required int count,
    Color? dotColor,
  }) {
    final bool isSelected = controller.activeFilter.value == id;

    return InkWell(
      onTap: () => controller.activeFilter.value = id,
      borderRadius: BorderRadius.circular(8),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5.5),
        decoration: BoxDecoration(
          color: isSelected ? _cardBg : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? _borderHairline : Colors.transparent,
          ),
          boxShadow: isSelected && !_isDark
              ? [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.03),
                    blurRadius: 4,
                    offset: const Offset(0, 1),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (dotColor != null) ...[
              Container(
                width: 5,
                height: 5,
                decoration: BoxDecoration(
                  color: dotColor.withOpacity(isSelected ? 1.0 : 0.65),
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 5.5),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                color: isSelected ? _textMain : _textSub,
              ),
            ),
            const SizedBox(width: 5),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(
                color: isSelected ? _surfaceSubtle : _textMain.withOpacity(0.04),
                borderRadius: BorderRadius.circular(5),
              ),
              child: Text(
                '$count',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: isSelected ? _textMain : _textSub,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // 3. ACTIVITY CARD (MODERN, CLEAN, CATCHY WITH PROGRESS STRIP)
  // ===========================================================================
  Widget _buildModernActivityCard(
    ActivityMainData mainData, {
    required bool isQuiz,
    required bool isMobile,
  }) {
    final activity = mainData.activity;
    final Color accentColor = isQuiz ? _quizAccent : _taskAccent;
    final double cardWidth = isMobile ? 274.0 : 292.0;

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
            padding: const EdgeInsets.all(13.5),
            decoration: BoxDecoration(
              color: _cardBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isMissedByStudent ? _roseAccent.withOpacity(0.35) : accentColor.withOpacity(_isDark ? 0.28 : 0.18),
                width: 0.8,
              ),
              gradient: LinearGradient(
                colors: [
                  (isMissedByStudent ? _roseAccent : accentColor).withOpacity(_isDark ? 0.13 : 0.055),
                  Colors.transparent,
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Baris 1: Subject Pill + Type Badge ───────────────────────
                Row(
                  children: [
                    Expanded(
                      child: Row(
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
                          Flexible(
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
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7.5,
                        vertical: 2.5,
                      ),
                      decoration: BoxDecoration(
                        color: accentColor.withOpacity(0.09),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: accentColor.withOpacity(0.18),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isQuiz ? Remix.question_line : Remix.file_list_3_line,
                            size: 10.5,
                            color: accentColor,
                          ),
                          const SizedBox(width: 3.5),
                          Text(
                            isQuiz ? AppHelper.translate('quiz').toTitleCase() : AppHelper.translate('task').toTitleCase(),
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w600,
                              color: accentColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),

                // ── Baris 2: Activity Title ──────────────────────────────────
                Text(
                  activity.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13.5,
                    color: _textMain,
                    letterSpacing: -0.15,
                  ),
                ),
                const SizedBox(height: 5),

                // ── Baris 3: Deadline & Spec Metadata ────────────────────────
                Row(
                  children: [
                    Flexible(
                      child: _buildDeadlineInfo(mainData, details.isSubmitted),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      child: Text(
                        '•',
                        style: TextStyle(fontSize: 10, color: _textMuted),
                      ),
                    ),
                    Flexible(
                      child: Text(
                        metaSpec,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w500,
                          color: _textSub,
                        ),
                      ),
                    ),
                  ],
                ),

                const Spacer(),

                // ── Baris 4: Catchy Visual Progress Strip ────────────────────
                _buildCardProgressStrip(
                  details: details,
                  isQuiz: isQuiz,
                  accentColor: accentColor,
                  isMissed: isMissedByStudent,
                ),
                const SizedBox(height: 10),

                // ── Baris 5: Footer (Guru + Action / Status Pill) ────────────
                Container(
                  padding: const EdgeInsets.only(top: 8),
                  decoration: BoxDecoration(
                    border: Border(
                      top: BorderSide(color: _borderHairline),
                    ),
                  ),
                  child: Row(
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
                                  fontWeight: FontWeight.w500,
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
                        _buildTeacherFooterBadge(details, accentColor),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    });
  }

  // ===========================================================================
  // 4. CARD PROGRESS STRIP & HELPERS
  // ===========================================================================
  Widget _buildCardProgressStrip({
    required ActivitySecondaryDetails details,
    required bool isQuiz,
    required Color accentColor,
    required bool isMissed,
  }) {
    if (!controller.isStudentView) {
      final int total = details.totalStudents;
      final int sub = details.submittedCount.clamp(0, total > 0 ? total : 9999);
      final double ratio = total > 0 ? (sub / total).clamp(0.0, 1.0) : 0.0;
      final int pct = (ratio * 100).round();
      final Color barColor = pct >= 100 ? _emeraldAccent : (pct >= 50 ? accentColor : _amberAccent);

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  '${details.submittedCount}/${details.totalStudents} ${AppHelper.translate('students').toLowerCase()}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w500,
                    color: _textSub,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                '$pct%',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: barColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          _buildCatchyProgressBar(
            ratio: ratio,
            primaryColor: accentColor,
            secondaryColor: barColor,
            height: 4.5,
          ),
        ],
      );
    }

    // Student / Parent View Progress Strip
    if (details.isGraded && details.obtainedScore != null) {
      final double score = details.obtainedScore!;
      final double max = details.maxScore > 0 ? details.maxScore : 100.0;
      final double ratio = (score / max).clamp(0.0, 1.0);
      final bool isSuccess = details.isPassed ?? ((score / max * 100) >= 70);
      final Color scoreColor = isSuccess ? _emeraldAccent : _roseAccent;

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                AppHelper.translate('score').toTitleCase(),
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w500,
                  color: _textSub,
                ),
              ),
              Text(
                '${score % 1 == 0 ? score.toInt() : score.toStringAsFixed(1)}/${max.toInt()}',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: scoreColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          _buildCatchyProgressBar(
            ratio: ratio,
            primaryColor: scoreColor,
            secondaryColor: scoreColor,
            height: 4.5,
          ),
        ],
      );
    }

    if (details.isSubmitted) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  AppHelper.translate('waiting_for_grade'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w500,
                    color: _amberAccent,
                  ),
                ),
              ),
              const Text(
                '100%',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: _emeraldAccent,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          _buildCatchyProgressBar(
            ratio: 1.0,
            primaryColor: _emeraldAccent,
            secondaryColor: _emeraldAccent,
            height: 4.5,
          ),
        ],
      );
    }

    // Belum dikerjakan oleh siswa
    final Color pendingColor = isMissed ? _roseAccent : accentColor;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(
                isMissed ? AppHelper.translate('missing').toTitleCase() : AppHelper.translate('pending').toTitleCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w500,
                  color: isMissed ? _roseAccent : _textSub,
                ),
              ),
            ),
            Text(
              '0%',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: _textMuted,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        _buildCatchyProgressBar(
          ratio: 0.04,
          primaryColor: pendingColor.withOpacity(0.45),
          secondaryColor: pendingColor.withOpacity(0.45),
          height: 4.5,
        ),
      ],
    );
  }

  Widget _buildCatchyProgressBar({
    required double ratio,
    required Color primaryColor,
    required Color secondaryColor,
    double height = 5.0,
  }) {
    final double clamped = ratio.clamp(0.0, 1.0);
    return LayoutBuilder(
      builder: (context, constraints) {
        final double maxW = constraints.maxWidth.isFinite ? constraints.maxWidth : 120.0;
        final double fillW = (maxW * clamped).clamp(0.0, maxW);
        return Container(
          height: height,
          width: maxW,
          decoration: BoxDecoration(
            color: _isDark ? Colors.white.withOpacity(0.07) : const Color(0xFFE2E8F0).withOpacity(0.85),
            borderRadius: BorderRadius.circular(height),
          ),
          alignment: Alignment.centerLeft,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
            width: fillW,
            height: height,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(height),
              gradient: LinearGradient(
                colors: [primaryColor, secondaryColor],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildTeacherFooterBadge(
    ActivitySecondaryDetails details,
    Color accentColor,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7.5, vertical: 3),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: _borderHairline),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Remix.user_follow_line,
            size: 10.5,
            color: accentColor,
          ),
          const SizedBox(width: 4),
          Text(
            '${details.submittedCount}/${details.totalStudents}',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: _textMain,
            ),
          ),
          const SizedBox(width: 2),
          Icon(
            Remix.arrow_right_s_line,
            size: 12,
            color: _textMuted,
          ),
        ],
      ),
    );
  }

  Widget _buildDeadlineInfo(ActivityMainData mainData, bool isSubmitted) {
    final now = controller.trueSchoolTime;
    final diff = mainData.dueDate.difference(now);

    final bool isUrgent = !isSubmitted && (mainData.dueStatus == ActivityDueStatus.dueToday || (diff.inHours < 24 && !diff.isNegative));
    Color color = isUrgent ? _amberAccent : _textSub;

    String dateText;
    if (mainData.dueStatus == ActivityDueStatus.passed) {
      dateText = DateFormat('d MMM, HH:mm').format(mainData.dueDate);
      if (!isSubmitted && controller.isStudentView) {
        color = _roseAccent;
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
      final Color statusColor = isSuccess ? _emeraldAccent : _roseAccent;

      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: statusColor.withOpacity(0.09),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: statusColor.withOpacity(0.20)),
        ),
        child: RichText(
          text: TextSpan(
            style: TextStyle(fontFamily: 'PlusJakartaSans', color: statusColor),
            children: [
              TextSpan(
                text: score % 1 == 0 ? score.toInt().toString() : score.toStringAsFixed(1),
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 11,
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
        padding: const EdgeInsets.symmetric(horizontal: 7.5, vertical: 3),
        decoration: BoxDecoration(
          color: _emeraldAccent.withOpacity(0.08),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: _emeraldAccent.withOpacity(0.20)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              EvaIcons.checkmarkCircle2Outline,
              size: 11,
              color: _emeraldAccent,
            ),
            const SizedBox(width: 4),
            Text(
              AppHelper.translate('submitted').toTitleCase(),
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: _emeraldAccent,
              ),
            ),
          ],
        ),
      );
    }

    if (isMissed) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 7.5, vertical: 3),
        decoration: BoxDecoration(
          color: _roseAccent.withOpacity(0.08),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: _roseAccent.withOpacity(0.20)),
        ),
        child: Text(
          AppHelper.translate('missing').toTitleCase(),
          style: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: _roseAccent,
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
      decoration: BoxDecoration(
        color: accentColor.withOpacity(0.10),
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: accentColor.withOpacity(0.22)),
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
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderHairline),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: _emeraldAccent.withOpacity(0.09),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: _emeraldAccent.withOpacity(0.20)),
            ),
            child: const Icon(
              EvaIcons.doneAllOutline,
              size: 18,
              color: _emeraldAccent,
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
