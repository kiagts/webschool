import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/school_setting_controller.dart';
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

class TeachingAssignmentListController extends GetxController {
  final BuildContext context;
  TeachingAssignmentListController({required this.context});

  final dbRefs = Get.find<FirestoreReferences>();
  final items = RxList<TeachingAssignmentModel>([]);
  final subjects = RxList<SubjectModel>([]);
  final classrooms = RxList<ClassroomModel>([]);
  final teachers = RxList<UserModel>([]);
  final documents = RxList<DocumentSnapshot>([]);
  final displayItems = RxList<TeachingAssignmentModel>([]);
  final selectedClassroom = Rxn<ClassroomModel>();
  final selectedTeacher = Rxn<UserModel>();
  final selectedSubject = Rxn<SubjectModel>();
  final isLoading = RxBool(false);
  final firstLoading = RxBool(true);
  final searchText = TextEditingController();
  Rxn<UserModel> user = Get.find<UserController>().userData;
  final SchoolSettingController setting = Get.find();

  @override
  void onInit() {
    super.onInit();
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

      QuerySnapshot querySnapshot = await query.get();
      items.assignAll(querySnapshot.docs.map((doc) => TeachingAssignmentModel.fromFirestore(doc)).toList());
      documents.assignAll(querySnapshot.docs);

      Set<String> teacherListId = items.map((item) => item.teacherId ?? '').toSet();
      Set<String> subjectListId = items.map((item) => item.subjectId ?? '').toSet();
      Set<String> classroomListId = items.map((item) => item.classroomId ?? '').toSet();

      teachers.assignAll(await UserService.getUserByListId(teacherListId.toList()));
      subjects.assignAll(await AcademyService.getSubjectByListId(subjectListId.toList()));
      classrooms.assignAll(await AcademyService.getClassroomByListId(classroomListId.toList()));

      updateDisplayItems();
    } catch (e) {
      debugPrint('Error fetching data: $e');
      if (context.mounted) {
        AppSnackbar.error(context, tr('error_fetching_data').toSentenceCase());
      }
    } finally {
      firstLoading.value = false;
      isLoading.value = false;
    }
  }

  void updateDisplayItems() {
    final searchQuery = searchText.text.toLowerCase().trim();
    if (searchQuery.isEmpty) {
      displayItems.assignAll(items);
    } else {
      displayItems.assignAll(
        items.where((assignment) {
          final teacher = teachers.firstWhereOrNull((t) => t.id == assignment.teacherId);
          final classroom = classrooms.firstWhereOrNull((c) => c.id == assignment.classroomId);
          final subject = subjects.firstWhereOrNull((s) => s.id == assignment.subjectId);
          return (teacher?.name ?? '').toLowerCase().contains(searchQuery) || (classroom?.name ?? '').toLowerCase().contains(searchQuery) || (subject?.name ?? '').toLowerCase().contains(searchQuery);
        }).toList(),
      );
    }
  }

  Future<void> refreshData() async {
    firstLoading.value = true;
    isLoading.value = false;
    documents.clear();
    searchText.clear();
    await getData();
  }

  Future<bool> deleteData({required TeachingAssignmentModel data, required BuildContext context}) async {
    try {
      await dbRefs.teachingAssignmentRef.doc(data.id).delete();
      return true;
    } catch (e) {
      debugPrint('Error deleting teaching assignment: $e');
      if (context.mounted) {
        AppSnackbar.error(context, tr('error_deleting_teaching_assignment').toSentenceCase());
      }
      return false;
    }
  }
}
