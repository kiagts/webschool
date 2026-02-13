import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/curriculum/student_study_program_relation.dart';
import 'package:skulhub/models/curriculum/study_program.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/services/user_service.dart';

class ClassStudyProgramController extends GetxController {
  final BuildContext context;
  final String classroomId;
  ClassStudyProgramController({required this.context, required this.classroomId});

  Rxn<UserModel> user = Get.find<UserController>().userData;
  final dbRefs = Get.find<FirestoreReferences>();

  // Data
  final items = RxList<StudyProgram>([]);
  final authors = RxList<UserModel>([]);
  final subjects = RxList<SubjectModel>([]);

  // State
  final isLoading = RxBool(false);
  final searchQuery = ''.obs;
  // State Filter Mapel
  final selectedSubjectId = ''.obs;

  final RxMap<String, double> studyProgramProgress = <String, double>{}.obs;

  late TextEditingController searchTextController;
  Timer? _debounceTimer;

  @override
  void onInit() {
    super.onInit();
    searchTextController = TextEditingController();
    getData();
  }

  @override
  void onClose() {
    _debounceTimer?.cancel();
    searchTextController.dispose();
    super.onClose();
  }

  void onSearchTextChanged(String text) {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 500), () {
      searchQuery.value = text;
    });
  }

  void setSubjectFilter(String? id) {
    selectedSubjectId.value = id ?? '';
  }

  // --- LOGIC GROUPING + FILTERING + SORTING ---
  Map<String, List<StudyProgram>> get groupedItems {
    Map<String, List<StudyProgram>> grouped = {};

    // 1. Filter Text Search & Subject Selection
    List<StudyProgram> filtered = items.where((item) {
      bool matchSearch = true;
      bool matchSubject = true;

      if (searchQuery.value.isNotEmpty) {
        matchSearch = item.name.toLowerCase().contains(searchQuery.value.toLowerCase());
      }

      if (selectedSubjectId.value.isNotEmpty) {
        matchSubject = item.subjectId == selectedSubjectId.value;
      }

      return matchSearch && matchSubject;
    }).toList();

    // 2. Grouping logic
    for (var item in filtered) {
      final sId = item.subjectId;
      final tId = item.userId;
      final key = "$sId|$tId";

      if (!grouped.containsKey(key)) {
        grouped[key] = [];
      }
      grouped[key]!.add(item);
    }

    // 3. SORTING BERDASARKAN NAMA MAPEL (A-Z)
    // Kita ambil entries map, sort, lalu masukkan kembali ke Map baru.
    var sortedEntries = grouped.entries.toList()
      ..sort((a, b) {
        // Parse ID dari Key "subjectId|teacherId"
        final subjectIdA = a.key.split('|')[0];
        final subjectIdB = b.key.split('|')[0];

        // Ambil Nama Mapel dari List Subject
        final nameA = getSubjectById(subjectIdA)?.name?.toLowerCase() ?? '';
        final nameB = getSubjectById(subjectIdB)?.name?.toLowerCase() ?? '';

        // Bandingkan String Nama
        return nameA.compareTo(nameB);
      });

    return Map.fromEntries(sortedEntries);
  }

  SubjectModel? getSubjectById(String id) => subjects.firstWhereOrNull((s) => s.id == id);
  UserModel? getAuthorById(String id) => authors.firstWhereOrNull((a) => a.id == id);

  Future<void> getData() async {
    if (isLoading.value) return;
    isLoading.value = true;

    try {
      List<SubjectModel> classroomSubjects = user.value?.role == 'teacher' ? await AcademyService.getSubjectTAByClass(classId: classroomId, teacherId: user.value?.id ?? 'xxx') : await AcademyService.getSubjectTAByClass(classId: classroomId);
      subjects.assignAll(classroomSubjects);

      Query query = dbRefs.studyProgramRef.where('assignedClassIds', arrayContains: classroomId);
      if (user.value?.role == 'teacher') {
        query = query.where('userId', isEqualTo: user.value?.id ?? 'xxx');
      }

      QuerySnapshot querySnapshot = await query.get();
      final fetchedItems = querySnapshot.docs.map<StudyProgram>((doc) => StudyProgram.fromFirestore(doc)).toList();
      fetchedItems.sort((a, b) => a.name.compareTo(b.name));
      items.assignAll(fetchedItems);

      await _fetchAuthorsForItems(fetchedItems);

      if (user.value?.role == 'student') {
        await loadStudentProgress();
      }
    } catch (e) {
      debugPrint('Error fetching data: $e');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> _fetchAuthorsForItems(List<StudyProgram> items) async {
    final existingIds = authors.map((a) => a.id).toSet();
    final neededIds = items.map((p) => p.userId).toSet().where((id) => !existingIds.contains(id)).toList();
    if (neededIds.isNotEmpty) {
      authors.addAll(await UserService.getUserByListId(neededIds));
    }
  }

  Future<void> loadStudentProgress() async {
    if (user.value?.role != 'student') return;
    studyProgramProgress.clear();
    try {
      final sId = user.value!.id!;
      final pIds = items.map((p) => p.id).toList();
      if (pIds.isEmpty) return;

      final chunks = <List<String>>[];
      for (var i = 0; i < pIds.length; i += 10) {
        chunks.add(pIds.sublist(i, i + 10 > pIds.length ? pIds.length : i + 10));
      }

      final List<StudentStudyProgramRelation> rels = [];
      for (final chunk in chunks) {
        final snap = await dbRefs.studentStudyProgramRelationRef.where('studentId', isEqualTo: sId).where('classroomId', isEqualTo: classroomId).where('studyProgramId', whereIn: chunk).get();
        rels.addAll(snap.docs.map((doc) => StudentStudyProgramRelation.fromFirestore(doc)));
      }

      for (final p in items) {
        final r = rels.firstWhereOrNull((x) => x.studyProgramId == p.id);
        if (r != null) {
          final total = await _countTotalActivities(p.id);
          final done = r.activityProgress.where((x) => x.isLearned).length;
          studyProgramProgress[p.id] = total > 0 ? done / total : 0.0;
        } else {
          studyProgramProgress[p.id] = 0.0;
        }
      }
    } catch (e) {
      debugPrint('Error progress: $e');
    }
  }

  Future<int> _countTotalActivities(String studyProgramId) async {
    try {
      final snap = await dbRefs.activityRef.where('studyProgramId', isEqualTo: studyProgramId).where('assignedClassIds', arrayContains: classroomId).count().get();
      return snap.count ?? 0;
    } catch (e) {
      return 0;
    }
  }

  Future<void> refreshData() async {
    items.clear();
    authors.clear();
    subjects.clear();
    studyProgramProgress.clear();
    await getData();
  }
}
