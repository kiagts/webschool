import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:awesome_snackbar_content/awesome_snackbar_content.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import '../../../../models/module.dart';

class ModuleController extends GetxController {
  final String? docId;
  final Module? module;

  final formKey = GlobalKey<FormBuilderState>();
  final isLoading = false.obs;

  ModuleController({this.docId, this.module});

  CollectionReference get moduleRef => FirestoreReferences.instance.learningModuleRef;

  Future<void> saveData(BuildContext context) async {
    if (!formKey.currentState!.saveAndValidate()) return;
    final data = formKey.currentState!.value;

    isLoading.value = true;

    try {
      final now = Timestamp.now();
      final moduleData = {
        'id': docId ?? moduleRef.doc().id, // Use provided docId or generate new ID
        'userId': data['userId'],
        'studyProgramId': data['studyProgramId'],
        'title': data['title'],
        'description': data['description'],
        'order': data['order'],
        'createdAt': now,
        'updatedAt': now,
      };

      await moduleRef
          .doc(moduleData['id'])
          .set(
            moduleData,
            SetOptions(merge: true),
          );

      _showSnack(context, 'Success', 'Module saved successfully', ContentType.success);
    } catch (e) {
      _showSnack(context, 'Error', e.toString(), ContentType.failure);
    } finally {
      isLoading.value = false;
    }
  }

  void _showSnack(BuildContext context, String title, String message, ContentType type) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: AwesomeSnackbarContent(
          title: title,
          message: message,
          contentType: type,
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
