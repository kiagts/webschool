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
import 'package:skulhub/utils/services/firebase_service.dart';
import 'package:skulhub/utils/services/security_service.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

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
  final RxList<String> learnedActivityIds = <String>[].obs; // For current user (student)

  StudyProgramDetailController({required this.studyProgramId, required this.classroomId});

  @override
  void onInit() {
    super.onInit();
    firestoreRefs.init().then((_) {
      loadStudyProgram();
      loadEntities();
      // If teacher/admin, load the list of students for analytics
      if (user.value?.role != 'student') {
        loadClassStudents();
      }
    });
  }

  Future<void> loadStudyProgram() async {
    try {
      final doc = await firestoreRefs.studyProgramRef.doc(studyProgramId).get();
      if (doc.exists) {
        final studyProgramData = StudyProgram.fromFirestore(doc);
        studyProgram.value = studyProgramData;
        studyProgramName.value = studyProgramData.name.isNotEmpty ? studyProgramData.name : 'Study Program';

        authorizedAccess.value = await SecurityService.ensureAuthorizedAccess(
          classroomId: classroomId,
          authorId: studyProgram.value?.userId,
        );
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
      }
    } catch (e) {
      debugPrint('Error loading study program: $e');
    }
  }

  Future<void> loadEntities() async {
    try {
      fetchingEntities.value = true;
      final moduleSnapshot = await firestoreRefs.learningModuleRef.where('studyProgramId', isEqualTo: studyProgramId).where('assignedClassIds', arrayContains: classroomId).get();
      final unitSnapshot = await firestoreRefs.learningUnitRef.where('studyProgramId', isEqualTo: studyProgramId).where('assignedClassIds', arrayContains: classroomId).get();
      final activitySnapshot = await firestoreRefs.activityRef.where('studyProgramId', isEqualTo: studyProgramId).where('assignedClassIds', arrayContains: classroomId).get();

      final List<CurriculumEntity> modules = moduleSnapshot.docs.map((doc) {
        final module = Module.fromFirestore(doc);
        return ModuleEntity(
          id: module.id,
          title: module.title.isNotEmpty ? module.title : 'Untitled Module',
          briefDescription: module.briefDescription,
          order: module.order,
          data: module,
        );
      }).toList();

      final List<CurriculumEntity> units = unitSnapshot.docs.map((doc) {
        final unit = LearningUnit.fromFirestore(doc);
        return LearningUnitEntity(
          id: unit.id,
          title: unit.title.isNotEmpty ? unit.title : 'Untitled Unit',
          briefDescription: unit.briefDescription,
          order: unit.order,
          moduleId: unit.moduleId ?? '',
          data: unit,
        );
      }).toList();

      final List<CurriculumEntity> activities = activitySnapshot.docs.map((doc) {
        final activity = Activity.fromFirebase(doc);
        return ActivityEntity(
          id: activity.id,
          title: activity.title.isNotEmpty ? activity.title : 'Untitled Activity',
          briefDescription: activity.briefDescription,
          order: activity.order,
          moduleId: activity.moduleId ?? '',
          unitId: activity.unitId ?? '',
          data: activity,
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

  // --- NEW: Load Students in Class ---
  Future<void> loadClassStudents() async {
    try {
      // 1. Get Admissions for this class
      QuerySnapshot admissionSnap = await firestoreRefs.studentAdmissionRef.where('classroom_id', isEqualTo: classroomId).where('running_year', isEqualTo: setting.schoolSetting.value?.runningYear ?? fiEqualSafety).get();

      List<String> studentIds = admissionSnap.docs.map((d) => d['user_id'] as String).toList();

      if (studentIds.isNotEmpty) {
        // Chunk queries because 'whereIn' allows max 10
        List<UserModel> loadedStudents = [];
        for (var i = 0; i < studentIds.length; i += 10) {
          var end = (i + 10 < studentIds.length) ? i + 10 : studentIds.length;
          var sublist = studentIds.sublist(i, end);
          var userSnap = await firestoreRefs.userRef.where(FieldPath.documentId, whereIn: sublist).get();
          loadedStudents.addAll(userSnap.docs.map((d) => UserModel.fromFirestore(d)).toList());
        }
        studentsInClass.assignAll(loadedStudents);
      }
    } catch (e) {
      debugPrint("Error loading students: $e");
    }
  }

  // --- NEW: Get Analytics for Specific Activity ---
  Future<void> loadActivityAnalytics(String activityId) async {
    loadingAnalytics.value = true;
    currentActivityAnalytics.clear();

    try {
      // Get all relations for this study program & class
      // For now, we query relations for the known students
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

      // Sort: Completed first, then by name
      statusList.sort((a, b) {
        if (a.isCompleted && !b.isCompleted) return -1;
        if (!a.isCompleted && b.isCompleted) return 1;
        return (a.student.name ?? '').compareTo(b.student.name ?? '');
      });

      currentActivityAnalytics.assignAll(statusList);
    } catch (e) {
      debugPrint("Error loading analytics: $e");
    } finally {
      loadingAnalytics.value = false;
    }
  }

  Future<void> loadStudentProgress() async {
    // 1. Tetap load data personal student jika ada (untuk keperluan internal lain)
    if (user.value?.role == 'student') {
      await _loadStudentOwnProgress();
    }

    // 2. PERUBAHAN: Selalu hitung status progress kelas (Class Settings) untuk semua role
    // Ini memastikan variable averageClassProgress terisi untuk Admin DAN Student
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
    // Note: roots.refresh() dipanggil di loadStudentProgress
  }

  void _calculateClassCompletionStatus() {
    int totalActivitiesCount = 0;
    int finishedActivitiesCount = 0;

    void traverse(CurriculumEntity node) {
      if (node.type == CurriculumEntityType.activity) {
        totalActivitiesCount++;

        final activity = node.data as Activity;
        final settings = activity.settingsByClass[classroomId];

        if (settings != null && settings.status == 'finished') {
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
    try {
      await firestoreRefs.activityRef.doc(activityId).update({
        'settingsByClass.$classroomId': newSettings.toFirebase(),
      });
      _updateLocalActivityData(roots, activityId, newSettings);

      // Hitung ulang status kelas setiap kali ada update setting
      _calculateClassCompletionStatus();

      roots.refresh();
    } catch (e) {
      debugPrint("Error updating activity settings: $e");
    }
  }

  void _updateLocalActivityData(List<CurriculumEntity> nodes, String targetId, ClassActivitySettings newSettings) {
    for (var node in nodes) {
      if (node.type == CurriculumEntityType.activity && node.id == targetId) {
        Activity currentActivity = node.data as Activity;
        Map<String, ClassActivitySettings> updatedMap = Map.from(currentActivity.settingsByClass);
        updatedMap[classroomId] = newSettings;
        node.data = currentActivity.copyWith(settingsByClass: updatedMap);
        return;
      }
      if (node.children.isNotEmpty) {
        _updateLocalActivityData(node.children, targetId, newSettings);
      }
    }
  }

  void buildHierarchy(List<CurriculumEntity> modules, List<CurriculumEntity> units, List<CurriculumEntity> activities) {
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
      final moduleId = (activity).moduleId;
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
    if (user.value?.role != 'student') return 0.0;
    return learnedActivityIds.length / (totalActivities > 0 ? totalActivities : 1);
  }
}
