import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/teracher/teaching_assignment_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:skulhub/constans/app_constants.dart';

class TeachingAssignmentFormController extends GetxController {
  final TeachingAssignmentModel? ta;
  TeachingAssignmentFormController({this.ta});
  InstitutionSettingController setting = Get.find();

  final dbRefs = Get.find<FirestoreReferences>();
  final selectedClassroom = Rxn<ClassroomModel>();
  final selectedTeacher = Rxn<UserModel>();
  final selectedSubject = Rxn<SubjectModel>();
  final weeklyMeetingTX = TextEditingController();
  final isLoading = RxBool(false);

  @override
  void onReady() {
    super.onReady();
    initData();
  }

  Future<void> initData() async {
    if (ta != null) {
      DocumentSnapshot docTeacher = await dbRefs.userRef.doc(ta?.teacherId).get();
      selectedTeacher.value = docTeacher.exists ? UserModel.fromFirestore(docTeacher) : null;

      DocumentSnapshot docSubject = await dbRefs.subjectRef.doc(ta?.subjectId).get();
      selectedSubject.value = docSubject.exists ? SubjectModel.fromFirestore(docSubject) : null;

      DocumentSnapshot docClassroom = await dbRefs.classroomRef.doc(ta?.classroomId).get();
      selectedClassroom.value = docClassroom.exists ? ClassroomModel.fromFirestore(docClassroom) : null;

      weeklyMeetingTX.text = (ta?.weeklyMeetings ?? 0).toString();
    }
  }

  void clearData() {
    selectedTeacher.value = null;
    selectedSubject.value = null;
    selectedClassroom.value = null;
    weeklyMeetingTX.text = '0';
  }

  void save({required BuildContext context}) async {
    if (isLoading.value) return;
    if (selectedClassroom.value == null || selectedTeacher.value == null || selectedSubject.value == null) {
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('fill_required_field'));
      }
      return;
    }

    if (weeklyMeetingTX.text == '' || (int.tryParse(weeklyMeetingTX.text) ?? 0) <= 0) {
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('weekly_meeting_must_number and more than 0'));
      }
      return;
    }

    isLoading.value = true;
    DocumentReference ref = dbRefs.teachingAssignmentRef.doc(ta?.id);

    TeachingAssignmentModel data = TeachingAssignmentModel(
      id: ref.id,
      teacherId: selectedTeacher.value?.id,
      subjectId: selectedSubject.value?.id,
      classroomId: selectedClassroom.value?.id,
      runningYear: setting.schoolSetting.value?.runningYear,
      weeklyMeetings: int.tryParse(weeklyMeetingTX.text) ?? 0,
      name: selectedTeacher.value?.name,
      searchIndex: AppHelper.searchIndexGenerator(selectedTeacher.value?.name ?? ''),
    );

    if (ta == null) {
      if (!(await duplicateValidation())) {
        if (context.mounted) {
          AppSnackbar.error(context, AppHelper.translate('subject_already_assigned_into_class'));
        }
        isLoading.value = false;
        return;
      }

      await ref.set(data.toFirestore());
      if (context.mounted) {
        AppSnackbar.success(context, AppHelper.translate('data_saved_successfully'));
      }
      clearData();
    } else {
      if (selectedSubject.value?.id != ta?.subjectId || selectedClassroom.value?.id != ta?.classroomId) {
        if (!(await duplicateValidation())) {
          if (context.mounted) {
            AppSnackbar.error(context, AppHelper.translate('subject_already_assigned_into_class'));
          }
          isLoading.value = false;
          return;
        }
      }
      await ref.set(data.toFirestore(exceptNull: true), SetOptions(merge: true));
      if (context.mounted) AppRoutes.goBack(context: context);
    }
    isLoading.value = false;
  }

  Future<bool> duplicateValidation() async {
    QuerySnapshot checkDuplicate = await dbRefs.teachingAssignmentRef.where('classroom_id', isEqualTo: selectedClassroom.value?.id ?? fiEqualSafety).where('subject_id', isEqualTo: selectedSubject.value?.id ?? fiEqualSafety).get();
    if (checkDuplicate.size > 0) return false;
    return true;
  }
}
