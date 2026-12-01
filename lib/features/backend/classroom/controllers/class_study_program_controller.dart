import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/curriculum/student_study_program_relation.dart';
import 'package:skulhub/models/curriculum/study_program.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/services/user_service.dart';

class ClassStudyProgramController extends GetxController {
  final BuildContext context;
  final String classroomId;
  ClassStudyProgramController({
    required this.context,
    required this.classroomId,
  });

  Rxn<UserModel> user = Get.find<UserController>().userData;
  final dbRefs = Get.find<FirestoreReferences>();

  // Data
  final items = RxList<StudyProgram>([]);
  final Map<String, List<Activity>> _cachedActivities = {};

  final authors = RxList<UserModel>([]);
  final subjects = RxList<SubjectModel>([]);

  // State
  final isLoading = RxBool(false);
  final searchQuery = ''.obs;
  final selectedSubjectId = ''.obs;
  // Status filter: 'all', 'pending' (belum selesai / ada tugas wajib), 'completed' (100% selesai)
  final selectedStatusFilter = 'all'.obs;

  // --- PROGRESS & ACTIVITY BREAKDOWN STATE ---
  final RxMap<String, double> completionRate = <String, double>{}.obs;
  final RxMap<String, int> missingActivities = <String, int>{}.obs;
  final RxMap<String, int> totalActivitiesMap = <String, int>{}.obs;
  final RxMap<String, int> completedActivitiesMap = <String, int>{}.obs;
  final RxMap<String, Map<String, int>> activityTypeBreakdownMap = <String, Map<String, int>>{}.obs;

  late TextEditingController searchTextController;
  Timer? _debounceTimer;

  bool get isStudent => user.value?.role == 'student';

  @override
  void onInit() {
    super.onInit();
    searchTextController = TextEditingController();
    getData();
  }

  @override
  void onClose() {
    _debounceTimer?.cancel();
    searchTextController.dispose();
    super.onClose();
  }

  void onSearchTextChanged(String text) {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 300), () {
      searchQuery.value = text;
    });
  }

  void setSubjectFilter(String? id) {
    selectedSubjectId.value = id ?? '';
  }

  void setStatusFilter(String status) {
    selectedStatusFilter.value = status;
  }

  // --- LOGIC GROUPING ---
  Map<String, List<StudyProgram>> get groupedItems {
    final Map<String, List<StudyProgram>> grouped = {};
    final q = searchQuery.value.trim().toLowerCase();
    final subjFilter = selectedSubjectId.value;
    final statusFilter = selectedStatusFilter.value;

    final List<StudyProgram> filtered = items.where((item) {
      if (q.isNotEmpty) {
        final subjectName = getSubjectById(item.subjectId)?.name?.toLowerCase() ?? '';
        final teacherName = getAuthorById(item.userId)?.name?.toLowerCase() ?? '';
        final nameMatch = item.name.toLowerCase().contains(q) || subjectName.contains(q) || teacherName.contains(q);
        if (!nameMatch) return false;
      }

      if (subjFilter.isNotEmpty && item.subjectId != subjFilter) {
        return false;
      }

      if (statusFilter != 'all') {
        final rate = completionRate[item.id] ?? 0.0;
        final missing = missingActivities[item.id] ?? 0;
        final totalAct = totalActivitiesMap[item.id] ?? 0;
        final isCompleted = totalAct > 0 && rate >= 0.999 && missing == 0;

        if (statusFilter == 'completed' && !isCompleted) return false;
        if (statusFilter == 'pending' && isCompleted) return false;
      }

      return true;
    }).toList();

    for (final item in filtered) {
      final key = '${item.subjectId}|${item.userId}';
      grouped.putIfAbsent(key, () => <StudyProgram>[]).add(item);
    }

    final sortedEntries = grouped.entries.toList()
      ..sort((a, b) {
        final nameA = getSubjectById(a.key.split('|')[0])?.name?.toLowerCase() ?? '';
        final nameB = getSubjectById(b.key.split('|')[0])?.name?.toLowerCase() ?? '';
        return nameA.compareTo(nameB);
      });

    return Map.fromEntries(sortedEntries);
  }

  SubjectModel? getSubjectById(String id) => subjects.firstWhereOrNull((s) => s.id == id);
  UserModel? getAuthorById(String id) => authors.firstWhereOrNull((a) => a.id == id);

  Map<String, int> getBreakdownForProgram(String programId) {
    return activityTypeBreakdownMap[programId] ?? const {'lesson': 0, 'task': 0, 'quiz': 0};
  }

  Future<void> getData() async {
    if (isLoading.value) return;
    isLoading.value = true;
    _cachedActivities.clear();

    try {
      // 1. Fetch Subjects & Study Programs in parallel
      final subjectsFuture = user.value?.role == 'teacher'
          ? AcademyService.getSubjectTAByClass(
              classId: classroomId,
              teacherId: user.value?.id ?? 'xxx',
            )
          : AcademyService.getSubjectTAByClass(classId: classroomId);

      Query query = dbRefs.studyProgramRef.where('assignedClassIds', arrayContains: classroomId);
      if (user.value?.role == 'teacher') {
        query = query.where('userId', isEqualTo: user.value?.id ?? 'xxx');
      }

      final results = await Future.wait([
        subjectsFuture,
        query.get(),
      ]);

      final classroomSubjects = results[0] as List<SubjectModel>;
      classroomSubjects.sort(
        (a, b) => (a.name ?? '').toLowerCase().compareTo((b.name ?? '').toLowerCase()),
      );
      subjects.assignAll(classroomSubjects);

      final querySnapshot = results[1] as QuerySnapshot;
      final fetchedItems = querySnapshot.docs.map<StudyProgram>((doc) => StudyProgram.fromFirestore(doc)).toList();
      fetchedItems.sort(
        (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      );
      items.assignAll(fetchedItems);

      // 2. Fetch Authors & Calculate Completion in parallel
      await Future.wait([
        _fetchAuthorsForItems(fetchedItems),
        _fetchActivitiesAndCalculateCompletion(),
      ]);
    } catch (e) {
      debugPrint('Error fetching study program data: $e');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> _fetchAuthorsForItems(List<StudyProgram> programItems) async {
    final existingIds = authors.map((a) => a.id).toSet();
    final neededIds = programItems.map((p) => p.userId).where((id) => id.isNotEmpty && !existingIds.contains(id)).toSet().toList();
    if (neededIds.isNotEmpty) {
      authors.addAll(await UserService.getUserByListId(neededIds));
    }
  }

  Future<void> _fetchActivitiesAndCalculateCompletion() async {
    completionRate.clear();
    missingActivities.clear();
    totalActivitiesMap.clear();
    completedActivitiesMap.clear();
    activityTypeBreakdownMap.clear();

    if (items.isEmpty) return;

    // A. Fetch StudentStudyProgramRelation if user is Student
    final List<StudentStudyProgramRelation> studentRelations = [];
    if (isStudent && user.value?.id != null) {
      final sId = user.value!.id!;
      final pIds = items.map((p) => p.id).where((id) => id.isNotEmpty).toList();

      final chunks = <List<String>>[];
      for (var i = 0; i < pIds.length; i += 10) {
        chunks.add(
          pIds.sublist(i, i + 10 > pIds.length ? pIds.length : i + 10),
        );
      }

      final relationSnaps = await Future.wait(
        chunks.map(
          (chunk) => dbRefs.studentStudyProgramRelationRef.where('studentId', isEqualTo: sId).where('classroomId', isEqualTo: classroomId).where('studyProgramId', whereIn: chunk).get(),
        ),
      );

      for (final snap in relationSnaps) {
        studentRelations.addAll(
          snap.docs.map((doc) => StudentStudyProgramRelation.fromFirestore(doc)),
        );
      }
    }

    // B. Process each StudyProgram in parallel
    await Future.wait(
      items.map((program) async {
        try {
          final snap = await dbRefs.activityRef.where('studyProgramId', isEqualTo: program.id).where('assignedClassIds', arrayContains: classroomId).get();

          final activities = snap.docs.map((doc) => Activity.fromFirebase(doc)).toList();
          _cachedActivities[program.id] = activities;

          final int totalActivities = activities.length;
          totalActivitiesMap[program.id] = totalActivities;

          // Count breakdown by activity type (lesson/material, task, quiz)
          int lessonCnt = 0;
          int taskCnt = 0;
          int quizCnt = 0;
          for (final act in activities) {
            final tName = act.type.toString().split('.').last.toLowerCase();
            if (tName.contains('quiz')) {
              quizCnt++;
            } else if (tName.contains('task') || tName.contains('assignment')) {
              taskCnt++;
            } else {
              lessonCnt++;
            }
          }
          activityTypeBreakdownMap[program.id] = {
            'lesson': lessonCnt,
            'task': taskCnt,
            'quiz': quizCnt,
          };

          if (totalActivities == 0) {
            completionRate[program.id] = 0.0;
            completedActivitiesMap[program.id] = 0;
            missingActivities[program.id] = 0;
            return;
          }

          int classFinishedCount = 0;
          for (final act in activities) {
            final settings = act.settingsByClass[classroomId];
            if (settings != null && settings.status == 'finished') {
              classFinishedCount++;
            }
          }

          if (isStudent) {
            final relation = studentRelations.firstWhereOrNull((r) => r.studyProgramId == program.id);

            int studentLearnedTotal = 0;
            int missingCount = 0;

            for (final act in activities) {
              final settings = act.settingsByClass[classroomId];
              bool isLearned = false;
              if (relation != null) {
                final prog = relation.activityProgress.firstWhereOrNull((ap) => ap.activityId == act.id);
                if (prog != null && prog.isLearned) {
                  isLearned = true;
                }
              }

              if (isLearned) {
                studentLearnedTotal++;
              }

              if (settings != null && settings.status == 'finished' && !isLearned) {
                missingCount++;
              }
            }

            // Effective completed count for student
            final int effectiveCompleted = studentLearnedTotal > 0 ? studentLearnedTotal : (classFinishedCount - missingCount).clamp(0, totalActivities);

            completedActivitiesMap[program.id] = effectiveCompleted;
            completionRate[program.id] = effectiveCompleted / totalActivities;
            missingActivities[program.id] = missingCount;
          } else {
            completedActivitiesMap[program.id] = classFinishedCount;
            completionRate[program.id] = classFinishedCount / totalActivities;
            missingActivities[program.id] = 0;
          }
        } catch (e) {
          debugPrint('Error calculating progress for ${program.id}: $e');
          completionRate[program.id] = 0.0;
          completedActivitiesMap[program.id] = 0;
          totalActivitiesMap[program.id] = 0;
        }
      }),
    );
  }

  Future<void> refreshData() async {
    items.clear();
    authors.clear();
    subjects.clear();
    completionRate.clear();
    missingActivities.clear();
    totalActivitiesMap.clear();
    completedActivitiesMap.clear();
    activityTypeBreakdownMap.clear();
    _cachedActivities.clear();
    await getData();
  }
}
