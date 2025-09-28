import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/models/module.dart';
import 'package:skulhub/models/learning_unit.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:flutter_fancy_tree_view2/flutter_fancy_tree_view2.dart';
import '../../../../models/curriculum_entity.dart';

class StudyProgramDetailController extends GetxController {
  final String studyProgramId;
  final FirestoreReferences firestoreRefs = Get.find<FirestoreReferences>();
  final RxBool isLoading = false.obs;
  final RxBool firstLoading = true.obs;
  final RxBool fetchingEntities = false.obs;

  final RxList<CurriculumEntity> roots = <CurriculumEntity>[].obs;
  late final TreeController<CurriculumEntity> treeController;
  final RxString studyProgramName = 'Study Program'.obs;
  final RxList<Map<String, dynamic>> classes = <Map<String, dynamic>>[].obs;

  // Map to store expansion state of nodes
  final Map<String, bool> _expansionState = {};

  StudyProgramDetailController(this.studyProgramId) {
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
      debugPrint('Error loading study program name: $e');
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
      // Restore expansion state after rebuilding
      _restoreExpansionState();
    }
  }

  void buildHierarchy(List<CurriculumEntity> modules, List<CurriculumEntity> units, List<CurriculumEntity> activities) {
    final root = StudyProgramEntity(
      id: studyProgramId,
      title: studyProgramName.value,
      order: 0,
      briefDescription: null, // Add briefDescription if available from StudyProgram
    );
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
    debugPrint('Hierarchy built: ${root.children.length} top-level nodes');
  }
}
