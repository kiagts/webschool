import 'dart:async';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import '../controllers/study_program_list_controller.dart';
import 'study_program_form_screen.dart';
import 'study_program_curriculum_screen.dart';

class StudyProgramListScreen extends StatefulWidget {
  const StudyProgramListScreen({super.key});

  @override
  State<StudyProgramListScreen> createState() => _StudyProgramListScreenState();
}

class _StudyProgramListScreenState extends State<StudyProgramListScreen> with AutomaticKeepAliveClientMixin {
  late StudyProgramListController controller;
  UserModel? get user => Get.find<UserController>().userData.value;
  late TextEditingController _searchTextController;
  Timer? _debounceTimer;

  @override
  bool get wantKeepAlive => true; // Keep the state alive across tab switches

  @override
  void initState() {
    super.initState();
    // Initialize controller
    if (Get.isRegistered<StudyProgramListController>(tag: 'list')) {
      controller = Get.find<StudyProgramListController>(tag: 'list');
    } else {
      controller = Get.put(StudyProgramListController(context: context), tag: 'list');
    }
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
    // Defer controller deletion to after the current frame
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (Get.isRegistered<StudyProgramListController>(tag: 'list')) {
        Get.delete<StudyProgramListController>(tag: 'list', force: true);
      }
    });
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context); // Required for AutomaticKeepAliveClientMixin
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
              : controller.displayItems.isEmpty
              ? SizedBox(
                  height: 250,
                  child: Center(
                    child: Text(
                      AppHelper.translate('no_study_programs').toSentenceCase(),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 15, fontWeight: FontWeight.w600),
                    ),
                  ),
                )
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
                : controller.displayItems.isEmpty
                ? Center(
                    child: Text(
                      AppHelper.translate('no_study_programs').toSentenceCase(),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 15, fontWeight: FontWeight.w600),
                    ),
                  )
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
      spacing: kSpacing,
      children: [
        DynamicButton(
          onTap: () async {
            final result = await AppRoutes.pushGlobalScreen(
              child: const StudyProgramFormScreen(),
            );
            if (result != null) await controller.refreshData();
          },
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
            final program = controller.displayItems[index];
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
                  // Index and Name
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
                      Expanded(
                        child: Text(
                          program.name,
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                          ),
                          textAlign: TextAlign.right,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  // Academic Year
                  Text(
                    '${AppHelper.translate('academic_year').toTitleCase()}: ${program.academicYear}',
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
                        onPressed: () async {
                          final result = await AppRoutes.pushGlobalScreen(
                            child: StudyProgramFormScreen(studyProgramId: program.id),
                          );
                          if (result != null) await controller.refreshData();
                        },
                        icon: const Icon(Icons.edit),
                        iconSize: 20,
                        tooltip: AppHelper.translate('edit').toTitleCase(),
                      ),
                      IconButton(
                        onPressed: () => AppRoutes.pushGlobalScreen(
                          child: StudyProgramCurriculumScreen(studyProgramId: program.id),
                        ),
                        icon: const Icon(Icons.book),
                        iconSize: 20,
                        tooltip: AppHelper.translate('manage_curriculum').toTitleCase(),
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
