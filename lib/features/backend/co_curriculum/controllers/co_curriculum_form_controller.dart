import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/models/co_curriculum/co_curriculum_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import 'co_curriculum_dashboard_controller.dart';

class CoCurriculumFormController extends GetxController {
  final CoCurriculumModel? coCurriculumData;
  CoCurriculumFormController({this.coCurriculumData});

  final dbRefs = Get.find<FirestoreReferences>();
  GlobalKey<FormBuilderState> formKey = GlobalKey<FormBuilderState>();

  TextEditingController nameController = TextEditingController();
  TextEditingController scheduleController = TextEditingController();
  TextEditingController locationController = TextEditingController();

  final categoryOptions = ['Sports', AppHelper.translate("clubs_societies"), 'Uniform Bodies', 'Others'];
  final selectedCategory = Rx<String?>(null);
  final isActive = RxBool(true);

  final isLoading = RxBool(false);

  @override
  void onInit() {
    super.onInit();
    initData();
  }

  Future<void> initData() async {
    selectedCategory.value = 'Others';
    if (coCurriculumData != null) {
      nameController.text = coCurriculumData!.name;
      scheduleController.text = coCurriculumData!.schedule ?? '';
      locationController.text = coCurriculumData!.location ?? '';
      selectedCategory.value = coCurriculumData!.category;
      isActive.value = coCurriculumData!.isActive;
    }
  }

  void clearData() {
    nameController.text = '';
    scheduleController.text = '';
    locationController.text = '';
    selectedCategory.value = 'Others';
    isActive.value = true;
  }

  void save({required BuildContext context}) async {
    if (isLoading.value) return;
    if (!formKey.currentState!.validate()) {
      if (context.mounted) AppSnackbar.error(context, AppHelper.translate('fill_required_field'));
      return;
    }
    if (selectedCategory.value == null) {
      if (context.mounted) AppSnackbar.error(context, AppHelper.translate('select_category'));
      return;
    }

    isLoading.value = true;
    DocumentReference ref = dbRefs.coCurriculumRef.doc(coCurriculumData?.id);

    CoCurriculumModel data = CoCurriculumModel(
      id: ref.id,
      name: nameController.text,
      category: selectedCategory.value!,
      participantsCount: coCurriculumData?.participantsCount ?? 0,
      isActive: isActive.value,
      schedule: scheduleController.text,
      location: locationController.text,
      adminIds: coCurriculumData?.adminIds ?? const [],
    );

    Map<String, dynamic> payload = data.toFirestore();
    payload['search_index'] = AppHelper.searchIndexGenerator(nameController.text);

    CoCurriculumDashboardController.invalidateCache();
    if (coCurriculumData == null) {
      await ref.set(payload);
      if (context.mounted) AppSnackbar.success(context, AppHelper.translate('data_saved_successfully'));
      clearData();
    } else {
      await ref.set(payload, SetOptions(merge: true));
      if (context.mounted) AppRoutes.goBack(context: context);
    }
    isLoading.value = false;
  }
}
