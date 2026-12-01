import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class SubjectFormController extends GetxController {
  final SubjectModel? subjectData;
  SubjectFormController({this.subjectData});
  InstitutionSettingController setting = Get.find();

  final dbRefs = Get.find<FirestoreReferences>();
  GlobalKey<FormBuilderState> formKey = GlobalKey<FormBuilderState>();
  TextEditingController nameController = TextEditingController();
  TextEditingController codeController = TextEditingController();

  final imageUrl = Rx<String>('');
  final fileImage = Rxn<XFile>();
  final isLoading = RxBool(false);

  @override
  void onReady() {
    super.onReady();
    initData();
  }

  Future<void> initData() async {
    if (subjectData != null) {
      nameController.text = subjectData!.name ?? '';
      codeController.text = subjectData!.code ?? '';
      imageUrl.value = subjectData!.image ?? '';
    }
  }

  void clearData() {
    nameController.text = '';
    codeController.text = '';
    imageUrl.value = '';
  }

  void save({required BuildContext context}) async {
    if (isLoading.value) return;
    if (!formKey.currentState!.validate()) {
      if (context.mounted) AppSnackbar.error(context, AppHelper.translate('fill_required_field'));
      return;
    }
    isLoading.value = true;
    DocumentReference ref = dbRefs.subjectRef.doc(subjectData?.id);

    if (fileImage.value != null) {
      await uploadImage();
    }

    SubjectModel dataSubject = SubjectModel(
      id: ref.id,
      name: nameController.text,
      code: codeController.text,
      searchIndex: AppHelper.searchIndexGenerator(nameController.text),
      image: imageUrl.value,
      status: 'active',
    );

    if (subjectData == null) {
      dataSubject
        ..runningYear = setting.schoolSetting.value?.runningYear
        ..status = 'active';

      await ref.set(dataSubject.toFirestore());
      if (context.mounted) AppSnackbar.success(context, AppHelper.translate('data_saved_successfully'));
      clearData();
    } else {
      await ref.set(dataSubject.toFirestore(exceptNull: true), SetOptions(merge: true));
      if (context.mounted) AppRoutes.goBack(context: context);
    }
    isLoading.value = false;
  }

  Future<void> uploadImage() async {
    String fileName = DateTime.now().millisecondsSinceEpoch.toString();
    String extension = '.jpg';
    String uploadPath = '${dbRefs.schoolId}/subject/$fileName$extension';
    TaskSnapshot? uploadTasks = await StorageService.uploadFile(file: fileImage.value!, path: uploadPath, contentType: 'image/jpeg');
    if (uploadTasks != null) {
      imageUrl.value = await uploadTasks.ref.getDownloadURL();
    }
  }
}
