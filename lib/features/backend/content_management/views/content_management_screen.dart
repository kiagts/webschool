// content_management_screen.dart
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/features/backend/article/views/article_management_screen.dart';
import 'package:skulhub/features/backend/event/views/event_management_screen.dart';
import 'package:skulhub/features/backend/noticeboard/views/noticeboard_management_screen.dart';
import 'package:skulhub/shared_components/backend/sidebar.dart';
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
  final List<String> _tabKeys = ['event', 'noticeboard', 'article'];
  final RxInt _activeTabIndex = 0.obs;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _tabKeys.length, vsync: this);
    _tabController.addListener(() {
      if (_tabController.indexIsChanging) {
        _activeTabIndex.value = _tabController.index;
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).primaryColor;

    return Scaffold(
      backgroundColor: Colors.transparent, // Transparan agar menyatu dengan background dasar wrapper
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // === HEADER (Title & Subtitle) ===
          Padding(
            padding: const EdgeInsets.only(bottom: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Content Management',
                  style: TextStyle(
                    fontSize: ResponsiveBuilder.isDesktop(context) ? 20 : 18,
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Create, modify, and monitor your institutional public events, articles and announcement boards',
                  style: TextStyle(fontSize: 13, color: Theme.of(context).disabledColor),
                ),
              ],
            ),
          ),

          // === MAIN CARD CONTENT CONTAINER ===
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: isDark ? Colors.white10 : Colors.grey.shade200, width: 1.5),
                boxShadow: [
                  BoxShadow(color: primaryColor.withOpacity(0.02), blurRadius: 10, offset: const Offset(0, 4)),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: ResponsiveBuilder.isMobile(context) ? _buildMobileTabsLayout(primaryColor, isDark) : _buildDesktopTabsLayout(primaryColor, isDark),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --- MOBILE LAYOUT: Top Scrollable Tabs Swiper ---
  Widget _buildMobileTabsLayout(Color primaryColor, bool isDark) {
    return Column(
      children: [
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: isDark ? Colors.white10 : Colors.grey.shade100, width: 1.5)),
          ),
          child: TabBar(
            controller: _tabController,
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            labelColor: primaryColor,
            unselectedLabelColor: Theme.of(context).disabledColor,
            indicatorColor: primaryColor,
            indicatorWeight: 3,
            dividerColor: Colors.transparent,
            labelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
            unselectedLabelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
            padding: const EdgeInsets.symmetric(horizontal: 8),
            tabs: _tabKeys.map((key) {
              return Tab(
                height: 44,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(_getIconForTab(key), size: 16),
                    const SizedBox(width: 8),
                    Text(AppHelper.translate(key).toTitleCase()),
                  ],
                ),
              );
            }).toList(),
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: const [
              EventManagementScreen(),
              NoticeboardManagementScreen(),
              ArticleManagementScreen(),
            ],
          ),
        ),
      ],
    );
  }

  // --- DESKTOP LAYOUT: Futuristic Left Vertical Multi-Panel Menu ---
  Widget _buildDesktopTabsLayout(Color primaryColor, bool isDark) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 220,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
          decoration: BoxDecoration(
            border: Border(right: BorderSide(color: isDark ? Colors.white10 : Colors.grey.shade100, width: 1.5)),
          ),
          child: Obx(
            () => Column(
              children: _tabKeys.asMap().entries.map((entry) {
                final index = entry.key;
                final key = entry.value;
                final isSelected = _activeTabIndex.value == index;

                return Container(
                  margin: const EdgeInsets.only(bottom: 4),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () => _tabController.animateTo(index),
                      borderRadius: BorderRadius.circular(8),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                          color: isSelected ? primaryColor.withOpacity(0.08) : Colors.transparent,
                          borderRadius: BorderRadius.circular(8),
                          border: isSelected ? Border(left: BorderSide(color: primaryColor, width: 3)) : null,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              _getIconForTab(key),
                              size: 18,
                              color: isSelected
                                  ? primaryColor
                                  : isDark
                                  ? Colors.grey.shade400
                                  : const Color(0xFF6B7280),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                AppHelper.translate(key).toTitleCase(),
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                                  color: isSelected
                                      ? primaryColor
                                      : isDark
                                      ? Colors.grey.shade400
                                      : const Color(0xFF6B7280),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ),
        Expanded(
          child: TabBarView(
            physics: const NeverScrollableScrollPhysics(), // Diatur lewat klik panel kiri murni
            controller: _tabController,
            children: const [
              EventManagementScreen(),
              NoticeboardManagementScreen(),
              ArticleManagementScreen(),
            ],
          ),
        ),
      ],
    );
  }

  IconData _getIconForTab(String key) {
    return {
      'event': EvaIcons.calendarOutline,
      'noticeboard': EvaIcons.fileTextOutline,
      'article': EvaIcons.bookOpenOutline,
    }[key]!;
  }
}
