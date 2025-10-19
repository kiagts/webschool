import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/teracher/teaching_assignment_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

class TeachingAssignmentListController extends GetxController {
  final BuildContext context;
  TeachingAssignmentListController({required this.context});

  final dbRefs = Get.find<FirestoreReferences>();
  final items = RxList<TeachingAssignmentModel>([]);
  final subjects = RxList<SubjectModel>([]);
  final classrooms = RxList<ClassroomModel>([]);
  final teachers = RxList<UserModel>([]);
  final displayItems = RxList<TeachingAssignmentModel>([]);
  final selectedClassroom = Rxn<ClassroomModel>();
  final selectedTeacher = Rxn<UserModel>();
  final selectedSubject = Rxn<SubjectModel>();
  final searchQuery = ''.obs; // Reactive variable for search query
  String _lastSearchQuery = ''; // Track last search query to detect changes
  DocumentSnapshot? _lastDocument; // For server-side pagination
  final isLoading = RxBool(false);
  final firstLoading = RxBool(true);
  final currentPage = 1.obs;
  final hasMorePages = RxBool(false);
  final totalAssignments = RxInt(0); // Statistic for total assignments
  int pageSize = 20; // Match StudentAdmissionListController
  Rxn<UserModel> user = Get.find<UserController>().userData;
  final InstitutionSettingController setting = Get.find();

  @override
  void onInit() {
    super.onInit();
    // Listen for search query changes to reset pagination
    searchQuery.listen((query) {
      if (query != _lastSearchQuery) {
        _lastSearchQuery = query;
        currentPage.value = 1;
        _lastDocument = null;
        displayItems.clear();
        firstLoading.value = true;
        getData();
      }
    });
    getData();
  }

  Future<void> getData() async {
    if (isLoading.value) return;
    isLoading.value = true;

    try {
      // Build base query
      Query query = dbRefs.teachingAssignmentRef.where('running_year', isEqualTo: setting.schoolSetting.value?.runningYear).orderBy('teacher_id');
      if (selectedTeacher.value?.id != null) {
        query = query.where('teacher_id', isEqualTo: selectedTeacher.value?.id);
      }
      if (selectedClassroom.value?.id != null) {
        query = query.where('classroom_id', isEqualTo: selectedClassroom.value?.id);
      }
      if (selectedSubject.value?.id != null) {
        query = query.where('subject_id', isEqualTo: selectedSubject.value?.id);
      }
      if (searchQuery.value.trim().isNotEmpty) {
        query = query.where('search_index', arrayContains: searchQuery.value.trim().toLowerCase());
      }

      // Fetch statistics
      await _fetchStatistics();

      // Apply server-side pagination
      query = query.limit(pageSize);
      if (_lastDocument != null) {
        query = query.startAfterDocument(_lastDocument!);
      }

      QuerySnapshot querySnapshot = await query.get();
      debugPrint('Fetched ${querySnapshot.docs.length} teaching assignments');

      List<TeachingAssignmentModel> newItems = querySnapshot.docs.map((doc) => TeachingAssignmentModel.fromFirestore(doc)).toList();
      _lastDocument = querySnapshot.docs.isNotEmpty ? querySnapshot.docs.last : null;
      hasMorePages.value = querySnapshot.docs.length == pageSize;

      // Fetch related data for current page
      List<String> teacherIds = newItems.map((item) => item.teacherId ?? 'xxx').where((id) => id.isNotEmpty && id != 'xxx').toSet().toList();
      List<String> subjectIds = newItems.map((item) => item.subjectId ?? 'xxx').where((id) => id.isNotEmpty && id != 'xxx').toSet().toList();
      List<String> classroomIds = newItems.map((item) => item.classroomId ?? 'xxx').where((id) => id.isNotEmpty && id != 'xxx').toSet().toList();

      List<UserModel> newTeachers = [];
      List<SubjectModel> newSubjects = [];
      List<ClassroomModel> newClassrooms = [];

      if (teacherIds.isNotEmpty) {
        final existingTeacherIds = teachers.map((teacher) => teacher.id).toSet();
        final newTeacherIds = teacherIds.where((id) => !existingTeacherIds.contains(id)).toList();
        if (newTeacherIds.isNotEmpty) {
          newTeachers = await UserService.getUserByListId(newTeacherIds);
          teachers.addAll(newTeachers);
        }
      }

      if (subjectIds.isNotEmpty) {
        final existingSubjectIds = subjects.map((subject) => subject.id).toSet();
        final newSubjectIds = subjectIds.where((id) => !existingSubjectIds.contains(id)).toList();
        if (newSubjectIds.isNotEmpty) {
          newSubjects = await AcademyService.getSubjectByListId(newSubjectIds);
          subjects.addAll(newSubjects);
        }
      }

      if (classroomIds.isNotEmpty) {
        final existingClassroomIds = classrooms.map((classroom) => classroom.id).toSet();
        final newClassroomIds = classroomIds.where((id) => !existingClassroomIds.contains(id)).toList();
        if (newClassroomIds.isNotEmpty) {
          newClassrooms = await AcademyService.getClassroomByListId(newClassroomIds);
          classrooms.addAll(newClassrooms);
        }
      }

      // Check and update name and searchIndex
      await _updateNamesAndSearchIndex(newItems, newTeachers);

      // Update display items (replace for numbered pagination)
      displayItems.assignAll(newItems);

      firstLoading.value = false;
      isLoading.value = false;
    } catch (e) {
      debugPrint('Error fetching data: $e');
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('error_fetching_data').toSentenceCase());
      }
      firstLoading.value = false;
      isLoading.value = false;
    }
  }

  Future<void> _fetchStatistics() async {
    Query baseQuery = dbRefs.teachingAssignmentRef.where('running_year', isEqualTo: setting.schoolSetting.value?.runningYear);
    if (selectedTeacher.value?.id != null) {
      baseQuery = baseQuery.where('teacher_id', isEqualTo: selectedTeacher.value?.id);
    }
    if (selectedClassroom.value?.id != null) {
      baseQuery = baseQuery.where('classroom_id', isEqualTo: selectedClassroom.value?.id);
    }
    if (selectedSubject.value?.id != null) {
      baseQuery = baseQuery.where('subject_id', isEqualTo: selectedSubject.value?.id);
    }
    if (searchQuery.value.trim().isNotEmpty) {
      baseQuery = baseQuery.where('search_index', arrayContains: searchQuery.value.trim().toLowerCase());
    }

    QuerySnapshot totalSnapshot = await baseQuery.get();
    totalAssignments.value = totalSnapshot.size;

    debugPrint('Stats: Total=${totalAssignments.value}');
  }

  Future<void> _updateNamesAndSearchIndex(List<TeachingAssignmentModel> items, List<UserModel> newTeachers) async {
    WriteBatch batch = FirebaseFirestore.instance.batch();
    bool hasUpdates = false;

    for (var item in items) {
      final teacher = newTeachers.firstWhereOrNull((t) => t.id == item.teacherId) ?? teachers.firstWhereOrNull((t) => t.id == item.teacherId);
      if (teacher != null && (item.name != teacher.name || item.searchIndex == null || item.searchIndex!.isEmpty)) {
        final updatedAssignment = item.copyWith(
          name: teacher.name,
          searchIndex: AppHelper.searchIndexGenerator(teacher.name ?? ''),
        );
        batch.update(dbRefs.teachingAssignmentRef.doc(item.id), updatedAssignment.toFirestore(exceptNull: true));
        hasUpdates = true;
      }
    }

    if (hasUpdates) {
      try {
        await batch.commit();
        debugPrint('Batch updated names and searchIndex for teaching assignments');
      } catch (e) {
        debugPrint('Error during batch update: $e');
        if (context.mounted) {
          AppSnackbar.error(context, AppHelper.translate('error_updating_names').toSentenceCase());
        }
      }
    }
  }

  Future<void> refreshData() async {
    firstLoading.value = true;
    isLoading.value = false;
    _lastDocument = null;
    displayItems.clear();
    items.clear();
    teachers.clear();
    subjects.clear();
    classrooms.clear();
    searchQuery.value = '';
    await getData();
  }

  void nextPage() {
    if (hasMorePages.value) {
      currentPage.value++;
      getData();
    }
  }

  void previousPage() {
    if (currentPage.value > 1) {
      currentPage.value--;
      _lastDocument = null; // Reset to fetch from start
      displayItems.clear();
      getData();
    }
  }

  Future<bool> deleteData({required TeachingAssignmentModel data, required BuildContext context}) async {
    try {
      await dbRefs.teachingAssignmentRef.doc(data.id).delete();
      return true;
    } catch (e) {
      debugPrint('Error deleting teaching assignment: $e');
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('error_deleting_teaching_assignment').toSentenceCase());
      }
      return false;
    }
  }
}
