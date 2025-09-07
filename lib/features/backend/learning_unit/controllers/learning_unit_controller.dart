import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:awesome_snackbar_content/awesome_snackbar_content.dart';
import 'package:skulhub/reference/firebase_reference.dart';

import '../../../../models/learning_unit.dart';

class LearningUnitController extends GetxController {
  final String? docId;
  final LearningUnit? learningUnit;
  final BuildContext context;

  LearningUnitController({
    required this.context,
    this.docId,
    this.learningUnit,
  });

  final formKey = GlobalKey<FormBuilderState>();
  final isLoading = false.obs;

  final CollectionReference learningUnitRef = FirestoreReferences.instance.learningUnitRef;

  Future<void> saveData() async {
    if (!formKey.currentState!.saveAndValidate()) return;

    final formData = formKey.currentState!.value;
    isLoading.value = true;

    try {
      final DocumentReference docRef = docId != null ? learningUnitRef.doc(docId) : learningUnitRef.doc();

      final newUnit = LearningUnit(
        id: docRef.id,
        userId: formData['userId'],
        moduleId: formData['moduleId'],
        title: formData['title'],
        lessonPlanUrl: formData['lessonPlanUrl'],
        lessonPlanContent: formData['lessonPlanContent'],
        order: int.tryParse(formData['order'].toString()) ?? 0,
      );

      await docRef.set(newUnit.toFirestore(), SetOptions(merge: true));

      _showSnackBar(
        title: 'Success',
        message: docId == null ? 'Learning Unit created successfully' : 'Learning Unit updated successfully',
        type: ContentType.success,
      );

      Navigator.of(context).pop(true);
    } catch (e) {
      _showSnackBar(
        title: 'Error',
        message: e.toString(),
        type: ContentType.failure,
      );
    } finally {
      isLoading.value = false;
    }
  }

  void _showSnackBar({
    required String title,
    required String message,
    required ContentType type,
  }) {
    final snackBar = SnackBar(
      elevation: 0,
      behavior: SnackBarBehavior.floating,
      backgroundColor: Colors.transparent,
      content: AwesomeSnackbarContent(
        title: title,
        message: message,
        contentType: type,
      ),
    );
    ScaffoldMessenger.of(context).showSnackBar(snackBar);
  }
}
