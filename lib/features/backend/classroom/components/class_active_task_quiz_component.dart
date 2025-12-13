import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/curriculum/study_program.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/firebase_service.dart';
import 'package:skulhub/utils/services/user_service.dart';

// --- Model for this Component ---
class ClassActivityInsight {
  final Activity activity;
  final DateTime dueDate;
  final ActivityDueStatus dueStatus;

  // Enriched Details
  final String subjectName;
  final String teacherName;
  final String? teacherAvatarUrl;
  final String programName;

  // IDs for Navigation/Reference
  final String studyProgramId; // Added
  final String teacherId; // Added

  // Teacher/Admin View Data
  final int submittedCount;
  final int totalStudents;

  // Student View Data
  final bool isSubmitted;
  final String? studentStatus;

  ClassActivityInsight({
    required this.activity,
    required this.dueDate,
    required this.dueStatus,
    required this.subjectName,
    required this.teacherName,
    this.teacherAvatarUrl,
    required this.programName,
    required this.studyProgramId, // Required
    required this.teacherId, // Required
    this.submittedCount = 0,
    this.totalStudents = 0,
    this.isSubmitted = false,
    this.studentStatus,
  });

  double get progress => totalStudents > 0 ? submittedCount / totalStudents : 0.0;
}

enum ActivityDueStatus { passed, nearDue, dueToday, upcoming }

// --- Controller ---
class ClassActiveTaskQuizController extends GetxController {
  final String classroomId;
  ClassActiveTaskQuizController(this.classroomId);

  final dbRefs = Get.find<FirestoreReferences>();
  final userController = Get.find<UserController>();

  final isLoading = true.obs;
  final RxList<ClassActivityInsight> activeActivities = <ClassActivityInsight>[].obs;

  int? _totalStudentsInClass;

  @override
  void onInit() {
    super.onInit();
    fetchClassActivities();
  }

  Future<void> fetchClassActivities() async {
    isLoading.value = true;
    try {
      final user = userController.userData.value;
      if (user == null) return;

      final String currentUserId = user.id ?? '';
      final String userRole = user.role ?? 'student';

      // 1. Fetch Activities
      final snapshot = await dbRefs.activityRef.where('assignedClassIds', arrayContains: classroomId).get();

      final List<Activity> allActivities = snapshot.docs.map((doc) => Activity.fromFirebase(doc)).toList();

      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);

      final List<Activity> timeFilteredActivities = [];
      final Set<String> studyProgramIds = {};

      for (var activity in allActivities) {
        if (activity.type != ActivityType.quiz && activity.type != ActivityType.task) continue;

        final scheduleMap = activity.classSchedules?[classroomId];
        if (scheduleMap == null) continue;

        final dueDateTimestamp = scheduleMap['endTime'];
        if (dueDateTimestamp is! Timestamp) continue;
        final dueDate = dueDateTimestamp.toDate();
        final dueDateTime = DateTime(dueDate.year, dueDate.month, dueDate.day);

        // Hide old items (older than yesterday)
        if (dueDateTime.isBefore(today.subtract(const Duration(days: 1)))) continue;

        timeFilteredActivities.add(activity);
        studyProgramIds.add(activity.studyProgramId);
      }

      // 2. Fetch Study Programs
      final studyPrograms = await FirebaseService.getItemsByListId<StudyProgram>(
        collectionRef: dbRefs.studyProgramRef,
        listIds: studyProgramIds.toList(),
        fromFirestore: StudyProgram.fromFirestore,
      );

      final studyProgramMap = {for (var sp in studyPrograms) sp.id: sp};

      // 3. Filter Privacy & Collect IDs
      final List<Activity> fullyFilteredActivities = [];
      final Set<String> subjectIds = {};
      final Set<String> teacherIds = {};

      for (var activity in timeFilteredActivities) {
        final program = studyProgramMap[activity.studyProgramId];
        if (program == null) continue;

        // Teacher Privacy: Only show own activities
        if (userRole == 'teacher') {
          if (program.userId != currentUserId) continue;
        }

        fullyFilteredActivities.add(activity);

        subjectIds.add(program.subjectId);
        teacherIds.add(program.userId);
      }

      // Pre-fetch student count
      if (userRole == 'teacher' || userRole == 'admin') {
        if (_totalStudentsInClass == null) {
          final students = await UserService.getStudentByClass(classroomId);
          _totalStudentsInClass = students.length;
        }
      }

      // 4. Fetch Subjects and Teachers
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

      // 5. Build Insights
      final List<ClassActivityInsight> insights = [];

      for (var activity in fullyFilteredActivities) {
        final program = studyProgramMap[activity.studyProgramId]!;

        final scheduleMap = activity.classSchedules?[classroomId];
        final dueDateTimestamp = scheduleMap?['endTime'] ?? Timestamp.now();
        final dueDate = dueDateTimestamp.toDate();
        final dueDateTime = DateTime(dueDate.year, dueDate.month, dueDate.day);

        ActivityDueStatus status;
        if (dueDateTime.isAtSameMomentAs(today)) {
          status = ActivityDueStatus.dueToday;
        } else if (dueDateTime.difference(today).inDays <= 3 && dueDateTime.isAfter(today)) {
          status = ActivityDueStatus.nearDue;
        } else if (dueDateTime.isBefore(today)) {
          status = ActivityDueStatus.passed;
        } else {
          status = ActivityDueStatus.upcoming;
        }

        final subjectName = subjectMap[program.subjectId] ?? 'Unknown Subject';
        final teacherUser = teacherMap[program.userId];
        final teacherName = teacherUser?.name ?? 'Unknown Teacher';
        final teacherAvatar = teacherUser?.image;
        final programName = program.name;

        if (userRole == 'student') {
          final isSubmitted = await _checkStudentSubmission(activity, currentUserId);
          insights.add(
            ClassActivityInsight(
              activity: activity,
              dueDate: dueDate,
              dueStatus: status,
              subjectName: subjectName,
              teacherName: teacherName,
              teacherAvatarUrl: teacherAvatar,
              programName: programName,
              // Added IDs
              studyProgramId: program.id,
              teacherId: program.userId,
              isSubmitted: isSubmitted,
              studentStatus: isSubmitted ? 'Submitted' : 'Pending',
            ),
          );
        } else {
          final submittedCount = await _fetchSubmissionCount(activity.type, activity.id, classroomId);
          insights.add(
            ClassActivityInsight(
              activity: activity,
              dueDate: dueDate,
              dueStatus: status,
              subjectName: subjectName,
              teacherName: teacherName,
              teacherAvatarUrl: teacherAvatar,
              programName: programName,
              // Added IDs
              studyProgramId: program.id,
              teacherId: program.userId,
              submittedCount: submittedCount,
              totalStudents: _totalStudentsInClass ?? 0,
            ),
          );
        }
      }

      insights.sort((a, b) => a.dueDate.compareTo(b.dueDate));
      activeActivities.value = insights;
    } catch (e) {
      debugPrint("Error fetching class activities: $e");
    } finally {
      isLoading.value = false;
    }
  }

  Future<bool> _checkStudentSubmission(Activity activity, String studentId) async {
    try {
      if (activity.type == ActivityType.quiz) {
        final qSnap = await dbRefs.quizResultRef.where('activityId', isEqualTo: activity.id).where('userId', isEqualTo: studentId).limit(1).get();
        return qSnap.docs.isNotEmpty;
      } else {
        final tSnap = await dbRefs.taskSubmissionsRef.where('activityId', isEqualTo: activity.id).where('submittedBy', isEqualTo: studentId).limit(1).get();
        if (tSnap.docs.isNotEmpty) return true;

        final groupSnap = await dbRefs.taskSubmissionsRef.where('activityId', isEqualTo: activity.id).where('studentIds', arrayContains: studentId).limit(1).get();
        return groupSnap.docs.isNotEmpty;
      }
    } catch (e) {
      return false;
    }
  }

  Future<int> _fetchSubmissionCount(ActivityType type, String activityId, String classroomId) async {
    try {
      if (type == ActivityType.quiz) {
        final snapshot = await dbRefs.quizResultRef.where('activityId', isEqualTo: activityId).where('classroomId', isEqualTo: classroomId).get();
        final uniqueUserIds = snapshot.docs.map((doc) => (doc.data() as Map<String, dynamic>)['userId'] as String?).where((uid) => uid != null && uid.isNotEmpty).toSet();
        return uniqueUserIds.length;
      } else if (type == ActivityType.task) {
        final snapshot = await dbRefs.taskSubmissionsRef.where('activityId', isEqualTo: activityId).where('classroomId', isEqualTo: classroomId).get();
        final uniqueStudentIds = <String>{};
        for (var doc in snapshot.docs) {
          final data = doc.data() as Map<String, dynamic>;
          final studentIds = data['studentIds'];
          if (studentIds is List && studentIds.isNotEmpty) {
            uniqueStudentIds.addAll(List<String>.from(studentIds));
          } else {
            final submittedBy = data['submittedBy'] as String?;
            if (submittedBy != null && submittedBy.isNotEmpty) {
              uniqueStudentIds.add(submittedBy);
            }
          }
        }
        return uniqueStudentIds.length;
      }
    } catch (e) {
      debugPrint("Error fetching submissions: $e");
    }
    return 0;
  }
}

// --- Component Widget ---
class ClassActiveTaskQuizComponent extends StatefulWidget {
  final String classroomId;
  const ClassActiveTaskQuizComponent({super.key, required this.classroomId});

  @override
  State<ClassActiveTaskQuizComponent> createState() => _ClassActiveTaskQuizComponentState();
}

class _ClassActiveTaskQuizComponentState extends State<ClassActiveTaskQuizComponent> {
  late final ClassActiveTaskQuizController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.put(ClassActiveTaskQuizController(widget.classroomId), tag: 'active_task_${widget.classroomId}');
  }

  @override
  void dispose() {
    Get.delete<ClassActiveTaskQuizController>(tag: 'active_task_${widget.classroomId}');
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4.0, vertical: 8.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                "Active Activities",
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
              IconButton(
                icon: const Icon(EvaIcons.refreshOutline, size: 18),
                onPressed: controller.fetchClassActivities,
                color: Colors.grey,
              ),
            ],
          ),
        ),

        Obx(() {
          if (controller.isLoading.value) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(20.0),
                child: LoadingAnimationWidget(),
              ),
            );
          }

          if (controller.activeActivities.isEmpty) {
            return _buildEmptyState();
          }

          return SizedBox(
            height: 200,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: controller.activeActivities.length,
              separatorBuilder: (c, i) => const SizedBox(width: 16),
              itemBuilder: (context, index) {
                return _buildActivityCard(controller.activeActivities[index]);
              },
            ),
          );
        }),
      ],
    );
  }

  Widget _buildEmptyState() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.withOpacity(0.1)),
      ),
      child: Column(
        children: [
          Icon(EvaIcons.layersOutline, size: 40, color: Colors.grey.shade300),
          const SizedBox(height: 12),
          Text(
            "No active tasks or quizzes.",
            style: TextStyle(color: Colors.grey.shade500),
          ),
        ],
      ),
    );
  }

  Widget _buildActivityCard(ClassActivityInsight insight) {
    final activity = insight.activity;
    final isQuiz = activity.type == ActivityType.quiz;
    final userRole = controller.userController.userData.value?.role;
    final isStudent = userRole == 'student';

    final LinearGradient typeGradient = isQuiz ? const LinearGradient(colors: [Color(0xFF8E2DE2), Color(0xFF4A00E0)]) : const LinearGradient(colors: [Color(0xFF00B4DB), Color(0xFF0083B0)]);

    final Color typeColor = isQuiz ? const Color(0xFF4A00E0) : const Color(0xFF0083B0);
    final IconData typeIcon = isQuiz ? EvaIcons.questionMarkCircleOutline : EvaIcons.clipboardOutline;

    Color statusColor = Colors.grey.shade600;
    String statusText = 'Due ${DateFormat('MMM dd').format(insight.dueDate)}';

    if (insight.dueStatus == ActivityDueStatus.dueToday) {
      statusColor = const Color(0xFFFC5C7D);
      statusText = 'Due Today, ${DateFormat.Hm().format(insight.dueDate)}';
    } else if (insight.dueStatus == ActivityDueStatus.nearDue) {
      statusColor = const Color(0xFFFF9966);
    } else if (insight.dueStatus == ActivityDueStatus.passed) {
      statusColor = Colors.red;
      statusText = 'Overdue';
    }

    double cardWidth = ResponsiveBuilder.isMobile(context) ? 280.0 : 320.0;

    return Container(
      width: cardWidth,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: typeColor.withOpacity(0.08),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
        border: Border.all(color: Colors.grey.withOpacity(0.1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Header: Icon + Type + Date + Subject Badge
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  gradient: typeGradient,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(typeIcon, color: Colors.white, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          Activity.activityTypeString(activity.type)?.toUpperCase() ?? 'ACTIVITY',
                          style: TextStyle(
                            color: typeColor,
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.5,
                          ),
                        ),
                        // ** Subject Badge **
                        Flexible(
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: typeColor.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              insight.subjectName,
                              style: TextStyle(fontSize: 9, color: typeColor, fontWeight: FontWeight.bold),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      statusText,
                      style: TextStyle(color: statusColor, fontWeight: FontWeight.bold, fontSize: 11),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // 2. Title
          Text(
            activity.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.bold,
              fontSize: 15,
            ),
          ),

          const SizedBox(height: 8),

          // 3. Program & Teacher Details (with Avatar)
          Row(
            children: [
              // Avatar
              ImageWidget(
                imageUrl: insight.teacherAvatarUrl,
                height: 28,
                width: 28,
                borderRadius: 28,
                bgColor: AppHelper.getBgImageColor(insight.teacherId),
                initial: AppHelper.getInitials(insight.teacherName),
                initialFontSize: 8,
              ),

              const SizedBox(width: 8),

              // Info
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      insight.programName,
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Theme.of(context).textTheme.bodyMedium?.color),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      insight.teacherName,
                      style: TextStyle(fontSize: 10, color: Colors.grey.shade500),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),

          const Spacer(),

          // 4. Footer: Status/Stats
          if (isStudent) _buildStudentStatus(context, insight) else _buildTeacherStatsWithGradient(context, insight),
        ],
      ),
    );
  }

  Widget _buildStudentStatus(BuildContext context, ClassActivityInsight insight) {
    final isSubmitted = insight.isSubmitted;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          "Your Status",
          style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: isSubmitted ? Colors.green.withOpacity(0.1) : Colors.orange.withOpacity(0.1),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isSubmitted ? Colors.green.withOpacity(0.5) : Colors.orange.withOpacity(0.5),
            ),
          ),
          child: Row(
            children: [
              Icon(
                isSubmitted ? EvaIcons.checkmarkCircle2 : EvaIcons.clockOutline,
                size: 14,
                color: isSubmitted ? Colors.green : Colors.orange,
              ),
              const SizedBox(width: 4),
              Text(
                isSubmitted ? "Submitted" : "Pending",
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: isSubmitted ? Colors.green : Colors.orange,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTeacherStatsWithGradient(BuildContext context, ClassActivityInsight insight) {
    final progress = insight.progress; // 0.0 to 1.0

    // Threshold Logic (from Teacher Dashboard)
    LinearGradient progressGradient;

    if (progress < 0.3) {
      progressGradient = const LinearGradient(colors: [Color(0xFFFF5F6D), Color(0xFFFFC371)]); // Red/Orange (Low)
    } else if (progress < 0.7) {
      progressGradient = const LinearGradient(colors: [Color(0xFFF2994A), Color(0xFFF2C94C)]); // Orange/Yellow (Medium)
    } else {
      progressGradient = const LinearGradient(colors: [Color(0xFF11998e), Color(0xFF38ef7d)]); // Green (High)
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              "Progress",
              style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
            ),
            RichText(
              text: TextSpan(
                children: [
                  TextSpan(
                    text: "${insight.submittedCount}",
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  TextSpan(
                    text: "/${insight.totalStudents}",
                    style: TextStyle(color: Colors.grey.shade500, fontSize: 11),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),

        Stack(
          children: [
            // Background Track
            Container(
              height: 8,
              width: double.infinity,
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            // Foreground Gradient
            LayoutBuilder(
              builder: (context, constraints) {
                return Container(
                  height: 8,
                  width: constraints.maxWidth * progress,
                  decoration: BoxDecoration(
                    gradient: progressGradient,
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: [
                      BoxShadow(
                        color: progressGradient.colors.first.withOpacity(0.4),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
      ],
    );
  }
}
