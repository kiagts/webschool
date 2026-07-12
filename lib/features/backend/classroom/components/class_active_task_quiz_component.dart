import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/config/routes/app_url.dart';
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
import 'package:skulhub/utils/services/firebase_service.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/helpers/enum_helper.dart';

import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/utils/services/app_service.dart';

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

class ClassActiveTaskQuizController extends GetxController {
  final String classroomId;
  final UserModel? user;

  ClassActiveTaskQuizController(this.classroomId, this.user);

  final dbRefs = Get.find<FirestoreReferences>();
  final isInitialLoading = true.obs;

  final RxList<ActivityMainData> quizList = <ActivityMainData>[].obs;
  final RxList<ActivityMainData> taskList = <ActivityMainData>[].obs;
  final RxMap<String, ActivitySecondaryDetails> detailsCache = <String, ActivitySecondaryDetails>{}.obs;

  int? _totalStudentsInClass;
  final InstitutionSettingController _settingController = Get.find<InstitutionSettingController>();
  Duration _timeOffset = Duration.zero;

  int get _schoolGmtOffset => _settingController.schoolSetting.value?.gmtOffset ?? 7;
  DateTime get _trueNowUtc => DateTime.now().toUtc().add(_timeOffset);

  DateTime get trueSchoolTime {
    final utc = _trueNowUtc;
    final shifted = utc.add(Duration(hours: _schoolGmtOffset));
    return DateTime(shifted.year, shifted.month, shifted.day, shifted.hour, shifted.minute, shifted.second);
  }

  DateTime _convertTimestampToSchoolTime(Timestamp ts) {
    final utc = ts.toDate().toUtc();
    final shifted = utc.add(Duration(hours: _schoolGmtOffset));
    return DateTime(shifted.year, shifted.month, shifted.day, shifted.hour, shifted.minute, shifted.second);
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
      if (user == null) return;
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

        if (dueDateTime.isBefore(today.subtract(const Duration(days: 7)))) continue;

        relevantActivities.add(activity);
        studyProgramIds.add(activity.studyProgramId);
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
        final dueDate = _convertTimestampToSchoolTime(scheduleMap?['endTime'] as Timestamp);
        final dueDateTime = DateTime(dueDate.year, dueDate.month, dueDate.day);

        ActivityDueStatus status;
        if (dueDateTime.isAtSameMomentAs(today)) {
          status = ActivityDueStatus.dueToday;
        } else if (dueDateTime.difference(today).inDays <= 2 && dueDateTime.isAfter(today)) {
          status = ActivityDueStatus.nearDue;
        } else if (dueDateTime.isBefore(today)) {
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
          if (activity.quizQuestions != null) qCount = activity.quizQuestions!.length;
          final durationVal = activity.quizDuration;
          if (durationVal is int && durationVal > 0) {
            durStr = "$durationVal m";
          } else {
            durStr = "-";
          }
        } else {
          tempTasks.add(data);
          if ((activity.taskIsGroupTask?[classroomId] ?? false) == true) groupTask = true;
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
      ]);

      final subjectMap = {for (var s in (results[0] as List<SubjectModel>)) s.id: s.name};
      final teacherMap = {for (var t in (results[1] as List<UserModel>)) t.id: t};

      if (userRole == 'teacher' || userRole == 'admin') {
        if (_totalStudentsInClass == null) {
          final students = await UserService.getStudentByClass(classroomId);
          _totalStudentsInClass = students.length;
        }
      }

      for (var item in allItems) {
        final teacherUser = teacherMap[item.teacherId];
        final currentDetails = detailsCache[item.activity.id]!;
        detailsCache[item.activity.id] = currentDetails.copyWith(
          subjectName: subjectMap[item.subjectId] ?? AppHelper.translate('subject'),
          teacherName: teacherUser?.name ?? AppHelper.translate('teacher'),
          teacherAvatarUrl: teacherUser?.image,
        );
        _loadStatsForItem(item.activity, currentUserId, userRole);
      }
    } catch (e) {
      debugPrint("Error fetching class activities: $e");
      isInitialLoading.value = false;
    }
  }

  Future<void> _loadStatsForItem(Activity activity, String userId, String userRole) async {
    if (userRole == 'student') {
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
      final submittedCount = await _fetchSubmissionCount(activity.type, activity.id, classroomId);
      if (detailsCache.containsKey(activity.id)) {
        final currentDetails = detailsCache[activity.id]!;
        detailsCache[activity.id] = currentDetails.copyWith(
          submittedCount: submittedCount,
          totalStudents: _totalStudentsInClass ?? 0,
        );
      }
    }
  }

  Future<Map<String, dynamic>> _checkStudentStatus(Activity activity, String studentId) async {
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
            double currentScore = result.markPercentage ?? result.totalMark ?? 0.0;
            if (currentScore >= highestScore) {
              highestScore = currentScore;
              if (result.passingStatus == QuizResultPassingStatus.passed)
                finalPassedStatus = true;
              else if (result.passingStatus == QuizResultPassingStatus.failed)
                finalPassedStatus = false;
            }
          }
          if (highestScore > maxScore) maxScore = 100.0;
          return {'isSubmitted': true, 'isGraded': true, 'score': highestScore, 'maxScore': maxScore, 'isPassed': finalPassedStatus, 'attempts': attempts};
        }
      } else {
        final tSnap = await dbRefs.taskSubmissionsRef.where('activityId', isEqualTo: activity.id).where('submittedBy', isEqualTo: studentId).limit(1).get();
        DocumentSnapshot? submissionDoc;
        if (tSnap.docs.isNotEmpty) {
          submissionDoc = tSnap.docs.first;
        } else {
          final groupSnap = await dbRefs.taskSubmissionsRef.where('activityId', isEqualTo: activity.id).where('studentIds', arrayContains: studentId).limit(1).get();
          if (groupSnap.docs.isNotEmpty) submissionDoc = groupSnap.docs.first;
        }

        if (submissionDoc != null) {
          final task = TaskSubmission.fromFirestore(submissionDoc);
          bool? taskPassed;
          if (task.grade != null) {
            int kkm = 70;
            try {
              if ((activity as dynamic).taskPassingGrade != null) kkm = (activity as dynamic).taskPassingGrade;
            } catch (_) {}
            taskPassed = task.grade! >= kkm;
          }
          return {'isSubmitted': true, 'isGraded': task.grade != null, 'score': task.grade?.toDouble(), 'maxScore': 100.0, 'isPassed': taskPassed, 'attempts': activity.quizNumberOfAttempt};
        }
      }
    } catch (e) {
      debugPrint("Error checking student status: $e");
    }
    return {'isSubmitted': false, 'isGraded': false, 'score': null, 'maxScore': 100.0, 'isPassed': null, 'attempts': activity.quizNumberOfAttempt};
  }

  Future<int> _fetchSubmissionCount(ActivityType type, String activityId, String classroomId) async {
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
// UI COMPONENT (Futuristic & Clean Redesign)
// =============================================================================

class ClassActiveTaskQuizComponent extends StatefulWidget {
  final String classroomId;
  final UserModel? user;

  const ClassActiveTaskQuizComponent({super.key, required this.classroomId, this.user});

  @override
  State<ClassActiveTaskQuizComponent> createState() => _ClassActiveTaskQuizComponentState();
}

class _ClassActiveTaskQuizComponentState extends State<ClassActiveTaskQuizComponent> {
  late final ClassActiveTaskQuizController controller;

  // Soft Modern Colors Palette
  final Color softBlue = const Color(0xFF3B82F6);
  final Color softCoral = const Color(0xFFE56A63);

  @override
  void initState() {
    super.initState();
    controller = Get.put(ClassActiveTaskQuizController(widget.classroomId, widget.user), tag: 'active_task_${widget.classroomId}');
  }

  @override
  void dispose() {
    Get.delete<ClassActiveTaskQuizController>(tag: 'active_task_${widget.classroomId}');
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      if (controller.isInitialLoading.value) {
        return const Center(
          child: Padding(padding: EdgeInsets.all(20.0), child: LoadingAnimationWidget()),
        );
      }

      final hasQuizzes = controller.quizList.isNotEmpty;
      final hasTasks = controller.taskList.isNotEmpty;

      if (!hasQuizzes && !hasTasks) return _buildGlobalEmptyState();

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // --- SECTION: QUIZZES ---
          if (hasQuizzes) ...[
            _buildSectionHeader(
              title: AppHelper.translate('quizzes').toTitleCase(),
              icon: EvaIcons.bulbOutline,
              color: softBlue,
            ),
            SizedBox(
              height: 195, // Compact height
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                itemCount: controller.quizList.length,
                separatorBuilder: (_, __) => const SizedBox(width: 16),
                itemBuilder: (_, i) => _buildFuturisticCard(controller.quizList[i], isQuiz: true),
              ),
            ),
            if (hasTasks) const SizedBox(height: 24),
          ],

          // --- SECTION: TASKS ---
          if (hasTasks) ...[
            _buildSectionHeader(
              title: AppHelper.translate('school_tasks').toTitleCase(),
              icon: EvaIcons.fileTextOutline,
              color: softCoral,
            ),
            SizedBox(
              height: 195,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                itemCount: controller.taskList.length,
                separatorBuilder: (_, __) => const SizedBox(width: 16),
                itemBuilder: (_, i) => _buildFuturisticCard(controller.taskList[i], isQuiz: false),
              ),
            ),
          ],
        ],
      );
    });
  }

  Widget _buildSectionHeader({required String title, required IconData icon, required Color color, VoidCallback? onViewAll}) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withOpacity(0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 18, color: color),
          ),
          const SizedBox(width: 12),
          Text(
            title,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: Theme.of(context).colorScheme.onSurface,
              letterSpacing: 0.2,
            ),
          ),
          const Spacer(),
          if (onViewAll != null)
            InkWell(
              onTap: onViewAll,
              borderRadius: BorderRadius.circular(20),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Row(
                  children: [
                    Text(
                      AppHelper.translate('see_all').toTitleCase(),
                      style: TextStyle(fontSize: 12, color: Theme.of(context).disabledColor, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(width: 4),
                    Icon(EvaIcons.arrowIosForward, size: 14, color: Theme.of(context).disabledColor),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildFuturisticCard(ActivityMainData mainData, {required bool isQuiz}) {
    final activity = mainData.activity;
    final isStudent = controller.user?.role == 'student';
    final themeColor = isQuiz ? softBlue : softCoral;
    final theme = Theme.of(context);

    // Compact width
    double cardWidth = ResponsiveBuilder.isMobile(context) ? 280.0 : 300.0;

    // --- BUNGKUS KESELURUHAN CARD DENGAN SATU OBX ---
    return Obx(() {
      // Ambil details dari cache secara reaktif.
      // Karena ini di dalam Obx, jika key ini di-update, seluruh card akan otomatis me-rebuild dirinya.
      final details = controller.detailsCache[activity.id];

      // Safety check jika data cache tiba-tiba kosong (meskipun logic kita sudah memastikannya ada)
      if (details == null) return const SizedBox.shrink();

      return InkWell(
        onTap: () => context.push('${AppUrl.classroom}/${widget.classroomId}/study-program/${activity.studyProgramId}?activity=${activity.id}'),
        borderRadius: BorderRadius.circular(20),
        child: Container(
          width: cardWidth,
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: themeColor.withOpacity(0.15), width: 1.2),
            boxShadow: [
              BoxShadow(
                color: themeColor.withOpacity(0.04),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. TOP TAG & ICONS (Tidak perlu Obx lagi di sini)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: themeColor.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          details.subjectName.toUpperCase(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: themeColor, letterSpacing: 0.5),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(isQuiz ? EvaIcons.bulbOutline : EvaIcons.fileTextOutline, size: 18, color: themeColor.withOpacity(0.6)),
                  ],
                ),
                const SizedBox(height: 12),

                // 2. TITLE & DEADLINE
                Text(
                  activity.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, height: 1.3, color: theme.colorScheme.onSurface),
                ),
                const SizedBox(height: 6),
                _buildDeadlineInfo(mainData),

                const Spacer(),

                // 3. META INFO (Pill Chips) (Tidak perlu Obx lagi di sini)
                Row(
                  children: [
                    if (isQuiz) ...[
                      _buildPillChip(EvaIcons.listOutline, "${details.questionCount} ${AppHelper.translate('questions')}"),
                      const SizedBox(width: 6),
                      _buildPillChip(EvaIcons.clockOutline, details.durationString.isNotEmpty ? details.durationString : "-"),
                    ] else ...[
                      _buildPillChip(details.isGroupTask ? EvaIcons.peopleOutline : EvaIcons.personOutline, details.isGroupTask ? AppHelper.translate('group') : AppHelper.translate('individual')),
                    ],
                  ],
                ),
                const SizedBox(height: 12),

                // 4. FOOTER (Teacher / Action Button) (Tidak perlu Obx lagi di sini)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          ImageWidget(
                            width: 26,
                            height: 26,
                            borderRadius: 13,
                            imageUrl: details.teacherAvatarUrl,
                            initial: AppHelper.getInitials(details.teacherName),
                            bgColor: AppHelper.getBgImageColor(mainData.teacherId),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              details.teacherName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 11, color: theme.disabledColor, fontWeight: FontWeight.w500),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),

                    if (isStudent)
                      _buildStudentAction(details, isQuiz, themeColor)
                    else
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(color: themeColor.withOpacity(0.08), borderRadius: BorderRadius.circular(10)),
                        child: Text(
                          "${details.submittedCount}/${details.totalStudents}",
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: themeColor),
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

  Widget _buildPillChip(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Theme.of(context).dividerColor.withOpacity(0.05),
        borderRadius: BorderRadius.circular(12), // Pill shape
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 10, color: Theme.of(context).disabledColor),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(fontSize: 10, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7), fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  Widget _buildDeadlineInfo(ActivityMainData mainData) {
    final now = controller.trueSchoolTime;
    final diff = mainData.dueDate.difference(now);
    final theme = Theme.of(context);

    bool isUrgent = mainData.dueStatus == ActivityDueStatus.dueToday || (diff.inHours < 24 && !diff.isNegative);
    Color color = isUrgent ? const Color(0xFFF87171) : theme.disabledColor;

    String dateText;
    if (mainData.dueStatus == ActivityDueStatus.passed) {
      dateText = "${AppHelper.translate('ends_at')} ${DateFormat('d MMM, HH:mm').format(mainData.dueDate)}";
      color = const Color(0xFFEF4444); // Stronger red
    } else if (isUrgent) {
      if (diff.isNegative) {
        final hoursAgo = diff.inHours.abs();
        dateText = AppHelper.translate('ended_hours_ago', args: [hoursAgo.toString()]);
      } else {
        dateText = AppHelper.translate('hours_left', args: [diff.inHours.toString()]);
      }
    } else {
      dateText = DateFormat('d MMM, HH:mm').format(mainData.dueDate);
    }

    return Row(
      children: [
        Icon(isUrgent ? EvaIcons.alertCircleOutline : EvaIcons.calendarOutline, size: 12, color: color),
        const SizedBox(width: 5),
        Text(
          dateText,
          style: TextStyle(fontSize: 11, color: color, fontWeight: isUrgent ? FontWeight.w700 : FontWeight.w500),
        ),
      ],
    );
  }

  Widget _buildStudentAction(ActivitySecondaryDetails details, bool isQuiz, Color themeColor) {
    if (details.isGraded && details.obtainedScore != null) {
      final double score = details.obtainedScore!;
      final double max = details.maxScore > 0 ? details.maxScore : 100.0;

      bool isSuccess = details.isPassed ?? ((score / max * 100) >= 70);
      final Color statusColor = isSuccess ? const Color(0xFF10B981) : const Color(0xFFF43F5E);

      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: statusColor.withOpacity(0.08),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: statusColor.withOpacity(0.2)),
        ),
        child: RichText(
          text: TextSpan(
            style: TextStyle(fontFamily: 'PlusJakartaSans', color: statusColor),
            children: [
              TextSpan(
                text: score % 1 == 0 ? score.toInt().toString() : score.toStringAsFixed(1),
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
              ),
              TextSpan(
                text: "/${max.toInt()}",
                style: TextStyle(fontSize: 10, color: statusColor.withOpacity(0.6), fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      );
    }

    if (details.isSubmitted) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xFFF59E0B).withOpacity(0.1),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            const Icon(EvaIcons.clockOutline, size: 12, color: Color(0xFFD97706)),
            const SizedBox(width: 4),
            Text(
              AppHelper.translate('waiting_for_grade'),
              style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Color(0xFFD97706)),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: themeColor,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(color: themeColor.withOpacity(0.3), blurRadius: 8, offset: const Offset(0, 3)),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            isQuiz ? AppHelper.translate('start') : AppHelper.translate('do_it'),
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.white, letterSpacing: 0.5),
          ),
        ],
      ),
    );
  }

  Widget _buildGlobalEmptyState() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 20),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.06)),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF10B981).withOpacity(0.08),
              shape: BoxShape.circle,
            ),
            child: const Icon(EvaIcons.doneAllOutline, size: 28, color: Color(0xFF10B981)),
          ),
          const SizedBox(height: 16),
          Text(
            AppHelper.translate('yay_no_pending_work'),
            style: TextStyle(fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.onSurface, fontSize: 14),
          ),
          const SizedBox(height: 4),
          Text(
            AppHelper.translate('no_active_quiz_or_task'),
            style: TextStyle(fontSize: 12, color: Theme.of(context).disabledColor),
          ),
        ],
      ),
    );
  }
}
