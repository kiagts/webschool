import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import '../controllers/class_study_program_controller.dart';

class ClassStudyProgram extends StatefulWidget {
  final String classroomId;

  const ClassStudyProgram({super.key, required this.classroomId});

  @override
  State<ClassStudyProgram> createState() => _ClassStudyProgramState();
}

class _ClassStudyProgramState extends State<ClassStudyProgram> {
  late ClassStudyProgramController controller;
  UserModel? get user => Get.find<UserController>().userData.value;

  @override
  void initState() {
    super.initState();
    // Initialize controller with classroomId
    if (Get.isRegistered<ClassStudyProgramController>(tag: 'class_${widget.classroomId}')) {
      controller = Get.find<ClassStudyProgramController>(tag: 'class_${widget.classroomId}');
    } else {
      controller = Get.put(
        ClassStudyProgramController(context: context, classroomId: widget.classroomId),
        tag: 'class_${widget.classroomId}',
      );
    }
  }

  @override
  void dispose() {
    // Defer controller deletion to after the current frame
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (Get.isRegistered<ClassStudyProgramController>(tag: 'class_${widget.classroomId}')) {
        Get.delete<ClassStudyProgramController>(tag: 'class_${widget.classroomId}', force: true);
      }
    });
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ResponsiveBuilder(
      mobileBuilder: (context, constraints) => mobileBuilder(),
      desktopBuilder: (context, constraints) => desktopBuilder(),
    );
  }

  Widget mobileBuilder() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppHelper.translate('study_program').toTitleCase(),
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700, fontSize: 18),
        ),
        const SizedBox(height: 10),
        buildTabsAndFilter(context),
        const SizedBox(height: 10),
        Obx(
          () => controller.isLoading.value
              ? SizedBox(height: 160, child: LoadingAnimationWidget(height: 28))
              : controller.displayItems.isEmpty
              ? SizedBox(
                  height: 100,
                  child: Text(
                    AppHelper.translate('no_study_programs').toSentenceCase(),
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w500),
                  ),
                )
              : listItems(),
        ),
        SafeArea(top: false, child: SizedBox.shrink()),
      ],
    );
  }

  Widget desktopBuilder() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppHelper.translate('study_program').toTitleCase(),
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700, fontSize: 18),
        ),
        const SizedBox(height: 10),
        buildTabsAndFilter(context),
        const SizedBox(height: 10),
        Obx(
          () => controller.isLoading.value
              ? SizedBox(height: 160, child: LoadingAnimationWidget(height: 28))
              : controller.displayItems.isEmpty
              ? SizedBox(
                  height: 100,
                  child: Text(
                    AppHelper.translate('no_study_programs').toSentenceCase(),
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w500),
                  ),
                )
              : listItems(),
        ),
      ],
    );
  }

  Widget searchWidget() => SizedBox(
    height: 38,
    child: TextField(
      controller: controller.searchTextController,
      onChanged: controller.onSearchTextChanged,
      style: AppDecoration.inputTextStyle(context),
      decoration: AppDecoration.customInputDecoration(
        context,
        bgColor: Theme.of(context).canvasColor,
        hintText: AppHelper.translate('search_here').toSentenceCase(),
        borderRadius: 30,
        prefixIcon: Icon(EvaIcons.searchOutline, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
        suffixIcon: IconButton(
          onPressed: () {
            controller.searchTextController.clear();
            controller.searchQuery.value = '';
            controller.refreshData();
          },
          icon: Icon(EvaIcons.refreshOutline, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
        ),
      ),
    ),
  );

  Widget buildTabsAndFilter(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: EdgeInsets.zero,
      child: Obx(
        () => Row(
          children: [
            _buildSortTab('all', AppHelper.translate('all').toSentenceCase()),
            const SizedBox(width: 8),
            ...controller.subjects.map(
              (subject) => Row(
                children: [
                  _buildSortTab(subject.id ?? '', (subject.name ?? '').toSentenceCase()),
                  const SizedBox(width: 8),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSortTab(String value, String label) {
    return Obx(
      () => InkWell(
        splashColor: Colors.transparent,
        hoverColor: Colors.transparent,
        highlightColor: Colors.transparent,
        onTap: () {
          controller.selectedTab.value = value;
          controller.filterList();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: controller.selectedTab.value == value ? Theme.of(context).primaryColor.withOpacity(0.1) : Colors.transparent,
            border: Border.all(
              color: controller.selectedTab.value == value ? Theme.of(context).primaryColor : Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
            ),
            borderRadius: BorderRadius.circular(kBorderRadius),
          ),
          child: Text(
            label,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontSize: 13,
              color: controller.selectedTab.value == value ? Theme.of(context).primaryColor : Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
            ),
          ),
        ),
      ),
    );
  }

  Widget listItems() => Column(
    children: [
      StaggeredGrid.count(
        crossAxisCount: ResponsiveBuilder.isMobile(context)
            ? 2
            : ResponsiveBuilder.isTablet(context)
            ? 2
            : 3,
        mainAxisSpacing: kSpacing,
        crossAxisSpacing: kSpacing,
        children: List.generate(
          controller.displayItems.length,
          (index) {
            final program = controller.displayItems[index];
            final user = controller.authors.firstWhereOrNull((u) => u.id == program.userId);
            final subject = controller.subjects.firstWhereOrNull((s) => s.id == program.subjectId);
            return InkWell(
              splashColor: Colors.transparent,
              hoverColor: Colors.transparent,
              onTap: () {
                context.push('${AppUrl.classroom}/${widget.classroomId}/study-program/${program.id}');

                //   AppRoutes.pushGlobalScreen(
                //   child: StudyProgramDetailScreen(studyProgramId: program.id, classroomId: widget.classroomId),
                // );
              },
              child: ClipRRect(
                borderRadius: BorderRadius.circular(kBorderRadius),
                child: Stack(
                  clipBehavior: Clip.hardEdge,
                  alignment: Alignment.bottomCenter,
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        color: Theme.of(context).cardColor,
                        borderRadius: BorderRadius.circular(kBorderRadius),
                        border: Border.all(
                          color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
                        ),
                      ),
                      padding: const EdgeInsets.all(kSpacing),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (program.image != null && program.image!.isNotEmpty) ...[
                            Padding(
                              padding: const EdgeInsets.only(bottom: kSpacing),
                              child: AspectRatio(
                                aspectRatio: 3 / 2,
                                child: ClipRRect(
                                  borderRadius: BorderRadiusGeometry.vertical(top: Radius.circular(kBorderRadius - (kSpacing / 2))),
                                  child: ImageWidget(imageUrl: program.image!, height: 100),
                                ),
                              ),
                            ),
                          ] else ...[
                            Padding(
                              padding: const EdgeInsets.only(bottom: kSpacing),
                              child: AspectRatio(
                                aspectRatio: 3 / 2,
                                child: ClipRRect(
                                  borderRadius: BorderRadiusGeometry.vertical(top: Radius.circular(kBorderRadius - (kSpacing / 2))),
                                  child: Image.asset('assets/images/raster/course_bg.webp', fit: BoxFit.cover),
                                ),
                              ),
                            ),
                          ],
                          Text(
                            program.name,
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: ResponsiveBuilder.isDesktop(context) ? 14 : 13, fontWeight: FontWeight.w600),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            program.academicYear,
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                            ),
                          ),
                          const SizedBox(height: 4),
                          if (subject != null)
                            Text(
                              subject.name ?? '',
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                              ),
                              overflow: TextOverflow.ellipsis,
                              maxLines: 1,
                            ),
                          const SizedBox(height: 4),
                          if (user != null)
                            Row(
                              children: [
                                ImageWidget(
                                  imageUrl: user.image,
                                  width: 35,
                                  height: 35,
                                  borderRadius: 40,
                                  bgColor: AppHelper.getBgImageColor(user.id),
                                  initial: AppHelper.getInitials(user.name),
                                ),
                                SizedBox(width: 5),
                                Flexible(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        user.name ?? '',
                                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                          fontSize: 12,
                                          color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                                          fontWeight: FontWeight.w600,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      Container(
                                        margin: EdgeInsets.only(top: 2),
                                        padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: AppHelper.getBgImageColor(user.id),
                                          borderRadius: BorderRadius.circular(30),
                                        ),
                                        child: Text(
                                          user.role ?? '',
                                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 10, color: Colors.white),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                    if (user?.role != 'student')
                      Obx(() {
                        final progress = controller.studyProgramProgress[program.id] ?? 0.0;
                        final percentText = '${(progress * 100).toInt()}% ${AppHelper.translate('completed').toLowerCase()}';

                        return Column(
                          children: [
                            LinearProgressIndicator(
                              value: progress,
                              backgroundColor: Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
                              valueColor: AlwaysStoppedAnimation<Color>(Theme.of(context).colorScheme.primary),
                              minHeight: 4,
                              borderRadius: BorderRadius.circular(3),
                            ),
                            // const SizedBox(height: 4),
                            // Row(
                            //   mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            //   children: [
                            //     Text(
                            //       percentText,
                            //       style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            //         fontSize: 10,
                            //         color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                            //       ),
                            //     ),
                            //     if (controller.isLoadingProgress.value)
                            //       const SizedBox(
                            //         width: 12,
                            //         height: 12,
                            //         child: CircularProgressIndicator(strokeWidth: 1.5),
                            //       ),
                            //   ],
                            // ),
                          ],
                        );
                      }),
                  ],
                ),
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
            onTap: () => controller.loadMore(),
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
