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

class TeachingAssignmentGroup {
  final UserModel? teacher;
  final String teacherName;
  final List<TeachingAssignmentModel> assignments;
  final int totalWeeklyHours; // Added field

  TeachingAssignmentGroup({
    this.teacher,
    required this.teacherName,
    required this.assignments,
    required this.totalWeeklyHours,
  });
}

class TeachingAssignmentListController extends GetxController {
  final BuildContext context;
  TeachingAssignmentListController({required this.context});

  final dbRefs = Get.find<FirestoreReferences>();

  // Data Stores
  final items = RxList<TeachingAssignmentModel>([]);
  final subjects = RxList<SubjectModel>([]);
  final classrooms = RxList<ClassroomModel>([]);
  final teachers = RxList<UserModel>([]);

  // Grouping & Display
  final groupedItems = RxList<TeachingAssignmentGroup>([]);
  final displayGroups = RxList<TeachingAssignmentGroup>([]);

  // Filters
  final selectedClassroom = Rxn<ClassroomModel>();
  final selectedTeacher = Rxn<UserModel>();
  final selectedSubject = Rxn<SubjectModel>();
  final searchQuery = ''.obs;

  // State
  final isLoading = RxBool(false);
  final firstLoading = RxBool(true);

  // Client-Side Pagination
  final currentPage = 1.obs;
  final pageSize = 10;
  final hasMorePages = RxBool(false);
  final totalAssignments = RxInt(0);
  final totalGroups = RxInt(0);

  Rxn<UserModel> user = Get.find<UserController>().userData;
  final InstitutionSettingController setting = Get.find();

  @override
  void onInit() {
    super.onInit();
    searchQuery.listen((_) {
      refreshData();
    });
    getData();
  }

  Future<void> getData() async {
    if (isLoading.value) return;
    isLoading.value = true;

    try {
      Query query = dbRefs.teachingAssignmentRef.where('running_year', isEqualTo: setting.schoolSetting.value?.runningYear);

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

      QuerySnapshot querySnapshot = await query.get();
      List<TeachingAssignmentModel> allFetchedItems = querySnapshot.docs.map((doc) => TeachingAssignmentModel.fromFirestore(doc)).toList();

      totalAssignments.value = allFetchedItems.length;

      await _fetchRelatedData(allFetchedItems);
      await _updateNamesAndSearchIndex(allFetchedItems);
      _groupAndSortData(allFetchedItems);
      _updatePagination();
    } catch (e) {
      debugPrint('Error fetching data: $e');
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('error_fetching_data').toSentenceCase());
      }
    } finally {
      firstLoading.value = false;
      isLoading.value = false;
    }
  }

  Future<void> _fetchRelatedData(List<TeachingAssignmentModel> assignments) async {
    List<String> teacherIds = assignments.map((item) => item.teacherId ?? '').where((id) => id.isNotEmpty).toSet().toList();
    List<String> subjectIds = assignments.map((item) => item.subjectId ?? '').where((id) => id.isNotEmpty).toSet().toList();
    List<String> classroomIds = assignments.map((item) => item.classroomId ?? '').where((id) => id.isNotEmpty).toSet().toList();

    final existingTeacherIds = teachers.map((e) => e.id).toSet();
    final newTeacherIds = teacherIds.where((id) => !existingTeacherIds.contains(id)).toList();
    if (newTeacherIds.isNotEmpty) {
      teachers.addAll(await UserService.getUserByListId(newTeacherIds));
    }

    final existingSubjectIds = subjects.map((e) => e.id).toSet();
    final newSubjectIds = subjectIds.where((id) => !existingSubjectIds.contains(id)).toList();
    if (newSubjectIds.isNotEmpty) {
      subjects.addAll(await AcademyService.getSubjectByListId(newSubjectIds));
    }

    final existingClassroomIds = classrooms.map((e) => e.id).toSet();
    final newClassroomIds = classroomIds.where((id) => !existingClassroomIds.contains(id)).toList();
    if (newClassroomIds.isNotEmpty) {
      classrooms.addAll(await AcademyService.getClassroomByListId(newClassroomIds));
    }
  }

  void _groupAndSortData(List<TeachingAssignmentModel> assignments) {
    Map<String, List<TeachingAssignmentModel>> grouped = {};

    for (var assignment in assignments) {
      final tId = assignment.teacherId ?? 'unknown';
      if (!grouped.containsKey(tId)) {
        grouped[tId] = [];
      }
      grouped[tId]!.add(assignment);
    }

    List<TeachingAssignmentGroup> groups = grouped.entries.map((entry) {
      final teacherId = entry.key;
      final teacher = teachers.firstWhereOrNull((t) => t.id == teacherId);
      final teacherName = teacher?.name ?? AppHelper.translate('unknown_teacher');

      // Calculate Total Hours
      int totalHours = 0;
      for (var assignment in entry.value) {
        totalHours += (assignment.weeklyMeetings ?? 0);
      }

      // Sort assignments by Classroom Name
      List<TeachingAssignmentModel> sortedAssignments = List.from(entry.value);
      sortedAssignments.sort((a, b) {
        final classA = classrooms.firstWhereOrNull((c) => c.id == a.classroomId);
        final classB = classrooms.firstWhereOrNull((c) => c.id == b.classroomId);
        final nameA = (classA?.name ?? '').toLowerCase();
        final nameB = (classB?.name ?? '').toLowerCase();
        return nameA.compareTo(nameB);
      });

      return TeachingAssignmentGroup(
        teacher: teacher,
        teacherName: teacherName,
        assignments: sortedAssignments,
        totalWeeklyHours: totalHours,
      );
    }).toList();

    groups.sort((a, b) => a.teacherName.toLowerCase().compareTo(b.teacherName.toLowerCase()));

    groupedItems.assignAll(groups);
    totalGroups.value = groups.length;
  }

  void _updatePagination() {
    int start = (currentPage.value - 1) * pageSize;
    int end = start + pageSize;

    if (start >= groupedItems.length) {
      start = 0;
      end = pageSize;
      currentPage.value = 1;
    }

    if (end > groupedItems.length) {
      end = groupedItems.length;
    }

    displayGroups.assignAll(groupedItems.sublist(start, end));
    hasMorePages.value = end < groupedItems.length;
  }

  Future<void> _updateNamesAndSearchIndex(List<TeachingAssignmentModel> items) async {
    WriteBatch batch = FirebaseFirestore.instance.batch();
    bool hasUpdates = false;

    for (var item in items) {
      final teacher = teachers.firstWhereOrNull((t) => t.id == item.teacherId);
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
      } catch (e) {
        debugPrint('Error during batch update: $e');
      }
    }
  }

  Future<void> refreshData() async {
    firstLoading.value = true;
    currentPage.value = 1;
    displayGroups.clear();
    groupedItems.clear();
    await getData();
  }

  void nextPage() {
    if (hasMorePages.value) {
      currentPage.value++;
      _updatePagination();
    }
  }

  void previousPage() {
    if (currentPage.value > 1) {
      currentPage.value--;
      _updatePagination();
    }
  }

  Future<bool> deleteData({required TeachingAssignmentModel data, required BuildContext context}) async {
    try {
      await dbRefs.teachingAssignmentRef.doc(data.id).delete();

      final teacherId = data.teacherId ?? 'unknown';
      final groupIndex = groupedItems.indexWhere((g) => (g.teacher?.id ?? 'unknown') == teacherId);

      if (groupIndex != -1) {
        groupedItems[groupIndex].assignments.removeWhere((a) => a.id == data.id);
        if (groupedItems[groupIndex].assignments.isEmpty) {
          groupedItems.removeAt(groupIndex);
          totalGroups.value = groupedItems.length;
        }
        totalAssignments.value--;
        _updatePagination();
      }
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
