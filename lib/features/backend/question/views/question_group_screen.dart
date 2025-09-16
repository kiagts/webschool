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
import 'package:skulhub/models/question/question_group_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/dropdown_search_field_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/ui/app_dialog.dart';
import '../components/teacher_dialog.dart';
import '../controllers/question_group_controller.dart';

class QuestionGroupScreen extends StatefulWidget {
  const QuestionGroupScreen({super.key});

  @override
  State<QuestionGroupScreen> createState() => _QuestionGroupScreenState();
}

class _QuestionGroupScreenState extends State<QuestionGroupScreen> {
  late QuestionGroupController controller;
  UserModel? get user => Get.find<UserController>().userData.value;

  @override
  void initState() {
    super.initState();
    controller = Get.put(QuestionGroupController(context: context), tag: 'group_picker');
  }

  @override
  void dispose() {
    Get.delete<QuestionGroupController>(tag: 'group_picker');
    super.dispose();
  }

  // Show dialog to filter by teacher
  void _showTeacherFilterDialog() {
    showDialog(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          backgroundColor: Theme.of(context).cardColor,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(kBorderRadius)),
          title: Text(
            AppHelper.translate('select_teacher').toTitleCase(),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          contentPadding: const EdgeInsets.all(16),
          content: SizedBox(
            width: double.maxFinite.clamp(0, 800),
            child: TeacherDialog(
              classroomId: null,
              selectedTeacher: controller.selectedTeacher.value,
              onTeacherSelected: (teacher) {
                controller.selectedTeacher.value = teacher;
                controller.refreshData();
                Navigator.pop(dialogContext);
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(
                AppHelper.translate('close').toSentenceCase(),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontSize: 14,
                  color: Colors.grey.shade700,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  // Show form dialog for creating or editing a question group
  void _showGroupFormDialog({QuestionGroupModel? group}) {
    showDialog(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          backgroundColor: Theme.of(context).cardColor,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(kBorderRadius)),
          contentPadding: const EdgeInsets.all(0),
          content: SizedBox(
            width: double.maxFinite.clamp(0, 800),
            child: controller.groupForm(group: group),
          ),
          actions: [
            TextButton(
              onPressed: () {
                controller.clearForm();
                Navigator.pop(dialogContext);
              },
              child: Text(
                AppHelper.translate('cancel').toSentenceCase(),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontSize: 14,
                  color: Colors.grey.shade700,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return ResponsiveBuilder(
      mobileBuilder: (context, constraints) {
        return mobileBuilder();
      },
      desktopBuilder: (context, constraints) {
        return desktopBuilder();
      },
    );
  }

  Widget mobileBuilder() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.all(kSpacing),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              SizedBox(width: 180, child: searchWidget()),
              topMenu(isMobile: true),
            ],
          ),
        ),
        Obx(
          () => controller.isLoading.value
              ? SizedBox(height: 160, child: LoadingAnimationWidget())
              : SingleChildScrollView(
                  padding: EdgeInsets.all(kSpacing),
                  child: listItems(isMobile: true),
                ),
        ),
      ],
    );
  }

  Widget desktopBuilder() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.all(kSpacing),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              SizedBox(width: 240, child: searchWidget()),
              topMenu(),
            ],
          ),
        ),
        Expanded(
          child: Obx(
            () => controller.isLoading.value
                ? LoadingAnimationWidget()
                : SingleChildScrollView(
                    padding: EdgeInsets.all(kSpacing),
                    child: listItems(),
                  ),
          ),
        ),
      ],
    );
  }

  Widget searchWidget() => SizedBox(
    height: 38,
    child: TextField(
      controller: controller.searchText,
      style: AppDecoration.inputTextStyle(context),
      decoration: AppDecoration.customInputDecoration(
        context,
        bgColor: Theme.of(context).canvasColor,
        hintText: AppHelper.translate('search_here').toSentenceCase(),
        borderRadius: 30,
        prefixIcon: Icon(EvaIcons.searchOutline, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
        suffixIcon: IconButton(
          onPressed: controller.refreshData,
          icon: Icon(EvaIcons.refreshOutline, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
        ),
      ),
    ),
  );

  Widget topMenu({bool isMobile = false}) {
    Color primary = Theme.of(context).colorScheme.primary;
    TextStyle? body = Theme.of(context).textTheme.bodyMedium;
    return Wrap(
      spacing: kSpacing,
      children: [
        DynamicButton(
          onTap: () => _showGroupFormDialog(),
          builder: (isHovered) {
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(EvaIcons.plus, color: Colors.white),
                if (!isMobile) ...[
                  SizedBox(width: 4),
                  Text(AppHelper.translate('add_new').toTitleCase(), style: body?.copyWith(color: Colors.white, fontSize: 13)),
                ],
              ],
            );
          },
          backgroundColor: primary,
          hoverColor: primary.withOpacity(0.8),
        ),
        DynamicButton(
          onTap: _showTeacherFilterDialog,
          builder: (isHovered) {
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(EvaIcons.personOutline, color: Colors.white),
                if (!isMobile) ...[
                  SizedBox(width: 4),
                  Text(AppHelper.translate('filter_by_teacher').toTitleCase(), style: body?.copyWith(color: Colors.white, fontSize: 13)),
                ],
              ],
            );
          },
          backgroundColor: Colors.blueAccent,
          hoverColor: Colors.blueAccent.withOpacity(0.8),
        ),
        Obx(
          () => DropdownButton<String>(
            value: controller.sortOption.value,
            items: [
              DropdownMenuItem(value: 'created_at', child: Text(AppHelper.translate('sort_by_created_at').toSentenceCase())),
              DropdownMenuItem(value: 'name_asc', child: Text(AppHelper.translate('sort_by_name_asc').toSentenceCase())),
              DropdownMenuItem(value: 'name_desc', child: Text(AppHelper.translate('sort_by_name_desc').toSentenceCase())),
            ],
            onChanged: (value) {
              if (value != null) {
                controller.sortOption.value = value;
                controller.refreshData();
              }
            },
            hint: Text(AppHelper.translate('sort').toSentenceCase()),
          ),
        ),
      ],
    );
  }

  Widget listItems({bool isMobile = false}) => Column(
    children: [
      StaggeredGrid.count(
        crossAxisCount: isMobile ? 1 : 2,
        mainAxisSpacing: kSpacing,
        crossAxisSpacing: kSpacing,
        children: List.generate(
          controller.displayItems.length,
          (index) {
            final item = controller.displayItems[index];
            final teacher = controller.teachers.firstWhereOrNull((element) => element.id == item.authorId);
            return Container(
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
                ),
              ),
              padding: const EdgeInsets.all(kSpacing),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Index and Title
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.primary,
                          borderRadius: BorderRadius.circular(kBorderRadius),
                        ),
                        child: Text(
                          '${index + 1}',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 12, color: Colors.white),
                        ),
                      ),
                      Text(
                        item.title ?? AppHelper.translate('unnamed_group'),
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  // Created By
                  if (user?.role == 'admin' && teacher != null) ...[
                    Text(
                      '${AppHelper.translate('created_by').toTitleCase()}: ${teacher.name ?? AppHelper.translate('unknown')}',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  // Created At
                  Text(
                    '${AppHelper.translate('created_at').toTitleCase()}: ${item.createdAt != null ? AppHelper.dateFormat(timestamp: item.createdAt!, format: 'dd MM yyyy') : AppHelper.translate('unknown')}',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 8),
                  // Actions
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      IconButton(
                        onPressed: () => _showGroupFormDialog(group: item),
                        icon: const Icon(Remix.edit_box_line),
                        iconSize: 20,
                      ),
                      IconButton(
                        onPressed: () => controller.delete(item),
                        icon: const Icon(Remix.delete_bin_4_line),
                        iconSize: 20,
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      ),
      const SizedBox(height: kSpacing),
      if (controller.hasMorePages.value)
        Padding(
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
        ),
    ],
  );
}
