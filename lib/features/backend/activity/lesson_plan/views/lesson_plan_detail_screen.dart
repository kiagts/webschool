import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';

class LessonPlanDetailScreen extends StatefulWidget {
  final Activity activity;
  const LessonPlanDetailScreen({super.key, required this.activity});

  @override
  State<LessonPlanDetailScreen> createState() => _LessonPlanDetailScreenState();
}

class _LessonPlanDetailScreenState extends State<LessonPlanDetailScreen> {
  final ScrollController _scrollController = ScrollController();
  final ValueNotifier<bool> _showTitleInAppBar = ValueNotifier<bool>(false);

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    _showTitleInAppBar.value = _scrollController.offset > 50;
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _showTitleInAppBar.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).cardColor,
      body: CustomScrollView(
        controller: _scrollController,
        slivers: [
          SliverAppBar(
            pinned: true,
            centerTitle: false,
            titleSpacing: 0,
            automaticallyImplyLeading: false,
            title: ValueListenableBuilder<bool>(
              valueListenable: _showTitleInAppBar,
              builder: (context, showTitle, _) {
                return showTitle
                    ? Padding(
                        padding: EdgeInsets.symmetric(horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing),
                        child: Text(
                          widget.activity.title,
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontSize: ResponsiveBuilder.isDesktop(context) ? 20 : 18,
                            fontWeight: FontWeight.w700,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      )
                    : const SizedBox.shrink();
              },
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: kSpacing),
                child: IconButton(
                  onPressed: () => AppRoutes.goBack(context: context),
                  icon: Icon(
                    EvaIcons.close,
                    size: 24,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(
                vertical: kSpacing,
                horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.activity.title,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontSize: ResponsiveBuilder.isDesktop(context) ? 20 : 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: kSpacing),
                  if (widget.activity.lessonPlanOverview != null) ...[
                    Text(
                      'Overview',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontSize: ResponsiveBuilder.isDesktop(context) ? 18 : 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: kSpacing / 2),
                    Text(
                      widget.activity.lessonPlanOverview!,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontSize: ResponsiveBuilder.isDesktop(context) ? 14 : 13,
                      ),
                    ),
                    const SizedBox(height: kSpacing),
                  ],
                  if (widget.activity.lessonPlanObjectives != null) ...[
                    Text(
                      'Objectives',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontSize: ResponsiveBuilder.isDesktop(context) ? 18 : 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: kSpacing / 2),
                    Text(
                      widget.activity.lessonPlanObjectives!,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontSize: ResponsiveBuilder.isDesktop(context) ? 14 : 13,
                      ),
                    ),
                    const SizedBox(height: kSpacing),
                  ],
                  if (widget.activity.lessonPlanMaterials != null) ...[
                    Text(
                      'Materials',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontSize: ResponsiveBuilder.isDesktop(context) ? 18 : 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: kSpacing / 2),
                    Text(
                      widget.activity.lessonPlanMaterials!,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontSize: ResponsiveBuilder.isDesktop(context) ? 14 : 13,
                      ),
                    ),
                    const SizedBox(height: kSpacing),
                  ],
                  if (widget.activity.lessonPlanProcedure != null && widget.activity.lessonPlanProcedure!.isNotEmpty) ...[
                    Text(
                      'Procedure',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontSize: ResponsiveBuilder.isDesktop(context) ? 18 : 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: kSpacing / 2),

                    StaggeredGrid.count(
                      crossAxisCount: 1,
                      mainAxisSpacing: kSpacing,
                      crossAxisSpacing: kSpacing,
                      children: widget.activity.lessonPlanProcedure!.map((step) {
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(EvaIcons.checkmark),
                            SizedBox(width: kSpacing),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    step.title,
                                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                      fontSize: ResponsiveBuilder.isDesktop(context) ? 16 : 14,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  const SizedBox(height: kSpacing / 4),
                                  Text(
                                    step.description,
                                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                      fontSize: ResponsiveBuilder.isDesktop(context) ? 14 : 13,
                                    ),
                                  ),
                                  if (step.duration != null) ...[
                                    const SizedBox(height: kSpacing / 4),
                                    Text(
                                      'Duration: ${step.duration}',
                                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                        fontSize: ResponsiveBuilder.isDesktop(context) ? 14 : 12,
                                        fontStyle: FontStyle.italic,
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: kSpacing),
                                ],
                              ),
                            ),
                          ],
                        );
                      }).toList(),
                    ),
                  ],
                  if (widget.activity.lessonPlanAssessment != null) ...[
                    Text(
                      'Assessment',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontSize: ResponsiveBuilder.isDesktop(context) ? 18 : 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: kSpacing / 2),
                    Text(
                      widget.activity.lessonPlanAssessment!,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontSize: ResponsiveBuilder.isDesktop(context) ? 14 : 13,
                      ),
                    ),
                    const SizedBox(height: kSpacing),
                  ],
                  if (widget.activity.lessonPlanHomework != null) ...[
                    Text(
                      'Homework',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontSize: ResponsiveBuilder.isDesktop(context) ? 18 : 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: kSpacing / 2),
                    Text(
                      widget.activity.lessonPlanHomework!,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontSize: ResponsiveBuilder.isDesktop(context) ? 14 : 13,
                      ),
                    ),
                    const SizedBox(height: kSpacing),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
