import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:csv/csv.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/institutional/department_model.dart';
import 'package:skulhub/models/institutional/faculty_model.dart';
import 'package:skulhub/models/institutional/section_model.dart';
import 'package:skulhub/models/institutional/study_year_model.dart';
import 'package:skulhub/models/institutional/track_major_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/cloud_function_reference.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:file_saver/file_saver.dart';

class UserBulkImportController extends GetxController {
  final dbRefs = Get.find<FirestoreReferences>();
  final InstitutionSettingController setting = Get.find<InstitutionSettingController>();

  final selectedClassroom = Rxn<ClassroomModel>();
  final userType = Rxn<UserType>();
  final pickedFile = Rxn<PlatformFile>();
  final isLoading = RxBool(false);
  final uploadProgress = RxDouble(0.0);
  final errorMessage = RxnString();
  final rowStatuses = <String>[].obs;
  final csvData = <List<dynamic>>[].obs;

  // Added for hierarchical dropdowns
  final selectedFaculty = Rxn<FacultyModel>();
  final selectedDepartment = Rxn<DepartmentModel>();
  final selectedTrackMajor = Rxn<TrackMajorModel>();
  final selectedStudyYear = Rxn<StudyYearModel>();
  final selectedSection = Rxn<SectionModel>();
  final selectedFacultySecondary = Rxn<FacultyModel>();
  final selectedDepartmentSecondary = Rxn<DepartmentModel>();
  final selectedTrackMajorSecondary = Rxn<TrackMajorModel>();
  final selectedStudyYearSecondary = Rxn<StudyYearModel>();
  final selectedSectionSecondary = Rxn<SectionModel>();
  final selectedClassroomSecondary = Rxn<ClassroomModel>();
  final isDualAdmission = RxBool(false);

  void setCsvData(List<List<dynamic>> data) {
    csvData.assignAll(data);
    initializeRowStatuses(data.length - 1);
  }

  void initializeRowStatuses(int count) {
    rowStatuses.clear();
    rowStatuses.addAll(List.generate(count, (_) => 'queued'));
  }

  // Fetch methods for dropdowns
  Future<List<FacultyModel>> fetchFaculties({required bool isPrimary}) async {
    QuerySnapshot snapshot = await dbRefs.facultyRef.get();
    return snapshot.docs.map((doc) => FacultyModel.fromFirestore(doc)).toList();
  }

  Future<List<DepartmentModel>> fetchDepartments({required bool isPrimary}) async {
    final faculty = isPrimary ? selectedFaculty.value : selectedFacultySecondary.value;
    if (faculty == null) return [];
    QuerySnapshot snapshot = await dbRefs.departmentsRef.where('faculty_id', isEqualTo: faculty.id).get();
    return snapshot.docs.map((doc) => DepartmentModel.fromFirestore(doc)).toList();
  }

  Future<List<TrackMajorModel>> fetchTrackMajors({required bool isPrimary}) async {
    Query query = dbRefs.trackMajorRef;
    query = query.where('learning_mode', isEqualTo: isPrimary ? 'inPerson' : 'remote');
    if (setting.schoolSetting.value?.type == 'university') {
      final faculty = isPrimary ? selectedFaculty.value : selectedFacultySecondary.value;
      final department = isPrimary ? selectedDepartment.value : selectedDepartmentSecondary.value;
      if (faculty != null) query = query.where('faculty_id', isEqualTo: faculty.id);
      if (department != null) query = query.where('department_id', isEqualTo: department.id);
    }
    QuerySnapshot snapshot = await query.get();
    return snapshot.docs.map((doc) => TrackMajorModel.fromFirestore(doc)).toList();
  }

  Future<List<StudyYearModel>> fetchStudyYears({required bool isPrimary}) async {
    QuerySnapshot snapshot = await dbRefs.studyYearRef.get();
    return snapshot.docs.map((doc) => StudyYearModel.fromFirestore(doc)).toList();
  }

  Future<List<SectionModel>> fetchSections({required bool isPrimary}) async {
    Query query = dbRefs.sectionRef;
    final trackMajor = isPrimary ? selectedTrackMajor.value : selectedTrackMajorSecondary.value;
    final studyYear = isPrimary ? selectedStudyYear.value : selectedStudyYearSecondary.value;
    if (trackMajor != null) query = query.where('track_major_id', isEqualTo: trackMajor.id);
    //if (studyYear != null) query = query.where('study_year_id', isEqualTo: studyYear.id);
    if (setting.schoolSetting.value?.type == 'university') {
      final faculty = isPrimary ? selectedFaculty.value : selectedFacultySecondary.value;
      final department = isPrimary ? selectedDepartment.value : selectedDepartmentSecondary.value;
      if (faculty != null) query = query.where('faculty_id', isEqualTo: faculty.id);
      if (department != null) query = query.where('department_id', isEqualTo: department.id);
    }
    QuerySnapshot snapshot = await query.get();
    return snapshot.docs.map((doc) => SectionModel.fromFirestore(doc)).toList();
  }

  Future<List<ClassroomModel>> fetchClassrooms({required bool isPrimary}) async {
    Query query = dbRefs.classroomRef.where('running_year', isEqualTo: setting.schoolSetting.value?.runningYear ?? fiEqualSafety);
    final section = isPrimary ? selectedSection.value : selectedSectionSecondary.value;
    final studyYear = isPrimary ? selectedStudyYear.value : selectedStudyYearSecondary.value;
    final trackMajor = isPrimary ? selectedTrackMajor.value : selectedTrackMajorSecondary.value;
    if (section != null) query = query.where('section_id', isEqualTo: section.id);
    if (studyYear != null) query = query.where('study_year_id', isEqualTo: studyYear.id);
    if (trackMajor != null) query = query.where('track_major_id', isEqualTo: trackMajor.id);
    if (setting.schoolSetting.value?.type == 'university') {
      final faculty = isPrimary ? selectedFaculty.value : selectedFacultySecondary.value;
      final department = isPrimary ? selectedDepartment.value : selectedDepartmentSecondary.value;
      if (faculty != null) query = query.where('faculty_id', isEqualTo: faculty.id);
      if (department != null) query = query.where('department_id', isEqualTo: department.id);
    }
    QuerySnapshot snapshot = await query.get();
    return snapshot.docs.map((doc) => ClassroomModel.fromFirestore(doc)).toList();
  }

  void resetDownstreamSelections({required bool isPrimary, bool facultyChanged = false, bool departmentChanged = false, bool trackMajorChanged = false, bool studyYearChanged = false, bool sectionChanged = false}) {
    if (isPrimary) {
      if (facultyChanged) {
        selectedDepartment.value = null;
        selectedTrackMajor.value = null;
        selectedStudyYear.value = null;
        selectedSection.value = null;
        selectedClassroom.value = null;
      } else if (departmentChanged) {
        selectedTrackMajor.value = null;
        selectedStudyYear.value = null;
        selectedSection.value = null;
        selectedClassroom.value = null;
      } else if (trackMajorChanged || studyYearChanged) {
        selectedSection.value = null;
        selectedClassroom.value = null;
      } else if (sectionChanged) {
        selectedClassroom.value = null;
      }
    } else {
      if (facultyChanged) {
        selectedDepartmentSecondary.value = null;
        selectedTrackMajorSecondary.value = null;
        selectedStudyYearSecondary.value = null;
        selectedSectionSecondary.value = null;
        selectedClassroomSecondary.value = null;
      } else if (departmentChanged) {
        selectedTrackMajorSecondary.value = null;
        selectedStudyYearSecondary.value = null;
        selectedSectionSecondary.value = null;
        selectedClassroomSecondary.value = null;
      } else if (trackMajorChanged || studyYearChanged) {
        selectedSectionSecondary.value = null;
        selectedClassroomSecondary.value = null;
      } else if (sectionChanged) {
        selectedClassroomSecondary.value = null;
      }
    }
  }

  Future<void> saveImport({
    required BuildContext context,
  }) async {
    if (isLoading.value) return;
    if (userType.value == null) {
      errorMessage.value = AppHelper.translate('select_user_type');
      return;
    }
    if (userType.value == UserType.student && selectedClassroom.value == null) {
      errorMessage.value = AppHelper.translate('select_classroom');
      return;
    }
    if (userType.value == UserType.student) {
      if (setting.schoolSetting.value?.type == 'university') {
        if (selectedFaculty.value == null) {
          errorMessage.value = AppHelper.translate('select_faculty');
          return;
        }
        if (selectedDepartment.value == null) {
          errorMessage.value = AppHelper.translate('select_department');
          return;
        }
      }
      if (selectedTrackMajor.value == null) {
        errorMessage.value = AppHelper.translate('select_track_major');
        return;
      }
      if (selectedTrackMajor.value?.learningMode != 'inPerson') {
        errorMessage.value = AppHelper.translate('primary_track_must_be_inperson');
        return;
      }
      if (selectedStudyYear.value == null) {
        errorMessage.value = AppHelper.translate('select_study_year');
        return;
      }
      if (selectedSection.value == null) {
        errorMessage.value = AppHelper.translate('select_section');
        return;
      }
      if (isDualAdmission.value && setting.schoolSetting.value?.supportsDualPaths == true) {
        if (selectedClassroomSecondary.value == null) {
          errorMessage.value = AppHelper.translate('select_remote_classroom');
          return;
        }
        if (setting.schoolSetting.value?.type == 'university') {
          if (selectedFacultySecondary.value == null) {
            errorMessage.value = AppHelper.translate('select_remote_faculty');
            return;
          }
          if (selectedDepartmentSecondary.value == null) {
            errorMessage.value = AppHelper.translate('select_remote_department');
            return;
          }
        }
        if (selectedTrackMajorSecondary.value == null) {
          errorMessage.value = AppHelper.translate('select_remote_track_major');
          return;
        }
        if (selectedTrackMajorSecondary.value?.learningMode != 'remote') {
          errorMessage.value = AppHelper.translate('secondary_track_must_be_remote');
          return;
        }
        if (selectedStudyYearSecondary.value == null) {
          errorMessage.value = AppHelper.translate('select_remote_study_year');
          return;
        }
        if (selectedSectionSecondary.value == null) {
          errorMessage.value = AppHelper.translate('select_remote_section');
          return;
        }
      }
    }
    if (csvData.length <= 1) {
      errorMessage.value = AppHelper.translate('no_data_to_import');
      return;
    }

    isLoading.value = true;
    errorMessage.value = null;

    try {
      final headerRow = csvData[0];
      List<String> headers = headerRow.map((e) => (e?.toString() ?? '').toLowerCase()).toList();

      if (!headers.contains('name') || !headers.contains('email') || !headers.contains('password')) {
        throw Exception(AppHelper.translate('invalid_csv_format'));
      }

      int totalRows = csvData.length - 1;
      List<String> rowErrors = [];
      int successfulRows = 0;

      for (var i = 1; i < csvData.length; i++) {
        rowStatuses[i - 1] = 'importing';
        await Future.delayed(Duration.zero); // Yield to allow UI update
        final row = csvData[i];
        try {
          String name = (row[1]?.toString() ?? '').trim();
          String regId = (row[2]?.toString() ?? '').trim();
          String email = (row[3]?.toString() ?? '').trim();
          String password = (row[4]?.toString() ?? '').trim();

          if (name.isEmpty || email.isEmpty || password.isEmpty) {
            rowErrors.add(AppHelper.translate('invalid_row_data', args: [(i + 1).toString()]));
            rowStatuses[i - 1] = 'failed';
            uploadProgress.value = i / totalRows;
            await Future.delayed(Duration.zero); // Yield to allow UI update
            continue;
          }

          var addUserResult = await addAuthUser({
            'email': email,
            'password': password,
            'name': name,
            'schoolId': dbRefs.schoolId.value,
            'role': UserModel.userTypeString(userType.value),
          });

          if (addUserResult.data['success'] != true) {
            rowErrors.add(AppHelper.translate('row_auth_failed', args: [(i + 1).toString(), email, addUserResult.data['message'] ?? 'unknown']));
            rowStatuses[i - 1] = 'failed';
            uploadProgress.value = i / totalRows;
            await Future.delayed(Duration.zero); // Yield to allow UI update
            continue;
          }

          String uid = addUserResult.data['uid'];
          DocumentReference userRef = dbRefs.userRef.doc(uid);

          UserModel user = UserModel(
            id: uid,
            name: name,
            email: email,
            role: UserModel.userTypeString(userType.value),
            regId: userType.value == UserType.student || userType.value == UserType.teacher ? regId : null,
            searchIndex: AppHelper.searchIndexGenerator(name),
            status: UserStatus.active,
          );

          await userRef.set(user.toFirestore(), SetOptions(merge: true));

          if (userType.value == UserType.student) {
            String currentYear = setting.schoolSetting.value?.runningYear ?? fiEqualSafety;
            DocumentReference admRef = dbRefs.studentAdmissionRef.doc();
            StudentAdmissionModel adm = StudentAdmissionModel(
              id: admRef.id,
              userId: uid,
              classroomId: selectedClassroom.value?.id,
              runningYear: currentYear,
              name: name,
              searchIndex: AppHelper.searchIndexGenerator(name),
              admissionStatus: 'active',
              facultyId: setting.schoolSetting.value?.type == 'university' ? selectedFaculty.value?.id : null,
              departmentId: setting.schoolSetting.value?.type == 'university' ? selectedDepartment.value?.id : null,
              trackMajorId: selectedTrackMajor.value?.id,
              studyYearId: selectedStudyYear.value?.id,
              sectionId: selectedSection.value?.id,
              learningMode: 'inPerson',
            );
            await admRef.set(adm.toFirestore(exceptNull: true), SetOptions(merge: true));

            if (isDualAdmission.value && setting.schoolSetting.value?.supportsDualPaths == true) {
              DocumentReference admRefSecondary = dbRefs.studentAdmissionRef.doc();
              StudentAdmissionModel admSecondary = StudentAdmissionModel(
                id: admRefSecondary.id,
                userId: uid,
                classroomId: selectedClassroomSecondary.value!.id,
                runningYear: currentYear,
                name: name,
                searchIndex: AppHelper.searchIndexGenerator(name),
                admissionStatus: 'active',
                facultyId: setting.schoolSetting.value?.type == 'university' ? selectedFacultySecondary.value?.id : null,
                departmentId: setting.schoolSetting.value?.type == 'university' ? selectedDepartmentSecondary.value?.id : null,
                trackMajorId: selectedTrackMajorSecondary.value?.id,
                studyYearId: selectedStudyYearSecondary.value?.id,
                sectionId: selectedSectionSecondary.value?.id,
                learningMode: 'remote',
              );
              await admRefSecondary.set(admSecondary.toFirestore(exceptNull: true), SetOptions(merge: true));
            }
          }

          successfulRows++;
          rowStatuses[i - 1] = 'success';
          uploadProgress.value = i / totalRows;
          await Future.delayed(Duration.zero); // Yield to allow UI update
        } catch (e) {
          print(e);
          rowErrors.add(AppHelper.translate('error_importing_row', args: [(i + 1).toString(), e.toString()]));
          rowStatuses[i - 1] = 'failed';
          uploadProgress.value = i / totalRows;
          await Future.delayed(Duration.zero); // Yield to allow UI update
        }
      }

      if (successfulRows == totalRows) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(AppHelper.translate('users_imported_successfully')),
              backgroundColor: Colors.green,
            ),
          );
        }
      } else if (successfulRows > 0) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(AppHelper.translate('partial_import_success', args: [successfulRows.toString(), totalRows.toString(), rowErrors.length.toString()])),
              backgroundColor: Colors.orange,
              duration: const Duration(seconds: 5),
            ),
          );
        }
      } else {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(AppHelper.translate('no_users_imported')),
              backgroundColor: Colors.red,
            ),
          );
        }
      }

      if (rowErrors.isNotEmpty) {
        errorMessage.value = AppHelper.translate('import_with_errors', args: [rowErrors.join('\n')]);
      }
    } catch (e) {
      errorMessage.value = AppHelper.translate('unexpected_error', args: [e.toString()]);
      debugPrint(e.toString());
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppHelper.translate('unexpected_error', args: [e.toString()])),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      isLoading.value = false;
      if (context.mounted && errorMessage.value == null) {
        Navigator.of(context).pop();
      }
    }
  }

  Future<void> generateCsvTemplate(BuildContext context) async {
    const headers = ['No', 'Name', 'Reg ID', 'Email', 'Password'];
    List<List<String>> rows = [
      headers,
      ['1', 'John Doe', 'JD001', 'john.doe@example.com', 'password123'],
    ];

    String csvContent = const ListToCsvConverter().convert(rows);
    Uint8List bytes = utf8.encode(csvContent);

    try {
      if (kIsWeb) {
        String filePath = await FileSaver.instance.saveFile(
          name: 'user_import_template',
          bytes: bytes,
          fileExtension: 'csv',
          mimeType: MimeType.other,
        );
        AppSnackbar.success(context, AppHelper.translate('csv_template_downloaded').toSentenceCase());
      } else {
        final saveAs = await FileSaver.instance.saveAs(
          name: 'user_import_template',
          bytes: bytes,
          fileExtension: 'csv',
          mimeType: MimeType.other,
        );
        if (saveAs == null) return;
        AppSnackbar.success(context, AppHelper.translate('csv_template_downloaded').toSentenceCase());
      }
    } catch (e) {
      AppSnackbar.error(context, AppHelper.translate('failed_to_generate_csv').toSentenceCase());
    }
  }
}
