import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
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

  // Single selection for Edit mode
  final selectedClassroom = Rxn<ClassroomModel>();
  // Multiple selection for Add mode
  final selectedClassrooms = <ClassroomModel>[].obs;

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
    selectedClassrooms.clear();
    weeklyMeetingTX.text = '0';
  }

  // --- N-GRAM SEARCH INDEX GENERATOR (Min 3 Huruf) ---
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

  void save({required BuildContext context}) async {
    if (isLoading.value) return;

    // Common Validation
    if (selectedTeacher.value == null || selectedSubject.value == null) {
      if (context.mounted) AppSnackbar.error(context, AppHelper.translate('fill_required_field'));
      return;
    }

    if (weeklyMeetingTX.text == '' || (int.tryParse(weeklyMeetingTX.text) ?? 0) <= 0) {
      if (context.mounted) AppSnackbar.error(context, AppHelper.translate('weekly_meeting_must_number and more than 0'));
      return;
    }

    isLoading.value = true;

    // Ambil base info untuk denormalisasi
    String tName = selectedTeacher.value?.name ?? 'Unknown Teacher';
    String sName = selectedSubject.value?.name ?? 'Unknown Subject';

    // --- ADD MODE (Multiple Classrooms) ---
    if (ta == null) {
      if (selectedClassrooms.isEmpty) {
        isLoading.value = false;
        if (context.mounted) AppSnackbar.error(context, AppHelper.translate('select_at_least_one_classroom'));
        return;
      }

      // 1. Check for duplicates in ALL selected classrooms first
      for (var classroom in selectedClassrooms) {
        bool isUnique = await duplicateValidation(classroomId: classroom.id, subjectId: selectedSubject.value?.id);

        if (!isUnique) {
          isLoading.value = false;
          if (context.mounted) {
            AppSnackbar.error(context, '${AppHelper.translate('subject_already_assigned_into_class')}: ${classroom.name}');
          }
          return;
        }
      }

      // 2. Save Loop
      for (var classroom in selectedClassrooms) {
        DocumentReference ref = dbRefs.teachingAssignmentRef.doc(); // Generate new ID

        String cName = classroom.name ?? 'Unknown Class';
        List<String> sIndex = _generateSearchIndex('$tName $sName $cName');

        TeachingAssignmentModel data = TeachingAssignmentModel(
          id: ref.id,
          teacherId: selectedTeacher.value?.id,
          subjectId: selectedSubject.value?.id,
          classroomId: classroom.id,
          runningYear: setting.schoolSetting.value?.runningYear,
          weeklyMeetings: int.tryParse(weeklyMeetingTX.text) ?? 0,
          name: tName, // Mempertahankan name sebagai kompatibilitas jika dibutuhkan
          teacherName: tName, // Denormalisasi Teacher
          subjectName: sName, // Denormalisasi Subject
          className: cName, // Denormalisasi Class
          searchIndex: sIndex, // Menyimpan Search Index Baru
        );

        await ref.set(data.toFirestore());
      }

      if (context.mounted) {
        AppSnackbar.success(context, AppHelper.translate('data_saved_successfully'));
      }
      clearData();
    }
    // --- EDIT MODE (Single Classroom) ---
    else {
      if (selectedClassroom.value == null) {
        isLoading.value = false;
        if (context.mounted) AppSnackbar.error(context, AppHelper.translate('fill_required_field'));
        return;
      }

      String cName = selectedClassroom.value?.name ?? 'Unknown Class';
      List<String> sIndex = _generateSearchIndex('$tName $sName $cName');

      DocumentReference ref = dbRefs.teachingAssignmentRef.doc(ta?.id);

      TeachingAssignmentModel data = TeachingAssignmentModel(
        id: ref.id,
        teacherId: selectedTeacher.value?.id,
        subjectId: selectedSubject.value?.id,
        classroomId: selectedClassroom.value?.id,
        runningYear: setting.schoolSetting.value?.runningYear,
        weeklyMeetings: int.tryParse(weeklyMeetingTX.text) ?? 0,
        name: tName, // Mempertahankan name sebagai kompatibilitas jika dibutuhkan
        teacherName: tName, // Denormalisasi Teacher
        subjectName: sName, // Denormalisasi Subject
        className: cName, // Denormalisasi Class
        searchIndex: sIndex, // Menyimpan Search Index Baru
      );

      // Validate duplicate only if critical fields changed
      if (selectedSubject.value?.id != ta?.subjectId || selectedClassroom.value?.id != ta?.classroomId) {
        bool isUnique = await duplicateValidation(classroomId: selectedClassroom.value?.id, subjectId: selectedSubject.value?.id);

        if (!isUnique) {
          isLoading.value = false;
          if (context.mounted) {
            AppSnackbar.error(context, AppHelper.translate('subject_already_assigned_into_class'));
          }
          return;
        }
      }

      await ref.set(data.toFirestore(exceptNull: true), SetOptions(merge: true));
      if (context.mounted) AppRoutes.goBack(context: context);
    }

    isLoading.value = false;
  }

  Future<bool> duplicateValidation({String? classroomId, String? subjectId}) async {
    QuerySnapshot checkDuplicate = await dbRefs.teachingAssignmentRef.where('classroom_id', isEqualTo: classroomId ?? fiEqualSafety).where('subject_id', isEqualTo: subjectId ?? fiEqualSafety).get();

    if (checkDuplicate.size > 0) return false;
    return true;
  }
}
