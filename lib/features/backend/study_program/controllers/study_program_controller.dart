import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:awesome_snackbar_content/awesome_snackbar_content.dart';

import 'package:skulhub/models/study_program.dart';
import 'package:skulhub/reference/firebase_reference.dart';

class StudyProgramController extends GetxController {
  final String? docId;
  StudyProgramController({this.docId});

  final formKey = GlobalKey<FormBuilderState>();
  final isLoading = false.obs;
  final isFetching = false.obs;

  final studyProgram = Rxn<StudyProgram>();

  final CollectionReference _ref = FirestoreReferences.instance.studyProgramRef;

  @override
  void onReady() {
    if (docId != null) {
      _loadData();
    }
    super.onReady();
  }

  Future<void> _loadData() async {
    isFetching.value = true;
    try {
      final doc = await _ref.doc(docId).get();
      if (doc.exists) {
        final model = StudyProgram.fromFirestore(doc);
        studyProgram.value = model;

        formKey.currentState?.patchValue({
          'name': model.name,
          'academicYear': model.academicYear,
          'syllabusUrl': model.syllabusUrl,
          'objectives': model.objectives,
          'assignedClassIds': model.assignedClassIds,
        });
      }
    } catch (e) {
      debugPrint('Error loading study program: $e');
    } finally {
      isFetching.value = false;
    }
  }

  Future<void> saveData(BuildContext context) async {
    if (!(formKey.currentState?.saveAndValidate() ?? false)) return;

    final formData = formKey.currentState!.value;
    final now = Timestamp.now();

    isLoading.value = true;
    try {
      if (docId == null) {
        final newModel = StudyProgram(
          id: '',
          userId: 'CURRENT_USER_ID', // ambil dari auth
          subjectId: formData['subjectId'],
          name: formData['name'],
          academicYear: formData['academicYear'],
          syllabusUrl: formData['syllabusUrl'],
          objectives: List<String>.from(formData['objectives'] ?? []),
          assignedClassIds: List<String>.from(formData['assignedClassIds'] ?? []),
          createdAt: now,
          updatedAt: now,
        );
        await _ref.add(newModel.toFirestore());
        _showSnackbar(context, 'Success', 'Study Program added successfully', ContentType.success);
      } else {
        await _ref.doc(docId).update({
          ...formData,
          'updatedAt': now,
        });
        _showSnackbar(context, 'Success', 'Study Program updated successfully', ContentType.success);
      }
    } catch (e) {
      _showSnackbar(context, 'Error', e.toString(), ContentType.failure);
    } finally {
      isLoading.value = false;
    }
  }

  void _showSnackbar(BuildContext context, String title, String message, ContentType type) {
    final snackBar = SnackBar(
      elevation: 0,
      backgroundColor: Colors.transparent,
      behavior: SnackBarBehavior.floating,
      content: AwesomeSnackbarContent(
        title: title,
        message: message,
        contentType: type,
      ),
    );
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(snackBar);
  }
}
