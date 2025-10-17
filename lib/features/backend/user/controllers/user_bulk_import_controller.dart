import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:csv/csv.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:file_picker/file_picker.dart';
import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/cloud_function_reference.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:universal_platform/universal_platform.dart';

class UserBulkImportController extends GetxController {
  final dbRefs = Get.find<FirestoreReferences>();
  final InstitutionSettingController setting = Get.find<InstitutionSettingController>();

  final selectedClassroom = Rxn<ClassroomModel>();
  final userType = Rxn<UserType>();
  final pickedFile = Rxn<PlatformFile>();
  final isLoading = RxBool(false);
  final uploadProgress = RxDouble(0.0);
  final errorMessage = RxnString();

  Future<void> saveImport({
    required List<dynamic> csvData,
    required BuildContext context,
  }) async {
    if (isLoading.value) return;
    if (userType.value == null) {
      errorMessage.value = tr('select_user_type');
      return;
    }
    if (userType.value == UserType.student && selectedClassroom.value == null) {
      errorMessage.value = tr('select_classroom');
      return;
    }
    if (csvData.length <= 1) {
      errorMessage.value = tr('no_data_to_import');
      return;
    }

    isLoading.value = true;
    errorMessage.value = null;

    try {
      final headerRow = csvData[0] as List<dynamic>;
      List<String> headers = headerRow.map((e) => (e?.toString() ?? '').toLowerCase()).toList();

      if (!headers.contains('name') || !headers.contains('email') || !headers.contains('password')) {
        throw Exception(tr('invalid_csv_format'));
      }

      int totalRows = csvData.length - 1;
      List<String> rowErrors = [];
      int successfulRows = 0;

      for (var i = 1; i < csvData.length; i++) {
        final row = csvData[i] as List<dynamic>;
        try {
          String name = (row[1]?.toString() ?? '').trim();
          String regId = (row[2]?.toString() ?? '').trim();
          String email = (row[3]?.toString() ?? '').toLowerCase().trim();
          String password = row[4]?.toString() ?? '';

          if (email.isEmpty || password.isEmpty || name.isEmpty) {
            rowErrors.add(tr('row_missing_fields', args: [i.toString()]));
            uploadProgress.value = i / totalRows;
            continue;
          }
          if (!RegExp(r'^[^@]+@[^@]+\.[^@]+').hasMatch(email)) {
            rowErrors.add(tr('row_invalid_email', args: [i.toString(), email]));
            uploadProgress.value = i / totalRows;
            continue;
          }
          if (password.length < 8) {
            rowErrors.add(tr('row_password_short', args: [i.toString(), email]));
            uploadProgress.value = i / totalRows;
            continue;
          }

          QuerySnapshot checkEmail = await dbRefs.userRef.where('email', isEqualTo: email).get();
          if (checkEmail.size > 0) {
            rowErrors.add(tr('row_email_exists', args: [i.toString(), email]));
            uploadProgress.value = i / totalRows;
            continue;
          }

          var addUserResult = await addAuthUser({
            'email': email,
            'password': password,
            'name': name,
            'agencyId': setting.schoolSetting.value?.agencyId ?? 'defaultAgencyId',
            'schoolId': dbRefs.schoolId.value,
            'role': UserModel.userTypeString(userType.value),
          });

          if (addUserResult.data['success'] != true) {
            rowErrors.add(tr('row_auth_failed', args: [i.toString(), email, addUserResult.data['message'] ?? 'unknown']));
            uploadProgress.value = i / totalRows;
            continue;
          }

          String uid = addUserResult.data['uid'];
          DocumentReference userRef = dbRefs.userRef.doc(uid);

          UserModel dataUser = UserModel(
            id: uid,
            name: name,
            searchIndex: AppHelper.searchIndexGenerator(name),
            role: UserModel.userTypeString(userType.value),
            email: email,
            regId: regId,
            status: UserStatus.active,
            joinedAt: Timestamp.now(),
          );

          await userRef.set(dataUser.toFirestore(), SetOptions(merge: true));

          if (userType.value == UserType.student) {
            DocumentReference admissionRef = dbRefs.studentAdmissionRef.doc();
            StudentAdmissionModel admissionData = StudentAdmissionModel(
              id: admissionRef.id,
              userId: uid,
              runningYear: setting.schoolSetting.value?.runningYear,
              admissionStatus: StudentAdmissionModel.studentAdmissionStatusString(StudentAdmissionStatus.active),
              classroomId: selectedClassroom.value?.id,
            );
            await admissionRef.set(admissionData.toFirestore(), SetOptions(merge: true));
          }

          successfulRows++;
          uploadProgress.value = i / totalRows;
        } catch (rowError) {
          rowErrors.add(tr('row_processing_error', args: [i.toString(), row[3]?.toString() ?? 'unknown email', rowError.toString()]));
          uploadProgress.value = i / totalRows;
        }
      }

      if (context.mounted) {
        if (successfulRows == totalRows) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(tr('users_imported_successfully')),
              backgroundColor: Colors.green,
            ),
          );
        } else if (successfulRows > 0) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(tr('partial_import_success', args: [successfulRows.toString(), totalRows.toString(), rowErrors.length.toString()])),
              backgroundColor: Colors.orange,
              duration: const Duration(seconds: 5),
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(tr('no_users_imported')),
              backgroundColor: Colors.red,
            ),
          );
        }

        if (rowErrors.isNotEmpty) {
          errorMessage.value = tr('import_with_errors', args: [rowErrors.join('\n')]);
        }
      }
    } catch (e) {
      errorMessage.value = tr('unexpected_error', args: [e.toString()]);
      debugPrint(e.toString());
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(tr('unexpected_error', args: [e.toString()])),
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
