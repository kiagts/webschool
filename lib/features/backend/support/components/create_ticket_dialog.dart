// create_ticket_dialog.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/models/support_ticket/support_ticket_model.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import '../controllers/support_ticket_list_controller.dart';

class CreateTicketDialog {
  final SupportTicketListController controller;
  final BuildContext context;

  CreateTicketDialog({required this.controller, required this.context});

  void show() {
    final titleController = TextEditingController();
    final noticeController = TextEditingController();
    final selectedTopic = Rxn<String>();

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(kBorderRadius)),
        backgroundColor: Theme.of(context).cardColor,
        title: Text(
          AppHelper.translate('create_ticket').toTitleCase(),
          style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
        ),
        content: SizedBox(
          width: 400,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              spacing: kSpacing * 1.3,
              children: [
                TextField(
                  controller: titleController,
                  style: AppDecoration.inputTextStyle(context),
                  decoration: AppDecoration.customInputDecoration(
                    context,
                    labelText: AppHelper.translate('title').toTitleCase(),
                    hintText: AppHelper.translate('title').toTitleCase(),
                  ),
                ),

                Obx(
                  () => DropdownButtonFormField<String>(
                    value: selectedTopic.value,
                    hint: Text(AppHelper.translate('select_topic').toTitleCase()),
                    items: controller.topics
                        .map(
                          (topic) => DropdownMenuItem<String>(
                            value: topic.id,
                            child: Text(topic.name),
                          ),
                        )
                        .toList(),
                    onChanged: (value) => selectedTopic.value = value,
                    style: AppDecoration.inputTextStyle(context),
                    decoration: AppDecoration.customInputDecoration(
                      context,
                      labelText: AppHelper.translate('select_topic').toTitleCase(),
                    ),
                  ),
                ),

                TextField(
                  controller: noticeController,
                  style: AppDecoration.inputTextStyle(context),
                  decoration: AppDecoration.customInputDecoration(
                    context,
                    labelText: AppHelper.translate('notice').toTitleCase(),
                    hintText: AppHelper.translate('notice').toTitleCase(),
                  ),
                  maxLines: 3,
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(AppHelper.translate('cancel').toTitleCase()),
          ),
          TextButton(
            onPressed: () async {
              if (titleController.text.isEmpty) {
                AppSnackbar.error(context, AppHelper.translate('fill_required_field'));
                return;
              }
              await _createTicket(titleController.text, selectedTopic.value, noticeController.text);
              Navigator.pop(dialogContext);
              controller.refreshData();
            },
            child: Text(AppHelper.translate('create').toTitleCase()),
          ),
        ],
      ),
    );
  }

  Future<void> _createTicket(String title, String? topicId, String? notice) async {
    try {
      final user = controller.userController.userData.value!;
      String? resolvedDepartmentId;

      // Logika khusus untuk extract departmentId jika pengirim adalah siswa
      if (user.role == 'student') {
        final admissionSnapshot = await controller.dbRefs.studentAdmissionRef.where('user_id', isEqualTo: user.id).limit(1).get();

        if (admissionSnapshot.docs.isEmpty) {
          AppSnackbar.error(context, AppHelper.translate('no_admission_found'));
          return;
        }

        final admission = StudentAdmissionModel.fromFirestore(admissionSnapshot.docs.first);
        final classroomSnapshot = await controller.dbRefs.classroomRef.doc(admission.classroomId).get();
        final classroom = ClassroomModel.fromFirestore(classroomSnapshot);
        resolvedDepartmentId = classroom.departmentId;
      }

      final ticket = SupportTicketModel(
        userId: user.id ?? '',
        userName: user.name ?? '-',
        userRole: user.role ?? 'user',
        userImage: user.image,
        departmentId: resolvedDepartmentId,
        title: title,
        topicId: topicId,
        notice: notice?.isNotEmpty ?? false ? notice : null,
        createdAt: Timestamp.now(),
      );

      await controller.dbRefs.supportTicketsRef.add(ticket.toFirestore(exceptNull: true));
      AppSnackbar.success(context, 'Ticket created successfully');
    } catch (e) {
      AppSnackbar.error(context, 'Failed to create ticket: $e');
    }
  }
}
