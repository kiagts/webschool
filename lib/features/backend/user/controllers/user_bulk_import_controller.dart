import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:excel/excel.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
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
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:file_saver/file_saver.dart';

import '../../../../utils/helpers/capitalize.dart';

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

  // Progress tracker variables
  final currentProcessingName = RxString('');
  final currentIndex = RxInt(0);

  final importedData = <List<dynamic>>[].obs;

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

  void initializeRowStatuses(int count) {
    rowStatuses.clear();
    rowStatuses.addAll(List.generate(count, (_) => 'queued'));
  }

  void parseExcel(List<int> bytes) {
    try {
      var excel = Excel.decodeBytes(bytes);
      List<List<dynamic>> tempData = [];

      for (var table in excel.tables.keys) {
        var sheet = excel.tables[table]!;
        for (int i = 0; i < sheet.rows.length; i++) {
          var rowData = sheet.rows[i].map((cell) => cell?.value).toList();
          tempData.add(rowData);
        }
        break;
      }

      importedData.assignAll(tempData);
      initializeRowStatuses(tempData.length - 1);
    } catch (e) {
      errorMessage.value = 'Failed to parse Excel: $e';
    }
  }

  // Helper untuk membaca nilai cell dan MENGHAPUS tanda (') di awal string
  String getCellValue(dynamic cellValue) {
    if (cellValue == null) return '';
    String val = '';

    if (cellValue is TextCellValue)
      val = cellValue.value.text ?? '';
    else if (cellValue is IntCellValue)
      val = cellValue.value.toString();
    else if (cellValue is DoubleCellValue) {
      String str = cellValue.value.toString();
      if (str.endsWith('.0')) str = str.substring(0, str.length - 2);
      val = str;
    } else if (cellValue is DateCellValue) {
      val = "${cellValue.year}-${cellValue.month.toString().padLeft(2, '0')}-${cellValue.day.toString().padLeft(2, '0')}";
    } else {
      val = cellValue.toString().trim();
    }

    // Cek dan hapus single quote di awal karakter
    if (val.startsWith("'")) {
      val = val.substring(1);
    }

    return val.trim();
  }

  // ... (Pertahankan fungsi fetchFaculties, fetchDepartments, fetchTrackMajors, fetchStudyYears, fetchSections, fetchClassrooms, dan resetDownstreamSelections persis seperti sebelumnya) ...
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
    if (trackMajor != null) query = query.where('track_major_id', isEqualTo: trackMajor.id);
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

  Future<void> saveImport({required BuildContext context}) async {
    if (isLoading.value) return;
    if (userType.value == null) {
      errorMessage.value = AppHelper.translate('select_user_type');
      return;
    }
    if (userType.value == UserType.student && selectedClassroom.value == null) {
      errorMessage.value = AppHelper.translate('select_classroom');
      return;
    }

    if (importedData.length <= 1) {
      errorMessage.value = AppHelper.translate('no_data_to_import');
      return;
    }

    isLoading.value = true;
    errorMessage.value = null;

    try {
      int totalRows = importedData.length - 1;
      List<String> rowErrors = [];
      int successfulRows = 0;

      for (var i = 1; i < importedData.length; i++) {
        final row = importedData[i];
        String name = getCellValue(row.length > 1 ? row[1] : '');

        // Update UI states
        currentIndex.value = i;
        currentProcessingName.value = name.isNotEmpty ? name : 'Unknown User';
        rowStatuses[i - 1] = 'importing';

        // Memberi waktu UI untuk melakukan re-render animasi progress
        await Future.delayed(const Duration(milliseconds: 50));

        try {
          String email = getCellValue(row.length > 2 ? row[2] : '');
          String password = getCellValue(row.length > 3 ? row[3] : '');
          String regId = getCellValue(row.length > 4 ? row[4] : '');
          String teacherCode = getCellValue(row.length > 5 ? row[5] : '');
          String phone = getCellValue(row.length > 6 ? row[6] : '');
          String address = getCellValue(row.length > 7 ? row[7] : '');
          String birthdateStr = getCellValue(row.length > 8 ? row[8] : '');

          if (name.isEmpty || email.isEmpty || password.isEmpty) {
            rowErrors.add(AppHelper.translate('invalid_row_data', args: [(i + 1).toString()]));
            rowStatuses[i - 1] = 'failed';
            continue;
          }

          var addUserResult = await addAuthUser({
            'email': email,
            'password': password,
            'name': name,
            'agencyId': setting.schoolSetting.value?.agencyId,
            'schoolId': dbRefs.schoolId.value,
            'role': UserModel.userTypeString(userType.value),
          });

          if (addUserResult.data['success'] != true) {
            rowErrors.add(AppHelper.translate('row_auth_failed', args: [(i + 1).toString(), email, addUserResult.data['message'] ?? 'unknown']));
            rowStatuses[i - 1] = 'failed';
            continue;
          }

          String uid = addUserResult.data['uid'];
          DocumentReference userRef = dbRefs.userRef.doc(uid);

          Timestamp? parsedBirthdate;
          if (birthdateStr.isNotEmpty) {
            try {
              parsedBirthdate = Timestamp.fromDate(DateTime.parse(birthdateStr));
            } catch (e) {
              debugPrint("Invalid birthdate format for $name");
            }
          }

          String? registrationId = (userType.value == UserType.student || userType.value == UserType.teacher || userType.value == UserType.staff) ? regId : null;

          List<String>? searchIndex = {...AppHelper.searchIndexGenerator(name), email, registrationId ?? ''}.toList();

          searchIndex.removeWhere((e) => e == '');

          UserModel user = UserModel(
            id: uid,
            name: name,
            email: email,
            role: UserModel.userTypeString(userType.value),
            regId: registrationId,
            teacherCode: userType.value == UserType.teacher ? (teacherCode.isNotEmpty ? teacherCode : null) : null,
            phone: phone.isNotEmpty ? phone : null,
            address: address.isNotEmpty ? address : null,
            birthdate: parsedBirthdate,
            searchIndex: searchIndex,
            status: UserStatus.active,
            schoolId: dbRefs.schoolId.value,
            agencyId: setting.schoolSetting.value?.agencyId,
            subscriptionTier: 'free',
          );

          await userRef.set(user.toFirestore(), SetOptions(merge: true));

          if (userType.value == UserType.student) {
            String currentYear = setting.schoolSetting.value?.runningYear ?? fiEqualSafety;
            DocumentReference admRef = dbRefs.studentAdmissionRef.doc();
            StudentAdmissionModel adm = StudentAdmissionModel(
              id: admRef.id,
              userId: uid,
              classroomId: selectedClassroom.value?.id,
              className: selectedClassroom.value?.name,
              runningYear: currentYear,
              name: name,
              searchIndex: searchIndex,
              admissionStatus: 'active',
              facultyId: setting.schoolSetting.value?.type == 'university' ? selectedFaculty.value?.id : null,
              departmentId: setting.schoolSetting.value?.type == 'university' ? selectedDepartment.value?.id : null,
              trackMajorId: selectedTrackMajor.value?.id,
              studyYearId: selectedStudyYear.value?.id,
              sectionId: selectedSection.value?.id,
              learningMode: 'inPerson',
            );
            await admRef.set(adm.toFirestore(exceptNull: true), SetOptions(merge: true));
          }

          successfulRows++;
          rowStatuses[i - 1] = 'success';
          uploadProgress.value = i / totalRows;
        } catch (e) {
          rowErrors.add(AppHelper.translate('error_importing_row', args: [(i + 1).toString(), e.toString()]));
          rowStatuses[i - 1] = 'failed';
        }
      }

      if (successfulRows == totalRows) {
        if (context.mounted) AppSnackbar.success(context, AppHelper.translate('users_imported_successfully'));
      } else if (successfulRows > 0) {
        if (context.mounted) AppSnackbar.warning(context, AppHelper.translate('partial_import_success', args: [successfulRows.toString(), totalRows.toString(), rowErrors.length.toString()]));
      }

      if (rowErrors.isNotEmpty) {
        errorMessage.value = AppHelper.translate('import_with_errors', args: [rowErrors.join('\n')]);
      }
    } catch (e) {
      errorMessage.value = AppHelper.translate('unexpected_error', args: [e.toString()]);
      if (context.mounted) AppSnackbar.error(context, errorMessage.value!);
    } finally {
      isLoading.value = false;
      currentProcessingName.value = '';
      if (context.mounted && errorMessage.value == null) {
        Navigator.of(context).pop();
      }
    }
  }

  Future<void> generateExcelTemplate(BuildContext context) async {
    try {
      var excel = Excel.createExcel();
      String sheetName = 'Users';
      Sheet sheetObject = excel[sheetName];
      excel.setDefaultSheet(sheetName);

      if (excel.tables.keys.contains('Sheet1')) {
        excel.delete('Sheet1');
      }

      sheetObject.appendRow([
        TextCellValue('No'),
        TextCellValue('Name'),
        TextCellValue('Email'),
        TextCellValue('Password'),
        TextCellValue("Reg ID (Use ' before 0, e.g. '0123)"),
        TextCellValue('Teacher Code (Optional)'),
        TextCellValue("Phone (Use ' before 0)"),
        TextCellValue('Address'),
        TextCellValue('Birthdate (YYYY-MM-DD)'),
      ]);

      sheetObject.appendRow([
        TextCellValue('1'),
        TextCellValue('John Doe'),
        TextCellValue('john.doe@example.com'),
        TextCellValue('password123'),
        TextCellValue("'0123456789"),
        TextCellValue('T001'),
        TextCellValue("'08123456789"),
        TextCellValue('Jl. Merdeka No 1'),
        TextCellValue('1990-01-01'),
      ]);

      var fileBytes = excel.save();
      if (fileBytes != null) {
        if (kIsWeb) {
          await FileSaver.instance.saveFile(
            name: 'user_import_template',
            bytes: Uint8List.fromList(fileBytes),
            fileExtension: 'xlsx',
            mimeType: MimeType.microsoftExcel,
          );
        } else {
          await FileSaver.instance.saveAs(
            name: 'user_import_template',
            bytes: Uint8List.fromList(fileBytes),
            fileExtension: 'xlsx',
            mimeType: MimeType.microsoftExcel,
          );
        }
        if (context.mounted) AppSnackbar.success(context, AppHelper.translate('excel_template_downloaded').toSentenceCase());
      }
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, AppHelper.translate('failed_to_generate_excel').toSentenceCase());
    }
  }
}
