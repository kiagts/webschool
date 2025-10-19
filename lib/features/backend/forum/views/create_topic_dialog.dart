import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import '../controllers/forum_controller.dart';

class CreateTopicDialog extends StatefulWidget {
  const CreateTopicDialog({super.key});

  @override
  _CreateTopicDialogState createState() => _CreateTopicDialogState();
}

class _CreateTopicDialogState extends State<CreateTopicDialog> {
  final controller = Get.find<ForumController>();
  final TextEditingController nameController = TextEditingController();
  final TextEditingController descController = TextEditingController();
  final List<String> selectedModerators = [];
  List<String> availableModerators = [];
  XFile? coverImage;
  bool isLoading = false;

  @override
  void initState() {
    super.initState();
    _fetchTeachers();
  }

  Future<void> _fetchTeachers() async {
    // Mocked teacher list; replace with actual Firestore query
    setState(() {
      availableModerators = [
        'Teacher 1',
        'Teacher 2',
        'Teacher 3',
      ]; // Replace with actual data
    });
  }

  Future<void> _pickImage() async {
    final image = await StorageService.getImage(source: ImageSource.gallery, context: context);
    if (image != null) {
      setState(() {
        coverImage = image;
      });
    }
  }

  Future<void> _createTopic() async {
    if (nameController.text.isEmpty) {
      AppSnackbar.error(context, AppHelper.translate('topic_name_required'));
      return;
    }

    setState(() {
      isLoading = true;
    });

    try {
      String? coverImageUrl;
      if (coverImage != null) {
        final uploadTask = await StorageService.uploadFile(
          path: 'forum/topics/${DateTime.now().millisecondsSinceEpoch}',
          file: coverImage!,
        );
        if (uploadTask == null) throw Exception('Upload failed');
        coverImageUrl = await uploadTask.ref.getDownloadURL();
      }

      await controller.createTopic(
        name: nameController.text,
        description: descController.text,
        coverImageUrl: coverImageUrl,
        moderatorIds: selectedModerators,
      );

      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) AppSnackbar.error(context, AppHelper.translate('failed_to_create_topic'));
    } finally {
      setState(() {
        isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(AppHelper.translate('create_topic')),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              decoration: InputDecoration(
                labelText: AppHelper.translate('topic_name'),
                border: OutlineInputBorder(),
              ),
            ),
            SizedBox(height: 16),
            TextField(
              controller: descController,
              decoration: InputDecoration(
                labelText: AppHelper.translate('description'),
                border: OutlineInputBorder(),
              ),
              maxLines: 3,
            ),
            SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Text(
                    coverImage == null ? AppHelper.translate('select_cover_image') : AppHelper.translate('image_selected'),
                  ),
                ),
                IconButton(
                  icon: Icon(Icons.image),
                  onPressed: _pickImage,
                ),
              ],
            ),
            SizedBox(height: 16),
            DropdownButtonFormField<String>(
              decoration: InputDecoration(
                labelText: AppHelper.translate('select_moderators'),
                border: OutlineInputBorder(),
              ),
              items: availableModerators.map((teacher) {
                return DropdownMenuItem(
                  value: teacher,
                  child: Text(teacher),
                );
              }).toList(),
              onChanged: (value) {
                if (value != null && !selectedModerators.contains(value)) {
                  setState(() {
                    selectedModerators.add(value);
                  });
                }
              },
            ),
            SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: selectedModerators.map((moderator) {
                return Chip(
                  label: Text(moderator),
                  onDeleted: () {
                    setState(() {
                      selectedModerators.remove(moderator);
                    });
                  },
                );
              }).toList(),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(AppHelper.translate('cancel')),
        ),
        ElevatedButton(
          onPressed: isLoading ? null : _createTopic,
          child: isLoading ? CircularProgressIndicator(color: Colors.white) : Text(AppHelper.translate('create')),
        ),
      ],
    );
  }
}
