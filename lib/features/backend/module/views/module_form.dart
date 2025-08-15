import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import '../controllers/module_controller.dart';

class ModuleForm extends StatelessWidget {
  final String? docId;
  final dynamic module;

  const ModuleForm({super.key, this.docId, this.module});

  @override
  Widget build(BuildContext context) {
    final controller = Get.put(ModuleController(docId: docId, module: module));

    return Scaffold(
      appBar: AppBar(
        title: Text(docId == null ? 'Add Module' : 'Edit Module'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: FormBuilder(
          key: controller.formKey,
          initialValue: module != null
              ? {
                  'title': module.title,
                  'description': module.description,
                  'order': module.order,
                }
              : {},
          child: Column(
            children: [
              FormBuilderTextField(
                name: 'title',
                decoration: const InputDecoration(labelText: 'Module Title'),
              ),
              const SizedBox(height: 16),
              FormBuilderTextField(
                name: 'description',
                decoration: const InputDecoration(labelText: 'Description'),
                maxLines: 3,
              ),
              const SizedBox(height: 16),
              FormBuilderTextField(
                name: 'order',
                decoration: const InputDecoration(labelText: 'Order'),
                keyboardType: TextInputType.number,
              ),
              const Spacer(),
              Obx(
                () => ElevatedButton(
                  onPressed: controller.isLoading.value ? null : () => controller.saveData(context),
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
