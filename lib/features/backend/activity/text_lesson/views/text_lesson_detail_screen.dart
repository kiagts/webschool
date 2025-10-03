import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/shared_components/backend/widget/custom_content_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';

class TextLessonDetailScreen extends StatefulWidget {
  final Activity activity;
  const TextLessonDetailScreen({super.key, required this.activity});

  @override
  State<TextLessonDetailScreen> createState() => _TextLessonDetailScreenState();
}

class _TextLessonDetailScreenState extends State<TextLessonDetailScreen> {
  final ScrollController _scrollController = ScrollController();
  final ValueNotifier<bool> _showTitleInAppBar = ValueNotifier<bool>(false);

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    // Adjust the threshold as needed (e.g., when title is out of view)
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
                  for (var i = 0; i < (widget.activity.lessonTextContent ?? []).length; i++)
                    CustomContentWidget(
                      data: (widget.activity.lessonTextContent ?? [])[i],
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
