import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/support_ticket/support_ticket_model.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import '../controllers/support_ticket_list_controller.dart';

class TopicsDialog {
  final SupportTicketListController controller;
  final BuildContext context;

  TopicsDialog({required this.controller, required this.context});

  void show() {
    final newTopicController = TextEditingController();
    final editTopicController = TextEditingController();
    final editDescriptionController = TextEditingController();

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
        backgroundColor: Theme.of(context).cardColor,
        title: Text(
          AppHelper.translate('support_topics').toTitleCase(),
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: SizedBox(
          width: 400,
          child: SingleChildScrollView(
            child: Obx(
              () => Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ...controller.topics.map((topic) {
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      visualDensity: const VisualDensity(horizontal: -3),
                      title: Text(
                        topic.name,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      subtitle: topic.description != null ? Text(topic.description!) : null,
                      leading: const Icon(Remix.arrow_right_s_fill),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Remix.edit_line, size: 20),
                            onPressed: () => _showEditTopicDialog(dialogContext, topic, editTopicController, editDescriptionController),
                          ),
                          IconButton(
                            icon: const Icon(Remix.delete_bin_line, size: 20),
                            onPressed: () => _confirmDeleteTopic(dialogContext, topic),
                          ),
                        ],
                      ),
                    );
                  }),
                  const SizedBox(height: 10),
                  TextField(
                    controller: newTopicController,
                    decoration: AppDecoration.customInputDecoration(
                      context,
                      labelText: AppHelper.translate('new').toTitleCase(),
                      hintText: AppHelper.translate('new').toTitleCase(),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(AppHelper.translate('close').toTitleCase()),
          ),
          TextButton(
            onPressed: () async {
              if (newTopicController.text.isNotEmpty) {
                await controller.addTopic(newTopicController.text);
                newTopicController.clear();
                Navigator.pop(dialogContext);
                show(); // Reopen dialog to refresh the topic list
              } else {
                AppSnackbar.error(context, AppHelper.translate('enter_topic_name'));
              }
            },
            child: Text(AppHelper.translate('add').toTitleCase()),
          ),
        ],
      ),
    );
  }

  void _showEditTopicDialog(BuildContext dialogContext, SupportTopicModel topic, TextEditingController editTopicController, TextEditingController editDescriptionController) {
    editTopicController.text = topic.name;
    editDescriptionController.text = topic.description ?? '';

    showDialog(
      context: context,
      builder: (editContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(kBorderRadius)),
        backgroundColor: Theme.of(context).cardColor,
        title: Text(
          AppHelper.translate('edit_topic').toTitleCase(),
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: editTopicController,
              decoration: InputDecoration(
                labelText: AppHelper.translate('topic_name').toTitleCase(),
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: editDescriptionController,
              decoration: InputDecoration(
                labelText: AppHelper.translate('description').toTitleCase(),
                border: const OutlineInputBorder(),
              ),
              maxLines: 3,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(editContext),
            child: Text(AppHelper.translate('cancel').toTitleCase()),
          ),
          TextButton(
            onPressed: () async {
              if (editTopicController.text.isNotEmpty) {
                await controller.updateTopic(
                  topic.id ?? '',
                  editTopicController.text,
                  editDescriptionController.text.isNotEmpty ? editDescriptionController.text : null,
                );
                Navigator.pop(editContext);
                Navigator.pop(dialogContext);
                show(); // Reopen main topics dialog to refresh
              } else {
                AppSnackbar.error(context, AppHelper.translate('enter_topic_name'));
              }
            },
            child: Text(AppHelper.translate('save').toTitleCase()),
          ),
        ],
      ),
    );
  }

  void _confirmDeleteTopic(BuildContext dialogContext, SupportTopicModel topic) {
    showDialog(
      context: context,
      builder: (confirmContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
        backgroundColor: Theme.of(context).cardColor,
        title: Text(
          AppHelper.translate('delete_topic').toTitleCase(),
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Text(
          AppHelper.translate('confirm_delete_topic').toSentenceCase(),
          style: Theme.of(context).textTheme.bodySmall,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(confirmContext),
            child: Text(AppHelper.translate('cancel').toTitleCase()),
          ),
          TextButton(
            onPressed: () async {
              await controller.deleteTopic(topic.id ?? 'xxx');
              Navigator.pop(confirmContext);
              Navigator.pop(dialogContext);
              show(); // Reopen main topics dialog to refresh
            },
            child: Text(AppHelper.translate('delete').toTitleCase()),
          ),
        ],
      ),
    );
  }
}
