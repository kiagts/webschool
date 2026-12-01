import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/models/learning_center/learning_center_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class LearningCenterFormController extends GetxController {
  final LearningCenter? learningCenterData;
  LearningCenterFormController({this.learningCenterData});

  final dbRefs = Get.find<FirestoreReferences>();
  GlobalKey<FormBuilderState> formKey = GlobalKey<FormBuilderState>();
  TextEditingController nameController = TextEditingController();
  TextEditingController descriptionController = TextEditingController();
  final imageUrl = Rx<String>('');
  final fileImage = Rxn<XFile>();
  final visibilityOptions = ['public', 'private'];
  final selectedVisibility = Rx<String?>(null);
  final isLoading = RxBool(false);

  @override
  void onInit() {
    super.onInit();
    initData();
  }

  Future<void> initData() async {
    selectedVisibility.value = 'public';
    if (learningCenterData != null) {
      nameController.text = learningCenterData!.name;
      descriptionController.text = learningCenterData!.description ?? '';
      imageUrl.value = learningCenterData!.image ?? '';
      selectedVisibility.value = learningCenterData!.visibility;
    } else {
      selectedVisibility.value = 'public';
    }
  }

  void clearData() {
    nameController.text = '';
    descriptionController.text = '';
    imageUrl.value = '';
    fileImage.value = null;
    selectedVisibility.value = 'public';
  }

  void save({required BuildContext context}) async {
    if (isLoading.value) return;
    if (!formKey.currentState!.validate()) {
      if (context.mounted) AppSnackbar.error(context, AppHelper.translate('fill_required_field'));
      return;
    }
    if (selectedVisibility.value == null) {
      if (context.mounted) AppSnackbar.error(context, AppHelper.translate('select_visibility'));
      return;
    }

    isLoading.value = true;
    DocumentReference ref = dbRefs.learningCentersRef.doc(learningCenterData?.id);

    if (fileImage.value != null) {
      await uploadImage();
    }

    LearningCenter dataLearningCenter = LearningCenter(
      id: ref.id,
      name: nameController.text,
      adminIds: learningCenterData?.adminIds ?? [],
      searchIndex: AppHelper.searchIndexGenerator(nameController.text),
      image: imageUrl.value,
      description: descriptionController.text,
      visibility: selectedVisibility.value,
    );

    if (learningCenterData == null) {
      await ref.set(dataLearningCenter.toFirestore());
      if (context.mounted) AppSnackbar.success(context, AppHelper.translate('data_saved_successfully'));
      clearData();
    } else {
      await ref.set(dataLearningCenter.toFirestore(exceptNull: true), SetOptions(merge: true));
      if (context.mounted) AppRoutes.goBack(context: context);
    }
    isLoading.value = false;
  }

  Future<void> uploadImage() async {
    String fileName = DateTime.now().millisecondsSinceEpoch.toString();
    String extension = '.jpg';
    String uploadPath = '${dbRefs.schoolId}/learning_center/$fileName$extension';
    TaskSnapshot? uploadTasks = await StorageService.uploadFile(file: fileImage.value!, path: uploadPath, contentType: 'image/jpeg');
    if (uploadTasks != null) {
      imageUrl.value = await uploadTasks.ref.getDownloadURL();
    }
  }
}
