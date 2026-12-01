import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:crypto/crypto.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class UserPasswordController extends GetxController {
  UserModel? get user => Get.find<UserController>().userData.value;
  GlobalKey<FormState> formKey = GlobalKey<FormState>();
  final dbRefs = Get.find<FirestoreReferences>();
  TextEditingController cPasswordController = TextEditingController();
  TextEditingController nPasswordController = TextEditingController();
  TextEditingController ncPasswordController = TextEditingController();

  final isLoading = RxBool(false);

  void save({required BuildContext context}) async {
    if (isLoading.value) return;
    if (!formKey.currentState!.validate()) {
      if (context.mounted) AppSnackbar.error(context, AppHelper.translate('fill_required_field').toSentenceCase());
      return;
    }

    if (nPasswordController.text.trim() != ncPasswordController.text.trim()) {
      if (context.mounted) AppSnackbar.error(context, AppHelper.translate('confirmation_password_must_same_to_new_password').toSentenceCase());
      return;
    }

    // String password0 = md5.convert(utf8.encode(cPasswordController.text)).toString();
    //
    // if (user?.password != password0) {
    //   if (context.mounted) NotificationWidget(title: AppHelper.translate('current_password'), description: AppHelper.translate('current_password_incorrect')).error(context);
    //   return;
    // }
    //
    // isLoading.value = true;
    // DocumentReference ref = dbRefs.userRef.doc(user?.id);
    //
    // await ref.set({'password': password0}, SetOptions(merge: true));
    // user?.password = password0;
    //
    // if (context.mounted) NotificationWidget(title: AppHelper.translate('data_updated'), description: AppHelper.translate('password_changed_successfully')).success(context);
    isLoading.value = false;
  }
}
