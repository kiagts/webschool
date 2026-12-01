import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/models/event/event_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class EventFormController extends GetxController {
  final EventModel? eventData;
  EventFormController({this.eventData});

  final dbRefs = Get.find<FirestoreReferences>();
  GlobalKey<FormBuilderState> formKey = GlobalKey<FormBuilderState>();
  TextEditingController titleController = TextEditingController();
  final contents = RxList<Map<String, dynamic>>([]);
  final firstLoading = RxBool(true);
  final imageUrl = Rx<String>('');
  final fileImage = Rxn<XFile>();
  final startAt = Rxn<Timestamp>();
  final endAt = Rxn<Timestamp>();
  final isHoliday = RxBool(false);
  final isLoading = RxBool(false);

  @override
  void onInit() {
    super.onInit();
    initData();
  }

  Future<void> initData() async {
    if (eventData != null) {
      titleController.text = eventData!.title ?? '';
      contents.value = eventData!.body;
      // if (eventData!.description != null && eventData!.description!.isNotEmpty) {
      //   descriptionController.document = Document.fromJson(AppHelper.jsonDecodeHelper(eventData!.description!));
      // }
      imageUrl.value = eventData!.image ?? '';
      startAt.value = eventData!.startAt;
      endAt.value = eventData!.endAt;
      isHoliday.value = eventData!.isHoliday ?? false;
    }

    firstLoading.value = false;
  }

  void clearData() {
    titleController.text = '';
    contents.clear();
    imageUrl.value = '';
    startAt.value = null;
    endAt.value = null;
    isHoliday.value = false;
  }

  Future<void> onContentSaved(Map<String, dynamic> content) async {
    debugPrint('Content saved: $content');
  }

  Future<void> save({required BuildContext context}) async {
    if (isLoading.value) return;
    if (!formKey.currentState!.validate()) {
      if (context.mounted) AppSnackbar.error(context, AppHelper.translate('fill_required_field'));
      return;
    }
    if (contents.isEmpty) {
      AppSnackbar.error(context, AppHelper.translate('body_required'));
      return;
    }

    isLoading.value = true;
    DocumentReference ref = dbRefs.eventRef.doc(eventData?.id);

    if (fileImage.value != null) {
      await uploadImage();
    }

    EventModel dataEvent = EventModel(
      id: ref.id,
      title: titleController.text,
      searchIndex: AppHelper.searchIndexGenerator(titleController.text),
      image: imageUrl.value,
      body: contents,
      startAt: startAt.value,
      endAt: endAt.value,
      isHoliday: isHoliday.value,
      status: eventData == null ? 'active' : eventData!.status,
    );

    try {
      if (eventData == null) {
        await ref.set(dataEvent.toFirestore());
        if (context.mounted) AppSnackbar.success(context, AppHelper.translate('data_saved_successfully'));
        clearData();
      } else {
        await ref.set(dataEvent.toFirestore(exceptNull: true), SetOptions(merge: true));
        if (context.mounted) AppRoutes.goBack(context: context);
      }
    } catch (e) {
      debugPrint('Error saving event: $e');
      if (context.mounted) AppSnackbar.error(context, AppHelper.translate('error_saving_event'));
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> uploadImage() async {
    String fileName = DateTime.now().millisecondsSinceEpoch.toString();
    String extension = '.jpg';
    String uploadPath = '${dbRefs.schoolId}/event/$fileName$extension';
    TaskSnapshot? uploadTasks = await StorageService.uploadFile(file: fileImage.value!, path: uploadPath, contentType: 'image/jpeg');
    if (uploadTasks != null) {
      imageUrl.value = await uploadTasks.ref.getDownloadURL();
    }
  }
}
