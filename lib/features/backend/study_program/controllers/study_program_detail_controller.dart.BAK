import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/models/module.dart';
import 'package:skulhub/models/learning_unit.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/firebase_service.dart';
import 'package:skulhub/utils/services/user_service.dart';
import '../../../../models/curriculum_entity.dart';
import '../../../../models/study_program.dart';

class StudyProgramDetailController extends GetxController {
  final String studyProgramId;
  final String classroomId;
  final FirestoreReferences firestoreRefs = Get.find<FirestoreReferences>();
  final RxBool isLoading = false.obs;
  final RxBool firstLoading = true.obs;
  final RxBool fetchingEntities = false.obs;
  final studyProgram = Rxn<StudyProgram>();
  final subject = Rxn<SubjectModel>();
  final author = Rxn<UserModel>();
  final RxList<CurriculumEntity> roots = <CurriculumEntity>[].obs;
  final RxString studyProgramName = 'Study Program'.obs;
  final RxList<Map<String, dynamic>> classes = <Map<String, dynamic>>[].obs;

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
      }
    } catch (e) {
      debugPrint('Error loading study program or subject: $e');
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
      debugPrint('Loaded ${classes.length} classes');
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
          id: module.id ?? 'unknown_${doc.id}',
          title: module.title.isNotEmpty ? module.title : 'Untitled Module',
          briefDescription: module.briefDescription,
          order: module.order ?? 0,
          data: module,
        );
      }).toList();

      final List<CurriculumEntity> units = unitSnapshot.docs.map((doc) {
        final unit = LearningUnit.fromFirestore(doc);
        return LearningUnitEntity(
          id: unit.id ?? 'unknown_${doc.id}',
          title: unit.title.isNotEmpty ? unit.title : 'Untitled Unit',
          briefDescription: unit.briefDescription,
          order: unit.order ?? 0,
          moduleId: unit.moduleId ?? '',
          data: unit,
        );
      }).toList();

      final List<CurriculumEntity> activities = activitySnapshot.docs.map((doc) {
        final activity = Activity.fromFirebase(doc);
        return ActivityEntity(
          id: activity.id ?? 'unknown_${doc.id}',
          title: activity.title.isNotEmpty ? activity.title : 'Untitled Activity',
          briefDescription: activity.briefDescription,
          order: activity.order ?? 0,
          moduleId: activity.moduleId ?? '',
          unitId: activity.unitId ?? '',
          data: activity,
        );
      }).toList();

      debugPrint('Loaded ${modules.length} modules, ${units.length} units, ${activities.length} activities');

      buildHierarchy(modules, units, activities);
    } catch (e) {
      debugPrint('Error loading entities: $e');
    } finally {
      fetchingEntities.value = false;
      firstLoading.value = false;
      roots.refresh();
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
      final moduleId = (activity as ActivityEntity).moduleId;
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

    debugPrint('Hierarchy built: ${roots.length} top-level nodes');
  }
}
