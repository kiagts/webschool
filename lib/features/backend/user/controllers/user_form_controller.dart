import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/models/student/student_parent_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/cloud_function_reference.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/api_service.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class UserFormController extends GetxController {
  final String? userId;
  UserFormController({this.userId});
  InstitutionSettingController setting = Get.find();

  UserModel? userData;
  final dbRefs = Get.find<FirestoreReferences>();

  GlobalKey<FormBuilderState> formKey = GlobalKey<FormBuilderState>();
  GlobalKey<FormBuilderState> formUpdatePasswordKey = GlobalKey<FormBuilderState>();
  GlobalKey<FormBuilderState> formUpdateEmailKey = GlobalKey<FormBuilderState>();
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
  TextEditingController updateEmailController = TextEditingController();

  final selectedClassroom = Rxn<ClassroomModel>();
  final isParentDetailSelected = Rx(false);
  final isGuardianDetailSelected = Rx(false);
  final father = Rxn<UserModel>();
  final mother = Rxn<UserModel>();
  final guardian = Rxn<UserModel>();
  final birthdate = Rxn<Timestamp>();
  final gender = Rxn<String>();
  final userType = Rxn<UserType>();
  final imageUrl = Rx<String>('');
  final fileImage = Rxn<XFile>();
  final isLoading = RxBool(false);
  final updateLoading = RxBool(false);
  final updateEmailLoading = RxBool(false);

  final firstLoading = RxBool(true);

  @override
  void onReady() {
    super.onReady();
    ParentType.values.map((e) {
      return parentTextController[e] = {
        'name': TextEditingController(),
        'phone': TextEditingController(),
        'address': TextEditingController(),
        'occupation': TextEditingController(),
      };
    }).toList();
    initData();
  }

  Future<void> initData() async {
    if (userId != null) {
      userData = await UserService.getUserById(userId!);

      if (userData == null) return;

      nameController.text = userData!.name ?? '';
      regIdController.text = userData!.regId ?? '';
      teacherCodeController.text = userData!.teacherCode ?? '';
      occupationController.text = userData!.occupation ?? '';
      descriptionController.text = userData!.description ?? '';
      addressController.text = userData!.address ?? '';
      phoneController.text = userData!.phone ?? '';
      emailController.text = userData!.email ?? '';
      imageUrl.value = userData!.image ?? '';
      userType.value = UserModel.userTypeEnum(userData!.role);
      birthdate.value = userData!.birthdate;
      gender.value = userData!.gender;
      addressController.text = userData!.address ?? '';
      updateEmailController.text = userData!.email ?? '';

      ParentType.values.map((e) {
        Map? data = e == ParentType.father ? userData!.fatherDetail : (e == ParentType.mother ? userData!.motherDetail : userData!.guardianDetail);
        data?.forEach((key, controller) {
          parentTextController[e]?[key]?.text = controller;
        });
      }).toList();
      getAdmission();
      getParentAccount(type: ParentType.father, studentId: userData!.id);
      getParentAccount(type: ParentType.mother, studentId: userData!.id);
      getParentAccount(type: ParentType.guardian, studentId: userData!.id);
    }

    firstLoading.value = false;
  }

  void clearData() {
    nameController.text = '';
    regIdController.text = '';
    teacherCodeController.text = '';
    occupationController.text = '';
    descriptionController.text = '';
    addressController.text = '';
    emailController.text = '';
    passwordController.text = '';
    phoneController.text = '';
    imageUrl.value = '';
    birthdate.value = null;
    gender.value = null;
    addressController.text = '';
    updatePasswordController.text = '';
    updateEmailController.text = '';
    ParentType.values.map((e) {
      parentTextController[e]?.forEach((key, controller) {
        controller.text = '';
      });
    }).toList();
  }

  void addUser({required BuildContext context}) async {
    if (isLoading.value) return;
    if (!formKey.currentState!.validate() || userType.value == null) {
      if (context.mounted) AppSnackbar.error(context, tr('fill_required_field'));
      return;
    }

    String email0 = emailController.text.toLowerCase().trim();
    String password0 = passwordController.text;

    isLoading.value = true;

    try {
      var addUser = await addAuthUser({
        'email': email0,
        'password': password0,
        'name': nameController.text,
        'agencyId': setting.schoolSetting.value?.agencyId,
        'schoolId': dbRefs.schoolId.value,
        'role': UserModel.userTypeString(userType.value),
      });

      if (addUser.data['success'] != true) return;

      var uid = addUser.data['uid'];

      final userRef = dbRefs.userRef;
      DocumentReference ref = userRef.doc(uid);

      if (fileImage.value != null) {
        await uploadImage();
      }

      UserModel dataUser = UserModel(
        name: nameController.text,
        gender: gender.value,
        birthdate: birthdate.value,
        searchIndex: AppHelper.searchIndexGenerator(nameController.text.trim()),
        occupation: occupationController.text,
        description: descriptionController.text,
        role: userData != null ? null : UserModel.userTypeString(userType.value),
        email: email0,
        image: imageUrl.value,
        phone: phoneController.text.trim(),
        regId: regIdController.text.trim(),
        teacherCode: userType.value == UserType.teacher ? teacherCodeController.text.trim() : null,
        address: addressController.text,
        status: UserStatus.active,
      );

      if (userType.value == UserType.student) {
        Map<String, String> fatherData = Map.fromEntries(parentTextController[ParentType.father]!.entries.map((entry) => MapEntry(entry.key, entry.value.text)));
        Map<String, String> motherData = Map.fromEntries(parentTextController[ParentType.mother]!.entries.map((entry) => MapEntry(entry.key, entry.value.text)));
        Map<String, String> guardianData = Map.fromEntries(parentTextController[ParentType.guardian]!.entries.map((entry) => MapEntry(entry.key, entry.value.text)));

        if (isParentDetailSelected.value) {
          dataUser = dataUser.copyWith(
            fatherDetail: fatherData,
            motherDetail: motherData,
          );
        }

        if (isGuardianDetailSelected.value) {
          dataUser = dataUser.copyWith(
            guardianDetail: guardianData,
          );
        }
      }

      await ref.set(dataUser.toFirestore(), SetOptions(merge: true));

      if (userType.value == UserType.student) {
        DocumentReference admissionRef = dbRefs.studentAdmissionRef.doc();
        StudentAdmissionModel admissionData = StudentAdmissionModel(
          id: admissionRef.id,
          userId: ref.id,
          runningYear: setting.schoolSetting.value?.runningYear,
          admissionStatus: StudentAdmissionModel.studentAdmissionStatusString(StudentAdmissionStatus.active),
          classroomId: selectedClassroom.value?.id,
        );
        await admissionRef.set(admissionData.toFirestore(), SetOptions(merge: true));

        if (father.value != null) {
          linkParent(type: ParentType.father, parentId: father.value?.id, studentId: ref.id);
        }
        if (mother.value != null) {
          linkParent(type: ParentType.mother, parentId: mother.value?.id, studentId: ref.id);
        }
        if (guardian.value != null) {
          linkParent(type: ParentType.guardian, parentId: guardian.value?.id, studentId: ref.id);
        }
      }

      if (context.mounted) AppSnackbar.success(context, tr('data_saved_successfully'));
      clearData();

      ApiService.syncUserToMySQL(dataUser);
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, e.toString());
      debugPrint(e.toString());
    }

    isLoading.value = false;
  }

  void editUser({required BuildContext context}) async {
    if (isLoading.value) return;
    if (!formKey.currentState!.validate() || userType.value == null) {
      if (context.mounted) AppSnackbar.error(context, tr('fill_required_field'));
      return;
    }

    final userRef = dbRefs.userRef;
    isLoading.value = true;
    DocumentReference ref = userRef.doc(userData?.id);

    try {
      if (fileImage.value != null) {
        await uploadImage();
      }

      UserModel dataUser = UserModel(
        name: nameController.text,
        gender: gender.value,
        birthdate: birthdate.value,
        searchIndex: AppHelper.searchIndexGenerator(nameController.text.trim()),
        occupation: occupationController.text,
        description: descriptionController.text,
        image: imageUrl.value,
        phone: phoneController.text.trim(),
        regId: regIdController.text.trim(),
        teacherCode: userType.value == UserType.teacher ? teacherCodeController.text.trim() : null,
        address: addressController.text,
      );

      if (userType.value == UserType.student) {
        Map<String, String> fatherData = Map.fromEntries(parentTextController[ParentType.father]!.entries.map((entry) => MapEntry(entry.key, entry.value.text)));
        Map<String, String> motherData = Map.fromEntries(parentTextController[ParentType.mother]!.entries.map((entry) => MapEntry(entry.key, entry.value.text)));
        Map<String, String> guardianData = Map.fromEntries(parentTextController[ParentType.guardian]!.entries.map((entry) => MapEntry(entry.key, entry.value.text)));

        if (isParentDetailSelected.value) {
          dataUser = dataUser.copyWith(
            fatherDetail: fatherData,
            motherDetail: motherData,
          );
        }

        if (isGuardianDetailSelected.value) {
          dataUser = dataUser.copyWith(
            guardianDetail: guardianData,
          );
        }
      }

      await ref.set(dataUser.toFirestore(), SetOptions(merge: true));

      if (userType.value == UserType.student) {
        if (father.value != null) {
          linkParent(type: ParentType.father, parentId: father.value?.id, studentId: ref.id);
        }
        if (mother.value != null) {
          linkParent(type: ParentType.mother, parentId: mother.value?.id, studentId: ref.id);
        }
        if (guardian.value != null) {
          linkParent(type: ParentType.guardian, parentId: guardian.value?.id, studentId: ref.id);
        }
      }

      if (context.mounted) AppSnackbar.success(context, tr('data_updated_successfully'));
      Future.delayed(Duration(seconds: 3));
      if (context.mounted) Navigator.pop(context);
      // ApiService.syncUserToMySQL(
      //   UserModel(
      //     name: nameController.text,
      //     gender: gender.value,
      //     birthdate: birthdate.value,
      //     occupation: occupationController.text,
      //     description: descriptionController.text,
      //     image: imageUrl.value,
      //     phone: phoneController.text.trim(),
      //     regId: regIdController.text.trim(),
      //     teacherCode: userType.value == UserType.teacher ? teacherCodeController.text.trim() : null,
      //     address: addressController.text,
      //   ),
      // );
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, e.toString());
      debugPrint(e.toString());
    }
    isLoading.value = false;
  }

  void updatePassword({required BuildContext context}) async {
    if (updateLoading.value) return;
    if (userData == null) return;
    if (updatePasswordController.text.isEmpty) {
      if (context.mounted) AppSnackbar.error(context, tr('enter_new_password'));
      return;
    }
    if (!formUpdatePasswordKey.currentState!.validate()) {
      if (context.mounted) AppSnackbar.error(context, tr('password_validation_failed'));
      return;
    }

    updateLoading.value = true;

    try {
      var updatePasswordResult = await updateAuthUserPassword({
        'uid': userData!.id,
        'password': updatePasswordController.text,
      });
      if (updatePasswordResult.data != true) {
        throw Exception('Failed to update password');
      }

      if (context.mounted) {
        AppSnackbar.success(context, tr('password_updated_successfully'));
        updatePasswordController.clear();
      }
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, e.toString());
      debugPrint(e.toString());
    } finally {
      updateLoading.value = false;
    }
  }

  void updateEmail({required BuildContext context}) async {
    if (updateEmailLoading.value) return;
    if (userData == null) return;
    if (updateEmailController.text.isEmpty) {
      if (context.mounted) AppSnackbar.error(context, tr('enter_new_email'));
      return;
    }
    if (!formUpdateEmailKey.currentState!.validate()) {
      if (context.mounted) AppSnackbar.error(context, tr('email_validation_failed'));
      return;
    }

    updateEmailLoading.value = true;

    try {
      var updateEmailResult = await updateAuthUserEmail({
        'uid': userData!.id,
        'email': updateEmailController.text.toLowerCase().trim(),
      });
      if (updateEmailResult.data != true) {
        throw Exception('Failed to update email');
      }

      // Update Firestore with the new email
      final userRef = dbRefs.userRef.doc(userData!.id);
      await userRef.update({'email': updateEmailController.text.toLowerCase().trim()});

      if (context.mounted) {
        AppSnackbar.success(context, tr('email_updated_successfully'));
        emailController.text = updateEmailController.text; // Sync with main form display
      }
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, e.toString());
      debugPrint(e.toString());
    } finally {
      updateEmailLoading.value = false;
    }
  }

  Future<void> uploadImage() async {
    String fileName = DateTime.now().millisecondsSinceEpoch.toString();
    String extension = '.jpg';
    String uploadPath = 'user/$fileName$extension';
    TaskSnapshot? uploadTasks = await StorageService.uploadFile(file: fileImage.value!, path: uploadPath, contentType: 'image/jpeg');
    if (uploadTasks != null) {
      imageUrl.value = await uploadTasks.ref.getDownloadURL();
    }
  }

  void getAdmission() async {
    Query query = dbRefs.studentAdmissionRef.where('user_id', isEqualTo: userData!.id);
    query = query.where('running_year', isEqualTo: setting.schoolSetting.value?.runningYear ?? fiEqualSafety);
    QuerySnapshot querySnapshot = await query.get();
    if (querySnapshot.size < 1) return;
    StudentAdmissionModel admission = StudentAdmissionModel.fromFirestore(querySnapshot.docs.first);
    DocumentSnapshot classDoc = await dbRefs.classroomRef.doc(admission.classroomId ?? fiEqualSafety).get();
    if (classDoc.exists) selectedClassroom.value = ClassroomModel.fromFirestore(classDoc);
  }

  Future<List<UserModel>> getParent(String type) async {
    QuerySnapshot snapshot = await dbRefs.userRef.where('schoolId', isEqualTo: dbRefs.schoolId.value).where('role', isEqualTo: 'parent').get();
    List<UserModel> users = snapshot.docs.map((doc) {
      UserModel returnData = UserModel.fromFirestore(doc);
      return returnData;
    }).toList();
    return users;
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
    DocumentReference ref = dbRefs.studentParentRef.doc(check.docs.firstOrNull?.id);
    StudentParentModel data = StudentParentModel(
      id: ref.id,
      parentId: parentId,
      studentId: studentId,
      relationType: typeString,
    );
    ref.set(data.toFirestore(), SetOptions(merge: true));
  }
}
