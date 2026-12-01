import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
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

  // Progress & Last Opened Activity Tracking
  final RxDouble averageClassProgress = 0.0.obs;
  final RxList<String> learnedActivityIds = <String>[].obs;
  final RxSet<String> accessedActivityIds = <String>{}.obs;
  final RxMap<String, DateTime> lastAccessedAtByActivity = <String, DateTime>{}.obs;
  final RxnString lastAccessedActivityId = RxnString();

  // Clean Chapter & Filter State (No 3D/Swipe overhead)
  final RxInt currentChapterIndex = 0.obs;
  // 'chapter' (Clean Chapter List) or 'tree' (Compact Tree)
  final RxString curriculumViewMode = 'chapter'.obs;
  // Status filter for Curriculum tab: 'all', 'playing', 'completed', 'missing', 'todo'
  final RxString activityStatusFilter = 'all'.obs;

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

  /// Strict check ensuring a Module, LearningUnit, or Activity has valid `assignedClassIds`.
  bool isEntityAssignedToClass(List<String>? assignedClassIds) {
    final cleaned = (assignedClassIds ?? const <String>[]).map((id) => id.trim()).where((id) => id.isNotEmpty).toList();
    if (cleaned.isEmpty) return false;
    if (isPreviewMode) {
      final effId = effectiveClassroomId;
      if (effId.isNotEmpty && effId != 'preview') {
        return cleaned.contains(effId);
      }
      return true;
    }
    return cleaned.contains(classroomId);
  }

  /// Evaluates whether an activity is marked 'finished' for the classroom.
  bool isActivityFinishedForClass(Activity activity) {
    final targetClassId = effectiveClassroomId;
    if (targetClassId.isNotEmpty && targetClassId != 'preview') {
      final s = activity.settingsByClass[targetClassId];
      if (s != null) return s.status == 'finished';
      return false;
    }
    return activity.settingsByClass.values.any((s) => s.status == 'finished');
  }

  /// Evaluates whether an activity is locked for the current classroom.
  bool isActivityLocked(CurriculumEntity actNode) {
    if (actNode.type != CurriculumEntityType.activity) return false;
    final act = actNode.data as Activity;
    final targetClassId = effectiveClassroomId;
    if (targetClassId.isEmpty || targetClassId == 'preview') return false;
    return act.settingsByClass[targetClassId]?.isLocked ?? false;
  }

  /// Evaluates whether an activity is completed/finished for the current user.
  bool isActivityCompleted(CurriculumEntity actNode) {
    if (actNode.type != CurriculumEntityType.activity) return false;
    if (user.value?.role == 'student') {
      return learnedActivityIds.contains(actNode.id);
    }
    return isActivityFinishedForClass(actNode.data as Activity);
  }

  /// Evaluates whether an activity is currently PLAYING (in progress):
  /// - Student: has been opened/accessed by the student and not yet completed (or is the active onProgress class session).
  /// - Teacher/Admin: class session status is `'onProgress'`.
  bool isActivityPlaying(CurriculumEntity actNode) {
    if (actNode.type != CurriculumEntityType.activity) return false;
    if (isActivityCompleted(actNode)) return false;
    if (isActivityLocked(actNode) && user.value?.role == 'student') return false;

    final act = actNode.data as Activity;
    final targetClassId = effectiveClassroomId;
    final ClassActivitySettings? settings = (targetClassId.isNotEmpty && targetClassId != 'preview') ? act.settingsByClass[targetClassId] : null;
    final bool classOnProgress = settings?.status == 'onProgress';

    if (user.value?.role == 'student') {
      return accessedActivityIds.contains(actNode.id) || lastAccessedActivityId.value == actNode.id || classOnProgress;
    }
    return classOnProgress;
  }

  /// Evaluates whether an activity is MISSING for a student.
  bool isActivityMissing(CurriculumEntity actNode) {
    if (actNode.type != CurriculumEntityType.activity) return false;
    if (user.value?.role != 'student') return false;
    if (learnedActivityIds.contains(actNode.id)) return false;
    if (isActivityLocked(actNode)) return false;

    final act = actNode.data as Activity;
    final targetClassId = effectiveClassroomId;
    final ClassActivitySettings? settings = (targetClassId.isNotEmpty && targetClassId != 'preview') ? act.settingsByClass[targetClassId] : null;

    final bool classFinished = settings != null ? settings.status == 'finished' : isActivityFinishedForClass(act);
    final bool pastDeadline = settings?.endTime != null && settings!.endTime!.toDate().isBefore(DateTime.now());

    return classFinished || pastDeadline;
  }

  /// Marks an activity as opened locally so the Last Opened Material banner & badges update immediately.
  void markActivityOpenedLocally(String activityId) {
    lastAccessedActivityId.value = activityId;
    accessedActivityIds.add(activityId);
    lastAccessedAtByActivity[activityId] = DateTime.now();
  }

  /// Returns the student's last opened activity node, or for teachers/admins the active/latest session activity.
  CurriculumEntity? get lastAccessedActivityNode {
    final allActs = allActivityNodes;
    if (allActs.isEmpty) return null;

    final String? lastId = lastAccessedActivityId.value;
    if (lastId != null && lastId.isNotEmpty) {
      final found = allActs.firstWhereOrNull((a) => a.id == lastId);
      if (found != null) return found;
    }

    // For teacher/admin, highlight the currently playing ('onProgress') or last finished class activity
    if (user.value?.role != 'student') {
      final playing = allActs.firstWhereOrNull((a) => isActivityPlaying(a));
      if (playing != null) return playing;
      final finishedList = allActs.where((a) => isActivityCompleted(a)).toList();
      if (finishedList.isNotEmpty) return finishedList.last;
    }

    return null;
  }

  DateTime? getLastAccessedTime(String activityId) {
    return lastAccessedAtByActivity[activityId];
  }

  bool matchesStatusFilter(CurriculumEntity actNode, String filter) {
    if (filter == 'all') return true;
    final completed = isActivityCompleted(actNode);
    final playing = isActivityPlaying(actNode);
    final missing = isActivityMissing(actNode);
    final locked = isActivityLocked(actNode) && user.value?.role == 'student';

    switch (filter) {
      case 'playing':
        return playing;
      case 'completed':
        return completed;
      case 'missing':
        return missing;
      case 'todo':
        return !completed && !missing && !locked;
      default:
        return true;
    }
  }

  void setActivityStatusFilter(String filter) {
    activityStatusFilter.value = filter;
    if (filter == 'all') return;

    final chapters = chapterNodes;
    if (chapters.isEmpty) return;

    final currentIdx = currentChapterIndex.value.clamp(0, chapters.length - 1);
    final currentMatches = getActivitiesForNode(chapters[currentIdx]).where((a) => matchesStatusFilter(a, filter)).toList();
    if (currentMatches.isNotEmpty) return;

    for (int i = 0; i < chapters.length; i++) {
      final matches = getActivitiesForNode(chapters[i]).where((a) => matchesStatusFilter(a, filter)).toList();
      if (matches.isNotEmpty) {
        currentChapterIndex.value = i;
        break;
      }
    }
  }

  void jumpToFirstMissingActivity() {
    final chapters = chapterNodes;
    for (int i = 0; i < chapters.length; i++) {
      final acts = getActivitiesForNode(chapters[i]);
      if (acts.any((a) => isActivityMissing(a))) {
        currentChapterIndex.value = i;
        return;
      }
    }
  }

  void jumpToActivityChapter(String activityId) {
    final chapters = chapterNodes;
    for (int i = 0; i < chapters.length; i++) {
      final acts = getActivitiesForNode(chapters[i]);
      if (acts.any((a) => a.id == activityId)) {
        currentChapterIndex.value = i;
        return;
      }
    }
  }

  List<CurriculumEntity> get allActivityNodes {
    final list = <CurriculumEntity>[];
    for (final r in roots) {
      list.addAll(getActivitiesForNode(r));
    }
    return list;
  }

  int get finishedClassActivitiesCount {
    return allActivityNodes.where((node) => isActivityFinishedForClass(node.data as Activity)).length;
  }

  int get completedActivitiesCount {
    return allActivityNodes.where((node) => isActivityCompleted(node)).length;
  }

  int get playingActivitiesCount {
    return allActivityNodes.where((node) => isActivityPlaying(node)).length;
  }

  int get missingActivitiesCount {
    return allActivityNodes.where((node) => isActivityMissing(node)).length;
  }

  int get todoActivitiesCount {
    return allActivityNodes.where((node) => !isActivityCompleted(node) && !isActivityMissing(node) && !(isActivityLocked(node) && user.value?.role == 'student')).length;
  }

  List<CurriculumEntity> get missingActivityNodes {
    return allActivityNodes.where((node) => isActivityMissing(node)).toList();
  }

  int getNodeCompletedCount(CurriculumEntity node) {
    final acts = getActivitiesForNode(node);
    return acts.where((a) => isActivityCompleted(a)).length;
  }

  int getNodeMissingCount(CurriculumEntity node) {
    final acts = getActivitiesForNode(node);
    return acts.where((a) => isActivityMissing(a)).length;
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
    currentChapterIndex.value = index.clamp(0, chapters.length - 1);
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

  String? getChapterTitleForActivity(CurriculumEntity actNode) {
    CurriculumEntity? curr = actNode.parent;
    while (curr != null) {
      if (curr.type == CurriculumEntityType.module) {
        return curr.title;
      }
      curr = curr.parent;
    }
    return null;
  }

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
    final done = acts.where((a) => isActivityCompleted(a)).length;
    return done / acts.length;
  }

  CurriculumEntity? get nextRecommendedActivity {
    final allActs = allActivityNodes;
    if (allActs.isEmpty) return null;

    final targetClassId = effectiveClassroomId;
    if (isPreviewMode && targetClassId.isEmpty) return allActs.first;

    // 1. If student has a currently playing (opened but not finished) last activity, resume it!
    final lastNode = lastAccessedActivityNode;
    if (user.value?.role == 'student' && lastNode != null && !isActivityCompleted(lastNode) && !isActivityLocked(lastNode)) {
      return lastNode;
    }

    // 2. Highest priority for students: any MISSING activity
    if (user.value?.role == 'student') {
      for (final actNode in allActs) {
        if (isActivityMissing(actNode)) {
          return actNode;
        }
      }
    }

    // 3. Currently open ('onProgress') activity that is not yet completed
    for (final actNode in allActs) {
      final act = actNode.data as Activity;
      final settings = act.settingsByClass[targetClassId];
      final isLocked = settings?.isLocked ?? false;
      if (isLocked && user.value?.role == 'student') continue;

      final isOpen = settings?.status == 'onProgress';
      final isDone = isActivityCompleted(actNode);
      if (isOpen && !isDone) return actNode;
    }

    // 4. Any unlocked activity that is not yet completed
    for (final actNode in allActs) {
      final act = actNode.data as Activity;
      final settings = act.settingsByClass[targetClassId];
      final isLocked = settings?.isLocked ?? false;
      if (isLocked && user.value?.role == 'student') continue;
      final isDone = isActivityCompleted(actNode);
      if (!isDone) {
        return actNode;
      }
    }

    // 5. Fallback to first unlocked activity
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

        if (isPreviewMode) {
          await loadEntities();
        } else {
          loadStudentProgress();
        }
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

      final targetClassId = effectiveClassroomId;

      if (!isPreviewMode && classroomId.isNotEmpty) {
        moduleSnapshot = await firestoreRefs.learningModuleRef.where('studyProgramId', isEqualTo: studyProgramId).where('assignedClassIds', arrayContains: classroomId).get();
        unitSnapshot = await firestoreRefs.learningUnitRef.where('studyProgramId', isEqualTo: studyProgramId).where('assignedClassIds', arrayContains: classroomId).get();
        activitySnapshot = await firestoreRefs.activityRef.where('studyProgramId', isEqualTo: studyProgramId).where('assignedClassIds', arrayContains: classroomId).get();
      } else if (targetClassId.isNotEmpty && targetClassId != 'preview') {
        moduleSnapshot = await firestoreRefs.learningModuleRef.where('studyProgramId', isEqualTo: studyProgramId).where('assignedClassIds', arrayContains: targetClassId).get();
        unitSnapshot = await firestoreRefs.learningUnitRef.where('studyProgramId', isEqualTo: studyProgramId).where('assignedClassIds', arrayContains: targetClassId).get();
        activitySnapshot = await firestoreRefs.activityRef.where('studyProgramId', isEqualTo: studyProgramId).where('assignedClassIds', arrayContains: targetClassId).get();
      } else {
        moduleSnapshot = await firestoreRefs.learningModuleRef.where('studyProgramId', isEqualTo: studyProgramId).get();
        unitSnapshot = await firestoreRefs.learningUnitRef.where('studyProgramId', isEqualTo: studyProgramId).get();
        activitySnapshot = await firestoreRefs.activityRef.where('studyProgramId', isEqualTo: studyProgramId).get();
      }

      final List<CurriculumEntity> modules = moduleSnapshot.docs
          .map((doc) {
            final module = Module.fromFirestore(doc);
            return module.id.isNotEmpty ? module : module.copyWith(id: doc.id);
          })
          .where((module) => isEntityAssignedToClass(module.assignedClassIds))
          .map((module) {
            return ModuleEntity(
              id: module.id,
              title: module.title.isNotEmpty ? module.title : AppHelper.translate('untitled'),
              briefDescription: module.briefDescription,
              order: module.order,
              data: module,
            );
          })
          .toList();

      final List<CurriculumEntity> units = unitSnapshot.docs
          .map((doc) {
            final unit = LearningUnit.fromFirestore(doc);
            return unit.id.isNotEmpty ? unit : unit.copyWith(id: doc.id);
          })
          .where((unit) => isEntityAssignedToClass(unit.assignedClassIds))
          .map((unit) {
            return LearningUnitEntity(
              id: unit.id,
              title: unit.title.isNotEmpty ? unit.title : AppHelper.translate('untitled'),
              briefDescription: unit.briefDescription,
              order: unit.order,
              moduleId: unit.moduleId ?? '',
              data: unit,
            );
          })
          .toList();

      final List<CurriculumEntity> activities = activitySnapshot.docs
          .map((doc) {
            final activity = Activity.fromFirebase(doc);
            return activity.id.isNotEmpty ? activity : activity.copyWith(id: doc.id);
          })
          .where((activity) => isEntityAssignedToClass(activity.assignedClassIds))
          .map((activity) {
            return ActivityEntity(
              id: activity.id,
              title: activity.title.isNotEmpty ? activity.title : AppHelper.translate('untitled_activity'),
              briefDescription: activity.briefDescription,
              order: activity.order,
              moduleId: activity.moduleId ?? '',
              unitId: activity.unitId ?? '',
              data: activity,
            );
          })
          .toList();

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
    if (user.value?.id == null) return;
    final relationId = '${user.value!.id}_$studyProgramId';
    final doc = await firestoreRefs.studentStudyProgramRelationRef.doc(relationId).get();

    if (doc.exists) {
      final relation = StudentStudyProgramRelation.fromFirestore(doc);
      final validIds = _getAllActivityIds().toSet();

      final learnedIds = <String>[];
      final accessedIds = <String>{};
      final Map<String, DateTime> timeMap = {};

      String? newestActivityId;
      DateTime? newestAccessTime;

      for (final p in relation.activityProgress) {
        if (validIds.isNotEmpty && !validIds.contains(p.activityId)) continue;

        accessedIds.add(p.activityId);
        if (p.isLearned) {
          learnedIds.add(p.activityId);
        }

        final DateTime accessTime = (p.lastAccessedAt ?? p.firstAccessedAt).toDate();
        timeMap[p.activityId] = accessTime;

        if (newestAccessTime == null || accessTime.isAfter(newestAccessTime)) {
          newestAccessTime = accessTime;
          newestActivityId = p.activityId;
        }
      }

      learnedActivityIds.assignAll(learnedIds);
      accessedActivityIds.assignAll(accessedIds);
      lastAccessedAtByActivity.assignAll(timeMap);

      if (newestActivityId != null) {
        lastAccessedActivityId.value = newestActivityId;
        jumpToActivityChapter(newestActivityId);
      }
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
    final validUnits = <CurriculumEntity>[];

    for (var unit in units) {
      final moduleId = (unit as LearningUnitEntity).moduleId;
      if (moduleId.isNotEmpty) {
        final module = modules.firstWhereOrNull((m) => m.id == moduleId);
        if (module != null) {
          unit.parent = module;
          module.children.add(unit);
          validUnits.add(unit);
        }
      } else {
        unassignedUnits.add(unit);
        validUnits.add(unit);
      }
    }

    for (var activity in activities) {
      final unitId = (activity as ActivityEntity).unitId;
      final moduleId = activity.moduleId;

      if (unitId.isNotEmpty) {
        final unit = validUnits.firstWhereOrNull((u) => u.id == unitId);
        if (unit != null) {
          activity.parent = unit;
          unit.children.add(activity);
        }
      } else if (moduleId.isNotEmpty) {
        final module = modules.firstWhereOrNull((m) => m.id == moduleId);
        if (module != null) {
          activity.parent = module;
          module.children.add(activity);
        }
      } else {
        unassignedActivities.add(activity);
      }
    }

    roots.clear();
    roots.addAll(modules);
    roots.addAll(unassignedUnits);
    roots.addAll(unassignedActivities);

    // Jump to last opened activity chapter first if available, else first 'onProgress' chapter
    if (lastAccessedActivityId.value != null) {
      jumpToActivityChapter(lastAccessedActivityId.value!);
    } else {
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
    final total = totalActivities;
    if (total <= 0) return 0.0;
    return (completedActivitiesCount / total).clamp(0.0, 1.0);
  }
}
