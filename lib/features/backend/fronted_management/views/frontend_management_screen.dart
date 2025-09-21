import 'package:contentsize_tabbarview/contentsize_tabbarview.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/shared_components/backend/desktop_appbar.dart';
import 'package:skulhub/shared_components/backend/mobile_sliver_appbar.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

class FrontendManagementScreen extends StatefulWidget {
  const FrontendManagementScreen({super.key});

  @override
  State<FrontendManagementScreen> createState() => _FrontendManagementScreenState();
}

class _FrontendManagementScreenState extends State<FrontendManagementScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  ScrollController? _scrollController;
  final List<String> _tabKeys = [
    'home_page',
    'feature_page',
    'about_page',
    'contact_page',
  ];
  final RxInt _activeTabIndex = 0.obs; // GetX reactive variable for active tab

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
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
      _activeTabIndex.value = _tabController.index; // Update reactive variable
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
      duration: Duration(milliseconds: 250),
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
        MobileSliverAppbar(),
        SliverToBoxAdapter(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.zero,
            controller: _scrollController,
            child: Container(
              margin: EdgeInsets.symmetric(horizontal: kSpacing / 2, vertical: kSpacing / 2),
              decoration: BoxDecoration(
                color: Theme.of(context).canvasColor,
                borderRadius: BorderRadius.circular(kBorderRadius),
              ),
              child: TabBar(
                controller: _tabController,
                isScrollable: true,
                physics: NeverScrollableScrollPhysics(),
                tabAlignment: TabAlignment.start,
                labelColor: Colors.white,
                splashBorderRadius: BorderRadius.circular(kBorderRadius),
                indicatorSize: TabBarIndicatorSize.tab,
                unselectedLabelColor: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                indicator: BoxDecoration(
                  borderRadius: BorderRadius.circular(kBorderRadius),
                  color: Theme.of(context).colorScheme.primary,
                ),
                dividerColor: Colors.transparent,
                labelStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w600),
                unselectedLabelStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w500),
                padding: EdgeInsets.zero,
                tabs: _tabKeys.asMap().entries.map((entry) {
                  final key = entry.value;
                  return Tab(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          {
                            'home_page': EvaIcons.homeOutline,
                            'feature_page': EvaIcons.starOutline,
                            'about_page': EvaIcons.infoOutline,
                            'contact_page': EvaIcons.phoneOutline,
                          }[key]!,
                          size: 18,
                        ),
                        SizedBox(width: 8),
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
            physics: NeverScrollableScrollPhysics(),
            controller: _tabController,
            children: [
              HomePageScreen(),
              FeaturePageScreen(),
              AboutPageScreen(),
              ContactPageScreen(),
            ],
          ),
        ),
      ],
    );
  }

  Widget desktopBuilder() {
    return Column(
      children: [
        DesktopAppBar(),
        SizedBox(height: kSpacing),
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.vertical(top: Radius.circular(kBorderRadius)),
              color: Theme.of(context).cardColor,
              border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.vertical(top: Radius.circular(kBorderRadius)),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 230,
                    padding: EdgeInsets.all(kSpacing),
                    child: Obx(
                      () => Column(
                        children: _tabKeys.asMap().entries.map((entry) {
                          final index = entry.key;
                          final key = entry.value;
                          final label = AppHelper.translate(key).toTitleCase();
                          final icon = {
                            'home_page': EvaIcons.homeOutline,
                            'feature_page': EvaIcons.starOutline,
                            'about_page': EvaIcons.infoOutline,
                            'contact_page': EvaIcons.phoneOutline,
                          }[key]!;
                          final isSelected = _activeTabIndex.value == index;
                          return InkWell(
                            splashColor: Colors.transparent,
                            hoverColor: Colors.transparent,
                            onTap: () {
                              _tabController.animateTo(index); // Updates _activeTabIndex via listener
                            },
                            child: Container(
                              width: double.infinity,
                              margin: EdgeInsets.symmetric(vertical: 5),
                              padding: EdgeInsets.symmetric(horizontal: 15, vertical: 12),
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
                                  SizedBox(width: 8),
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
                      physics: NeverScrollableScrollPhysics(),
                      controller: _tabController,
                      children: [
                        HomePageScreen(),
                        FeaturePageScreen(),
                        AboutPageScreen(),
                        ContactPageScreen(),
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

class HomePageScreen extends StatelessWidget {
  const HomePageScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(
        AppHelper.translate('home_page').toTitleCase(),
        style: Theme.of(context).textTheme.headlineSmall?.copyWith(
          fontWeight: FontWeight.w600,
          color: Theme.of(context).colorScheme.onSurface,
        ),
      ),
    );
  }
}

class FeaturePageScreen extends StatelessWidget {
  const FeaturePageScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(
        AppHelper.translate('feature_page').toTitleCase(),
        style: Theme.of(context).textTheme.headlineSmall?.copyWith(
          fontWeight: FontWeight.w600,
          color: Theme.of(context).colorScheme.onSurface,
        ),
      ),
    );
  }
}

class AboutPageScreen extends StatelessWidget {
  const AboutPageScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(
        AppHelper.translate('about_page').toTitleCase(),
        style: Theme.of(context).textTheme.headlineSmall?.copyWith(
          fontWeight: FontWeight.w600,
          color: Theme.of(context).colorScheme.onSurface,
        ),
      ),
    );
  }
}

class ContactPageScreen extends StatelessWidget {
  const ContactPageScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(
        AppHelper.translate('contact_page').toTitleCase(),
        style: Theme.of(context).textTheme.headlineSmall?.copyWith(
          fontWeight: FontWeight.w600,
          color: Theme.of(context).colorScheme.onSurface,
        ),
      ),
    );
  }
}
