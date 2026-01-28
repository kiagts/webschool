import 'dart:async';

import 'package:easy_separator/easy_separator.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/backend/question/components/teacher_dialog.dart';
import 'package:skulhub/models/question/question_group_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/dropdown_search_field_widget.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_dialog.dart';
import 'package:skulhub/utils/ui/app_modal.dart';

import '../controllers/question_group_controller.dart';

class QuestionGroupScreen extends StatefulWidget {
  const QuestionGroupScreen({super.key});

  @override
  State<QuestionGroupScreen> createState() => _QuestionGroupScreenState();
}

class _QuestionGroupScreenState extends State<QuestionGroupScreen> {
  late final QuestionGroupController controller;
  late TextEditingController _searchTextController;
  Timer? _debounceTimer;

  @override
  void initState() {
    super.initState();
    // Initialize the controller with the current context
    controller = Get.put(QuestionGroupController(context: context));
    // Initialize TextEditingController
    _searchTextController = TextEditingController();
  }

  // Handle search text changes with debounce
  void _onSearchTextChanged(String text) {
    // Cancel any existing timer
    _debounceTimer?.cancel();
    // Update search query
    controller.searchQuery.value = text;
    // Set a new timer to debounce updates
    _debounceTimer = Timer(Duration(milliseconds: 500), () {
      controller.updateDisplayItems();
    });
  }

  @override
  void dispose() {
    // Cancel debounce timer
    _debounceTimer?.cancel();
    // Dispose TextEditingController
    _searchTextController.dispose();
    // Dispose of the controller when the screen is disposed
    Get.delete<QuestionGroupController>();
    super.dispose();
  }

  bool get isAdmin => Get.find<UserController>().userData.value?.role == 'admin';

  void _showTeacherFilterDialog() {
    showDialog(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          backgroundColor: Theme.of(context).cardColor,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          title: Text(
            AppHelper.translate('filter_by_teacher').toTitleCase(),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          contentPadding: const EdgeInsets.all(16),
          content: SizedBox(
            width: double.maxFinite.clamp(0, 800),
            child: TeacherDialog(
              selectedTeacher: controller.selectedTeacher.value,
              onTeacherSelected: (teacher) {
                controller.selectedTeacher.value = teacher;
                controller.updateDisplayItems();
                Navigator.pop(dialogContext);
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(
                AppHelper.translate('close').toSentenceCase(),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 14, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).cardColor,
      appBar: AppBar(
        title: Text(
          AppHelper.translate('question_group').toTitleCase(),
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 15, fontWeight: FontWeight.w700),
        ),
      ),
      body: Obx(
        () => controller.bodyLoading.value
            ? LoadingAnimationWidget()
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: EdgeInsets.symmetric(vertical: kSpacing, horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        SizedBox(width: ResponsiveBuilder.isDesktop(context) ? 240 : 180, child: searchWidget()),
                        Row(
                          children: [
                            if (isAdmin)
                              Padding(
                                padding: const EdgeInsets.only(right: kSpacing),
                                child: DynamicButton(
                                  onTap: _showTeacherFilterDialog,
                                  builder: (isHovered) {
                                    return Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(EvaIcons.people, color: Colors.white),
                                        if (ResponsiveBuilder.isDesktop(context)) ...[
                                          SizedBox(width: 4),
                                          Text(
                                            AppHelper.translate('teacher_filter').toTitleCase(),
                                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, color: Colors.white),
                                          ),
                                        ],
                                      ],
                                    );
                                  },
                                  backgroundColor: Colors.blueAccent,
                                  hoverColor: Colors.blueAccent.withOpacity(0.8),
                                ),
                              ),
                            DynamicButton(
                              onTap: () async {
                                controller.titleController.text = '';
                                controller.selectedTeacher.value = null;
                                if (isAdmin && controller.teachers.isEmpty) {
                                  controller.teachers.assignAll(await UserService.getUserByType('teacher'));
                                }
                                if (context.mounted) {
                                  AppModal.show(
                                    context: context,
                                    builder: (p0) {
                                      return groupForm();
                                    },
                                  );
                                }
                              },
                              builder: (isHovered) {
                                return Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(EvaIcons.plus, color: Colors.white),
                                    if (ResponsiveBuilder.isDesktop(context)) ...[
                                      SizedBox(width: 4),
                                      Text(
                                        AppHelper.translate('add_new').toTitleCase(),
                                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, color: Colors.white),
                                      ),
                                    ],
                                  ],
                                );
                              },
                              backgroundColor: Theme.of(context).colorScheme.primary,
                              hoverColor: Theme.of(context).colorScheme.primary.withOpacity(0.8),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: controller.displayItems.isEmpty
                        ? Center(child: Text(AppHelper.translate('no_data').toSentenceCase()))
                        : SingleChildScrollView(
                            padding: EdgeInsets.symmetric(vertical: kSpacing, horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing),
                            child: Column(
                              children: [
                                StaggeredGrid.count(
                                  crossAxisCount: ResponsiveBuilder.isDesktop(context) ? 3 : 1,
                                  mainAxisSpacing: kSpacing,
                                  crossAxisSpacing: kSpacing,
                                  children: controller.displayItems.map((group) {
                                    return Container(
                                      decoration: BoxDecoration(
                                        color: Theme.of(context).cardColor,
                                        borderRadius: BorderRadius.circular(5),
                                        border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
                                      ),
                                      child: ListTile(
                                        title: Text(
                                          group.title ?? '',
                                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 14, fontWeight: FontWeight.w600),
                                        ),
                                        subtitle: isAdmin
                                            ? Text(
                                                controller.teachers.firstWhereOrNull((element) => element.id == group.authorId)?.name ?? AppHelper.translate('unknown'),
                                                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, color: Colors.grey.shade600),
                                              )
                                            : null,
                                        trailing: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            IconButton(
                                              onPressed: () async {
                                                controller.titleController.text = group.title ?? '';
                                                // controller.selectedTeacher.value = controller.teachers.firstWhereOrNull((element) => element.id == group.authorId);
                                                // if (isAdmin && controller.teachers.isEmpty) {
                                                //   controller.teachers.assignAll(await UserService.getUserByType('teacher'));
                                                // }
                                                if (context.mounted) {
                                                  AppModal.show(
                                                    context: context,
                                                    builder: (p0) {
                                                      return groupForm(group: group);
                                                    },
                                                  );
                                                }
                                              },
                                              icon: const Icon(Remix.edit_box_line),
                                              iconSize: 20,
                                            ),
                                            IconButton(
                                              onPressed: () {
                                                AppDialog.show(
                                                  context: context,
                                                  title: AppHelper.translate('delete_confirmation').toTitleCase(),
                                                  content: AppHelper.translate('delete_item_confirmation').toSentenceCase(),
                                                  confirmText: AppHelper.translate('delete').toTitleCase(),
                                                  cancelText: AppHelper.translate('cancel').toTitleCase(),
                                                  onConfirm: () async {
                                                    await controller.deleteData(group);
                                                  },
                                                );
                                              },
                                              icon: const Icon(Remix.delete_bin_4_line),
                                              iconSize: 20,
                                            ),
                                          ],
                                        ),
                                      ),
                                    );
                                  }).toList(),
                                ),
                                const SizedBox(height: kSpacing),
                                Obx(
                                  () => controller.hasMorePages.value
                                      ? Padding(
                                          padding: const EdgeInsets.all(8.0),
                                          child: DynamicButton(
                                            onTap: () {
                                              SchedulerBinding.instance.addPostFrameCallback((_) {
                                                controller.loadMore();
                                              });
                                            },
                                            builder: (isHovered) {
                                              return Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Icon(
                                                    controller.isLoading.value ? EvaIcons.loaderOutline : EvaIcons.downloadOutline,
                                                    color: Colors.white,
                                                  ),
                                                  const SizedBox(width: 4),
                                                  Text(
                                                    controller.isLoading.value ? AppHelper.translate('loading').toSentenceCase() : AppHelper.translate('load_more').toSentenceCase(),
                                                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                                      color: Colors.white,
                                                      fontSize: 13,
                                                    ),
                                                  ),
                                                ],
                                              );
                                            },
                                            backgroundColor: Theme.of(context).colorScheme.primary,
                                            hoverColor: Theme.of(context).colorScheme.primary.withOpacity(0.8),
                                          ),
                                        )
                                      : const SizedBox.shrink(),
                                ),
                              ],
                            ),
                          ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget searchWidget() => SizedBox(
    height: 38,
    child: TextField(
      controller: _searchTextController,
      onChanged: _onSearchTextChanged,
      style: AppDecoration.inputTextStyle(context),
      decoration: AppDecoration.customInputDecoration(
        context,
        bgColor: Theme.of(context).canvasColor,
        hintText: AppHelper.translate('search_here').toSentenceCase(),
        borderRadius: 30,
        prefixIcon: Icon(EvaIcons.searchOutline, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
        suffixIcon: IconButton(
          onPressed: () {
            _searchTextController.clear();
            controller.searchQuery.value = '';
            _debounceTimer?.cancel();
            controller.updateDisplayItems();
          },
          icon: Icon(EvaIcons.refreshOutline, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
        ),
      ),
    ),
  );

  Widget groupForm({QuestionGroupModel? group}) => SingleChildScrollView(
    child: Container(
      constraints: BoxConstraints(maxWidth: 600),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(kBorderRadius),
      ),
      padding: const EdgeInsets.all(15),
      margin: const EdgeInsets.all(20),
      child: EasySeparatedColumn(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        separatorBuilder: (context, index) => const SizedBox(height: 10),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Center(
              child: Text(
                AppHelper.translate('question_group').toTitleCase(),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontSize: 14,
                ),
              ),
            ),
          ),
          FormBuilderTextField(
            name: 'title',
            controller: controller.titleController,
            decoration: AppDecoration.customInputDecoration(context, hintText: AppHelper.translate('title').toSentenceCase()),
            style: AppDecoration.inputTextStyle(context),
          ),
          if (isAdmin)
            DropdownSearchFieldWidget<UserModel>(
              labelText: '${AppHelper.translate('select_teacher').toTitleCase()}*',
              hintText: AppHelper.translate('select_teacher').toSentenceCase(),
              selectedValue: controller.selectedTeacher.value,
              asyncItems: (p0) async => await UserService.getUserByType('teacher'),
              itemAsString: (UserModel item) => item.name ?? item.id ?? '',
              onChanged: (item) => controller.selectedTeacher.value = item,
              compareFn: (i, s) => i.id == s.id,
            ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.topRight,
            child: DynamicButton(
              onTap: () => group == null ? controller.addData() : controller.updateData(group: group),
              backgroundColor: Theme.of(context).colorScheme.primary,
              hoverColor: Theme.of(context).colorScheme.primary.withOpacity(0.8),
              builder: (isHovered) => Obx(
                () => controller.isLoading.value
                    ? const CircularProgressIndicator(color: Colors.white)
                    : Text(
                        AppHelper.translate('save').toTitleCase(),
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: isHovered ? Colors.white70 : Colors.white,
                        ),
                      ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
