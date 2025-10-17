import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:skulhub/constans/app_constants.dart';

class StudentAdmissionFormController extends GetxController {
  final formKey = GlobalKey<FormBuilderState>();
  final dbRefs = Get.find<FirestoreReferences>();
  final InstitutionSettingController setting = Get.find();

  final students = RxList<UserModel>([]);
  final availableStudents = RxList<UserModel>([]);
  final selectedStudents = RxList<UserModel>([]);
  final classrooms = RxList<ClassroomModel>([]);
  final allAdmissions = RxList<StudentAdmissionModel>([]);
  final selectedClassroom = Rx<ClassroomModel?>(null);
  final isLoading = RxBool(true);
  final isSaving = RxBool(false);
  final searchController = TextEditingController();
  final scrollController = ScrollController();

  @override
  void onInit() {
    super.onInit();
    fetchInitialData();
  }

  @override
  void onClose() {
    searchController.dispose();
    scrollController.dispose();
    super.onClose();
  }

  Future<void> fetchInitialData() async {
    try {
      isLoading.value = true;
      final classroomList = await AcademyService.getClassroom('');
      classroomList.sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));
      classrooms.assignAll(classroomList);

      students.assignAll(await UserService.getUserByType('student'));
      final QuerySnapshot admissionSnapshot = await dbRefs.studentAdmissionRef.where('running_year', isEqualTo: setting.schoolSetting.value?.runningYear ?? fiEqualSafety).get();

      allAdmissions.assignAll(
        admissionSnapshot.docs.map<StudentAdmissionModel>((doc) => StudentAdmissionModel.fromFirestore(doc)).toList(),
      );

      await refreshData();
    } catch (e) {
      debugPrint('Error fetching initial data: $e');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> refreshData() async {
    if (selectedClassroom.value == null) {
      availableStudents.clear();
      return;
    }

    final currentYear = setting.schoolSetting.value?.runningYear ?? fiEqualSafety;
    final admittedStudentIds = allAdmissions.where((admission) => admission.runningYear == currentYear).map((admission) => admission.userId).toSet();

    final searchText = searchController.text.toLowerCase();
    availableStudents.assignAll(
      students.where((student) {
        final matchesSearch = student.name?.toLowerCase().contains(searchText) ?? false;
        final notAdmitted = !admittedStudentIds.contains(student.id);
        final notSelected = !selectedStudents.contains(student);
        return matchesSearch && notAdmitted && notSelected;
      }).toList(),
    );
  }

  Future<bool?> saveData(BuildContext context) async {
    if (selectedClassroom.value == null || selectedStudents.isEmpty) {
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('select_classroom_and_students'));
      }
      return false;
    }

    try {
      isSaving.value = true;

      final currentYear = setting.schoolSetting.value?.runningYear ?? fiEqualSafety;
      final List<StudentAdmissionModel> newAdmissions = selectedStudents.map((student) {
        return StudentAdmissionModel(
          id: dbRefs.studentAdmissionRef.doc().id,
          userId: student.id,
          classroomId: selectedClassroom.value!.id,
          runningYear: currentYear,
          name: student.name,
          searchIndex: AppHelper.searchIndexGenerator(student.name ?? ''),
          admissionStatus: 'active',
        );
      }).toList();

      final duplicateStudents = newAdmissions
          .where((newAdmission) {
            return allAdmissions.any((existing) => existing.userId == newAdmission.userId && existing.runningYear == newAdmission.runningYear);
          })
          .map((admission) => admission.userId)
          .toSet();

      if (duplicateStudents.isNotEmpty) {
        if (context.mounted) {
          AppSnackbar.error(context, AppHelper.translate('duplicate_admission_error'));
        }
        return false;
      }

      final batch = FirebaseFirestore.instance.batch();
      for (var admission in newAdmissions) {
        batch.set(dbRefs.studentAdmissionRef.doc(admission.id), admission.toFirestore());
        allAdmissions.add(admission);
      }
      await batch.commit();

      if (context.mounted) {
        AppSnackbar.success(context, AppHelper.translate('admission_created_successfully'));
      }
      return true;
    } catch (e) {
      if (context.mounted) {
        AppSnackbar.error(context, '${AppHelper.translate('error')}: $e');
      }
      return false;
    } finally {
      isSaving.value = false;
    }
  }
}
