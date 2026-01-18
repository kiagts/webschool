import 'package:contentsize_tabbarview/contentsize_tabbarview.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/features/backend/article/views/article_management_screen.dart';
import 'package:skulhub/features/backend/event/views/event_management_screen.dart';
import 'package:skulhub/features/backend/noticeboard/views/noticeboard_management_screen.dart';
import 'package:skulhub/shared_components/backend/desktop_appbar.dart';
import 'package:skulhub/shared_components/backend/mobile_sliver_appbar.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

class ContentManagementScreen extends StatefulWidget {
  const ContentManagementScreen({super.key});

  @override
  State<ContentManagementScreen> createState() => _ContentManagementScreenState();
}

class _ContentManagementScreenState extends State<ContentManagementScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  ScrollController? _scrollController;

  // Updated Tab Keys to include 'article'
  final List<String> _tabKeys = [
    'event',
    'noticeboard',
    'article',
    //'gallery',
  ];
  final RxInt _activeTabIndex = 0.obs;

  @override
  void initState() {
    super.initState();
    // Updated length to match the new number of tabs
    _tabController = TabController(length: _tabKeys.length, vsync: this);
    _tabController.addListener(_handleTabChange);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _updateScrollController();
  }

  void _updateScrollController() {
    if (ResponsiveBuilder.isMobile(context)) {
      _scrollController ??= ScrollController();
    } else {
      _scrollController?.dispose();
      _scrollController = null;
    }
  }

  void _handleTabChange() {
    if (_tabController.indexIsChanging) {
      _activeTabIndex.value = _tabController.index;
      if (_scrollController != null) {
        _scrollToSelectedTab(_tabController.index);
      }
    }
  }

  @override
  void dispose() {
    _tabController.removeListener(_handleTabChange);
    _tabController.dispose();
    _scrollController?.dispose();
    super.dispose();
  }

  void _scrollToSelectedTab(int index) {
    if (_scrollController == null) return;
    final itemWidth = 140.0;
    final screenWidth = MediaQuery.of(context).size.width;
    final scrollOffset = (index * itemWidth) - (screenWidth / 2) + (itemWidth / 2);
    _scrollController!.animateTo(
      scrollOffset.clamp(0.0, _scrollController!.position.maxScrollExtent),
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeInOut,
    );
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

  Widget mobileBuilder() {
    return CustomScrollView(
      slivers: [
        const MobileSliverAppbar(),
        SliverToBoxAdapter(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.zero,
            controller: _scrollController,
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: kSpacing / 2, vertical: kSpacing / 2),
              decoration: BoxDecoration(
                color: Theme.of(context).canvasColor,
                borderRadius: BorderRadius.circular(kBorderRadius * 2),
              ),
              child: TabBar(
                controller: _tabController,
                isScrollable: true,
                physics: const NeverScrollableScrollPhysics(),
                tabAlignment: TabAlignment.start,
                labelColor: Colors.white,
                splashBorderRadius: BorderRadius.circular(kBorderRadius * 2),
                indicatorSize: TabBarIndicatorSize.tab,
                unselectedLabelColor: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                indicator: BoxDecoration(
                  borderRadius: BorderRadius.circular(kBorderRadius * 2),
                  color: Theme.of(context).colorScheme.primary,
                ),
                dividerColor: Colors.transparent,
                labelStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w600),
                unselectedLabelStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w500),
                padding: const EdgeInsets.all(5),
                tabs: _tabKeys.asMap().entries.map((entry) {
                  final key = entry.value;
                  return Tab(
                    height: 40,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          {
                            'event': EvaIcons.calendarOutline,
                            'noticeboard': EvaIcons.fileTextOutline,
                            'article': EvaIcons.bookOpenOutline, // Added Icon for Article
                            'gallery': EvaIcons.imageOutline,
                          }[key]!,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Text(AppHelper.translate(key).toTitleCase()),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: ContentSizeTabBarView(
            physics: const NeverScrollableScrollPhysics(),
            controller: _tabController,
            children: const [
              EventManagementScreen(),
              NoticeboardManagementScreen(),
              ArticleManagementScreen(), // Added Screen here
              //GalleryScreen(),
            ],
          ),
        ),
      ],
    );
  }

  Widget desktopBuilder() {
    return Column(
      children: [
        const DesktopAppBar(),
        const SizedBox(height: kSpacing),
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(kBorderRadius)),
              color: Theme.of(context).cardColor,
              border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(kBorderRadius)),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 230,
                    padding: const EdgeInsets.all(kSpacing),
                    child: Obx(
                      () => Column(
                        children: _tabKeys.asMap().entries.map((entry) {
                          final index = entry.key;
                          final key = entry.value;
                          final label = AppHelper.translate(key).toTitleCase();
                          final icon = {
                            'event': EvaIcons.calendarOutline,
                            'noticeboard': EvaIcons.fileTextOutline,
                            'article': EvaIcons.bookOpenOutline, // Added Icon for Article
                            'gallery': EvaIcons.imageOutline,
                          }[key]!;
                          final isSelected = _activeTabIndex.value == index;
                          return InkWell(
                            splashColor: Colors.transparent,
                            hoverColor: Colors.transparent,
                            onTap: () {
                              _tabController.animateTo(index);
                            },
                            child: Container(
                              width: double.infinity,
                              margin: const EdgeInsets.symmetric(vertical: 5),
                              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
                              decoration: BoxDecoration(
                                color: isSelected ? Theme.of(context).colorScheme.primary : Theme.of(context).canvasColor,
                                borderRadius: BorderRadius.circular(kBorderRadius),
                                border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.05)),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(
                                    icon,
                                    size: 20,
                                    color: isSelected ? Colors.white : Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                                  ),
                                  const SizedBox(width: 8),
                                  Flexible(
                                    child: Text(
                                      label,
                                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                        color: isSelected ? Colors.white : Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                                        fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                  VerticalDivider(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1), width: 1),
                  Expanded(
                    child: TabBarView(
                      physics: const NeverScrollableScrollPhysics(),
                      controller: _tabController,
                      children: const [
                        EventManagementScreen(),
                        NoticeboardManagementScreen(),
                        ArticleManagementScreen(), // Added Screen here
                        //GalleryScreen(),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
