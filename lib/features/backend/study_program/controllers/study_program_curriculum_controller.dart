import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/models/curriculum/module.dart';
import 'package:skulhub/models/curriculum/learning_unit.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/curriculum/study_program.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:skulhub/controller/user_controller.dart';
import '../../../../models/curriculum/curriculum_entity.dart';

class StudyProgramCurriculumController extends GetxController {
  final String studyProgramId;
  final FirestoreReferences firestoreRefs = Get.find<FirestoreReferences>();
  final UserController userController = Get.find<UserController>();

  final RxBool isLoading = false.obs;
  final RxBool firstLoading = true.obs;
  final RxBool fetchingEntities = false.obs;
  final RxBool isRefreshing = false.obs;

  // Root nodes
  final RxList<CurriculumEntity> roots = <CurriculumEntity>[].obs;

  // SIGNAL TO FORCE REBUILD DEEP IN THE TREE
  final RxInt updateSignal = 0.obs;

  final studyProgram = Rxn<StudyProgram>();
  final RxSet<String> expandedNodeIds = <String>{}.obs;

  StudyProgramCurriculumController(this.studyProgramId);

  @override
  void onInit() {
    super.onInit();
    firestoreRefs.init().then((_) {
      loadStudyProgram();
      loadEntities();
    });
  }

  // --- Expansion Logic ---
  void toggleExpansion(String nodeId) {
    if (expandedNodeIds.contains(nodeId)) {
      expandedNodeIds.remove(nodeId);
    } else {
      expandedNodeIds.add(nodeId);
    }
  }

  bool isExpanded(String nodeId) => expandedNodeIds.contains(nodeId);

  void expandAll() {
    void traverse(List<CurriculumEntity> nodes) {
      for (var node in nodes) {
        if (node.type == CurriculumEntityType.module || node.type == CurriculumEntityType.learningUnit) {
          expandedNodeIds.add(node.id);
          if (node.children.isNotEmpty) traverse(node.children);
        }
      }
    }

    traverse(roots);
  }

  // --- Data Loading ---
  Future<void> loadStudyProgram() async {
    try {
      final doc = await firestoreRefs.studyProgramRef.doc(studyProgramId).get();
      if (doc.exists) {
        studyProgram.value = StudyProgram.fromFirestore(doc);
      }
    } catch (e) {
      debugPrint('Error loading study program: $e');
    }
  }

  Future<void> loadEntities() async {
    try {
      fetchingEntities.value = true;

      final moduleSnapshot = await firestoreRefs.learningModuleRef.where('studyProgramId', isEqualTo: studyProgramId).get();
      final unitSnapshot = await firestoreRefs.learningUnitRef.where('studyProgramId', isEqualTo: studyProgramId).get();
      final activitySnapshot = await firestoreRefs.activityRef.where('studyProgramId', isEqualTo: studyProgramId).get();

      final modules = moduleSnapshot.docs.map((doc) {
        final m = Module.fromFirestore(doc);
        return ModuleEntity(id: doc.id, title: m.title.isNotEmpty ? m.title : 'Untitled Module', order: m.order ?? 0, data: m);
      }).toList();

      final units = unitSnapshot.docs.map((doc) {
        final u = LearningUnit.fromFirestore(doc);
        return LearningUnitEntity(id: doc.id, title: u.title.isNotEmpty ? u.title : 'Untitled Unit', order: u.order ?? 0, moduleId: u.moduleId ?? '', data: u);
      }).toList();

      final activities = activitySnapshot.docs.map((doc) {
        final a = Activity.fromFirebase(doc);
        return ActivityEntity(id: doc.id, title: a.title.isNotEmpty ? a.title : 'Untitled Activity', order: a.order ?? 0, moduleId: a.moduleId ?? '', unitId: a.unitId ?? '', data: a);
      }).toList();

      buildHierarchy(modules, units, activities);

      if (firstLoading.value) expandAll();
    } catch (e) {
      debugPrint('Error loading entities: $e');
    } finally {
      fetchingEntities.value = false;
      firstLoading.value = false;
      roots.refresh();
    }
  }

  void buildHierarchy(List<CurriculumEntity> modules, List<CurriculumEntity> units, List<CurriculumEntity> activities) {
    modules.sort((a, b) => a.order.compareTo(b.order));
    units.sort((a, b) => a.order.compareTo(b.order));
    activities.sort((a, b) => a.order.compareTo(b.order));

    for (var m in modules) m.children.clear();
    for (var u in units) u.children.clear();

    final unassignedUnits = <CurriculumEntity>[];
    final unassignedActivities = <CurriculumEntity>[];

    // Assign Units -> Modules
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

    // Assign Activities -> Units OR Modules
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
      if (!assigned) unassignedActivities.add(activity);
    }

    final newRoots = [...modules, ...unassignedUnits, ...unassignedActivities];
    newRoots.sort((a, b) => a.order.compareTo(b.order));

    roots.assignAll(newRoots);
  }

  int getNodeLevel(CurriculumEntity node) {
    if (node.type == CurriculumEntityType.module) return 0;
    if (node.type == CurriculumEntityType.learningUnit) return 1;
    return 2;
  }

  // --- Move & Delete Logic ---

  Future<void> moveUp(CurriculumEntity entity, BuildContext context) async {
    if (entity.type == CurriculumEntityType.studyProgram) return;

    final parentChildren = entity.parent?.children ?? roots;
    final currentIndex = parentChildren.indexWhere((node) => node.id == entity.id);

    if (currentIndex <= 0) return;

    final prevNode = parentChildren[currentIndex - 1];

    if (getNodeLevel(entity) != getNodeLevel(prevNode)) {
      AppSnackbar.error(context, 'Cannot move: Items must be at the same level');
      return;
    }

    try {
      isRefreshing.value = true;

      // 1. Swap locally
      parentChildren[currentIndex] = prevNode;
      parentChildren[currentIndex - 1] = entity;

      // 2. TRIGGER UPDATES
      updateSignal.value++; // Updates deep tree items
      roots.refresh(); // Updates root list

      final batch = FirebaseFirestore.instance.batch();
      final currentDocRef = getDocRef(entity);
      final prevDocRef = getDocRef(prevNode);

      if (currentDocRef != null && prevDocRef != null) {
        batch.update(currentDocRef, {'order': currentIndex - 1});
        batch.update(prevDocRef, {'order': currentIndex});
        await batch.commit();
      }
    } catch (e) {
      AppSnackbar.error(context, 'Error moving up');
      loadEntities();
    } finally {
      isRefreshing.value = false;
    }
  }

  Future<void> moveDown(CurriculumEntity entity, BuildContext context) async {
    if (entity.type == CurriculumEntityType.studyProgram) return;

    final parentChildren = entity.parent?.children ?? roots;
    final currentIndex = parentChildren.indexWhere((node) => node.id == entity.id);

    if (currentIndex == -1 || currentIndex >= parentChildren.length - 1) return;

    final nextNode = parentChildren[currentIndex + 1];

    if (getNodeLevel(entity) != getNodeLevel(nextNode)) {
      AppSnackbar.error(context, 'Cannot move: Items must be at the same level');
      return;
    }

    try {
      isRefreshing.value = true;

      parentChildren[currentIndex] = nextNode;
      parentChildren[currentIndex + 1] = entity;

      // 2. TRIGGER UPDATES
      updateSignal.value++;
      roots.refresh();

      final batch = FirebaseFirestore.instance.batch();
      final currentDocRef = getDocRef(entity);
      final nextDocRef = getDocRef(nextNode);

      if (currentDocRef != null && nextDocRef != null) {
        batch.update(currentDocRef, {'order': currentIndex + 1});
        batch.update(nextDocRef, {'order': currentIndex});
        await batch.commit();
      }
    } catch (e) {
      AppSnackbar.error(context, 'Error moving down');
      loadEntities();
    } finally {
      isRefreshing.value = false;
    }
  }

  Future<bool> deleteEntity({required CurriculumEntity entity, required BuildContext context}) async {
    try {
      if (entity.type == CurriculumEntityType.studyProgram) return false;

      final docRef = getDocRef(entity);
      if (docRef == null) return false;

      if (entity.children.isNotEmpty) {
        AppSnackbar.error(context, AppHelper.translate('cannot_delete_entity_with_children').toSentenceCase());
        return false;
      }

      if (entity.parent != null) {
        entity.parent!.children.removeWhere((e) => e.id == entity.id);
      } else {
        roots.removeWhere((e) => e.id == entity.id);
      }

      updateSignal.value++;
      roots.refresh();

      await docRef.delete();

      if (entity.type == CurriculumEntityType.activity && entity.data.type == 'whiteboard') {
        firestoreRefs.whiteboardRef.doc(entity.id).delete();
      }

      return true;
    } catch (e) {
      print(e);
      loadEntities();
      return false;
    }
  }

  DocumentReference? getDocRef(CurriculumEntity node) {
    switch (node.type) {
      case CurriculumEntityType.module:
        return firestoreRefs.learningModuleRef.doc(node.id);
      case CurriculumEntityType.learningUnit:
        return firestoreRefs.learningUnitRef.doc(node.id);
      case CurriculumEntityType.activity:
        return firestoreRefs.activityRef.doc(node.id);
      default:
        return null;
    }
  }
}
