import 'package:contentsize_tabbarview/contentsize_tabbarview.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:file_saver/file_saver.dart';
import 'package:flutter/material.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:get/get.dart';
import 'package:photo_viewer/photo_viewer.dart';
import 'package:readmore/readmore.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/shared_components/backend/widget/custom_aligned_expansion_tile.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../../../models/curriculum_entity.dart';
import '../controllers/study_program_detail_controller.dart';

class StudyProgramDetailScreen extends StatefulWidget {
  final String studyProgramId;
  final String classroomId;

  const StudyProgramDetailScreen({super.key, required this.studyProgramId, required this.classroomId});

  @override
  State<StudyProgramDetailScreen> createState() => _StudyProgramDetailScreenState();
}

class _StudyProgramDetailScreenState extends State<StudyProgramDetailScreen> with TickerProviderStateMixin {
  StudyProgramDetailController get controller => Get.put(
    StudyProgramDetailController(studyProgramId: widget.studyProgramId, classroomId: widget.classroomId),
    tag: widget.studyProgramId,
  );

  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: controller.roots.where((node) => node.type == CurriculumEntityType.module).length, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Get.delete<StudyProgramDetailController>(tag: widget.studyProgramId);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ResponsiveBuilder.isDesktop(context) ? null : Theme.of(context).cardColor,
      body: ResponsiveBuilder(
        mobileBuilder: (context, constraints) => mobileBuilder(),
        desktopBuilder: (context, constraints) => desktopBuilder(),
      ),
    );
  }

  Widget mobileBuilder() => Container();

  Widget desktopBuilder() => Obx(
    () {
      if (_tabController.length != controller.roots.where((node) => node.type == CurriculumEntityType.module).length) {
        _tabController.dispose();
        _tabController = TabController(
          length: controller.roots.where((node) => node.type == CurriculumEntityType.module).length,
          vsync: this,
        );
      }
      return Container(
        height: double.infinity,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.vertical(top: Radius.circular(kBorderRadius)),
          color: Theme.of(context).cardColor,
          border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
        ),
        child: controller.firstLoading.value
            ? LoadingAnimationWidget()
            : SingleChildScrollView(
                padding: EdgeInsets.all(kSpacing * 2),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    breadCrumbs(),
                    SizedBox(height: kSpacing),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 5,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              title(),
                              briefDescription(),
                              Padding(
                                padding: EdgeInsets.only(top: kSpacing * 2),
                                child: objective(),
                              ),
                              Padding(
                                padding: EdgeInsets.only(top: kSpacing * 3),
                                child: curriculum(),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(width: 50),
                        Flexible(
                          flex: 2,
                          child: _buildOverview(),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
      );
    },
  );

  Widget breadCrumbs() => DynamicButton(
    onTap: () => Navigator.of(context).pop(),
    builder: (isHovered) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 5,
        children: [
          Icon(Icons.arrow_back, color: Colors.white),
          Text(
            AppHelper.translate('go_back').toSentenceCase(),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 12, fontWeight: FontWeight.w500, color: Colors.white),
          ),
        ],
      );
    },
    backgroundColor: Theme.of(context).colorScheme.primary,
    hoverColor: Theme.of(context).colorScheme.primary.withOpacity(0.8),
  );

  Widget title() => Text(
    controller.studyProgram.value?.name ?? '',
    style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600, fontSize: ResponsiveBuilder.isDesktop(context) ? 20 : 16),
  );

  Widget briefDescription() => ReadMoreText(
    controller.studyProgram.value?.briefDescription ?? '',
    trimMode: TrimMode.Line,
    trimLines: 2,
    trimCollapsedText: 'Show more',
    trimExpandedText: 'Show less',
    style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w400, fontSize: 13, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8)),
    moreStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600, fontSize: 13),
    lessStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600, fontSize: 13),
  );

  Widget objective() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: kSpacing,
    children: [
      Text(
        AppHelper.translate('what_you_will_learn').toTitleCase(),
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600, fontSize: ResponsiveBuilder.isDesktop(context) ? 18 : 14),
      ),
      StaggeredGrid.count(
        crossAxisCount: ResponsiveBuilder.isDesktop(context) ? 2 : 1,
        crossAxisSpacing: kSpacing,
        mainAxisSpacing: kSpacing,
        children: (controller.studyProgram.value?.objectives ?? []).map((objective) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: [
              Icon(EvaIcons.checkmark, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8), size: 18),
              Expanded(
                child: Text(
                  objective,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w400, fontSize: 13, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8)),
                ),
              ),
            ],
          );
        }).toList(),
      ),
    ],
  );

  Widget curriculum() => Obx(
    () {
      final modules = controller.roots.where((node) => node.type == CurriculumEntityType.module).toList();
      if (modules.isEmpty) {
        return Text(
          'No modules available',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 14, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: kSpacing,
        children: [
          Text(
            AppHelper.translate('curriculums').toTitleCase(),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600, fontSize: ResponsiveBuilder.isDesktop(context) ? 18 : 14),
          ),
          Container(
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.04),
              borderRadius: BorderRadius.circular(5),
            ),
            child: TabBar(
              controller: _tabController,
              isScrollable: true,
              physics: NeverScrollableScrollPhysics(),
              tabAlignment: TabAlignment.start,
              labelColor: Colors.white,
              splashBorderRadius: BorderRadius.circular(5),
              indicatorSize: TabBarIndicatorSize.tab,
              unselectedLabelColor: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
              indicator: BoxDecoration(
                borderRadius: BorderRadius.circular(5),
                color: Theme.of(context).colorScheme.primary,
              ),
              indicatorPadding: EdgeInsets.zero,
              dividerColor: Colors.transparent,
              labelStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w500),
              unselectedLabelStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w500),
              padding: EdgeInsets.zero,

              tabs: modules
                  .map(
                    (module) => Tab(
                      height: 40,
                      text: module.title,
                    ),
                  )
                  .toList(),
            ),
          ),
          ContentSizeTabBarView(
            physics: NeverScrollableScrollPhysics(),
            controller: _tabController,
            children: modules.map((module) => _buildModuleContent(module)).toList(),
          ),
        ],
      );
    },
  );

  Widget _buildModuleContent(CurriculumEntity module) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (module.briefDescription != null && module.briefDescription!.isNotEmpty)
            Padding(
              padding: EdgeInsets.symmetric(vertical: kSpacing),
              child: Text(
                module.briefDescription!,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontSize: 12,
                  color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                ),
              ),
            ),
          ...module.children.map((child) {
            if (child.type == CurriculumEntityType.learningUnit && child.children.isNotEmpty) {
              return CustomAlignedExpansionTile(
                leading: Icon(
                  EvaIcons.checkmarkSquare,
                  size: 18,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
                title: Column(
                  spacing: 8,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      child.title,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 15, fontWeight: FontWeight.w600),
                    ),
                    if (child.briefDescription != null && child.briefDescription!.isNotEmpty)
                      Text(
                        child.briefDescription!,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          fontSize: 12,
                          color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                        ),
                      ),
                  ],
                ),
                children: child.children.map((activity) => _buildNodeTile(context, activity)).toList(),
              );
            } else {
              return _buildNodeTile(context, child);
            }
          }).toList(),
        ],
      ),
    );
  }

  Widget _buildOverview() {
    return Obx(() {
      final studyProgram = controller.studyProgram.value;
      final moduleCount = controller.roots.where((node) => node.type == CurriculumEntityType.module).length;
      final unitCount = controller.roots.expand((node) => node.children).where((node) => node.type == CurriculumEntityType.learningUnit).length;
      final activityCount = controller.roots.expand((node) => node.children).expand((node) => node.children).where((node) => node.type == CurriculumEntityType.activity).length;

      return Container(
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
          borderRadius: BorderRadius.circular(5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: kSpacing,
          children: [
            AspectRatio(
              aspectRatio: 3 / 2,
              child: ClipRRect(
                borderRadius: BorderRadius.vertical(top: Radius.circular(5)),
                child: PhotoViewerImage(
                  placeholder: (p0, p1) {
                    return LoadingAnimationWidget();
                  },
                  imageUrl: (studyProgram?.image ?? '') != '' ? studyProgram!.image! : 'assets/images/raster/course_bg.webp',
                  fit: BoxFit.cover,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: kSpacing),
              child: _buildAuthor(),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: kSpacing),
              child: Row(
                spacing: 8,
                children: [
                  Icon(EvaIcons.globe, size: 18, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7)),
                  Text(
                    controller.subject.value?.name ?? 'Unknown Subject',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7)),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: kSpacing),
              child: Row(
                spacing: 8,
                children: [
                  Icon(EvaIcons.bookOpenOutline, size: 18, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7)),
                  Text(
                    'Modules ($moduleCount)',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w400, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7)),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: kSpacing),
              child: Row(
                spacing: 8,
                children: [
                  Icon(EvaIcons.cubeOutline, size: 18, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7)),
                  Text(
                    'Learning Units ($unitCount)',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w400, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7)),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: kSpacing),
              child: Row(
                spacing: 8,
                children: [
                  Icon(EvaIcons.activityOutline, size: 18, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7)),
                  Text(
                    'Activities ($activityCount)',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w400, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7)),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: kSpacing),
              child: DynamicButton(
                onTap: () async {
                  await FileSaver.instance.saveFile(
                    name: "syllabus_${controller.studyProgram.value?.name}",
                    link: LinkDetails(link: controller.studyProgram.value?.syllabusUrl ?? ''),
                    fileExtension: "pdf",
                    includeExtension: false,
                    mimeType: MimeType.pdf,
                  );
                },
                builder: (isHovered) {
                  return Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    spacing: 8,
                    children: [
                      Icon(EvaIcons.fileTextOutline, size: 18, color: Colors.white),
                      Text(
                        AppHelper.translate('download_syllabus').toTitleCase(),
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w500, color: Colors.white),
                      ),
                    ],
                  );
                },
                backgroundColor: Theme.of(context).colorScheme.primary,
                hoverColor: Theme.of(context).colorScheme.primary.withOpacity(0.7),
              ),
            ),
            SizedBox(),
          ],
        ),
      );
    });
  }

  Widget _buildNodeTile(BuildContext context, CurriculumEntity node) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _getNodeIcon(node),
          const SizedBox(width: 8.0),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  node.title,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Row(
                  children: [
                    Text(
                      AppHelper.translate(Activity.activityTypeString(node.data.type) ?? 'task').toTitleCase(),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontSize: 11,
                        fontWeight: FontWeight.w400,
                        color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
                if (node.briefDescription != null && node.briefDescription!.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    node.briefDescription!,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontSize: 12,
                      color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _getNodeIcon(CurriculumEntity node) {
    return _getActivityIcon(Activity.activityTypeString(node.data.type) ?? 'task');
  }

  Widget _getActivityIcon(String category) {
    String icon;
    switch (category) {
      case 'lessonPlan':
        icon = 'assets/images/vector/lesson_plan_icon.svg';
        break;
      case 'textLesson':
        icon = 'assets/images/vector/summary_note_icon.svg';
        break;
      case 'readingMaterial':
        icon = 'assets/images/vector/reading_activity_icon.svg';
        break;
      case 'youtubeVideo':
        icon = 'assets/images/vector/youtube_icon.svg';
        break;
      case 'quiz':
        icon = 'assets/images/vector/quiz_maker_icon.svg';
        break;
      case 'task':
        icon = 'assets/images/vector/task.svg';
        break;
      case 'slideDeck':
        icon = 'assets/images/vector/slide_deck_icon.svg';
        break;
      case 'assignmentGrader':
        icon = 'assets/images/vector/grading_icon.svg';
        break;
      case 'whiteboard':
        icon = 'assets/images/vector/whiteboard.svg';
        break;
      default:
        icon = 'assets/images/vector/note_icon.svg';
        break;
    }
    return SvgPicture.asset(
      icon,
      semanticsLabel: category,
      height: 20,
      color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8),
    );
  }

  Widget _buildAuthor() => Row(
    children: [
      ImageWidget(
        imageUrl: controller.author.value?.image,
        width: 40,
        height: 40,
        borderRadius: 40,
        bgColor: AppHelper.getBgImageColor(controller.author.value?.id),
        initial: AppHelper.getInitials(controller.author.value?.name),
      ),
      SizedBox(width: 5),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              controller.author.value?.name ?? '',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontSize: 13,
                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                fontWeight: FontWeight.w600,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Container(
              margin: EdgeInsets.only(top: 2),
              padding: EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              decoration: BoxDecoration(
                color: AppHelper.getBgImageColor(controller.author.value?.id),
                borderRadius: BorderRadius.circular(30),
              ),
              child: Text(
                controller.author.value?.role ?? '',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 10, color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    ],
  );
}
