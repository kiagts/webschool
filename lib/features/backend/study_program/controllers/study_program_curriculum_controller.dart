import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/models/module.dart';
import 'package:skulhub/models/learning_unit.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/reference/firebase_reference.dart';

import '../../activity/views/activity_form_screen.dart';
import '../../learning_unit/views/learning_unit_form_screen.dart';
import '../../module/views/module_form_screen.dart';

enum CurriculumEntityType { module, learningUnit, activity }

class StudyProgramCurriculumController extends GetxController {
  final String studyProgramId;
  final FirestoreReferences firestoreRefs = FirestoreReferences.instance;
  final RxBool isLoading = false.obs;
  final RxBool firstLoading = true.obs;
  final RxString sortBy = 'order'.obs;
  final RxBool sortAscending = true.obs;

  // Data lists
  final RxList<Map<String, dynamic>> entities = <Map<String, dynamic>>[].obs;
  final RxList<Map<String, dynamic>> classes = <Map<String, dynamic>>[].obs;

  StudyProgramCurriculumController(this.studyProgramId);

  @override
  void onInit() {
    super.onInit();
    firestoreRefs.init().then((_) {
      loadClasses();
      loadEntities();
    });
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
      isLoading.value = true;
      final moduleSnapshot = await firestoreRefs.learningModuleRef.where('studyProgramId', isEqualTo: studyProgramId).get();
      final unitSnapshot = await firestoreRefs.learningUnitRef.where('studyProgramId', isEqualTo: studyProgramId).get();
      final activitySnapshot = await firestoreRefs.activityRef.where('studyProgramId', isEqualTo: studyProgramId).get();

      final List<Map<String, dynamic>> modules = moduleSnapshot.docs.map((doc) {
        final module = Module.fromFirestore(doc);
        return {
          'id': module.id ?? 'unknown_${doc.id}',
          'type': 'module',
          'data': module,
          'title': module.title.isNotEmpty ? module.title : 'Untitled Module',
          'order': module.order ?? 0,
          'level': 1,
          'parentId': null,
          'children': <Map<String, dynamic>>[],
          'moduleId': '',
        };
      }).toList();

      final List<Map<String, dynamic>> units = unitSnapshot.docs.map((doc) {
        final unit = LearningUnit.fromFirestore(doc);
        return {
          'id': unit.id ?? 'unknown_${doc.id}',
          'type': 'learningUnit',
          'data': unit,
          'title': unit.title.isNotEmpty ? unit.title : 'Untitled Unit',
          'order': unit.order ?? 0,
          'moduleId': unit.moduleId ?? '',
          'level': (unit.moduleId ?? '').isNotEmpty ? 2 : 1,
          'parentId': null,
          'children': <Map<String, dynamic>>[],
        };
      }).toList();

      final List<Map<String, dynamic>> activities = activitySnapshot.docs.map((doc) {
        final activity = Activity.fromFirebase(doc);
        return {
          'id': activity.id ?? 'unknown_${doc.id}',
          'type': 'activity',
          'data': activity,
          'title': activity.title.isNotEmpty ? activity.title : 'Untitled Activity',
          'order': activity.order ?? 0,
          'moduleId': activity.moduleId ?? '',
          'unitId': activity.unitId ?? '',
          'level': (activity.unitId ?? '').isNotEmpty ? 3 : ((activity.moduleId ?? '').isNotEmpty ? 2 : 1),
          'parentId': null,
          'children': <Map<String, dynamic>>[],
        };
      }).toList();

      print('Loaded ${modules.length} modules, ${units.length} units, ${activities.length} activities');

      buildHierarchy(modules, units, activities);
    } catch (e) {
      print('Error loading entities: $e');
    } finally {
      isLoading.value = false;
      firstLoading.value = false;
      entities.refresh();
    }
  }

  void buildHierarchy(List<Map<String, dynamic>> modules, List<Map<String, dynamic>> units, List<Map<String, dynamic>> activities) {
    modules.sort((a, b) => sortAscending.value ? (a['order'] as int).compareTo(b['order'] as int) : (b['order'] as int).compareTo(a['order'] as int));

    final unassignedUnits = <Map<String, dynamic>>[];
    for (var unit in units) {
      final moduleId = unit['moduleId'] as String;
      if (moduleId.isNotEmpty) {
        final module = modules.firstWhereOrNull((m) => m['id'] == moduleId);
        if (module != null) {
          unit['level'] = 2;
          unit['parentId'] = module['id'];
          (module['children'] as List<Map<String, dynamic>>).add(unit);
        } else {
          unit['level'] = 1;
          unit['parentId'] = null;
          unassignedUnits.add(unit);
        }
      } else {
        unit['level'] = 1;
        unit['parentId'] = null;
        unassignedUnits.add(unit);
      }
    }

    for (var module in modules) {
      final children = module['children'] as List<Map<String, dynamic>>;
      children.sort((a, b) => sortAscending.value ? (a['order'] as int).compareTo(b['order'] as int) : (b['order'] as int).compareTo(a['order'] as int));
      print('Module ${module['id']} has ${children.length} children (units)');
    }

    final unassignedActivities = <Map<String, dynamic>>[];
    for (var activity in activities) {
      final unitId = activity['unitId'] as String;
      final moduleId = activity['moduleId'] as String;
      bool assigned = false;

      if (unitId.isNotEmpty) {
        bool found = false;
        for (var module in modules) {
          final unit = (module['children'] as List<Map<String, dynamic>>).firstWhereOrNull((u) => u['id'] == unitId);
          if (unit != null) {
            activity['level'] = 3;
            activity['parentId'] = unit['id'];
            (unit['children'] as List<Map<String, dynamic>>).add(activity);
            assigned = true;
            found = true;
            break;
          }
        }
        if (!found) {
          final unit = unassignedUnits.firstWhereOrNull((u) => u['id'] == unitId);
          if (unit != null) {
            activity['level'] = unit['level'] + 1;
            activity['parentId'] = unit['id'];
            (unit['children'] as List<Map<String, dynamic>>).add(activity);
            assigned = true;
          }
        }
      } else if (moduleId.isNotEmpty) {
        final module = modules.firstWhereOrNull((m) => m['id'] == moduleId);
        if (module != null) {
          activity['level'] = 2;
          activity['parentId'] = module['id'];
          (module['children'] as List<Map<String, dynamic>>).add(activity);
          assigned = true;
        }
      }

      if (!assigned) {
        activity['level'] = 1;
        activity['parentId'] = null;
        unassignedActivities.add(activity);
      }
    }

    for (var module in modules) {
      for (var child in module['children'] as List<Map<String, dynamic>>) {
        if (child['type'] == 'learningUnit') {
          final unitChildren = child['children'] as List<Map<String, dynamic>>;
          unitChildren.sort((a, b) => sortAscending.value ? (a['order'] as int).compareTo(b['order'] as int) : (b['order'] as int).compareTo(a['order'] as int));
          print('Unit ${child['id']} has ${unitChildren.length} children (activities)');
        }
      }
    }

    unassignedUnits.sort((a, b) => sortAscending.value ? (a['order'] as int).compareTo(b['order'] as int) : (b['order'] as int).compareTo(a['order'] as int));
    unassignedActivities.sort((a, b) => sortAscending.value ? (a['order'] as int).compareTo(b['order'] as int) : (b['order'] as int).compareTo(a['order'] as int));

    entities.assignAll([...modules, ...unassignedUnits, ...unassignedActivities]);
    entities.sort((a, b) => sortAscending.value ? (a['order'] as int).compareTo(b['order'] as int) : (b['order'] as int).compareTo(a['order'] as int));

    print('Total top-level entities: ${entities.length}');
    print('Unassigned units: ${unassignedUnits.length}, Unassigned activities: ${unassignedActivities.length}');
  }

  Future<void> updateAllToFirestore(List<Map<String, dynamic>> list) async {
    try {
      isLoading.value = true;
      for (var e in list) {
        final docRef = getDocRef(e);
        if (docRef != null) {
          Map<String, dynamic> updateData = {
            'order': e['order'],
            'moduleId': e['moduleId'] ?? '',
            if (e['type'] == 'activity') 'unitId': e['unitId'] ?? '',
          };
          await docRef.update(updateData);
        }
        if (e['children'] != null && e['children'].isNotEmpty) {
          await updateAllToFirestore(e['children'] as List<Map<String, dynamic>>);
        }
      }
    } catch (e) {
      print('Error updating to Firestore: $e');
    } finally {
      isLoading.value = false;
    }
  }

  Map<String, dynamic>? findEntityById(String id, List<Map<String, dynamic>> entities) {
    for (var entity in entities) {
      if (entity['id'] == id) return entity;
      if (entity['children'] != null && (entity['children'] as List).isNotEmpty) {
        final found = findEntityById(id, entity['children'] as List<Map<String, dynamic>>);
        if (found != null) return found;
      }
    }
    return null;
  }

  Future<void> removeFromParent(Map<String, dynamic> entity) async {
    final parentId = entity['parentId'] as String?;
    if (parentId == null || parentId.isEmpty) return;
    final oldParent = findEntityById(parentId, entities);
    if (oldParent != null) {
      (oldParent['children'] as List<Map<String, dynamic>>).removeWhere((e) => e['id'] == entity['id']);
      await updateSiblingsOrder(oldParent['children'] as List<Map<String, dynamic>>);
    }
  }

  Future<void> updateSiblingsOrder(List<Map<String, dynamic>> siblings) async {
    try {
      WriteBatch batch = FirebaseFirestore.instance.batch();
      for (int i = 0; i < siblings.length; i++) {
        final entity = siblings[i];
        if (entity['order'] != i) {
          entity['order'] = i;
          final docRef = getDocRef(entity);
          if (docRef != null) {
            batch.update(docRef, {'order': i});
          }
        }
      }
      await batch.commit();
    } catch (e) {
      print('Error updating siblings order: $e');
    }
  }

  void editEntity(Map<String, dynamic> entity) {
    final data = entity['data'];
    switch (entity['type']) {
      case 'module':
        AppRoutes.pushGlobalScreen(
          child: ModuleFormScreen(studyProgramId: studyProgramId, moduleId: data.id),
          type: TransitionType.slideFromBottom,
        ).then((_) => loadEntities()); // Reload entities after edit to refresh UI
        break;
      case 'learningUnit':
        AppRoutes.pushGlobalScreen(
          child: LearningUnitFormScreen(studyProgramId: studyProgramId, learningUnitId: data.id),
          type: TransitionType.slideFromBottom,
        ).then((_) => loadEntities()); // Reload entities after edit to refresh UI
        break;
      case 'activity':
        AppRoutes.pushGlobalScreen(
          child: ActivityFormScreen(studyProgramId: studyProgramId, activityId: data.id),
          type: TransitionType.slideFromBottom,
        ).then((_) => loadEntities()); // Reload entities after edit to refresh UI
        break;
    }
  }

  Future<void> updateEntity(Map<String, dynamic> entity, String? newParentId, String newParentType) async {
    try {
      final docRef = getDocRef(entity);
      if (docRef == null) return;

      if (entity['type'] == 'module') return;

      Map<String, dynamic> updateData = {};

      if (newParentType == 'root') {
        updateData['moduleId'] = '';
        if (entity['type'] == 'activity') updateData['unitId'] = '';
      } else if (newParentType == 'module') {
        updateData['moduleId'] = newParentId ?? '';
        if (entity['type'] == 'activity') updateData['unitId'] = '';
      } else if (newParentType == 'learningUnit' && entity['type'] == 'activity') {
        updateData['unitId'] = newParentId ?? '';
        final parent = findEntityById(newParentId!, entities);
        updateData['moduleId'] = parent?['moduleId'] ?? '';
      }

      if (updateData.isNotEmpty) {
        await docRef.update(updateData);
      }
    } catch (e) {
      print('Error updating entity: $e');
    }
  }

  DocumentReference? getDocRef(Map<String, dynamic> entity) {
    final data = entity['data'];
    switch (entity['type']) {
      case 'module':
        return firestoreRefs.learningModuleRef.doc(data.id);
      case 'learningUnit':
        return firestoreRefs.learningUnitRef.doc(data.id);
      case 'activity':
        return firestoreRefs.activityRef.doc(data.id);
      default:
        return null;
    }
  }

  void refreshEntities() {
    entities.refresh();
  }
}
