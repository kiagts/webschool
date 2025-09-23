import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/models/module.dart';
import 'package:skulhub/models/learning_unit.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:flutter_fancy_tree_view2/flutter_fancy_tree_view2.dart';
import '../components/curriculum_entity.dart';

import '../../activity/views/activity_form_screen.dart';
import '../../learning_unit/views/learning_unit_form_screen.dart';
import '../../module/views/module_form_screen.dart';

class StudyProgramCurriculumController extends GetxController {
  final String studyProgramId;
  final FirestoreReferences firestoreRefs = FirestoreReferences.instance;
  final UserController userController = Get.find<UserController>();
  final RxBool isLoading = false.obs;
  final RxBool firstLoading = true.obs;
  final RxBool fetchingEntities = false.obs;
  final RxBool isRefreshing = false.obs;

  final RxList<CurriculumEntity> roots = <CurriculumEntity>[].obs;
  late final TreeController<CurriculumEntity> treeController;
  final RxString studyProgramName = 'Study Program'.obs;
  final RxList<Map<String, dynamic>> classes = <Map<String, dynamic>>[].obs;

  // Map to store expansion state of nodes
  final Map<String, bool> _expansionState = {};

  StudyProgramCurriculumController(this.studyProgramId) {
    treeController = TreeController<CurriculumEntity>(
      roots: roots,
      childrenProvider: (CurriculumEntity node) => node.children,
      parentProvider: (CurriculumEntity node) => node.parent,
    );
  }

  @override
  void onInit() {
    super.onInit();
    firestoreRefs.init().then((_) {
      loadStudyProgramName();
      loadClasses();
      loadEntities();
    });
  }

  @override
  void onClose() {
    treeController.dispose();
    super.onClose();
  }

  // Save the current expansion state of all nodes
  void _saveExpansionState() {
    _expansionState.clear();
    void traverse(CurriculumEntity node) {
      _expansionState[node.id] = treeController.getExpansionState(node);
      for (var child in node.children) {
        traverse(child);
      }
    }

    for (var root in roots) {
      traverse(root);
    }
  }

  // Restore the expansion state of all nodes, defaulting to expanded if no prior state
  void _restoreExpansionState() {
    void traverse(CurriculumEntity node) {
      // Default to expanded if no prior state exists
      if (!_expansionState.containsKey(node.id) || _expansionState[node.id]!) {
        treeController.expand(node);
      } else {
        treeController.collapse(node);
      }
      for (var child in node.children) {
        traverse(child);
      }
    }

    for (var root in roots) {
      traverse(root);
    }
  }

  Future<void> loadStudyProgramName() async {
    try {
      final doc = await firestoreRefs.studyProgramRef.doc(studyProgramId).get();
      if (doc.exists) {
        final data = doc.data() as Map<String, dynamic>? ?? {};
        studyProgramName.value = data['name'] as String? ?? 'Study Program';
      }
    } catch (e) {
      print('Error loading study program name: $e');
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
      print('Loaded ${classes.length} classes');
    } catch (e) {
      print('Error loading classes: $e');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> loadEntities() async {
    try {
      // Save expansion state before rebuilding
      _saveExpansionState();

      fetchingEntities.value = true;
      final moduleSnapshot = await firestoreRefs.learningModuleRef.where('studyProgramId', isEqualTo: studyProgramId).get();
      final unitSnapshot = await firestoreRefs.learningUnitRef.where('studyProgramId', isEqualTo: studyProgramId).get();
      final activitySnapshot = await firestoreRefs.activityRef.where('studyProgramId', isEqualTo: studyProgramId).get();

      final List<CurriculumEntity> modules = moduleSnapshot.docs.map((doc) {
        final module = Module.fromFirestore(doc);
        return ModuleEntity(
          id: module.id ?? 'unknown_${doc.id}',
          title: module.title.isNotEmpty ? module.title : 'Untitled Module',
          order: module.order ?? 0,
          data: module,
        );
      }).toList();

      final List<CurriculumEntity> units = unitSnapshot.docs.map((doc) {
        final unit = LearningUnit.fromFirestore(doc);
        return LearningUnitEntity(
          id: unit.id ?? 'unknown_${doc.id}',
          title: unit.title.isNotEmpty ? unit.title : 'Untitled Unit',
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
          order: activity.order ?? 0,
          moduleId: activity.moduleId ?? '',
          unitId: activity.unitId ?? '',
          data: activity,
        );
      }).toList();

      print('Loaded ${modules.length} modules, ${units.length} units, ${activities.length} activities');

      buildHierarchy(modules, units, activities);
    } catch (e) {
      print('Error loading entities: $e');
    } finally {
      fetchingEntities.value = false;
      firstLoading.value = false;
      roots.refresh();
      // Restore expansion state after rebuilding
      _restoreExpansionState();
    }
  }

  void buildHierarchy(List<CurriculumEntity> modules, List<CurriculumEntity> units, List<CurriculumEntity> activities) {
    final root = StudyProgramEntity(id: studyProgramId, title: studyProgramName.value, order: 0);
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

    for (var module in modules) {
      module.parent = root;
      root.children.add(module);
    }

    for (var unit in unassignedUnits) {
      unit.parent = root;
      root.children.add(unit);
    }

    for (var activity in unassignedActivities) {
      activity.parent = root;
      root.children.add(activity);
    }

    roots.clear();
    roots.add(root);

    // Expand all nodes by default after building hierarchy
    treeController.expandAll();
    treeController.rebuild();
    print('Hierarchy built: ${root.children.length} top-level nodes');
  }

  CurriculumEntity? findEntityById(String id, CurriculumEntity node) {
    if (node.id == id) return node;
    for (var child in node.children) {
      final found = findEntityById(id, child);
      if (found != null) return found;
    }
    return null;
  }

  Future<void> moveUp(CurriculumEntity entity, BuildContext context) async {
    if (entity.type == CurriculumEntityType.studyProgram) {
      AppSnackbar.error(context, 'Cannot move the study program root');
      return;
    }
    final parent = entity.parent;
    if (parent == null) {
      AppSnackbar.error(context, 'No parent found for this entity');
      return;
    }

    final siblings = parent.children;
    final currentIndex = siblings.indexWhere((node) => node.id == entity.id);
    if (currentIndex <= 0) {
      AppSnackbar.info(context, 'Already at the top');
      return;
    }

    final prevNode = siblings[currentIndex - 1];
    if (entity.level != prevNode.level) {
      AppSnackbar.error(context, 'Cannot move: Items must be at the same level (${entity.level} vs ${prevNode.level})');
      print('Move up failed: Entity ${entity.id} (level ${entity.level}) cannot swap with ${prevNode.id} (level ${prevNode.level})');
      return;
    }

    try {
      isRefreshing.value = true;
      final batch = FirebaseFirestore.instance.batch();
      final currentDocRef = getDocRef(entity);
      final prevDocRef = getDocRef(prevNode);

      if (currentDocRef != null && prevDocRef != null) {
        batch.update(currentDocRef, {'order': currentIndex - 1});
        batch.update(prevDocRef, {'order': currentIndex});
      }

      siblings.remove(entity);
      siblings.insert(currentIndex - 1, entity);

      await batch.commit();
      treeController.rebuild();
      print('Firestore updated for move up: ${entity.id}');
    } catch (e) {
      print('Error moving up: $e');
      AppSnackbar.error(context, 'Error moving up: $e');
    } finally {
      isRefreshing.value = false;
    }
  }

  Future<void> moveDown(CurriculumEntity entity, BuildContext context) async {
    if (entity.type == CurriculumEntityType.studyProgram) {
      AppSnackbar.error(context, 'Cannot move the study program root');
      return;
    }
    final parent = entity.parent;
    if (parent == null) {
      AppSnackbar.error(context, 'No parent found for this entity');
      return;
    }

    final siblings = parent.children;
    final currentIndex = siblings.indexWhere((node) => node.id == entity.id);
    if (currentIndex >= siblings.length - 1) {
      AppSnackbar.info(context, 'Already at the bottom');
      return;
    }

    final nextNode = siblings[currentIndex + 1];
    if (entity.level != nextNode.level) {
      AppSnackbar.error(context, 'Cannot move: Items must be at the same level (${entity.level} vs ${nextNode.level})');
      print('Move down failed: Entity ${entity.id} (level ${entity.level}) cannot swap with ${nextNode.id} (level ${nextNode.level})');
      return;
    }

    try {
      isRefreshing.value = true;
      final batch = FirebaseFirestore.instance.batch();
      final currentDocRef = getDocRef(entity);
      final nextDocRef = getDocRef(nextNode);

      if (currentDocRef != null && nextDocRef != null) {
        batch.update(currentDocRef, {'order': currentIndex + 1});
        batch.update(nextDocRef, {'order': currentIndex});
      }

      siblings.remove(entity);
      siblings.insert(currentIndex + 1, entity);

      await batch.commit();
      treeController.rebuild();
      print('Firestore updated for move down: ${entity.id}');
    } catch (e) {
      print('Error moving down: $e');
      AppSnackbar.error(context, 'Error moving down: $e');
    } finally {
      isRefreshing.value = false;
    }
  }

  void editEntity(CurriculumEntity entity) {
    final data = entity.data;
    final type = entity.type;
    switch (type) {
      case CurriculumEntityType.module:
        AppRoutes.pushGlobalScreen(
          child: ModuleFormScreen(studyProgramId: studyProgramId, moduleId: data.id),
          type: TransitionType.slideFromBottom,
        ).then((_) => loadEntities());
        break;
      case CurriculumEntityType.learningUnit:
        AppRoutes.pushGlobalScreen(
          child: LearningUnitFormScreen(studyProgramId: studyProgramId, learningUnitId: data.id),
          type: TransitionType.slideFromBottom,
        ).then((_) => loadEntities());
        break;
      case CurriculumEntityType.activity:
        AppRoutes.pushGlobalScreen(
          child: ActivityFormScreen(studyProgramId: studyProgramId, activityId: data.id),
          type: TransitionType.slideFromBottom,
        ).then((_) => loadEntities());
        break;
      default:
        break;
    }
  }

  Future<bool> deleteEntity({required CurriculumEntity entity, required BuildContext context}) async {
    try {
      if (entity.type == CurriculumEntityType.studyProgram) {
        AppSnackbar.error(context, 'Cannot move the study program root');
        return false;
      }
      final docRef = getDocRef(entity);
      if (docRef == null) {
        print('Error: No document reference found for entity ${entity.id}');
        return false;
      }

      if (entity.children.isNotEmpty) {
        AppSnackbar.error(context, AppHelper.translate('cannot_delete_entity_with_children').toSentenceCase());
        return false;
      }

      entity.parent?.children.remove(entity);
      await docRef.delete();

      await loadEntities();
      print('Successfully deleted ${entity.type} with ID ${entity.id}');
      return true;
    } catch (e) {
      print('Error deleting entity: $e');
      return false;
    }
  }

  DocumentReference? getDocRef(CurriculumEntity node) {
    final data = node.data;
    final type = node.type;
    switch (type) {
      case CurriculumEntityType.module:
        return firestoreRefs.learningModuleRef.doc(data.id);
      case CurriculumEntityType.learningUnit:
        return firestoreRefs.learningUnitRef.doc(data.id);
      case CurriculumEntityType.activity:
        return firestoreRefs.activityRef.doc(data.id);
      default:
        return null;
    }
  }
}
