import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/curriculum/curriculum_entity.dart';
import 'package:skulhub/models/curriculum/learning_unit.dart';
import 'package:skulhub/models/curriculum/module.dart';
import 'package:skulhub/models/curriculum/student_study_program_relation.dart';
import 'package:skulhub/models/curriculum/study_program.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/firebase_service.dart';
import 'package:skulhub/utils/services/security_service.dart';
import 'package:skulhub/utils/services/user_service.dart';

// Helper model for Analytics
class StudentActivityStatus {
  final UserModel student;
  final bool isCompleted;
  final DateTime? completedAt;
  final DateTime? firstAccessedAt;
  final DateTime? lastAccessedAt;
  final int totalTimeSpentSeconds;

  StudentActivityStatus({
    required this.student,
    required this.isCompleted,
    this.completedAt,
    this.firstAccessedAt,
    this.lastAccessedAt,
    this.totalTimeSpentSeconds = 0,
  });
}

class StudyProgramDetailController extends GetxController {
  final String studyProgramId;
  final String classroomId;
  final FirestoreReferences firestoreRefs = Get.find<FirestoreReferences>();

  final RxBool isLoading = false.obs;
  final RxBool firstLoading = true.obs;
  final RxBool fetchingEntities = false.obs;

  // Analytics State
  final RxBool loadingAnalytics = false.obs;
  final RxList<UserModel> studentsInClass = <UserModel>[].obs;
  final RxList<StudentActivityStatus> currentActivityAnalytics = <StudentActivityStatus>[].obs;

  final studyProgram = Rxn<StudyProgram>();
  final subject = Rxn<SubjectModel>();
  final author = Rxn<UserModel>();
  final RxList<CurriculumEntity> roots = <CurriculumEntity>[].obs;
  final RxString studyProgramName = 'Study Program'.obs;
  final authorizedAccess = RxnBool();

  Rxn<UserModel> user = Get.find<UserController>().userData;
  InstitutionSettingController setting = Get.find();

  // Progress tracking
  final RxDouble averageClassProgress = 0.0.obs;
  final RxList<String> learnedActivityIds = <String>[].obs;

  // === Card-Stack Swipe State for Chapters & Activities ===
  final RxInt currentChapterIndex = 0.obs;
  final RxMap<String, int> selectedUnitIndexByModule = <String, int>{}.obs;
  final RxMap<String, int> activeActivityIndexByChapter = <String, int>{}.obs;

  // 'stack' (3D Card-Stack Swipe - Default), 'tree' (Compact Tree)
  final RxString curriculumViewMode = 'stack'.obs;
  // Inside a Chapter: 'cards' (Swipeable Activity Card Stack) or 'list' (Compact List)
  final RxString activityDisplayMode = 'cards'.obs;
  final RxBool show3DHeroCanvas = true.obs;

  StudyProgramDetailController({
    required this.studyProgramId,
    required this.classroomId,
  });

  bool get isPreviewMode => classroomId.isEmpty || classroomId == 'preview';

  String get effectiveClassroomId {
    if (!isPreviewMode) return classroomId;
    final assigned = studyProgram.value?.assignedClassIds ?? const <String>[];
    return assigned.isNotEmpty ? assigned.first : '';
  }

  /// True if current user is the teacher who created the study program or an Admin.
  bool get isOwner {
    final currentUser = user.value;
    if (currentUser == null) return false;
    if (currentUser.role == 'admin') return true;
    final spUserId = studyProgram.value?.userId;
    return spUserId != null && spUserId.isNotEmpty && currentUser.id == spUserId;
  }

  /// Evaluates whether an activity is marked 'finished' for the classroom (Teacher/Admin progress).
  bool isActivityFinishedForClass(Activity activity) {
    final targetClassId = effectiveClassroomId;
    if (targetClassId.isNotEmpty && targetClassId != 'preview') {
      final s = activity.settingsByClass[targetClassId];
      if (s != null) return s.status == 'finished';
    }
    return activity.settingsByClass.values.any((s) => s.status == 'finished');
  }

  int get finishedClassActivitiesCount {
    int count = 0;
    void walk(CurriculumEntity node) {
      if (node.type == CurriculumEntityType.activity) {
        final act = node.data as Activity;
        if (isActivityFinishedForClass(act)) count++;
      }
      for (final c in node.children) {
        walk(c);
      }
    }

    for (final r in roots) {
      walk(r);
    }
    return count;
  }

  @override
  void onInit() {
    super.onInit();
    studyProgramName.value = AppHelper.translate('study_program');
    firestoreRefs.init().then((_) {
      loadStudyProgram();
      loadEntities();
      if (user.value?.role != 'student' && !isPreviewMode) {
        loadClassStudents();
      }
    });
  }

  // --- Structured Chapters (Bab) for Card-Stack Swipe ---
  List<CurriculumEntity> get chapterNodes {
    final modules = roots.where((n) => n.type == CurriculumEntityType.module).toList();
    final unassigned = roots.where((n) => n.type != CurriculumEntityType.module).toList();

    if (unassigned.isEmpty) return modules;

    final virtualModule = ModuleEntity(
      id: '__general_chapter__',
      title: AppHelper.translate('general_materials_chapter'),
      briefDescription: AppHelper.translate('general_materials_chapter_desc'),
      order: 9999,
      data: Module(
        id: '__general_chapter__',
        userId: studyProgram.value?.userId ?? '',
        studyProgramId: studyProgramId,
        title: AppHelper.translate('general_materials_chapter'),
        briefDescription: AppHelper.translate('general_materials_chapter_desc'),
        order: 9999,
        assignedClassIds: isPreviewMode ? [] : [classroomId],
      ),
    );
    virtualModule.children.addAll(unassigned);
    return [...modules, virtualModule];
  }

  void setChapterIndex(int index) {
    final chapters = chapterNodes;
    if (chapters.isEmpty) return;
    final wrapped = (index % chapters.length + chapters.length) % chapters.length;
    currentChapterIndex.value = wrapped;
  }

  void nextChapter() {
    final chapters = chapterNodes;
    if (chapters.isEmpty) return;
    currentChapterIndex.value = (currentChapterIndex.value + 1) % chapters.length;
  }

  void prevChapter() {
    final chapters = chapterNodes;
    if (chapters.isEmpty) return;
    currentChapterIndex.value = (currentChapterIndex.value - 1 + chapters.length) % chapters.length;
  }

  int getSelectedUnitIndex(String moduleId) {
    return selectedUnitIndexByModule[moduleId] ?? 0;
  }

  void setSelectedUnitIndex(String moduleId, int unitIdx) {
    selectedUnitIndexByModule[moduleId] = unitIdx;
    activeActivityIndexByChapter[moduleId] = 0;
    selectedUnitIndexByModule.refresh();
    activeActivityIndexByChapter.refresh();
  }

  int getActiveActivityIndex(String chapterId, int maxLen) {
    if (maxLen <= 0) return 0;
    final current = activeActivityIndexByChapter[chapterId] ?? 0;
    return current.clamp(0, maxLen - 1);
  }

  void setActiveActivityIndex(String chapterId, int index, int maxLen) {
    if (maxLen <= 0) return;
    final wrapped = (index % maxLen + maxLen) % maxLen;
    activeActivityIndexByChapter[chapterId] = wrapped;
    activeActivityIndexByChapter.refresh();
  }

  List<CurriculumEntity> getActivitiesForNode(CurriculumEntity node) {
    final list = <CurriculumEntity>[];
    void walk(CurriculumEntity current) {
      if (current.type == CurriculumEntityType.activity) {
        list.add(current);
      }
      for (final c in current.children) {
        walk(c);
      }
    }

    walk(node);
    return list;
  }

  // Get parent unit title for an activity node
  String? getUnitTitleForActivity(CurriculumEntity actNode) {
    final parent = actNode.parent;
    if (parent != null && parent.type == CurriculumEntityType.learningUnit) {
      return parent.title;
    }
    return null;
  }

  double getChapterProgress(CurriculumEntity chapter) {
    final acts = getActivitiesForNode(chapter);
    if (acts.isEmpty) return 0.0;

    if (user.value?.role == 'student') {
      final done = acts.where((a) => learnedActivityIds.contains(a.id)).length;
      return done / acts.length;
    } else {
      final done = acts.where((a) => isActivityFinishedForClass(a.data as Activity)).length;
      return done / acts.length;
    }
  }

  CurriculumEntity? get nextRecommendedActivity {
    final allActs = <CurriculumEntity>[];
    for (final r in roots) {
      allActs.addAll(getActivitiesForNode(r));
    }
    if (allActs.isEmpty) return null;

    final targetClassId = effectiveClassroomId;
    if (isPreviewMode && targetClassId.isEmpty) return allActs.first;

    for (final actNode in allActs) {
      final act = actNode.data as Activity;
      final settings = act.settingsByClass[targetClassId];
      final isLocked = settings?.isLocked ?? false;
      if (isLocked && user.value?.role == 'student') continue;

      final isOpen = settings?.status == 'onProgress';
      final isDone = user.value?.role == 'student' ? learnedActivityIds.contains(actNode.id) : isActivityFinishedForClass(act);
      if (isOpen && !isDone) return actNode;
    }

    for (final actNode in allActs) {
      final act = actNode.data as Activity;
      final settings = act.settingsByClass[targetClassId];
      final isLocked = settings?.isLocked ?? false;
      if (isLocked && user.value?.role == 'student') continue;

      final isFinished = settings?.status == 'finished';
      final isLearned = learnedActivityIds.contains(actNode.id);
      if (isFinished && !isLearned && user.value?.role == 'student') {
        return actNode;
      }
    }

    for (final actNode in allActs) {
      final act = actNode.data as Activity;
      final settings = act.settingsByClass[targetClassId];
      final isLocked = settings?.isLocked ?? false;
      if (isLocked && user.value?.role == 'student') continue;
      final isDone = user.value?.role == 'student' ? learnedActivityIds.contains(actNode.id) : isActivityFinishedForClass(act);
      if (!isDone) {
        return actNode;
      }
    }

    for (final actNode in allActs) {
      final act = actNode.data as Activity;
      final settings = act.settingsByClass[targetClassId];
      if (!(settings?.isLocked ?? false)) return actNode;
    }

    return allActs.first;
  }

  Future<void> loadStudyProgram() async {
    try {
      final doc = await firestoreRefs.studyProgramRef.doc(studyProgramId).get();
      if (doc.exists) {
        final studyProgramData = StudyProgram.fromFirestore(doc);
        studyProgram.value = studyProgramData;
        studyProgramName.value = studyProgramData.name.isNotEmpty ? studyProgramData.name : AppHelper.translate('study_program');

        final isAdminOrAuthor = user.value?.role == 'admin' || (user.value?.id != null && user.value?.id == studyProgramData.userId);

        if (isPreviewMode && isAdminOrAuthor) {
          authorizedAccess.value = true;
        } else {
          authorizedAccess.value = await SecurityService.ensureAuthorizedAccess(
            classroomId: effectiveClassroomId,
            authorId: studyProgram.value?.userId,
          );
          if (authorizedAccess.value == false && isAdminOrAuthor) {
            authorizedAccess.value = true;
          }
        }

        if (authorizedAccess.value == false) return;

        if (studyProgramData.subjectId.isNotEmpty) {
          final subjectData = await FirebaseService.getItemById(
            collectionRef: firestoreRefs.subjectRef,
            id: studyProgramData.subjectId,
            fromFirestore: SubjectModel.fromFirestore,
          );
          subject.value = subjectData;
        }
        if (studyProgramData.userId.isNotEmpty) {
          final userData = await UserService.getUserById(studyProgramData.userId);
          author.value = userData;
        }

        loadStudentProgress();
        if (user.value?.role != 'student' && studentsInClass.isEmpty && effectiveClassroomId.isNotEmpty) {
          loadClassStudents();
        }
      }
    } catch (e) {
      debugPrint('Error loading study program: $e');
    }
  }

  Future<void> loadEntities() async {
    try {
      fetchingEntities.value = true;

      QuerySnapshot moduleSnapshot;
      QuerySnapshot unitSnapshot;
      QuerySnapshot activitySnapshot;

      if (isPreviewMode) {
        moduleSnapshot = await firestoreRefs.learningModuleRef.where('studyProgramId', isEqualTo: studyProgramId).get();
        unitSnapshot = await firestoreRefs.learningUnitRef.where('studyProgramId', isEqualTo: studyProgramId).get();
        activitySnapshot = await firestoreRefs.activityRef.where('studyProgramId', isEqualTo: studyProgramId).get();
      } else {
        moduleSnapshot = await firestoreRefs.learningModuleRef.where('studyProgramId', isEqualTo: studyProgramId).where('assignedClassIds', arrayContains: classroomId).get();
        unitSnapshot = await firestoreRefs.learningUnitRef.where('studyProgramId', isEqualTo: studyProgramId).where('assignedClassIds', arrayContains: classroomId).get();
        activitySnapshot = await firestoreRefs.activityRef.where('studyProgramId', isEqualTo: studyProgramId).where('assignedClassIds', arrayContains: classroomId).get();

        if (moduleSnapshot.docs.isEmpty && unitSnapshot.docs.isEmpty && activitySnapshot.docs.isEmpty && user.value?.role != 'student') {
          moduleSnapshot = await firestoreRefs.learningModuleRef.where('studyProgramId', isEqualTo: studyProgramId).get();
          unitSnapshot = await firestoreRefs.learningUnitRef.where('studyProgramId', isEqualTo: studyProgramId).get();
          activitySnapshot = await firestoreRefs.activityRef.where('studyProgramId', isEqualTo: studyProgramId).get();
        }
      }

      final List<CurriculumEntity> modules = moduleSnapshot.docs.map((doc) {
        final module = Module.fromFirestore(doc);
        return ModuleEntity(
          id: module.id.isNotEmpty ? module.id : doc.id,
          title: module.title.isNotEmpty ? module.title : AppHelper.translate('untitled'),
          briefDescription: module.briefDescription,
          order: module.order,
          data: module.id.isNotEmpty ? module : module.copyWith(id: doc.id),
        );
      }).toList();

      final List<CurriculumEntity> units = unitSnapshot.docs.map((doc) {
        final unit = LearningUnit.fromFirestore(doc);
        return LearningUnitEntity(
          id: unit.id.isNotEmpty ? unit.id : doc.id,
          title: unit.title.isNotEmpty ? unit.title : AppHelper.translate('untitled'),
          briefDescription: unit.briefDescription,
          order: unit.order,
          moduleId: unit.moduleId ?? '',
          data: unit.id.isNotEmpty ? unit : unit.copyWith(id: doc.id),
        );
      }).toList();

      final List<CurriculumEntity> activities = activitySnapshot.docs.map((doc) {
        final activity = Activity.fromFirebase(doc);
        return ActivityEntity(
          id: activity.id.isNotEmpty ? activity.id : doc.id,
          title: activity.title.isNotEmpty ? activity.title : AppHelper.translate('untitled_activity'),
          briefDescription: activity.briefDescription,
          order: activity.order,
          moduleId: activity.moduleId ?? '',
          unitId: activity.unitId ?? '',
          data: activity.id.isNotEmpty ? activity : activity.copyWith(id: doc.id),
        );
      }).toList();

      buildHierarchy(modules, units, activities);
    } catch (e) {
      debugPrint('Error loading entities: $e');
    } finally {
      fetchingEntities.value = false;
      firstLoading.value = false;
      roots.refresh();
      loadStudentProgress();
    }
  }

  Future<void> loadClassStudents() async {
    final targetClassId = effectiveClassroomId;
    if (targetClassId.isEmpty || targetClassId == 'preview') return;
    try {
      QuerySnapshot admissionSnap = await firestoreRefs.studentAdmissionRef
          .where('classroom_id', isEqualTo: targetClassId)
          .where(
            'running_year',
            isEqualTo: setting.schoolSetting.value?.runningYear ?? fiEqualSafety,
          )
          .get();

      List<String> studentIds = admissionSnap.docs.map((d) => d['user_id'] as String).toList();

      if (studentIds.isNotEmpty) {
        List<UserModel> loadedStudents = [];
        for (var i = 0; i < studentIds.length; i += 10) {
          var end = (i + 10 < studentIds.length) ? i + 10 : studentIds.length;
          var sublist = studentIds.sublist(i, end);
          var userSnap = await firestoreRefs.userRef.where(FieldPath.documentId, whereIn: sublist).get();
          loadedStudents.addAll(
            userSnap.docs.map((d) => UserModel.fromFirestore(d)).toList(),
          );
        }
        studentsInClass.assignAll(loadedStudents);
      }
    } catch (e) {
      debugPrint('Error loading students: $e');
    }
  }

  Future<void> loadActivityAnalytics(String activityId) async {
    loadingAnalytics.value = true;
    currentActivityAnalytics.clear();

    try {
      List<StudentActivityStatus> statusList = [];

      for (var student in studentsInClass) {
        String relationId = '${student.id}_$studyProgramId';
        DocumentSnapshot doc = await firestoreRefs.studentStudyProgramRelationRef.doc(relationId).get();

        bool completed = false;
        DateTime? completedAt;
        DateTime? firstAccessedAt;
        DateTime? lastAccessedAt;
        int totalTimeSpentSeconds = 0;

        if (doc.exists) {
          final relation = StudentStudyProgramRelation.fromFirestore(doc);
          final activityProgress = relation.activityProgress.firstWhereOrNull((p) => p.activityId == activityId);

          if (activityProgress != null) {
            completed = activityProgress.isLearned;
            firstAccessedAt = activityProgress.firstAccessedAt.toDate();
            lastAccessedAt = activityProgress.lastAccessedAt?.toDate();
            totalTimeSpentSeconds = activityProgress.totalTimeSpentSeconds;

            if (completed) {
              completedAt = lastAccessedAt ?? firstAccessedAt;
            }
          }
        }

        statusList.add(
          StudentActivityStatus(
            student: student,
            isCompleted: completed,
            completedAt: completedAt,
            firstAccessedAt: firstAccessedAt,
            lastAccessedAt: lastAccessedAt,
            totalTimeSpentSeconds: totalTimeSpentSeconds,
          ),
        );
      }

      statusList.sort((a, b) {
        if (a.isCompleted && !b.isCompleted) return -1;
        if (!a.isCompleted && b.isCompleted) return 1;
        return (a.student.name ?? '').compareTo(b.student.name ?? '');
      });

      currentActivityAnalytics.assignAll(statusList);
    } catch (e) {
      debugPrint('Error loading analytics: $e');
    } finally {
      loadingAnalytics.value = false;
    }
  }

  Future<void> loadStudentProgress() async {
    if (user.value?.role == 'student') {
      await _loadStudentOwnProgress();
    }
    _calculateClassCompletionStatus();
    roots.refresh();
  }

  Future<void> _loadStudentOwnProgress() async {
    final relationId = '${user.value!.id}_$studyProgramId';
    final doc = await firestoreRefs.studentStudyProgramRelationRef.doc(relationId).get();

    if (doc.exists) {
      final relation = StudentStudyProgramRelation.fromFirestore(doc);
      final learnedIds = relation.activityProgress.where((p) => p.isLearned).map((p) => p.activityId).toList();
      learnedActivityIds.assignAll(learnedIds);
    }
  }

  void _calculateClassCompletionStatus() {
    int totalActivitiesCount = 0;
    int finishedActivitiesCount = 0;

    void traverse(CurriculumEntity node) {
      if (node.type == CurriculumEntityType.activity) {
        totalActivitiesCount++;
        final activity = node.data as Activity;
        if (isActivityFinishedForClass(activity)) {
          finishedActivitiesCount++;
        }
      }
      for (final child in node.children) {
        traverse(child);
      }
    }

    for (final root in roots) {
      traverse(root);
    }

    if (totalActivitiesCount == 0) {
      averageClassProgress.value = 0.0;
    } else {
      averageClassProgress.value = finishedActivitiesCount / totalActivitiesCount;
    }
  }

  Future<void> updateActivitySettings({
    required String activityId,
    required ClassActivitySettings newSettings,
  }) async {
    final targetClassId = effectiveClassroomId;
    if (targetClassId.isEmpty || targetClassId == 'preview') return;
    try {
      await firestoreRefs.activityRef.doc(activityId).update({
        'settingsByClass.$targetClassId': newSettings.toFirebase(),
      });
      _updateLocalActivityData(roots, activityId, targetClassId, newSettings);
      _calculateClassCompletionStatus();
      roots.refresh();
    } catch (e) {
      debugPrint('Error updating activity settings: $e');
    }
  }

  void _updateLocalActivityData(
    List<CurriculumEntity> nodes,
    String targetId,
    String targetClassId,
    ClassActivitySettings newSettings,
  ) {
    for (var node in nodes) {
      if (node.type == CurriculumEntityType.activity && node.id == targetId) {
        Activity currentActivity = node.data as Activity;
        Map<String, ClassActivitySettings> updatedMap = Map.from(currentActivity.settingsByClass);
        updatedMap[targetClassId] = newSettings;
        node.data = currentActivity.copyWith(settingsByClass: updatedMap);
        return;
      }
      if (node.children.isNotEmpty) {
        _updateLocalActivityData(
          node.children,
          targetId,
          targetClassId,
          newSettings,
        );
      }
    }
  }

  void buildHierarchy(
    List<CurriculumEntity> modules,
    List<CurriculumEntity> units,
    List<CurriculumEntity> activities,
  ) {
    modules.sort((a, b) => (a.order).compareTo(b.order));
    units.sort((a, b) => (a.order).compareTo(b.order));
    activities.sort((a, b) => (a.order).compareTo(b.order));

    final unassignedUnits = <CurriculumEntity>[];
    final unassignedActivities = <CurriculumEntity>[];

    for (var unit in units) {
      final moduleId = (unit as LearningUnitEntity).moduleId;
      if (moduleId.isNotEmpty) {
        final module = modules.firstWhereOrNull((m) => m.id == moduleId);
        if (module != null) {
          unit.parent = module;
          module.children.add(unit);
        } else {
          unassignedUnits.add(unit);
        }
      } else {
        unassignedUnits.add(unit);
      }
    }

    for (var activity in activities) {
      final unitId = (activity as ActivityEntity).unitId;
      final moduleId = activity.moduleId;
      bool assigned = false;

      if (unitId.isNotEmpty) {
        final unit = units.firstWhereOrNull((u) => u.id == unitId);
        if (unit != null) {
          activity.parent = unit;
          unit.children.add(activity);
          assigned = true;
        }
      }
      if (!assigned && moduleId.isNotEmpty) {
        final module = modules.firstWhereOrNull((m) => m.id == moduleId);
        if (module != null) {
          activity.parent = module;
          module.children.add(activity);
          assigned = true;
        }
      }
      if (!assigned) {
        unassignedActivities.add(activity);
      }
    }

    roots.clear();
    roots.addAll(modules);
    roots.addAll(unassignedUnits);
    roots.addAll(unassignedActivities);

    final targetClassId = effectiveClassroomId;
    final chaps = chapterNodes;
    for (int i = 0; i < chaps.length; i++) {
      final acts = getActivitiesForNode(chaps[i]);
      final hasOpen = acts.any((a) {
        final s = (a.data as Activity).settingsByClass[targetClassId];
        return s?.status == 'onProgress';
      });
      if (hasOpen) {
        currentChapterIndex.value = i;
        break;
      }
    }
  }

  int get totalActivities => _getAllActivityIds().length;

  List<String> _getAllActivityIds() {
    final activityIds = <String>[];
    void traverse(CurriculumEntity node) {
      if (node.type == CurriculumEntityType.activity) {
        activityIds.add(node.id);
      }
      for (final child in node.children) {
        traverse(child);
      }
    }

    for (final root in roots) {
      traverse(root);
    }
    return activityIds;
  }

  double get ownProgress {
    if (user.value?.role != 'student') return averageClassProgress.value;
    return learnedActivityIds.length / (totalActivities > 0 ? totalActivities : 1);
  }
}
