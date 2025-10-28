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

class StudyProgramDetailController extends GetxController {
  final String studyProgramId;
  final String classroomId;
  final FirestoreReferences firestoreRefs = Get.find<FirestoreReferences>();
  final RxBool isLoading = false.obs;
  final RxBool firstLoading = true.obs;
  final RxBool fetchingEntities = false.obs;
  final RxBool fetchingProgress = false.obs;

  final studyProgram = Rxn<StudyProgram>();
  final subject = Rxn<SubjectModel>();
  final author = Rxn<UserModel>();
  final RxList<CurriculumEntity> roots = <CurriculumEntity>[].obs;
  final RxString studyProgramName = 'Study Program'.obs;
  final RxList<Map<String, dynamic>> classes = <Map<String, dynamic>>[].obs;
  final authorizedAccess = RxnBool();

  Rxn<UserModel> user = Get.find<UserController>().userData;
  InstitutionSettingController setting = Get.find();

  // Progress tracking
  final RxMap<String, double> studentProgress = <String, double>{}.obs; // studentId -> progress (0.0 to 1.0)
  final RxDouble averageClassProgress = 0.0.obs;
  final RxList<String> learnedActivityIds = <String>[].obs; // For current user (student)

  StudyProgramDetailController({required this.studyProgramId, required this.classroomId});

  @override
  void onInit() {
    super.onInit();
    firestoreRefs.init().then((_) {
      loadStudyProgram();
      loadClasses();
      loadEntities();
    });
  }

  Future<void> loadStudyProgram() async {
    try {
      final doc = await firestoreRefs.studyProgramRef.doc(studyProgramId).get();
      if (doc.exists) {
        final studyProgramData = StudyProgram.fromFirestore(doc);
        studyProgram.value = studyProgramData;
        studyProgramName.value = studyProgramData.name.isNotEmpty ? studyProgramData.name : 'Study Program';

        authorizedAccess.value = await SecurityService.ensureAuthorizedAccess(classroomId: classroomId, authorId: studyProgram.value?.userId);
        if (authorizedAccess.value == false) return;

        // Check role-based access
        if (user.value!.role == 'student') {
          Query query = firestoreRefs.studentAdmissionRef;
          query = query.where('running_year', isEqualTo: setting.schoolSetting.value?.runningYear ?? fiEqualSafety);
          query = query.where('classroom_id', isEqualTo: classroomId);
          query = query.where('user_id', isEqualTo: user.value?.id ?? 'xxx');
          QuerySnapshot querySnapshot = await query.get();
          if (querySnapshot.size < 1) {
            authorizedAccess.value = false;
            return;
          }
        } else if (user.value!.role == 'teacher') {
          if (studyProgram.value?.userId != user.value?.id) {
            authorizedAccess.value = false;
            return;
          }
        } else if (user.value!.role != 'admin') {
          authorizedAccess.value = false;
          return;
        }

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

        // Load progress after study program is confirmed
        loadStudentProgress();
      }
    } catch (e) {
      debugPrint('Error loading study program: $e');
    }
  }

  Future<void> loadClasses() async {
    try {
      isLoading.value = true;
      final snapshot = await firestoreRefs.classroomRef.get();
      classes.assignAll(
        snapshot.docs.map((doc) {
          final data = doc.data() as Map<String, dynamic>? ?? {};
          return {
            'id': doc.id,
            'name': data['name'] as String? ?? 'Unknown Class',
          };
        }).toList(),
      );
    } catch (e) {
      debugPrint('Error loading classes: $e');
    } finally {
      isLoading.value = false;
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
    }
  }

  // NEW: Load progress for all students in class
  Future<void> loadStudentProgress() async {
    if (user.value?.role == 'student') {
      await _loadStudentOwnProgress();
    } else if (user.value?.role == 'teacher' || user.value?.role == 'admin') {
      await _loadAllStudentsProgress();
    }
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

  Future<void> _loadAllStudentsProgress() async {
    fetchingProgress.value = true;
    try {
      // 1. Get all students that belong to the classroom
      final students = await UserService.getStudentByClass(classroomId);
      if (students.isEmpty) {
        averageClassProgress.value = 0.0;
        return;
      }

      final studentIds = students.map((s) => s.id!).toList();
      final totalActivities = _getAllActivityIds().length;
      if (totalActivities == 0) {
        averageClassProgress.value = 0.0;
        return;
      }

      // ------------------------------------------------------------
      // 2. BATCH FETCH all StudentStudyProgramRelation docs
      // ------------------------------------------------------------
      final List<StudentStudyProgramRelation> relations = [];

      // Chunk IDs into groups of 10 (Firestore whereIn limit)
      final chunkedIds = AppHelper.chunkList(studentIds, 10);

      for (final chunk in chunkedIds) {
        final snapshot = await firestoreRefs.studentStudyProgramRelationRef
            .where('studentId', whereIn: chunk) // <-- batch
            .where('studyProgramId', isEqualTo: studyProgramId) // <-- same program
            .get();

        relations.addAll(
          snapshot.docs.map((doc) => StudentStudyProgramRelation.fromFirestore(doc)),
        );
      }

      // ------------------------------------------------------------
      // 3. Build a lookup: studentId → learned activity count
      // ------------------------------------------------------------
      final Map<String, int> learnedCountMap = {};
      for (final rel in relations) {
        final learned = rel.activityProgress.where((p) => p.isLearned).length;
        learnedCountMap[rel.studentId] = learned;
      }

      // ------------------------------------------------------------
      // 4. Fill progress for EVERY student (0 if no relation)
      // ------------------------------------------------------------
      double totalProgress = 0.0;
      for (final student in students) {
        final learned = learnedCountMap[student.id] ?? 0;
        final progress = learned / totalActivities;
        studentProgress[student.id!] = progress;
        totalProgress += progress;
      }

      // ------------------------------------------------------------
      // 5. Average for the whole class
      // ------------------------------------------------------------
      averageClassProgress.value = totalProgress / students.length;
    } catch (e) {
      debugPrint('Error loading class progress: $e');
      averageClassProgress.value = 0.0;
    } finally {
      fetchingProgress.value = false;
    }
  }

  // Helper: Get all activity IDs in the study program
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

  int get totalActivities {
    return _getAllActivityIds().length;
  }

  double get ownProgress {
    if (user.value?.role != 'student') return 0.0;
    return learnedActivityIds.length / (totalActivities > 0 ? totalActivities : 1);
  }
}
