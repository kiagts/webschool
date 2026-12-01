// study_program_list_controller.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/curriculum/study_program.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/teracher/teaching_assignment_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_dialog.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class StudyProgramListController extends GetxController {
  final BuildContext context;
  StudyProgramListController({required this.context});

  Rxn<UserModel> user = Get.find<UserController>().userData;
  final dbRefs = Get.find<FirestoreReferences>();
  final items = RxList<StudyProgram>([]);
  final displayItems = RxList<StudyProgram>([]);

  final isLoading = RxBool(false);
  final totalItems = RxInt(0);
  final currentPage = 1.obs;
  final hasMorePages = RxBool(false);
  int pageSize = 20;

  final searchQuery = ''.obs;
  String _lastSearchQuery = '';

  // --- FILTER & VIEW STATE (MODULAR & ONE-CLICK) ---
  final selectedTeacherFilter = Rxn<UserModel>();
  final selectedSubjectFilter = Rxn<SubjectModel>();
  final selectedYearFilter = RxnString();
  final filterSubjects = <SubjectModel>[].obs;

  // 'grid' (3D Futuristic Cards) or 'table' (Clean Data Matrix)
  final RxString viewMode = 'grid'.obs;
  final RxBool show3DHeader = true.obs;

  @override
  void onInit() {
    super.onInit();
    getData();
    _loadFilterSubjects();
  }

  // Quick Telemetry Getters for 3D Command Header
  int get totalProgramsCount => items.length;

  int get uniqueSubjectsCount => items.map((e) => e.subjectId).where((id) => id.isNotEmpty).toSet().length;

  int get totalAssignedClassesCount => items.expand((e) => e.assignedClassIds).toSet().length;

  int get syllabusAttachedCount => items.where((e) => (e.syllabusUrl ?? '').isNotEmpty).length;

  List<String> get availableAcademicYears {
    final years = items.map((e) => e.academicYear).where((y) => y.trim().isNotEmpty).toSet().toList();
    years.sort((a, b) => b.compareTo(a));
    return years;
  }

  bool get hasActiveFilters => selectedTeacherFilter.value != null || selectedSubjectFilter.value != null || (selectedYearFilter.value != null && selectedYearFilter.value!.isNotEmpty) || searchQuery.value.trim().isNotEmpty;

  void clearAllFilters() {
    selectedTeacherFilter.value = null;
    selectedSubjectFilter.value = null;
    selectedYearFilter.value = null;
    searchQuery.value = '';
    currentPage.value = 1;
    updateDisplayItems();
  }

  void toggleSubjectQuickFilter(SubjectModel subject) {
    if (selectedSubjectFilter.value?.id == subject.id) {
      selectedSubjectFilter.value = null;
    } else {
      selectedSubjectFilter.value = subject;
    }
    currentPage.value = 1;
    updateDisplayItems();
  }

  void toggleYearQuickFilter(String year) {
    if (selectedYearFilter.value == year) {
      selectedYearFilter.value = null;
    } else {
      selectedYearFilter.value = year;
    }
    currentPage.value = 1;
    updateDisplayItems();
  }

  // Mengambil daftar Subject untuk filter BottomSheet & Quick Pills
  Future<void> _loadFilterSubjects() async {
    try {
      if (user.value?.role == 'admin') {
        final subs = await AcademyService.getSubject('');
        filterSubjects.assignAll(subs);
      } else {
        final teacherId = user.value?.id ?? '';
        final assignments = await dbRefs.teachingAssignmentRef.where('teacher_id', isEqualTo: teacherId).get();
        final subjectIds = assignments.docs.map((doc) => TeachingAssignmentModel.fromFirestore(doc).subjectId).where((id) => id != null).cast<String>().toSet().toList();

        if (subjectIds.isNotEmpty) {
          final subs = await AcademyService.getSubjectByListId(subjectIds);
          filterSubjects.assignAll(subs);
        }
      }
    } catch (e) {
      debugPrint('Error loading filter subjects: $e');
    }
  }

  Future<void> getData() async {
    if (isLoading.value) return;
    isLoading.value = true;

    try {
      Query query = dbRefs.studyProgramRef;

      if (user.value?.role != 'admin') {
        query = query.where('userId', isEqualTo: user.value?.id ?? 'xxx');
      }

      QuerySnapshot querySnapshot = await query.get();
      List<StudyProgram> fetchedItems = querySnapshot.docs.map<StudyProgram>((doc) => StudyProgram.fromFirestore(doc)).toList();

      bool needsMigration = fetchedItems.any(
        (item) => item.authorName == null || item.subjectName == null || item.searchIndex == null || (item.searchIndex ?? []).isEmpty,
      );
      if (needsMigration) await _runDenormalizationBatch(fetchedItems);

      items.assignAll(fetchedItems);
      items.sort((a, b) => a.name.compareTo(b.name));
      totalItems.value = items.length;

      updateDisplayItems();
    } catch (e) {
      debugPrint('Error fetching study programs: $e');
    } finally {
      isLoading.value = false;
      update();
    }
  }

  Future<void> _runDenormalizationBatch(List<StudyProgram> currentList) async {
    final userIdsToFetch = currentList.where((p) => p.authorName == null).map((p) => p.userId).toSet().toList();
    final subjectIdsToFetch = currentList.where((p) => p.subjectName == null).map((p) => p.subjectId).toSet().toList();

    List<UserModel> fetchedUsers = [];
    if (userIdsToFetch.isNotEmpty) {
      fetchedUsers = await UserService.getUserByListId(userIdsToFetch.cast<String>());
    }
    Map<String, String> userMap = {for (var u in fetchedUsers) u.id!: u.name ?? AppHelper.translate('unknown')};

    List<SubjectModel> fetchedSubjects = [];
    if (subjectIdsToFetch.isNotEmpty) {
      fetchedSubjects = await AcademyService.getSubjectByListId(subjectIdsToFetch.cast<String>());
    }
    Map<String, String> subjectMap = {for (var s in fetchedSubjects) s.id!: s.name ?? AppHelper.translate('unknown_subject')};

    var batch = FirebaseFirestore.instance.batch();
    int count = 0;

    for (int i = 0; i < currentList.length; i++) {
      var p = currentList[i];
      bool changed = false;

      String newAuthor = p.authorName ?? userMap[p.userId] ?? AppHelper.translate('unknown');
      String newSubject = p.subjectName ?? subjectMap[p.subjectId] ?? AppHelper.translate('unknown_subject');
      if (p.authorName == null || p.subjectName == null) changed = true;

      List<String> newIndex = _generateSearchIndex('${p.name} ${p.academicYear} $newAuthor $newSubject');
      if (p.searchIndex == null || p.searchIndex!.isEmpty) changed = true;

      if (changed) {
        currentList[i] = p.copyWith(
          authorName: newAuthor,
          subjectName: newSubject,
          searchIndex: newIndex,
        );
        batch.update(dbRefs.studyProgramRef.doc(p.id), {
          'authorName': newAuthor,
          'subjectName': newSubject,
          'searchIndex': newIndex,
        });
        count++;
      }

      if (count >= 400) {
        await batch.commit();
        batch = FirebaseFirestore.instance.batch();
        count = 0;
      }
    }
    if (count > 0) await batch.commit();
  }

  List<String> _generateSearchIndex(String text) {
    final Set<String> index = {};
    final words = text.toLowerCase().split(RegExp(r'\s+'));
    for (var word in words) {
      word = word.replaceAll(RegExp(r'[^a-z0-9]'), '');
      if (word.isEmpty) continue;
      index.add(word);
      if (word.length >= 3) {
        for (int i = 3; i <= word.length; i++) {
          index.add(word.substring(0, i));
        }
      }
    }
    return index.toList();
  }

  void updateDisplayItems() {
    if (_lastSearchQuery != searchQuery.value) {
      currentPage.value = 1;
      _lastSearchQuery = searchQuery.value;
    }

    List<StudyProgram> filteredItems = items.toList();

    if (searchQuery.value.trim().isNotEmpty) {
      final query = searchQuery.value.trim().toLowerCase();
      filteredItems = filteredItems.where((item) {
        final inSearchIdx = item.searchIndex?.contains(query) ?? false;
        final inTitle = item.name.toLowerCase().contains(query);
        final inSubj = (item.subjectName ?? '').toLowerCase().contains(query);
        final inAuthor = (item.authorName ?? '').toLowerCase().contains(query);
        return inSearchIdx || inTitle || inSubj || inAuthor;
      }).toList();
    }

    if (selectedTeacherFilter.value != null) {
      filteredItems = filteredItems.where((item) => item.userId == selectedTeacherFilter.value!.id || item.authorName == selectedTeacherFilter.value!.name).toList();
    }
    if (selectedSubjectFilter.value != null) {
      filteredItems = filteredItems.where((item) => item.subjectId == selectedSubjectFilter.value!.id || item.subjectName == selectedSubjectFilter.value!.name).toList();
    }
    if (selectedYearFilter.value != null && selectedYearFilter.value!.isNotEmpty) {
      filteredItems = filteredItems.where((item) => item.academicYear == selectedYearFilter.value).toList();
    }

    totalItems.value = filteredItems.length;

    int start = (currentPage.value - 1) * pageSize;
    final newDisplayList = filteredItems.skip(start).take(pageSize).toList();

    hasMorePages.value = (start + pageSize) < filteredItems.length;

    displayItems.assignAll(newDisplayList);
    update();
  }

  Future<Map<String, dynamic>> checkAssociatedData(String studyProgramId) async {
    try {
      final moduleSnapshot = await dbRefs.learningModuleRef.where('studyProgramId', isEqualTo: studyProgramId).get();
      final learningUnitSnapshot = await dbRefs.learningUnitRef.where('studyProgramId', isEqualTo: studyProgramId).get();
      final activitySnapshot = await dbRefs.activityRef.where('studyProgramId', isEqualTo: studyProgramId).get();

      return {
        'modules': moduleSnapshot.docs,
        'learningUnits': learningUnitSnapshot.docs,
        'activities': activitySnapshot.docs,
      };
    } catch (e) {
      return {'modules': [], 'learningUnits': [], 'activities': []};
    }
  }

  // --- FUNGSI HAPUS STUDY PROGRAM ---
  Future<void> deleteStudyProgram(String studyProgramId, BuildContext context) async {
    AppDialog.show(
      context: context,
      title: AppHelper.translate('confirm_deletion'),
      content: AppHelper.translate('confirm_delete_study_program'),
      confirmText: AppHelper.translate('yes'),
      cancelText: AppHelper.translate('no'),
      onConfirm: () async {
        final associatedData = await checkAssociatedData(studyProgramId);
        final modules = associatedData['modules'] as List<QueryDocumentSnapshot>;
        final learningUnits = associatedData['learningUnits'] as List<QueryDocumentSnapshot>;
        final activities = associatedData['activities'] as List<QueryDocumentSnapshot>;

        if (activities.isNotEmpty) {
          if (!context.mounted) return;
          AppSnackbar.error(
            context,
            AppHelper.translate('cannot_delete_study_program_active'),
          );
          return;
        }

        AppDialog.show(
          context: context,
          title: AppHelper.translate('final_confirmation'),
          content: AppHelper.translate('confirm_delete_study_program_full'),
          confirmText: AppHelper.translate('delete'),
          cancelText: AppHelper.translate('cancel'),
          onConfirm: () async {
            try {
              isLoading.value = true;
              final batch = FirebaseFirestore.instance.batch();
              batch.delete(dbRefs.studyProgramRef.doc(studyProgramId));
              for (var module in modules) {
                batch.delete(dbRefs.learningModuleRef.doc(module.id));
              }
              for (var unit in learningUnits) {
                batch.delete(dbRefs.learningUnitRef.doc(unit.id));
              }

              await batch.commit();

              if (!context.mounted) return;
              AppSnackbar.success(
                context,
                AppHelper.translate('study_program_deleted_successfully'),
              );
              isLoading.value = false;
              await refreshData();
            } catch (e) {
              if (!context.mounted) return;
              AppSnackbar.error(
                context,
                '${AppHelper.translate('failed_to_delete_data')}: $e',
              );
            } finally {
              isLoading.value = false;
            }
          },
        );
      },
    );
  }

  // --- FUNGSI SHARE STUDY PROGRAM ---
  Future<void> shareStudyProgram({
    required StudyProgram sourceProgram,
    required UserModel targetTeacher,
    required SubjectModel targetSubject,
    required List<String> selectedClassIds,
    required BuildContext context,
  }) async {
    isLoading.value = true;

    try {
      final batch = FirebaseFirestore.instance.batch();
      final now = Timestamp.now();

      final newProgramRef = dbRefs.studyProgramRef.doc();
      final newProgramId = newProgramRef.id;

      final duplicatedProgram = sourceProgram.copyWith(
        id: newProgramId,
        userId: targetTeacher.id,
        authorName: targetTeacher.name,
        subjectId: targetSubject.id,
        subjectName: targetSubject.name,
        assignedClassIds: selectedClassIds,
        createdAt: now,
        updatedAt: now,
        searchIndex: _generateSearchIndex(
          '${sourceProgram.name} ${sourceProgram.academicYear} ${targetTeacher.name} ${targetSubject.name}',
        ),
      );
      batch.set(newProgramRef, duplicatedProgram.toFirestore());

      final moduleSnapshot = await dbRefs.learningModuleRef.where('studyProgramId', isEqualTo: sourceProgram.id).get();
      Map<String, String> moduleIdMap = {};

      for (var modDoc in moduleSnapshot.docs) {
        final newModRef = dbRefs.learningModuleRef.doc();
        moduleIdMap[modDoc.id] = newModRef.id;

        final modData = modDoc.data() as Map<String, dynamic>;
        modData['id'] = newModRef.id;
        modData['studyProgramId'] = newProgramId;
        modData['userId'] = targetTeacher.id;
        modData['assignedClassIds'] = selectedClassIds;
        modData['createdAt'] = now;
        modData['updatedAt'] = now;

        batch.set(newModRef, modData);
      }

      final unitSnapshot = await dbRefs.learningUnitRef.where('studyProgramId', isEqualTo: sourceProgram.id).get();
      Map<String, String> unitIdMap = {};

      for (var unitDoc in unitSnapshot.docs) {
        final newUnitRef = dbRefs.learningUnitRef.doc();
        unitIdMap[unitDoc.id] = newUnitRef.id;

        final unitData = unitDoc.data() as Map<String, dynamic>;
        unitData['id'] = newUnitRef.id;
        unitData['studyProgramId'] = newProgramId;
        unitData['userId'] = targetTeacher.id;
        unitData['assignedClassIds'] = selectedClassIds;
        unitData['createdAt'] = now;
        unitData['updatedAt'] = now;

        if (unitData['moduleId'] != null && unitData['moduleId'] != '') {
          unitData['moduleId'] = moduleIdMap[unitData['moduleId']] ?? '';
        }

        batch.set(newUnitRef, unitData);
      }

      final activitySnapshot = await dbRefs.activityRef.where('studyProgramId', isEqualTo: sourceProgram.id).get();

      for (var actDoc in activitySnapshot.docs) {
        final newActRef = dbRefs.activityRef.doc();
        final actData = actDoc.data() as Map<String, dynamic>;

        final String activityType = actData['type'] ?? '';

        actData['id'] = newActRef.id;
        actData['studyProgramId'] = newProgramId;
        actData['userId'] = targetTeacher.id;
        actData['createdAt'] = now;
        actData['updatedAt'] = now;

        actData['settingsByClass'] = {};
        actData['classSchedules'] = {};
        actData['taskIsGroupTask'] = {};
        actData['taskGroups'] = {};

        if (activityType == 'task' || activityType == 'quiz') {
          actData['assignedClassIds'] = [];
        } else {
          actData['assignedClassIds'] = selectedClassIds;
        }

        if (actData['moduleId'] != null && actData['moduleId'] != '') {
          actData['moduleId'] = moduleIdMap[actData['moduleId']] ?? '';
        }
        if (actData['unitId'] != null && actData['unitId'] != '') {
          actData['unitId'] = unitIdMap[actData['unitId']] ?? '';
        }

        batch.set(newActRef, actData);
      }

      await batch.commit();

      if (!context.mounted) return;
      AppSnackbar.success(
        context,
        AppHelper.translate(
          'study_program_shared_successfully',
          args: [targetTeacher.name ?? ''],
        ),
      );
    } catch (e) {
      debugPrint('Error sharing study program: $e');
      if (!context.mounted) return;
      AppSnackbar.error(
        context,
        '${AppHelper.translate('failed_to_share_study_program')}: $e',
      );
    } finally {
      isLoading.value = false;
      await refreshData();
    }
  }

  Future<void> refreshData() async {
    currentPage.value = 1;
    selectedTeacherFilter.value = null;
    selectedSubjectFilter.value = null;
    selectedYearFilter.value = null;
    items.clear();
    displayItems.clear();
    isLoading.value = false;
    await getData();
  }

  void loadMore() {
    if (hasMorePages.value) {
      currentPage.value++;
      updateDisplayItems();
    }
  }
}
