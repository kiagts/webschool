import 'package:easy_localization/easy_localization.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/models/forum/forum_topic_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_field_widget.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:form_builder_validators/form_builder_validators.dart';

import '../controllers/topics_controller.dart';

class TopicsScreen extends StatefulWidget {
  const TopicsScreen({super.key});

  @override
  State<TopicsScreen> createState() => _TopicsScreenState();
}

class _TopicsScreenState extends State<TopicsScreen> {
  late TopicsController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.put(TopicsController());
  }

  @override
  void dispose() {
    Get.delete<TopicsController>();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => AppRoutes.goBack(context: context),
          icon: Icon(EvaIcons.arrowBack),
        ),
        centerTitle: false,
        title: Text(
          tr('topics'),
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            fontSize: 15,
            fontWeight: FontWeight.bold,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: DynamicButton(
              onTap: () => _showAddEditDialog(),
              backgroundColor: Theme.of(context).colorScheme.primary,
              hoverColor: Theme.of(context).colorScheme.primaryContainer,
              strokeColor: Theme.of(context).colorScheme.primary,
              borderRadius: BorderRadius.circular(4),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              builder: (isHovered) => Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.add,
                    size: 18,
                    color: isHovered ? Theme.of(context).colorScheme.onPrimaryContainer : Theme.of(context).colorScheme.onPrimary,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    tr('add_topic'),
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontSize: 14,
                      color: isHovered ? Theme.of(context).colorScheme.onPrimaryContainer : Theme.of(context).colorScheme.onPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      body: Obx(() {
        if (controller.isLoading.value) {
          return Center(
            child: CircularProgressIndicator(
              color: Theme.of(context).colorScheme.primary,
            ),
          );
        }
        if (controller.topics.isEmpty) {
          return Center(
            child: Text(
              tr('no_topics_found'),
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontSize: 16,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          );
        }
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: 1200),
              child: ListView.separated(
                padding: const EdgeInsets.all(10),
                itemCount: controller.topics.length,
                separatorBuilder: (context, index) => Divider(
                  height: 1,
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
                itemBuilder: (context, index) {
                  final topic = controller.topics[index];
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    titleAlignment: ListTileTitleAlignment.top,
                    leading: ImageWidget(
                      imageUrl: topic.coverImage,
                      width: 50,
                      height: 50,
                      borderRadius: 5,
                    ),
                    title: Text(
                      topic.name,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 4),
                        Text(
                          topic.description,
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontSize: 14,
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                            height: 1.2,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${tr('moderators')}: ${topic.moderatorIds.length}',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontSize: 14,
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                    trailing: PopupMenuButton<String>(
                      icon: Icon(
                        Icons.more_vert,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                      onSelected: (value) {
                        switch (value) {
                          case 'edit':
                            _showAddEditDialog(topic: topic);
                            break;
                          case 'assign_moderators':
                            _showAssignModeratorsDialog(topic);
                            break;
                          case 'delete':
                            _confirmDelete(topic);
                            break;
                        }
                      },
                      itemBuilder: (context) => [
                        PopupMenuItem<String>(
                          value: 'edit',
                          child: Text(
                            tr('edit'),
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: Theme.of(context).colorScheme.onSurface,
                            ),
                          ),
                        ),
                        PopupMenuItem<String>(
                          value: 'assign_moderators',
                          child: Text(
                            tr('assign_moderators'),
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: Theme.of(context).colorScheme.onSurface,
                            ),
                          ),
                        ),
                        PopupMenuItem<String>(
                          value: 'delete',
                          child: Text(
                            tr('delete'),
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        );
      }),
    );
  }

  void _showAddEditDialog({ForumTopicModel? topic}) {
    final isEdit = topic != null;
    final nameController = TextEditingController(text: topic?.name ?? '');
    final descriptionController = TextEditingController(text: topic?.description ?? '');
    String status = topic?.status ?? 'active';
    final imageUrl = RxString(topic?.coverImage ?? '');
    final fileImage = Rxn<XFile>();
    final formKey = GlobalKey<FormBuilderState>();

    showDialog(
      context: context,
      builder: (context) {
        return Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: 500),
            child: Container(
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                borderRadius: BorderRadius.circular(5),
              ),
              child: Obx(
                () => SingleChildScrollView(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: FormBuilder(
                      key: formKey,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                isEdit ? tr('edit_topic') : tr('add_topic'),
                                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: Theme.of(context).colorScheme.onSurface,
                                ),
                              ),
                              IconButton(
                                icon: Icon(
                                  Icons.close,
                                  color: Theme.of(context).colorScheme.onSurface,
                                ),
                                onPressed: () => Navigator.pop(context),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Center(
                            child: ImageFieldWidget(
                              imageUrl: imageUrl.value,
                              fileImage: fileImage.value,
                              onTap: () => showModalBottomSheet(
                                context: context,
                                builder: (context) => Container(
                                  padding: const EdgeInsets.all(16),
                                  color: Theme.of(context).colorScheme.surface,
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      ListTile(
                                        leading: Icon(
                                          Icons.camera_alt,
                                          color: Theme.of(context).colorScheme.onSurface,
                                        ),
                                        title: Text(
                                          tr('take_photo'),
                                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                            color: Theme.of(context).colorScheme.onSurface,
                                          ),
                                        ),
                                        onTap: () async {
                                          Navigator.pop(context);
                                          var getImage = await StorageService.getImage(
                                            source: ImageSource.camera,
                                            context: context,
                                          );
                                          if (getImage != null) {
                                            fileImage.value = getImage;
                                            imageUrl.value = 'Uploading...';
                                          }
                                        },
                                      ),
                                      ListTile(
                                        leading: Icon(
                                          Icons.photo_library,
                                          color: Theme.of(context).colorScheme.onSurface,
                                        ),
                                        title: Text(
                                          tr('choose_from_gallery'),
                                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                            color: Theme.of(context).colorScheme.onSurface,
                                          ),
                                        ),
                                        onTap: () async {
                                          Navigator.pop(context);
                                          var getImage = await StorageService.getImage(
                                            source: ImageSource.gallery,
                                            context: context,
                                          );
                                          if (getImage != null) {
                                            fileImage.value = getImage;
                                            imageUrl.value = 'Uploading...';
                                          }
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          FormBuilderTextField(
                            name: 'topic_name',
                            controller: nameController,
                            decoration: InputDecoration(
                              labelText: tr('topic_name'),
                              hintText: tr('topic_name'),
                              hintStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                color: Theme.of(context).colorScheme.onSurfaceVariant.withOpacity(0.6),
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: BorderSide(color: Theme.of(context).colorScheme.outline),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: BorderSide(color: Theme.of(context).colorScheme.outline),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: BorderSide(color: Theme.of(context).colorScheme.primary, width: 2),
                              ),
                            ),
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: Theme.of(context).colorScheme.onSurface,
                            ),
                            validator: FormBuilderValidators.required(
                              errorText: tr('required'),
                            ),
                          ),
                          const SizedBox(height: 16),
                          FormBuilderTextField(
                            name: 'description',
                            controller: descriptionController,
                            decoration: InputDecoration(
                              labelText: tr('description'),
                              hintText: tr('description'),
                              hintStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                color: Theme.of(context).colorScheme.onSurfaceVariant.withOpacity(0.6),
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: BorderSide(color: Theme.of(context).colorScheme.outline),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: BorderSide(color: Theme.of(context).colorScheme.outline),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: BorderSide(color: Theme.of(context).colorScheme.primary, width: 2),
                              ),
                            ),
                            maxLines: 3,
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: Theme.of(context).colorScheme.onSurface,
                            ),
                          ),
                          const SizedBox(height: 16),
                          FormBuilderDropdown<String>(
                            name: 'status',
                            initialValue: status,
                            decoration: InputDecoration(
                              labelText: tr('status'),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: BorderSide(color: Theme.of(context).colorScheme.outline),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: BorderSide(color: Theme.of(context).colorScheme.outline),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: BorderSide(color: Theme.of(context).colorScheme.primary, width: 2),
                              ),
                            ),
                            items: ['active', 'inactive'].map((value) {
                              return DropdownMenuItem<String>(
                                value: value,
                                child: Text(
                                  value.capitalizeFirst!,
                                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    color: Theme.of(context).colorScheme.onSurface,
                                  ),
                                ),
                              );
                            }).toList(),
                            onChanged: (value) {
                              setState(() {
                                status = value!;
                              });
                            },
                          ),
                          const SizedBox(height: 16),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              DynamicButton(
                                onTap: () => Navigator.pop(context),
                                backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
                                hoverColor: Theme.of(context).colorScheme.surfaceContainerHigh,
                                borderRadius: BorderRadius.circular(4),
                                builder: (isHovered) => Text(
                                  tr('cancel'),
                                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    color: isHovered ? Theme.of(context).colorScheme.onSurfaceVariant : Theme.of(context).colorScheme.onSurface,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              DynamicButton(
                                onTap: () async {
                                  if (formKey.currentState?.saveAndValidate() ?? false) {
                                    if (nameController.text.trim().isEmpty) {
                                      Get.snackbar('Error', tr('topic_name_required'));
                                      return;
                                    }

                                    String finalImageUrl = imageUrl.value;
                                    if (fileImage.value != null) {
                                      final path = 'schools/${controller.dbRefs.schoolId.value}/topics/${isEdit ? topic.id : DateTime.now().millisecondsSinceEpoch}';
                                      final uploadTask = await StorageService.uploadFile(
                                        path: path,
                                        file: fileImage.value!,
                                        contentType: 'image/jpeg',
                                      );
                                      if (uploadTask != null) {
                                        finalImageUrl = await uploadTask.ref.getDownloadURL();
                                      }
                                    }

                                    if (isEdit) {
                                      controller.updateTopic(
                                        id: topic.id!,
                                        name: nameController.text,
                                        description: descriptionController.text,
                                        status: status,
                                        coverImage: finalImageUrl,
                                      );
                                    } else {
                                      controller.addTopic(
                                        name: nameController.text,
                                        description: descriptionController.text,
                                        status: status,
                                        coverImage: finalImageUrl,
                                      );
                                    }
                                    Navigator.pop(context);
                                  }
                                },
                                backgroundColor: Theme.of(context).colorScheme.primary,
                                hoverColor: Theme.of(context).colorScheme.primaryContainer,
                                strokeColor: Theme.of(context).colorScheme.primary,
                                borderRadius: BorderRadius.circular(4),
                                builder: (isHovered) => Text(
                                  isEdit ? tr('update') : tr('add'),
                                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    color: isHovered ? Theme.of(context).colorScheme.onPrimaryContainer : Theme.of(context).colorScheme.onPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  void _showAssignModeratorsDialog(ForumTopicModel topic) {
    final selectedModerators = topic.moderatorIds.toList().obs;
    final searchController = TextEditingController();
    final filteredTeachers = controller.teachers.toList().obs;

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          insetPadding: ResponsiveBuilder.isMobile(context) ? EdgeInsets.all(20) : null,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(5),
          ),
          backgroundColor: Theme.of(context).colorScheme.surface,
          title: Text(
            tr('assign_moderators'),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
          content: SizedBox(
            width: 700,
            height: 700,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  FormBuilderTextField(
                    name: 'search_teachers',
                    controller: searchController,
                    decoration: InputDecoration(
                      labelText: tr('search_teachers'),
                      hintText: tr('search_teachers'),
                      hintStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant.withOpacity(0.6),
                      ),
                      prefixIcon: Icon(
                        Icons.search,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(color: Theme.of(context).colorScheme.outline),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(color: Theme.of(context).colorScheme.outline),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(color: Theme.of(context).colorScheme.primary, width: 2),
                      ),
                    ),
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                    onChanged: (value) {
                      final query = value?.toLowerCase() ?? '';
                      filteredTeachers.value = controller.teachers.where((teacher) {
                        final fullName = '${teacher.name}'.toLowerCase();
                        return fullName.contains(query);
                      }).toList();
                    },
                  ),
                  const SizedBox(height: 16),
                  Obx(() {
                    if (filteredTeachers.isEmpty) {
                      return Text(
                        tr('no_teachers_found'),
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontSize: 14,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      );
                    }
                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      children: filteredTeachers.map((teacher) {
                        return CheckboxListTile(
                          title: Text(
                            '${teacher.name}',
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              fontSize: 14,
                              color: Theme.of(context).colorScheme.onSurface,
                            ),
                          ),
                          value: selectedModerators.contains(teacher.id),
                          onChanged: (bool? value) {
                            if (value == true) {
                              selectedModerators.add(teacher.id!);
                            } else {
                              selectedModerators.remove(teacher.id);
                            }
                          },
                          activeColor: Theme.of(context).colorScheme.primary,
                          checkColor: Theme.of(context).colorScheme.onPrimary,
                        );
                      }).toList(),
                    );
                  }),
                ],
              ),
            ),
          ),
          actions: [
            DynamicButton(
              onTap: () => Navigator.pop(context),
              backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
              hoverColor: Theme.of(context).colorScheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(4),
              builder: (isHovered) => Text(
                tr('cancel'),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: isHovered ? Theme.of(context).colorScheme.onSurfaceVariant : Theme.of(context).colorScheme.onSurface,
                ),
              ),
            ),
            DynamicButton(
              onTap: () {
                controller.updateModerators(topic.id!, selectedModerators);
                Navigator.pop(context);
              },
              backgroundColor: Theme.of(context).colorScheme.primary,
              hoverColor: Theme.of(context).colorScheme.primaryContainer,
              strokeColor: Theme.of(context).colorScheme.primary,
              borderRadius: BorderRadius.circular(4),
              builder: (isHovered) => Text(
                tr('save'),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: isHovered ? Theme.of(context).colorScheme.onPrimaryContainer : Theme.of(context).colorScheme.onPrimary,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  void _confirmDelete(ForumTopicModel topic) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(5),
          ),
          backgroundColor: Theme.of(context).colorScheme.surface,
          title: Text(
            tr('delete_topic'),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
          content: Text(
            tr('confirm_delete_topic', args: [topic.name]),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontSize: 14,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
          actions: [
            DynamicButton(
              onTap: () => Navigator.pop(context),
              backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
              hoverColor: Theme.of(context).colorScheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(4),
              builder: (isHovered) => Text(
                tr('cancel'),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: isHovered ? Theme.of(context).colorScheme.onSurfaceVariant : Theme.of(context).colorScheme.onSurface,
                ),
              ),
            ),
            DynamicButton(
              onTap: () {
                controller.deleteTopic(topic.id!);
                Navigator.pop(context);
              },
              backgroundColor: Theme.of(context).colorScheme.error,
              hoverColor: Theme.of(context).colorScheme.errorContainer,
              strokeColor: Theme.of(context).colorScheme.error,
              borderRadius: BorderRadius.circular(4),
              builder: (isHovered) => Text(
                tr('delete'),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: isHovered ? Theme.of(context).colorScheme.onErrorContainer : Theme.of(context).colorScheme.onError,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
