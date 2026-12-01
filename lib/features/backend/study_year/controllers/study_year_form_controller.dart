import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:get/get.dart';
import 'package:skulhub/models/institutional/study_year_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class StudyYearFormController extends GetxController {
  final StudyYearModel? studyYearData;
  StudyYearFormController({this.studyYearData});

  final dbRefs = Get.find<FirestoreReferences>();
  GlobalKey<FormBuilderState> formKey = GlobalKey<FormBuilderState>();
  TextEditingController nameController = TextEditingController();
  final isLoading = RxBool(false);

  @override
  void onReady() {
    super.onReady();
    initData();
  }

  Future<void> initData() async {
    if (studyYearData != null) {
      nameController.text = studyYearData!.name;
    }
  }

  void clearData() {
    nameController.clear();
  }

  void save({required BuildContext context}) async {
    if (isLoading.value) return;
    if (!formKey.currentState!.validate()) {
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('fill_required_field').toSentenceCase());
      }
      return;
    }

    isLoading.value = true;
    DocumentReference ref = dbRefs.studyYearRef.doc(studyYearData?.id);

    StudyYearModel studyYear = StudyYearModel(
      id: ref.id,
      name: nameController.text,
      adminIds: studyYearData?.adminIds ?? [],
    );

    try {
      if (studyYearData == null) {
        await ref.set(studyYear.toFirestore());
        if (context.mounted) {
          AppSnackbar.success(context, AppHelper.translate('study_year_added_successfully').toSentenceCase());
        }
        clearData();
      } else {
        await ref.set(studyYear.toFirestore(), SetOptions(merge: true));
        if (context.mounted) {
          AppSnackbar.success(context, AppHelper.translate('study_year_updated_successfully').toSentenceCase());
          Navigator.pop(context);
        }
      }
    } catch (e) {
      if (context.mounted) {
        AppSnackbar.error(context, e.toString());
      }
    } finally {
      isLoading.value = false;
    }
  }
}
