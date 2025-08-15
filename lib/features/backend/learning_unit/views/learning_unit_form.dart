import 'package:flutter/material.dart';
import 'package:form_builder_validators/form_builder_validators.dart';
import 'package:get/get.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';

import '../controllers/learning_unit_controller.dart';
import '../../../../models/learning_unit.dart';

class LearningUnitForm extends StatelessWidget {
  final String? docId;
  final LearningUnit? learningUnit;

  const LearningUnitForm({super.key, this.docId, this.learningUnit});

  @override
  Widget build(BuildContext context) {
    final controller = Get.put(
      LearningUnitController(
        context: context,
        docId: docId,
        learningUnit: learningUnit,
      ),
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(docId == null ? 'Add Learning Unit' : 'Edit Learning Unit'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: FormBuilder(
          key: controller.formKey,
          initialValue: {
            'title': learningUnit?.title ?? '',
            'lessonPlanUrl': learningUnit?.lessonPlanUrl ?? '',
            'lessonPlanContent': learningUnit?.lessonPlanContent ?? '',
            'moduleId': learningUnit?.moduleId ?? '',
            'order': learningUnit?.order.toString() ?? '0',
          },
          child: Column(
            children: [
              FormBuilderTextField(
                name: 'title',
                decoration: const InputDecoration(labelText: 'Unit Title'),
                validator: FormBuilderValidators.compose([
                  FormBuilderValidators.required(),
                  FormBuilderValidators.minLength(3),
                ]),
              ),
              const SizedBox(height: 16),
              FormBuilderTextField(
                name: 'lessonPlanUrl',
                decoration: const InputDecoration(labelText: 'Lesson Plan URL'),
              ),
              const SizedBox(height: 16),
              FormBuilderTextField(
                name: 'lessonPlanContent',
                decoration: const InputDecoration(labelText: 'Lesson Plan Content'),
                maxLines: 3,
              ),
              const SizedBox(height: 16),
              FormBuilderTextField(
                name: 'moduleId',
                decoration: const InputDecoration(labelText: 'Module ID'),
                validator: FormBuilderValidators.required(),
              ),
              const SizedBox(height: 16),
              FormBuilderTextField(
                name: 'order',
                decoration: const InputDecoration(labelText: 'Order'),
                validator: FormBuilderValidators.compose([
                  FormBuilderValidators.required(),
                  FormBuilderValidators.integer(),
                ]),
              ),
              const Spacer(),
              Obx(
                () => ElevatedButton(
                  onPressed: controller.isLoading.value ? null : controller.saveData,
                  child: controller.isLoading.value ? const CircularProgressIndicator() : const Text('Save'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
