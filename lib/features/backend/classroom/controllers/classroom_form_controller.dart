import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/institutional/department_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class ClassroomFormController extends GetxController {
  final ClassroomModel? classroomData;
  ClassroomFormController({this.classroomData});
  InstitutionSettingController setting = Get.find();

  final dbRefs = Get.find<FirestoreReferences>();
  GlobalKey<FormBuilderState> formKey = GlobalKey<FormBuilderState>();
  TextEditingController nameController = TextEditingController();
  TextEditingController codeController = TextEditingController();

  final imageUrl = Rx<String>('');
  final fileImage = Rxn<XFile>();
  final runningYears = RxList<String>([]);
  final selectedRunningYear = Rx<String?>(null);
  final selectedDepartment = Rx<DepartmentModel?>(null);
  final isLoading = RxBool(false);

  @override
  void onInit() {
    super.onInit();
    _generateRunningYears();
    initData();
  }

  Future<void> initData() async {
    if (classroomData != null) {
      nameController.text = classroomData!.name ?? '';
      codeController.text = classroomData!.code ?? '';
      imageUrl.value = classroomData!.image ?? '';
      selectedRunningYear.value = classroomData!.runningYear;
      if (classroomData!.departmentId != null) {
        selectedDepartment.value = await fetchDepartmentById(classroomData!.departmentId!);
      }
    }
    selectedRunningYear.value ??= setting.schoolSetting.value?.runningYear ?? _getDefaultRunningYear();
  }

  void _generateRunningYears() {
    final currentYear = DateTime.now().year;
    for (int i = -4; i <= 4; i++) {
      final startYear = currentYear + i;
      final endYear = startYear + 1;
      runningYears.add('$startYear-$endYear');
    }
  }

  String _getDefaultRunningYear() {
    final currentYear = DateTime.now().year;
    return '$currentYear-${currentYear + 1}';
  }

  Future<List<DepartmentModel>> fetchDepartments() async {
    QuerySnapshot snapshot = await dbRefs.departmentsRef.orderBy('name').get();
    return snapshot.docs.map((doc) => DepartmentModel.fromFirestore(doc)).toList();
  }

  Future<DepartmentModel?> fetchDepartmentById(String id) async {
    DocumentSnapshot doc = await dbRefs.departmentsRef.doc(id).get();
    return doc.exists ? DepartmentModel.fromFirestore(doc) : null;
  }

  void clearData() {
    nameController.text = '';
    codeController.text = '';
    imageUrl.value = '';
    selectedRunningYear.value = setting.schoolSetting.value?.runningYear ?? _getDefaultRunningYear();
    selectedDepartment.value = null;
  }

  void save({required BuildContext context}) async {
    if (isLoading.value) return;
    if (!formKey.currentState!.validate()) {
      if (context.mounted) AppSnackbar.error(context, AppHelper.translate('fill_required_field'));
      return;
    }
    if (selectedRunningYear.value == null) {
      if (context.mounted) AppSnackbar.error(context, AppHelper.translate('select_running_year'));
      return;
    }
    if (selectedDepartment.value == null) {
      if (context.mounted) AppSnackbar.error(context, AppHelper.translate('select_department'));
      return;
    }

    isLoading.value = true;
    DocumentReference ref = dbRefs.classroomRef.doc(classroomData?.id);

    if (fileImage.value != null) {
      await uploadImage();
    }

    ClassroomModel dataClassroom = ClassroomModel(
      id: ref.id,
      name: nameController.text,
      code: codeController.text,
      searchIndex: AppHelper.searchIndexGenerator(nameController.text),
      image: imageUrl.value,
      runningYear: selectedRunningYear.value,
      status: 'active',
      departmentId: selectedDepartment.value!.id,
    );

    if (classroomData == null) {
      await ref.set(dataClassroom.toFirestore());
      if (context.mounted) AppSnackbar.success(context, AppHelper.translate('data_saved_successfully'));
      clearData();
    } else {
      await ref.set(dataClassroom.toFirestore(exceptNull: true), SetOptions(merge: true));
      if (context.mounted) AppRoutes.goBack(context: context);
    }
    isLoading.value = false;
  }

  Future<void> uploadImage() async {
    String fileName = DateTime.now().millisecondsSinceEpoch.toString();
    String extension = '.jpg';
    String uploadPath = '${dbRefs.schoolId}/classroom/$fileName$extension';
    TaskSnapshot? uploadTasks = await StorageService.uploadFile(file: fileImage.value!, path: uploadPath, contentType: 'image/jpeg');
    if (uploadTasks != null) {
      imageUrl.value = await uploadTasks.ref.getDownloadURL();
    }
  }
}
