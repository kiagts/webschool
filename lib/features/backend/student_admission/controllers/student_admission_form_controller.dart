import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:get/Get.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/institutional/department_model.dart';
import 'package:skulhub/models/institutional/faculty_model.dart';
import 'package:skulhub/models/institutional/section_model.dart';
import 'package:skulhub/models/institutional/study_year_model.dart';
import 'package:skulhub/models/institutional/track_major_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:skulhub/constans/app_constants.dart';

class StudentAdmissionFormController extends GetxController {
  final formKey = GlobalKey<FormBuilderState>();
  final dbRefs = Get.find<FirestoreReferences>();
  final InstitutionSettingController setting = Get.find<InstitutionSettingController>();

  final students = RxList<UserModel>([]);
  final availableStudents = RxList<UserModel>([]);
  final selectedStudents = RxList<UserModel>([]);
  final faculties = RxList<FacultyModel>([]);
  final departments = RxList<DepartmentModel>([]);
  final trackMajors = RxList<TrackMajorModel>([]);
  final studyYears = RxList<StudyYearModel>([]);
  final sections = RxList<SectionModel>([]);
  final classrooms = RxList<ClassroomModel>([]);
  final allAdmissions = RxList<StudentAdmissionModel>([]);
  final selectedFaculty = Rx<FacultyModel?>(null);
  final selectedDepartment = Rx<DepartmentModel?>(null);
  final selectedTrackMajor = Rx<TrackMajorModel?>(null);
  final selectedStudyYear = Rx<StudyYearModel?>(null);
  final selectedSection = Rx<SectionModel?>(null);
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
      students.assignAll(await UserService.getUserByType('student'));
      final QuerySnapshot admissionSnapshot = await dbRefs.studentAdmissionRef.where('running_year', isEqualTo: setting.schoolSetting.value?.runningYear ?? fiEqualSafety).get();

      allAdmissions.assignAll(
        admissionSnapshot.docs.map<StudentAdmissionModel>((doc) => StudentAdmissionModel.fromFirestore(doc)).toList(),
      );

      await refreshData();
    } catch (e) {
      debugPrint('Error fetching initial data: $e');
      if (Get.context!.mounted) {
        AppSnackbar.error(Get.context!, AppHelper.translate('error_fetching_data').toSentenceCase());
      }
    } finally {
      isLoading.value = false;
    }
  }

  Future<List<FacultyModel>> fetchFaculties() async {
    QuerySnapshot snapshot = await dbRefs.facultyRef.get();
    return snapshot.docs.map((doc) => FacultyModel.fromFirestore(doc)).toList();
  }

  Future<List<DepartmentModel>> fetchDepartments() async {
    if (selectedFaculty.value == null) return [];
    QuerySnapshot snapshot = await dbRefs.departmentsRef.where('faculty_id', isEqualTo: selectedFaculty.value!.id).get();
    return snapshot.docs.map((doc) => DepartmentModel.fromFirestore(doc)).toList();
  }

  Future<List<TrackMajorModel>> fetchTrackMajors() async {
    Query query = dbRefs.trackMajorRef;
    if (setting.schoolSetting.value?.type == 'university') {
      if (selectedFaculty.value != null) query = query.where('faculty_id', isEqualTo: selectedFaculty.value!.id);
      if (selectedDepartment.value != null) query = query.where('department_id', isEqualTo: selectedDepartment.value!.id);
    }
    QuerySnapshot snapshot = await query.get();
    return snapshot.docs.map((doc) => TrackMajorModel.fromFirestore(doc)).toList();
  }

  Future<List<StudyYearModel>> fetchStudyYears() async {
    QuerySnapshot snapshot = await dbRefs.studyYearRef.get();
    return snapshot.docs.map((doc) => StudyYearModel.fromFirestore(doc)).toList();
  }

  Future<List<SectionModel>> fetchSections() async {
    Query query = dbRefs.sectionRef;
    if (selectedTrackMajor.value != null) query = query.where('track_major_id', isEqualTo: selectedTrackMajor.value!.id);
    if (selectedStudyYear.value != null) query = query.where('study_year_id', isEqualTo: selectedStudyYear.value!.id);
    if (setting.schoolSetting.value?.type == 'university') {
      if (selectedFaculty.value != null) query = query.where('faculty_id', isEqualTo: selectedFaculty.value!.id);
      if (selectedDepartment.value != null) query = query.where('department_id', isEqualTo: selectedDepartment.value!.id);
    }
    QuerySnapshot snapshot = await query.get();
    return snapshot.docs.map((doc) => SectionModel.fromFirestore(doc)).toList();
  }

  Future<List<ClassroomModel>> fetchClassrooms() async {
    Query query = dbRefs.classroomRef.where('running_year', isEqualTo: setting.schoolSetting.value?.runningYear ?? fiEqualSafety);
    if (selectedSection.value != null) query = query.where('section_id', isEqualTo: selectedSection.value!.id);
    if (selectedStudyYear.value != null) query = query.where('study_year_id', isEqualTo: selectedStudyYear.value!.id);
    if (selectedTrackMajor.value != null) query = query.where('track_major_id', isEqualTo: selectedTrackMajor.value!.id);
    if (setting.schoolSetting.value?.type == 'university') {
      if (selectedFaculty.value != null) query = query.where('faculty_id', isEqualTo: selectedFaculty.value!.id);
      if (selectedDepartment.value != null) query = query.where('department_id', isEqualTo: selectedDepartment.value!.id);
    }
    QuerySnapshot snapshot = await query.get();
    return snapshot.docs.map((doc) => ClassroomModel.fromFirestore(doc)).toList();
  }

  void resetDownstreamSelections({bool facultyChanged = false, bool departmentChanged = false, bool trackMajorChanged = false, bool studyYearChanged = false, bool sectionChanged = false}) {
    if (facultyChanged) {
      selectedDepartment.value = null;
      departments.clear();
    }
    if (facultyChanged || departmentChanged) {
      selectedTrackMajor.value = null;
      trackMajors.clear();
    }
    if (facultyChanged || departmentChanged || trackMajorChanged || studyYearChanged) {
      selectedSection.value = null;
      sections.clear();
    }
    if (facultyChanged || departmentChanged || trackMajorChanged || studyYearChanged || sectionChanged) {
      selectedClassroom.value = null;
      classrooms.clear();
      availableStudents.clear();
      selectedStudents.clear();
    }
  }

  Future<void> refreshData() async {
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
        AppSnackbar.error(context, AppHelper.translate('select_classroom_and_students').toSentenceCase());
      }
      return false;
    }
    if (setting.schoolSetting.value?.type == 'university') {
      if (selectedFaculty.value == null) {
        if (context.mounted) {
          AppSnackbar.error(context, AppHelper.translate('select_faculty').toSentenceCase());
        }
        return false;
      }
      if (selectedDepartment.value == null) {
        if (context.mounted) {
          AppSnackbar.error(context, AppHelper.translate('select_department').toSentenceCase());
        }
        return false;
      }
    }
    if (selectedTrackMajor.value == null) {
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('select_track_major').toSentenceCase());
      }
      return false;
    }
    if (selectedStudyYear.value == null) {
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('select_study_year').toSentenceCase());
      }
      return false;
    }
    if (selectedSection.value == null) {
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('select_section').toSentenceCase());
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
          admissionStatus: StudentAdmissionModel.studentAdmissionStatusString(StudentAdmissionStatus.active),
          facultyId: setting.schoolSetting.value?.type == 'university' ? selectedFaculty.value?.id : null,
          departmentId: setting.schoolSetting.value?.type == 'university' ? selectedDepartment.value?.id : null,
          trackMajorId: selectedTrackMajor.value?.id,
          studyYearId: selectedStudyYear.value?.id,
          sectionId: selectedSection.value?.id,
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
          AppSnackbar.error(context, AppHelper.translate('duplicate_admission_error').toSentenceCase());
        }
        return false;
      }

      final batch = FirebaseFirestore.instance.batch();
      for (var admission in newAdmissions) {
        batch.set(dbRefs.studentAdmissionRef.doc(admission.id), admission.toFirestore(exceptNull: true));
        allAdmissions.add(admission);
      }
      await batch.commit();

      if (context.mounted) {
        AppSnackbar.success(context, AppHelper.translate('admission_created_successfully').toSentenceCase());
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
