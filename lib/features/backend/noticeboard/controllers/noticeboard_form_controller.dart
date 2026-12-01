import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/models/noticeboard/noticeboard_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class NoticeboardFormController extends GetxController {
  final NoticeBoardModel? noticeboardData;
  NoticeboardFormController({this.noticeboardData});

  final dbRefs = Get.find<FirestoreReferences>();
  GlobalKey<FormBuilderState> formKey = GlobalKey<FormBuilderState>();
  TextEditingController titleController = TextEditingController();
  TextEditingController descriptionController = TextEditingController();
  final firstLoading = RxBool(true);
  final imageUrl = Rx<String>('');
  final fileImage = Rxn<XFile>();
  final isLoading = RxBool(false);

  @override
  void onInit() {
    super.onInit();
    initData();
  }

  Future<void> initData() async {
    if (noticeboardData != null) {
      titleController.text = noticeboardData!.title ?? '';
      descriptionController.text = noticeboardData!.description ?? '';
      imageUrl.value = noticeboardData!.image ?? '';
    }
    firstLoading.value = false;
  }

  void clearData() {
    titleController.text = '';
    descriptionController.text = '';
    imageUrl.value = '';
  }

  Future<void> save({required BuildContext context}) async {
    if (isLoading.value) return;
    if (!formKey.currentState!.validate()) {
      if (context.mounted) AppSnackbar.error(context, AppHelper.translate('fill_required_field'));
      return;
    }
    isLoading.value = true;
    DocumentReference ref = dbRefs.noticeboardRef.doc(noticeboardData?.id);

    if (fileImage.value != null) {
      await uploadImage();
    }

    NoticeBoardModel dataNoticeboard = NoticeBoardModel(
      id: ref.id,
      title: titleController.text,
      searchIndex: AppHelper.searchIndexGenerator(titleController.text),
      image: imageUrl.value,
      description: descriptionController.text,
      status: noticeboardData == null ? 'active' : noticeboardData!.status,
    );

    try {
      if (noticeboardData == null) {
        await ref.set(dataNoticeboard.toFirestore());
        if (context.mounted) AppSnackbar.success(context, AppHelper.translate('data_saved_successfully'));
        clearData();
      } else {
        await ref.set(dataNoticeboard.toFirestore(exceptNull: true), SetOptions(merge: true));
        if (context.mounted) AppRoutes.goBack(context: context);
      }
    } catch (e) {
      debugPrint('Error saving noticeboard: $e');
      if (context.mounted) AppSnackbar.error(context, AppHelper.translate('error_saving_noticeboard'));
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> uploadImage() async {
    String fileName = DateTime.now().millisecondsSinceEpoch.toString();
    String extension = '.jpg';
    String uploadPath = '${dbRefs.schoolId}/noticeboard/$fileName$extension';
    TaskSnapshot? uploadTasks = await StorageService.uploadFile(file: fileImage.value!, path: uploadPath, contentType: 'image/jpeg');
    if (uploadTasks != null) {
      imageUrl.value = await uploadTasks.ref.getDownloadURL();
    }
  }
}
