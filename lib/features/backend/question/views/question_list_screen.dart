import 'dart:async';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/backend/question/views/question_group_screen.dart';
import 'package:skulhub/models/question/question_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/backend/widget/view_question_content.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import '../components/question_group_dialog.dart';
import '../controllers/question_list_controller.dart';
import 'ai_question_creation_screen.dart';
import 'question_form_screen.dart';
import 'question_import_screen.dart';

class QuestionListScreen extends StatefulWidget {
  const QuestionListScreen({super.key});

  @override
  State<QuestionListScreen> createState() => _QuestionListScreenState();
}

class _QuestionListScreenState extends State<QuestionListScreen> {
  late QuestionListController controller;
  UserModel? get user => Get.find<UserController>().userData.value;
  late TextEditingController _searchTextController;
  Timer? _debounceTimer;

  @override
  void initState() {
    super.initState();
    if (Get.isRegistered<QuestionListController>(tag: 'list')) {
      controller = Get.find<QuestionListController>(tag: 'list');
    } else {
      controller = Get.put(QuestionListController(context: context), tag: 'list');
    }
    _searchTextController = TextEditingController();
  }

  void _onSearchTextChanged(String text) {
    _debounceTimer?.cancel();
    controller.searchQuery.value = text;
    _debounceTimer = Timer(const Duration(milliseconds: 500), () {
      controller.updateDisplayItems();
    });
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _searchTextController.dispose();
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (Get.isRegistered<QuestionListController>(tag: 'list')) {
        Get.delete<QuestionListController>(tag: 'list', force: true);
      }
    });
    super.dispose();
  }

  void _showQuestionGroupFilterDialog() {
    showDialog(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          backgroundColor: Theme.of(context).cardColor,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(kBorderRadius)),
          title: Text(
            AppHelper.translate('question_group').toTitleCase(),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          contentPadding: const EdgeInsets.all(16),
          content: SizedBox(
            width: double.maxFinite.clamp(0, 800),
            child: QuestionGroupDialog(
              authorId: user?.role == 'admin' ? null : user?.id,
              onGroupSelected: (group) {
                controller.selectedQuestionGroup.value = group;
                controller.refreshData();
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
        groupDropDown(),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: kSpacing),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(right: 8.0),
                  child: searchWidget(),
                ),
              ),
              topMenu(isMobile: true),
            ],
          ),
        ),
        Obx(
          () => controller.isLoading.value
              ? const SizedBox(height: 160, child: LoadingAnimationWidget())
              : controller.selectedQuestionGroup.value == null
              ? SizedBox(
                  height: 250,
                  child: Center(
                    child: Text(
                      AppHelper.translate('please_select_group').toSentenceCase(),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 15, fontWeight: FontWeight.w600),
                    ),
                  ),
                )
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(kSpacing),
                  child: listItems(),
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
          padding: const EdgeInsets.fromLTRB(kSpacing, kSpacing, kSpacing, 0),
          child: groupDropDown(),
        ),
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
                ? const LoadingAnimationWidget()
                : controller.selectedQuestionGroup.value == null
                ? Center(
                    child: Text(
                      AppHelper.translate('please_select_group').toSentenceCase(),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 15, fontWeight: FontWeight.w600),
                    ),
                  )
                : SingleChildScrollView(
                    padding: const EdgeInsets.all(kSpacing),
                    child: listItems(),
                  ),
          ),
        ),
      ],
    );
  }

  Widget groupDropDown() {
    return Obx(
      () => TextButton.icon(
        onPressed: _showQuestionGroupFilterDialog,
        iconAlignment: IconAlignment.end,
        icon: Icon(Icons.arrow_drop_down, color: Theme.of(context).colorScheme.onSurface),
        label: Text(
          controller.selectedQuestionGroup.value == null ? AppHelper.translate('select_group').toTitleCase() : controller.selectedQuestionGroup.value!.title ?? '',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurface),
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

  Widget topMenu({bool isMobile = false}) {
    Color primary = Theme.of(context).colorScheme.primary;
    TextStyle? body = Theme.of(context).textTheme.bodyMedium;

    return Wrap(
      spacing: isMobile ? 8 : kSpacing,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        DynamicButton(
          onTap: () => AppRoutes.pushGlobalScreen(child: const QuestionGroupScreen()),
          backgroundColor: Colors.blueGrey,
          hoverColor: Colors.blueGrey.withOpacity(0.8),
          builder: (isHovered) {
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(EvaIcons.gridOutline, color: Colors.white, size: 20),
                if (!isMobile) ...[
                  const SizedBox(width: 6),
                  Text(
                    AppHelper.translate('manage_groups').toTitleCase(),
                    style: body?.copyWith(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                ],
              ],
            );
          },
        ),

        // Consolidated 'Create' Dropdown Menu
        PopupMenuButton<int>(
          tooltip: AppHelper.translate('add_new'),
          offset: const Offset(0, 45),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          color: Theme.of(context).cardColor,
          elevation: 4,
          onSelected: (value) async {
            dynamic result;
            if (value == 1) {
              result = await AppRoutes.pushGlobalScreen(child: const QuestionFormScreen());
            } else if (value == 2) {
              result = await AppRoutes.pushGlobalScreen(child: const QuestionImportScreen());
            } else if (value == 3) {
              result = await AppRoutes.pushGlobalScreen(child: const AiQuestionCreationScreen());
            }
            if (result != null) await controller.refreshData();
          },
          itemBuilder: (context) => [
            PopupMenuItem(
              value: 1,
              child: Row(
                children: [
                  Icon(EvaIcons.editOutline, color: primary, size: 20),
                  const SizedBox(width: 12),
                  Text(AppHelper.translate('add_new').toTitleCase(), style: body?.copyWith(fontWeight: FontWeight.w500)),
                ],
              ),
            ),
            PopupMenuItem(
              value: 2,
              child: Row(
                children: [
                  const Icon(EvaIcons.uploadOutline, color: Colors.teal, size: 20),
                  const SizedBox(width: 12),
                  Text(AppHelper.translate('import_excel').toTitleCase(), style: body?.copyWith(fontWeight: FontWeight.w500)),
                ],
              ),
            ),
            PopupMenuItem(
              value: 3,
              child: Row(
                children: [
                  const Icon(EvaIcons.bulbOutline, color: Colors.blueAccent, size: 20),
                  const SizedBox(width: 12),
                  Text(AppHelper.translate('create_with_ai').toTitleCase(), style: body?.copyWith(fontWeight: FontWeight.w500)),
                ],
              ),
            ),
          ],
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: primary,
              borderRadius: BorderRadius.circular(kBorderRadius),
              boxShadow: [
                BoxShadow(
                  color: primary.withOpacity(0.3),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(EvaIcons.plus, color: Colors.white, size: 20),
                if (!isMobile) ...[
                  const SizedBox(width: 6),
                  Text(
                    'Create',
                    style: body?.copyWith(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                ],
                const SizedBox(width: 4),
                const Icon(Icons.keyboard_arrow_down, color: Colors.white, size: 18),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget listItems() => Column(
    children: [
      StaggeredGrid.count(
        crossAxisCount: ResponsiveBuilder.isMobile(context) ? 1 : 2,
        mainAxisSpacing: kSpacing,
        crossAxisSpacing: kSpacing,
        children: List.generate(
          controller.displayItems.length,
          (index) {
            final item = controller.displayItems[index];
            final group = controller.selectedQuestionGroup.value;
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
                  // Index and Type
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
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
                        QuestionModel.questionTypeText(item.questionType) ?? '',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  // Question
                  ViewQuestionContent(question: item),
                  const SizedBox(height: 8),
                  // Group
                  Text(
                    '${AppHelper.translate('group').toTitleCase()}: ${group?.title ?? AppHelper.translate('unknown')}',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontSize: 13,
                    ),
                  ),
                  if (user?.role == 'admin') ...[
                    const SizedBox(height: 8),
                    // Created By
                    Text(
                      '${AppHelper.translate('created_by').toTitleCase()}: ${teacher?.name ?? AppHelper.translate('unknown')}',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontSize: 13,
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  // Mark
                  Text(
                    '${AppHelper.translate('mark').toTitleCase()}: ${item.mark}',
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
                        onPressed: () => controller.edit(item),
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
      if (ResponsiveBuilder.isMobile(context)) const SafeArea(bottom: true, top: false, child: SizedBox.shrink()),
    ],
  );
}
