import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/activity/activity.dart';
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
  // Cache activities agar tidak fetch ulang (Map<StudyProgramId, List<Activity>>)
  final Map<String, List<Activity>> _cachedActivities = {};

  final authors = RxList<UserModel>([]);
  final subjects = RxList<SubjectModel>([]);

  // State
  final isLoading = RxBool(false);
  final searchQuery = ''.obs;
  final selectedSubjectId = ''.obs;

  // --- PROGRESS STATE ---
  // Class Completion Rate: (Activity Finished di Kelas / Total Activity)
  // Berlaku SAMA untuk Guru, Admin, dan Siswa (Menunjukkan progress silabus).
  final RxMap<String, double> completionRate = <String, double>{}.obs;

  // Missing Activities (Student Only):
  // Jumlah aktivitas yang sudah 'finished' di kelas tapi belum dikerjakan Siswa
  final RxMap<String, int> missingActivities = <String, int>{}.obs;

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

  // --- LOGIC GROUPING ---
  Map<String, List<StudyProgram>> get groupedItems {
    Map<String, List<StudyProgram>> grouped = {};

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

    for (var item in filtered) {
      final key = "${item.subjectId}|${item.userId}";
      if (!grouped.containsKey(key)) grouped[key] = [];
      grouped[key]!.add(item);
    }

    var sortedEntries = grouped.entries.toList()
      ..sort((a, b) {
        final nameA = getSubjectById(a.key.split('|')[0])?.name?.toLowerCase() ?? '';
        final nameB = getSubjectById(b.key.split('|')[0])?.name?.toLowerCase() ?? '';
        return nameA.compareTo(nameB);
      });

    return Map.fromEntries(sortedEntries);
  }

  SubjectModel? getSubjectById(String id) => subjects.firstWhereOrNull((s) => s.id == id);
  UserModel? getAuthorById(String id) => authors.firstWhereOrNull((a) => a.id == id);

  Future<void> getData() async {
    if (isLoading.value) return;
    isLoading.value = true;
    _cachedActivities.clear();

    try {
      // 1. Fetch Subjects
      List<SubjectModel> classroomSubjects = user.value?.role == 'teacher' ? await AcademyService.getSubjectTAByClass(classId: classroomId, teacherId: user.value?.id ?? 'xxx') : await AcademyService.getSubjectTAByClass(classId: classroomId);
      subjects.assignAll(classroomSubjects);

      // 2. Fetch Study Programs
      Query query = dbRefs.studyProgramRef.where('assignedClassIds', arrayContains: classroomId);
      if (user.value?.role == 'teacher') {
        query = query.where('userId', isEqualTo: user.value?.id ?? 'xxx');
      }

      QuerySnapshot querySnapshot = await query.get();
      final fetchedItems = querySnapshot.docs.map<StudyProgram>((doc) => StudyProgram.fromFirestore(doc)).toList();
      fetchedItems.sort((a, b) => a.name.compareTo(b.name));
      items.assignAll(fetchedItems);

      // 3. Fetch Authors
      await _fetchAuthorsForItems(fetchedItems);

      // 4. Calculate Logic
      await _fetchActivitiesAndCalculateCompletion();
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

  /// Logic:
  /// - Class Completion = (Activity Finished di Class) / Total Activity
  /// - Missing = (Activity Finished di Class) && (Student Not Learned)
  Future<void> _fetchActivitiesAndCalculateCompletion() async {
    completionRate.clear();
    missingActivities.clear();

    // A. Siapkan data Relation jika user adalah Siswa (untuk hitung Missing)
    List<StudentStudyProgramRelation> studentRelations = [];
    if (user.value?.role == 'student' && items.isNotEmpty) {
      final sId = user.value!.id!;
      final pIds = items.map((p) => p.id).toList();

      // Batch fetch relations
      final chunks = <List<String>>[];
      for (var i = 0; i < pIds.length; i += 10) {
        chunks.add(pIds.sublist(i, i + 10 > pIds.length ? pIds.length : i + 10));
      }

      for (final chunk in chunks) {
        final snap = await dbRefs.studentStudyProgramRelationRef.where('studentId', isEqualTo: sId).where('classroomId', isEqualTo: classroomId).where('studyProgramId', whereIn: chunk).get();
        studentRelations.addAll(snap.docs.map((doc) => StudentStudyProgramRelation.fromFirestore(doc)));
      }
    }

    // B. Loop per Program
    await Future.wait(
      items.map((program) async {
        try {
          // 1. Fetch Activity (Flat list assigned to this class)
          final snap = await dbRefs.activityRef.where('studyProgramId', isEqualTo: program.id).where('assignedClassIds', arrayContains: classroomId).get();

          // Gunakan Activity.fromFirebase seperti di model
          final activities = snap.docs.map((doc) => Activity.fromFirebase(doc)).toList();
          _cachedActivities[program.id] = activities;

          int totalActivities = activities.length;
          if (totalActivities == 0) {
            completionRate[program.id] = 0.0;
            return; // Skip calculation
          }

          // 2. Hitung Class Completion (FINISHED / TOTAL) -> BERLAKU UNTUK SEMUA ROLE
          int classFinishedCount = 0;
          for (var act in activities) {
            // Ambil settings spesifik kelas ini
            final settings = act.settingsByClass[classroomId];

            // Logic kunci dari StudyProgramDetailController:
            // Progress dihitung jika status == 'finished'
            if (settings != null && settings.status == 'finished') {
              classFinishedCount++;
            }
          }

          print('program ${program.id}');
          print('class finished $classFinishedCount');
          print('total activities $totalActivities');

          // Update completionRate
          completionRate[program.id] = classFinishedCount / totalActivities;

          // 3. Hitung Missing (KHUSUS SISWA)
          if (user.value?.role == 'student') {
            // Cari relasi siswa untuk program ini
            final relation = studentRelations.firstWhereOrNull((r) => r.studyProgramId == program.id);

            int missingCount = 0;
            for (var act in activities) {
              final settings = act.settingsByClass[classroomId];

              // Syarat Missing:
              // A. Aktivitas sudah dianggap 'finished' di kelas (Wajib dikerjakan)
              if (settings != null && settings.status == 'finished') {
                // B. Cek apakah Siswa sudah 'isLearned'
                bool isLearned = false;
                if (relation != null) {
                  final prog = relation.activityProgress.firstWhereOrNull((ap) => ap.activityId == act.id);
                  if (prog != null && prog.isLearned) isLearned = true;
                }

                // Jika sudah selesai di kelas TAPI siswa belum belajar -> Missing
                if (!isLearned) missingCount++;
              }
            }
            missingActivities[program.id] = missingCount;
          }
        } catch (e) {
          debugPrint('Error calc for ${program.id}: $e');
          completionRate[program.id] = 0.0;
        }
      }),
    );
  }

  Future<void> refreshData() async {
    items.clear();
    authors.clear();
    subjects.clear();
    completionRate.clear();
    missingActivities.clear();
    _cachedActivities.clear();
    await getData();
  }
}
