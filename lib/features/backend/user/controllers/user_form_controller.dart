import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/institutional/department_model.dart';
import 'package:skulhub/models/institutional/faculty_model.dart';
import 'package:skulhub/models/institutional/section_model.dart';
import 'package:skulhub/models/institutional/study_year_model.dart';
import 'package:skulhub/models/institutional/track_major_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/models/student/student_parent_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/cloud_function_reference.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class UserFormController extends GetxController {
  final String? userId;
  UserFormController({this.userId});
  InstitutionSettingController setting = Get.find<InstitutionSettingController>();

  UserModel? userData;
  final dbRefs = Get.find<FirestoreReferences>();

  GlobalKey<FormBuilderState> formKey = GlobalKey<FormBuilderState>();
  GlobalKey<FormBuilderState> formUpdatePasswordKey = GlobalKey<FormBuilderState>();
  TextEditingController nameController = TextEditingController();
  TextEditingController regIdController = TextEditingController();
  TextEditingController teacherCodeController = TextEditingController();
  TextEditingController occupationController = TextEditingController();
  TextEditingController descriptionController = TextEditingController();
  TextEditingController phoneController = TextEditingController();
  TextEditingController emailController = TextEditingController();
  TextEditingController passwordController = TextEditingController();
  TextEditingController addressController = TextEditingController();
  Map<ParentType, Map<String, TextEditingController>> parentTextController = {};
  TextEditingController updatePasswordController = TextEditingController();

  GlobalKey<FormBuilderState> formUpdateEmailKey = GlobalKey<FormBuilderState>();
  TextEditingController updateEmailController = TextEditingController();
  final updateEmailLoading = RxBool(false);

  final isParentDetailSelected = RxBool(false);
  final isGuardianDetailSelected = RxBool(false);
  final isDualAdmission = RxBool(false);
  final father = Rxn<UserModel>();
  final mother = Rxn<UserModel>();
  final guardian = Rxn<UserModel>();
  final birthdate = Rxn<Timestamp>();
  final gender = Rxn<String>();
  final userType = Rxn<UserType>();
  final imageUrl = Rx<String>('');
  final fileImage = Rxn<XFile>();
  final isLoading = RxBool(false);
  final firstLoading = RxBool(true);

  final selectedFaculty = Rxn<FacultyModel>();
  final selectedDepartment = Rxn<DepartmentModel>();
  final selectedTrackMajor = Rxn<TrackMajorModel>();
  final selectedStudyYear = Rxn<StudyYearModel>();
  final selectedSection = Rxn<SectionModel>();
  final selectedClassroom = Rxn<ClassroomModel>();
  final selectedFacultySecondary = Rxn<FacultyModel>();
  final selectedDepartmentSecondary = Rxn<DepartmentModel>();
  final selectedTrackMajorSecondary = Rxn<TrackMajorModel>();
  final selectedStudyYearSecondary = Rxn<StudyYearModel>();
  final selectedSectionSecondary = Rxn<SectionModel>();
  final selectedClassroomSecondary = Rxn<ClassroomModel>();
  final admissionPrimary = Rxn<StudentAdmissionModel>();
  final admissionSecondary = Rxn<StudentAdmissionModel>();
  // final faculties = RxList<FacultyModel>([]);
  // final departments = RxList<DepartmentModel>([]);
  // final trackMajors = RxList<TrackMajorModel>([]);
  // final studyYears = RxList<StudyYearModel>([]);
  // final sections = RxList<SectionModel>([]);
  // final classrooms = RxList<ClassroomModel>([]);
  // final facultiesSecondary = RxList<FacultyModel>([]);
  // final departmentsSecondary = RxList<DepartmentModel>([]);
  // final trackMajorsSecondary = RxList<TrackMajorModel>([]);
  // final studyYearsSecondary = RxList<StudyYearModel>([]);
  // final sectionsSecondary = RxList<SectionModel>([]);
  // final classroomsSecondary = RxList<ClassroomModel>([]);
  final existingAdmissions = RxList<StudentAdmissionModel>([]);
  final isCounselor = RxBool(false);

  @override
  void onReady() {
    super.onReady();
    initData();
  }

  Future<void> initData() async {
    parentTextController = {
      ParentType.father: {
        'name': TextEditingController(),
        'phone': TextEditingController(),
        'address': TextEditingController(),
        'occupation': TextEditingController(),
      },
      ParentType.mother: {
        'name': TextEditingController(),
        'phone': TextEditingController(),
        'address': TextEditingController(),
        'occupation': TextEditingController(),
      },
      ParentType.guardian: {
        'name': TextEditingController(),
        'phone': TextEditingController(),
        'address': TextEditingController(),
        'occupation': TextEditingController(),
      },
    };
    if (userId != null) {
      userData = await UserService.getUserById(userId!);
      if (userData == null) {
        firstLoading.value = false;
        return;
      }
      nameController.text = userData!.name ?? '';
      regIdController.text = userData!.regId ?? '';
      teacherCodeController.text = userData!.teacherCode ?? '';
      occupationController.text = userData!.occupation ?? '';
      descriptionController.text = userData!.description ?? '';
      phoneController.text = userData!.phone ?? '';
      emailController.text = userData!.email ?? '';
      addressController.text = userData!.address ?? '';
      imageUrl.value = userData!.image ?? '';
      birthdate.value = userData!.birthdate;
      gender.value = userData!.gender;
      updateEmailController.text = userData!.email ?? '';
      userType.value = UserModel.userTypeEnum(userData!.role);
      isCounselor.value = userData!.isCounselor;
      getParentAccount(type: ParentType.father, studentId: userId);
      getParentAccount(type: ParentType.mother, studentId: userId);
      getParentAccount(type: ParentType.guardian, studentId: userId);
      if (UserModel.userTypeEnum(userData!.role) == UserType.student) {
        await getAdmissions();
      }
    }
    firstLoading.value = false;
  }

  Future<void> getAdmissions() async {
    String currentYear = setting.schoolSetting.value?.runningYear ?? fiEqualSafety;
    QuerySnapshot snapshot = await dbRefs.studentAdmissionRef.where('user_id', isEqualTo: userId).where('running_year', isEqualTo: currentYear).get();
    existingAdmissions.assignAll(snapshot.docs.map((doc) => StudentAdmissionModel.fromFirestore(doc)).toList());

    for (var adm in existingAdmissions) {
      String mode = adm.learningMode ?? 'inPerson';
      if (mode == 'inPerson' && admissionPrimary.value == null) {
        admissionPrimary.value = adm;
        selectedClassroom.value = await fetchClassroomById(adm.classroomId);
        selectedSection.value = await fetchSectionById(selectedClassroom.value?.sectionId);
        selectedStudyYear.value = await fetchStudyYearById(selectedClassroom.value?.studyYearId);
        selectedTrackMajor.value = await fetchTrackMajorById(selectedClassroom.value?.trackMajorId);
        if (setting.schoolSetting.value?.type == 'university') {
          selectedFaculty.value = await fetchFacultyById(selectedClassroom.value?.facultyId);
          selectedDepartment.value = await fetchDepartmentById(selectedClassroom.value?.departmentId);
        }
      } else if (mode == 'remote' && admissionSecondary.value == null) {
        admissionSecondary.value = adm;
        selectedClassroomSecondary.value = await fetchClassroomById(adm.classroomId);
        selectedSectionSecondary.value = await fetchSectionById(selectedClassroomSecondary.value?.sectionId);
        selectedStudyYearSecondary.value = await fetchStudyYearById(selectedClassroomSecondary.value?.studyYearId);
        selectedTrackMajorSecondary.value = await fetchTrackMajorById(selectedClassroomSecondary.value?.trackMajorId);
        if (setting.schoolSetting.value?.type == 'university') {
          selectedFacultySecondary.value = await fetchFacultyById(selectedClassroomSecondary.value?.facultyId);
          selectedDepartmentSecondary.value = await fetchDepartmentById(selectedClassroomSecondary.value?.departmentId);
        }
        isDualAdmission.value = true;
      }
    }
  }

  Future<FacultyModel?> fetchFacultyById(String? id) async {
    if (id == null || id.isEmpty) return null;
    DocumentSnapshot doc = await dbRefs.facultyRef.doc(id).get();
    return doc.exists ? FacultyModel.fromFirestore(doc) : null;
  }

  Future<DepartmentModel?> fetchDepartmentById(String? id) async {
    if (id == null || id.isEmpty) return null;
    DocumentSnapshot doc = await dbRefs.departmentsRef.doc(id).get();
    return doc.exists ? DepartmentModel.fromFirestore(doc) : null;
  }

  Future<TrackMajorModel?> fetchTrackMajorById(String? id) async {
    if (id == null || id.isEmpty) return null;
    DocumentSnapshot doc = await dbRefs.trackMajorRef.doc(id).get();
    return doc.exists ? TrackMajorModel.fromFirestore(doc) : null;
  }

  Future<StudyYearModel?> fetchStudyYearById(String? id) async {
    if (id == null || id.isEmpty) return null;
    DocumentSnapshot doc = await dbRefs.studyYearRef.doc(id).get();
    return doc.exists ? StudyYearModel.fromFirestore(doc) : null;
  }

  Future<SectionModel?> fetchSectionById(String? id) async {
    if (id == null || id.isEmpty) return null;
    DocumentSnapshot doc = await dbRefs.sectionRef.doc(id).get();
    return doc.exists ? SectionModel.fromFirestore(doc) : null;
  }

  Future<ClassroomModel?> fetchClassroomById(String? id) async {
    if (id == null || id.isEmpty) return null;
    DocumentSnapshot doc = await dbRefs.classroomRef.doc(id).get();
    return doc.exists ? ClassroomModel.fromFirestore(doc) : null;
  }

  Future<List<FacultyModel>> fetchFaculties({required bool isPrimary}) async {
    QuerySnapshot snapshot = await dbRefs.facultyRef.get();
    var list = snapshot.docs.map((doc) => FacultyModel.fromFirestore(doc)).toList();
    //(isPrimary ? faculties : facultiesSecondary).assignAll(list);
    return list;
  }

  Future<List<DepartmentModel>> fetchDepartments({required bool isPrimary}) async {
    FacultyModel? faculty = isPrimary ? selectedFaculty.value : selectedFacultySecondary.value;
    if (faculty == null) return [];
    QuerySnapshot snapshot = await dbRefs.departmentsRef.where('faculty_id', isEqualTo: faculty.id).get();
    var list = snapshot.docs.map((doc) => DepartmentModel.fromFirestore(doc)).toList();
    //(isPrimary ? departments : departmentsSecondary).assignAll(list);
    return list;
  }

  Future<List<TrackMajorModel>> fetchTrackMajors({required bool isPrimary}) async {
    String mode = isPrimary ? 'inPerson' : 'remote';
    Query query = dbRefs.trackMajorRef.where('learning_mode', isEqualTo: mode);
    if (setting.schoolSetting.value?.type == 'university') {
      FacultyModel? faculty = isPrimary ? selectedFaculty.value : selectedFacultySecondary.value;
      DepartmentModel? department = isPrimary ? selectedDepartment.value : selectedDepartmentSecondary.value;
      if (faculty != null) query = query.where('faculty_id', isEqualTo: faculty.id);
      if (department != null) query = query.where('department_id', isEqualTo: department.id);
    }
    QuerySnapshot snapshot = await query.get();
    var list = snapshot.docs.map((doc) => TrackMajorModel.fromFirestore(doc)).toList();
    //(isPrimary ? trackMajors : trackMajorsSecondary).assignAll(list);
    return list;
  }

  Future<List<StudyYearModel>> fetchStudyYears({required bool isPrimary}) async {
    QuerySnapshot snapshot = await dbRefs.studyYearRef.get();
    var list = snapshot.docs.map((doc) => StudyYearModel.fromFirestore(doc)).toList();
    //(isPrimary ? studyYears : studyYearsSecondary).assignAll(list);
    return list;
  }

  Future<List<SectionModel>> fetchSections({required bool isPrimary}) async {
    TrackMajorModel? trackMajor = isPrimary ? selectedTrackMajor.value : selectedTrackMajorSecondary.value;
    //StudyYearModel? studyYear = isPrimary ? selectedStudyYear.value : selectedStudyYearSecondary.value;
    Query query = dbRefs.sectionRef;
    if (trackMajor != null) query = query.where('track_major_id', isEqualTo: trackMajor.id);
    //if (studyYear != null) query = query.where('study_year_id', isEqualTo: studyYear.id);
    if (setting.schoolSetting.value?.type == 'university') {
      FacultyModel? faculty = isPrimary ? selectedFaculty.value : selectedFacultySecondary.value;
      DepartmentModel? department = isPrimary ? selectedDepartment.value : selectedDepartmentSecondary.value;
      if (faculty != null) query = query.where('faculty_id', isEqualTo: faculty.id);
      if (department != null) query = query.where('department_id', isEqualTo: department.id);
    }
    QuerySnapshot snapshot = await query.get();
    var list = snapshot.docs.map((doc) => SectionModel.fromFirestore(doc)).toList();
    //(isPrimary ? sections : sectionsSecondary).assignAll(list);
    return list;
  }

  Future<List<ClassroomModel>> fetchClassrooms({required bool isPrimary}) async {
    SectionModel? section = isPrimary ? selectedSection.value : selectedSectionSecondary.value;
    StudyYearModel? studyYear = isPrimary ? selectedStudyYear.value : selectedStudyYearSecondary.value;
    TrackMajorModel? trackMajor = isPrimary ? selectedTrackMajor.value : selectedTrackMajorSecondary.value;
    Query query = dbRefs.classroomRef.where('running_year', isEqualTo: setting.schoolSetting.value?.runningYear ?? fiEqualSafety);
    if (section != null) query = query.where('section_id', isEqualTo: section.id);
    if (studyYear != null) query = query.where('study_year_id', isEqualTo: studyYear.id);
    if (trackMajor != null) query = query.where('track_major_id', isEqualTo: trackMajor.id);
    if (setting.schoolSetting.value?.type == 'university') {
      FacultyModel? faculty = isPrimary ? selectedFaculty.value : selectedFacultySecondary.value;
      DepartmentModel? department = isPrimary ? selectedDepartment.value : selectedDepartmentSecondary.value;
      if (faculty != null) query = query.where('faculty_id', isEqualTo: faculty.id);
      if (department != null) query = query.where('department_id', isEqualTo: department.id);
    }
    QuerySnapshot snapshot = await query.get();
    var list = snapshot.docs.map((doc) => ClassroomModel.fromFirestore(doc)).toList();
    //(isPrimary ? classrooms : classroomsSecondary).assignAll(list);
    return list;
  }

  void resetDownstreamSelectionsPrimary({bool facultyChanged = false, bool departmentChanged = false, bool trackMajorChanged = false, bool studyYearChanged = false, bool sectionChanged = false}) {
    if (facultyChanged) {
      selectedDepartment.value = null;
      //departments.clear();
    }
    if (facultyChanged || departmentChanged) {
      selectedTrackMajor.value = null;
      //trackMajors.clear();
    }
    if (facultyChanged || departmentChanged || trackMajorChanged) {
      selectedStudyYear.value = null;
      //studyYears.clear();
    }
    if (facultyChanged || departmentChanged || trackMajorChanged) {
      selectedSection.value = null;
      //sections.clear();
    }

    if (facultyChanged || departmentChanged || trackMajorChanged || studyYearChanged || sectionChanged) {
      selectedClassroom.value = null;
      //classrooms.clear();
    }
  }

  void resetDownstreamSelectionsSecondary({bool facultyChanged = false, bool departmentChanged = false, bool trackMajorChanged = false, bool studyYearChanged = false, bool sectionChanged = false}) {
    if (facultyChanged) {
      selectedDepartmentSecondary.value = null;
      //departmentsSecondary.clear();
    }
    if (facultyChanged || departmentChanged) {
      selectedTrackMajorSecondary.value = null;
      //trackMajorsSecondary.clear();
    }
    if (facultyChanged || departmentChanged || trackMajorChanged) {
      selectedStudyYearSecondary.value = null;
      //studyYearsSecondary.clear();
    }
    if (facultyChanged || departmentChanged || trackMajorChanged) {
      selectedSectionSecondary.value = null;
      //sectionsSecondary.clear();
    }
    if (facultyChanged || departmentChanged || trackMajorChanged || studyYearChanged || sectionChanged) {
      selectedClassroomSecondary.value = null;
      //classroomsSecondary.clear();
    }
  }

  Future<bool> saveData({required BuildContext context}) async {
    if (isLoading.value) return false;
    if (!formKey.currentState!.validate() || userType.value == null) {
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('fill_required_field').toSentenceCase());
      }
      return false;
    }
    if (userType.value == UserType.student) {
      if (selectedClassroom.value == null) {
        if (context.mounted) {
          AppSnackbar.error(context, AppHelper.translate('select_classroom').toSentenceCase());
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
      if (isDualAdmission.value && setting.schoolSetting.value?.supportsDualPaths == true) {
        if (selectedClassroomSecondary.value == null) {
          if (context.mounted) {
            AppSnackbar.error(context, AppHelper.translate('select_remote_classroom').toSentenceCase());
          }
          return false;
        }
        if (setting.schoolSetting.value?.type == 'university') {
          if (selectedFacultySecondary.value == null) {
            if (context.mounted) {
              AppSnackbar.error(context, AppHelper.translate('select_remote_faculty').toSentenceCase());
            }
            return false;
          }
          if (selectedDepartmentSecondary.value == null) {
            if (context.mounted) {
              AppSnackbar.error(context, AppHelper.translate('select_remote_department').toSentenceCase());
            }
            return false;
          }
        }
        if (selectedTrackMajorSecondary.value == null) {
          if (context.mounted) {
            AppSnackbar.error(context, AppHelper.translate('select_remote_track_major').toSentenceCase());
          }
          return false;
        }
        if (selectedStudyYearSecondary.value == null) {
          if (context.mounted) {
            AppSnackbar.error(context, AppHelper.translate('select_remote_study_year').toSentenceCase());
          }
          return false;
        }
        if (selectedSectionSecondary.value == null) {
          if (context.mounted) {
            AppSnackbar.error(context, AppHelper.translate('select_remote_section').toSentenceCase());
          }
          return false;
        }
      }
    }

    isLoading.value = true;
    try {
      DocumentReference ref = dbRefs.userRef.doc(userId);
      String currentUserId = userId ?? ref.id;

      if (userId == null) {
        var response = await addAuthUser({
          'email': emailController.text.toLowerCase().trim(),
          'password': passwordController.text,
          'name': nameController.text,
          'agencyId': setting.schoolSetting.value?.agencyId,
          'schoolId': dbRefs.schoolId.value,
          'role': UserModel.userTypeString(userType.value),
        });
        if (response.data['success'] != true) {
          if (context.mounted) {
            AppSnackbar.error(context, response.data['message'] ?? AppHelper.translate('user_creation_failed').toSentenceCase());
          }
          return false;
        }
        currentUserId = response.data['uid'];
        ref = dbRefs.userRef.doc(currentUserId);
      }

      if (fileImage.value != null) {
        await uploadImage();
      }

      List<String>? searchIndex = {...AppHelper.searchIndexGenerator(nameController.text.trim()), emailController.text.toLowerCase().trim(), regIdController.text.trim()}.toList();

      searchIndex.removeWhere((e) => e == '');

      UserModel dataUser = UserModel(
        id: currentUserId,
        name: nameController.text,
        email: emailController.text.toLowerCase().trim(),
        regId: regIdController.text.trim(),
        teacherCode: userType.value == UserType.teacher ? teacherCodeController.text.trim() : null,
        occupation: occupationController.text,
        description: descriptionController.text,
        phone: phoneController.text.trim(),
        address: addressController.text,
        image: imageUrl.value,
        birthdate: birthdate.value,
        gender: gender.value,
        schoolId: dbRefs.schoolId.value,
        agencyId: setting.schoolSetting.value?.agencyId,
        role: UserModel.userTypeString(userType.value),
        searchIndex: searchIndex,
        status: UserStatus.active,
        subscriptionTier: 'free',
        isCounselor: isCounselor.value,
      );

      if (userType.value == UserType.student) {
        Map<String, String> fatherData = Map.fromEntries(parentTextController[ParentType.father]!.entries.map((entry) => MapEntry(entry.key, entry.value.text)));
        Map<String, String> motherData = Map.fromEntries(parentTextController[ParentType.mother]!.entries.map((entry) => MapEntry(entry.key, entry.value.text)));
        Map<String, String> guardianData = Map.fromEntries(parentTextController[ParentType.guardian]!.entries.map((entry) => MapEntry(entry.key, entry.value.text)));
        if (isParentDetailSelected.value) {
          dataUser = dataUser.copyWith(fatherDetail: fatherData, motherDetail: motherData);
        }
        if (isGuardianDetailSelected.value) {
          dataUser = dataUser.copyWith(guardianDetail: guardianData);
        }
      }

      await ref.set(dataUser.toFirestore(), SetOptions(merge: true));

      if (userType.value == UserType.student) {
        String currentYear = setting.schoolSetting.value?.runningYear ?? fiEqualSafety;
        List<String> errorMessages = [];

        // Validate existing admissions
        QuerySnapshot snapshot = await dbRefs.studentAdmissionRef.where('user_id', isEqualTo: currentUserId).where('running_year', isEqualTo: currentYear).get();
        existingAdmissions.assignAll(snapshot.docs.map((doc) => StudentAdmissionModel.fromFirestore(doc)).toList());

        String? newTrackMajorId = selectedTrackMajor.value?.id;
        String? newClassroomId = selectedClassroom.value?.id;
        if (newTrackMajorId != null && existingAdmissions.any((a) => a.trackMajorId == newTrackMajorId && a.id != admissionPrimary.value?.id)) {
          errorMessages.add(AppHelper.translate('already_admitted_track_major').toSentenceCase());
        }
        if (newClassroomId != null && existingAdmissions.any((a) => a.classroomId == newClassroomId && a.id != admissionPrimary.value?.id)) {
          errorMessages.add(AppHelper.translate('already_admitted_classroom').toSentenceCase());
        }
        if (existingAdmissions.any((a) => (a.learningMode ?? 'inPerson') == 'inPerson' && a.id != admissionPrimary.value?.id)) {
          errorMessages.add(AppHelper.translate('already_admitted_inperson').toSentenceCase());
        }

        if (isDualAdmission.value && setting.schoolSetting.value?.supportsDualPaths == true) {
          String? newTrackMajorIdSecondary = selectedTrackMajorSecondary.value?.id;
          String? newClassroomIdSecondary = selectedClassroomSecondary.value?.id;
          if (newTrackMajorIdSecondary != null && existingAdmissions.any((a) => a.trackMajorId == newTrackMajorIdSecondary && a.id != admissionSecondary.value?.id)) {
            errorMessages.add(AppHelper.translate('already_admitted_remote_track_major').toSentenceCase());
          }
          if (newClassroomIdSecondary != null && existingAdmissions.any((a) => a.classroomId == newClassroomIdSecondary && a.id != admissionSecondary.value?.id)) {
            errorMessages.add(AppHelper.translate('already_admitted_remote_classroom').toSentenceCase());
          }
          if (existingAdmissions.any((a) => (a.learningMode ?? 'inPerson') == 'remote' && a.id != admissionSecondary.value?.id)) {
            errorMessages.add(AppHelper.translate('already_admitted_remote').toSentenceCase());
          }
        }

        if (errorMessages.isNotEmpty) {
          if (context.mounted) {
            AppSnackbar.error(context, errorMessages.join('\n').toSentenceCase());
          }
          isLoading.value = false;
          return false;
        }

        // Primary admission (inPerson)
        String primaryAdmId = admissionPrimary.value?.id ?? dbRefs.studentAdmissionRef.doc().id;
        StudentAdmissionModel primaryAdm = StudentAdmissionModel(
          id: primaryAdmId,
          userId: currentUserId,
          classroomId: selectedClassroom.value!.id,
          className: selectedClassroom.value!.name,
          studentImage: imageUrl.value,
          runningYear: currentYear,
          name: nameController.text,
          searchIndex: searchIndex,
          admissionStatus: StudentAdmissionModel.studentAdmissionStatusString(StudentAdmissionStatus.active),
          facultyId: setting.schoolSetting.value?.type == 'university' ? selectedFaculty.value?.id : null,
          departmentId: setting.schoolSetting.value?.type == 'university' ? selectedDepartment.value?.id : null,
          trackMajorId: selectedTrackMajor.value?.id,
          studyYearId: selectedStudyYear.value?.id,
          sectionId: selectedSection.value?.id,
          learningMode: 'inPerson',
        );
        await dbRefs.studentAdmissionRef.doc(primaryAdmId).set(primaryAdm.toFirestore(exceptNull: true), SetOptions(merge: true));

        // Secondary admission (remote) if dual
        if (isDualAdmission.value && setting.schoolSetting.value?.supportsDualPaths == true) {
          String secondaryAdmId = admissionSecondary.value?.id ?? dbRefs.studentAdmissionRef.doc().id;
          StudentAdmissionModel secondaryAdm = StudentAdmissionModel(
            id: secondaryAdmId,
            userId: currentUserId,
            classroomId: selectedClassroomSecondary.value!.id,
            className: selectedClassroom.value!.name,
            studentImage: imageUrl.value,
            runningYear: currentYear,
            name: nameController.text,
            searchIndex: searchIndex,
            admissionStatus: StudentAdmissionModel.studentAdmissionStatusString(StudentAdmissionStatus.active),
            facultyId: setting.schoolSetting.value?.type == 'university' ? selectedFacultySecondary.value?.id : null,
            departmentId: setting.schoolSetting.value?.type == 'university' ? selectedDepartmentSecondary.value?.id : null,
            trackMajorId: selectedTrackMajorSecondary.value?.id,
            studyYearId: selectedStudyYearSecondary.value?.id,
            sectionId: selectedSectionSecondary.value?.id,
            learningMode: 'remote',
          );
          await dbRefs.studentAdmissionRef.doc(secondaryAdmId).set(secondaryAdm.toFirestore(exceptNull: true), SetOptions(merge: true));
        } else if (admissionSecondary.value != null) {
          await dbRefs.studentAdmissionRef.doc(admissionSecondary.value!.id).delete();
          admissionSecondary.value = null;
        }

        if (father.value != null) {
          linkParent(type: ParentType.father, parentId: father.value!.id, studentId: currentUserId);
        }
        if (mother.value != null) {
          linkParent(type: ParentType.mother, parentId: mother.value!.id, studentId: currentUserId);
        }
        if (guardian.value != null) {
          linkParent(type: ParentType.guardian, parentId: guardian.value!.id, studentId: currentUserId);
        }
      }

      if (context.mounted) {
        AppSnackbar.success(context, AppHelper.translate(userId == null ? 'user_created_successfully' : 'user_updated_successfully').toSentenceCase());
      }
      return true;
    } catch (e) {
      if (context.mounted) {
        AppSnackbar.error(context, e.toString());
      }
      return false;
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> updatePassword({required BuildContext context}) async {
    if (isLoading.value) return;
    if (userData == null) return;

    if (updatePasswordController.text.isEmpty) {
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('enter_new_password').toSentenceCase());
      }
      return;
    }

    if (!formUpdatePasswordKey.currentState!.validate()) {
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('password_validation_failed').toSentenceCase());
      }
      return;
    }

    isLoading.value = true;
    try {
      var updatePasswordResult = await updateAuthUserPassword({
        'uid': userData!.id,
        'password': updatePasswordController.text,
      });

      if (updatePasswordResult.data != true) {
        throw Exception(AppHelper.translate('failed_to_update_password').toSentenceCase());
      }

      if (context.mounted) {
        AppSnackbar.success(context, AppHelper.translate('password_updated_successfully').toSentenceCase());
        updatePasswordController.clear();
      }

      // 1. Tangkap error spesifik dari Firebase Functions terlebih dahulu
    } on FirebaseFunctionsException catch (e) {
      print('🔥 Firebase Function Error [${e.code}]: ${e.message}');

      String errorMessage = AppHelper.translate('failed_to_update_password').toSentenceCase();

      // Terjemahkan kode error Firebase menjadi pesan yang jelas
      switch (e.code) {
        case 'not-found':
          errorMessage = 'Sistem Error: Nama fungsi tidak ditemukan. Cek ejaan fungsi di Node.js dan Flutter.';
          break;
        case 'internal':
          errorMessage = 'Sistem Error: ${e.message}';
          break;
        case 'unauthenticated':
          errorMessage = 'Sesi Anda tidak valid atau belum login.';
          break;
        case 'invalid-argument':
          errorMessage = 'Data tidak valid: ${e.message}'; // Mengambil pesan dari HttpsError di Node.js
          break;
        case 'unavailable':
        case 'deadline-exceeded':
          errorMessage = 'Koneksi ke peladen terputus (Timeout). Coba lagi dalam beberapa saat.';
          break;
        default:
          errorMessage = e.message ?? 'Terjadi kesalahan sistem (Kode: ${e.code}).';
      }

      if (context.mounted) {
        AppSnackbar.error(context, errorMessage);
      }

      // 2. Tangkap error umum lainnya (misal: koneksi internet mati, Exception buatan sendiri)
    } catch (e) {
      print('⚠️ General Error: $e');
      if (context.mounted) {
        // Hilangkan teks "Exception: " bawaan Dart agar UI lebih bersih
        String cleanError = e.toString().replaceAll('Exception: ', '');
        AppSnackbar.error(context, cleanError);
      }
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> updateEmail({required BuildContext context}) async {
    if (updateEmailLoading.value) return;
    if (userData == null) return;
    if (updateEmailController.text.isEmpty) {
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('enter_new_email').toSentenceCase());
      }
      return;
    }
    if (!formUpdateEmailKey.currentState!.validate()) {
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('email_validation_failed').toSentenceCase());
      }
      return;
    }

    updateEmailLoading.value = true;
    try {
      var updateEmailResult = await updateAuthUserEmail({
        'uid': userData!.id,
        'email': updateEmailController.text.toLowerCase().trim(),
      });

      if (updateEmailResult.data != true) {
        throw Exception(AppHelper.translate('failed_to_update_email').toSentenceCase());
      }

      // Update Firestore with the new email
      final userRef = dbRefs.userRef.doc(userData!.id);
      await userRef.update({'email': updateEmailController.text.toLowerCase().trim()});

      if (context.mounted) {
        AppSnackbar.success(context, AppHelper.translate('email_updated_successfully').toSentenceCase());
        // Sync the main email field so the UI reflects the new value
        emailController.text = updateEmailController.text;
        updateEmailController.clear();
      }
    } catch (e) {
      if (context.mounted) {
        AppSnackbar.error(context, e.toString());
      }
    } finally {
      updateEmailLoading.value = false;
    }
  }

  Future<void> uploadImage() async {
    String fileName = DateTime.now().millisecondsSinceEpoch.toString();
    String extension = '.jpg';
    String uploadPath = '${dbRefs.schoolId}/user/$fileName$extension';
    TaskSnapshot? uploadTasks = await StorageService.uploadFile(file: fileImage.value!, path: uploadPath, contentType: 'image/jpeg');
    if (uploadTasks != null) {
      imageUrl.value = await uploadTasks.ref.getDownloadURL();
    }
  }

  Future<List<UserModel>> getParent(String type) async {
    QuerySnapshot snapshot = await dbRefs.userRef.where('schoolId', isEqualTo: dbRefs.schoolId.value).where('role', isEqualTo: 'parent').get();
    return snapshot.docs.map((doc) => UserModel.fromFirestore(doc)).toList();
  }

  void autoUpdateParentValue({required ParentType type, required UserModel parent}) {
    parentTextController[type]?['name']?.text = parent.name ?? '';
    parentTextController[type]?['phone']?.text = parent.phone ?? '';
    parentTextController[type]?['address']?.text = parent.address ?? '';
    parentTextController[type]?['occupation']?.text = parent.occupation ?? '';
  }

  void getParentAccount({required ParentType type, required String? studentId}) async {
    String? typeString = StudentParentModel.parentTypeString(type);
    QuerySnapshot check = await dbRefs.studentParentRef.where('relation_type', isEqualTo: typeString ?? fiEqualSafety).where('student_id', isEqualTo: studentId ?? fiEqualSafety).get();
    if (check.size > 0) {
      StudentParentModel studentParent = StudentParentModel.fromFirestore(check.docs.first);
      DocumentSnapshot doc = await dbRefs.userRef.doc(studentParent.parentId).get();
      if (doc.exists) {
        UserModel parent = UserModel.fromFirestore(doc);
        if (type == ParentType.father) father.value = parent;
        if (type == ParentType.mother) mother.value = parent;
        if (type == ParentType.guardian) guardian.value = parent;
      }
    }
  }

  void linkParent({required ParentType type, required String? parentId, required String? studentId}) async {
    String? typeString = StudentParentModel.parentTypeString(type);
    QuerySnapshot check = await dbRefs.studentParentRef.where('relation_type', isEqualTo: typeString ?? fiEqualSafety).where('student_id', isEqualTo: studentId ?? fiEqualSafety).get();
    DocumentReference ref = dbRefs.studentParentRef.doc(check.docs.firstOrNull?.id ?? dbRefs.studentParentRef.doc().id);
    StudentParentModel data = StudentParentModel(
      id: ref.id,
      parentId: parentId,
      studentId: studentId,
      relationType: typeString,
    );
    await ref.set(data.toFirestore(exceptNull: true), SetOptions(merge: true));
  }
}
