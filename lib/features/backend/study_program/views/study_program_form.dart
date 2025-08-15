import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:form_builder_validators/form_builder_validators.dart';

import '../controllers/study_program_controller.dart';

class StudyProgramForm extends StatelessWidget {
  final String? docId;

  const StudyProgramForm({super.key, this.docId});

  @override
  Widget build(BuildContext context) {
    final controller = Get.put(StudyProgramController(docId: docId));

    return Scaffold(
      appBar: AppBar(
        title: Text(docId == null ? 'Add Study Program' : 'Edit Study Program'),
        centerTitle: true,
        elevation: 1,
      ),
      body: Obx(() {
        if (controller.isFetching.value) {
          return const Center(child: CircularProgressIndicator());
        }
        return Padding(
          padding: const EdgeInsets.all(16.0),
          child: FormBuilder(
            key: controller.formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FormBuilderTextField(
                  name: 'name',
                  decoration: const InputDecoration(
                    labelText: 'Program Name',
                    border: OutlineInputBorder(),
                  ),
                  validator: FormBuilderValidators.compose([
                    FormBuilderValidators.required(),
                    FormBuilderValidators.minLength(3),
                  ]),
                ),
                const SizedBox(height: 16),
                FormBuilderTextField(
                  name: 'academicYear',
                  decoration: const InputDecoration(
                    labelText: 'Academic Year',
                    border: OutlineInputBorder(),
                  ),
                  validator: FormBuilderValidators.required(),
                ),
                const SizedBox(height: 16),
                FormBuilderTextField(
                  name: 'syllabusUrl',
                  decoration: const InputDecoration(
                    labelText: 'Syllabus URL (Optional)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
                FormBuilderTextField(
                  name: 'objectives',
                  decoration: const InputDecoration(
                    labelText: 'Objectives (comma separated)',
                    border: OutlineInputBorder(),
                  ),
                  maxLines: 3,
                ),
                const Spacer(),
                SizedBox(
                  width: double.infinity,
                  child: Obx(
                    () => ElevatedButton.icon(
                      icon: controller.isLoading.value
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : const Icon(Icons.save),
                      label: Text(controller.isLoading.value ? 'Saving...' : 'Save'),
                      onPressed: controller.isLoading.value ? null : () => controller.saveData(context),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      }),
    );
  }
}
