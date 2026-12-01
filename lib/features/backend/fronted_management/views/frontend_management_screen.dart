// frontend_management_screen.dart
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/features/backend/fronted_management/views/about_setting_screen.dart';
import 'package:skulhub/features/backend/fronted_management/views/contact_setting_screen.dart';
import 'package:skulhub/features/backend/fronted_management/views/feature_setting_screen.dart';
import 'package:skulhub/features/backend/fronted_management/views/home_setting_screen.dart';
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
  final List<String> _tabKeys = [
    'home_page',
    'feature_page',
    'about_page',
    'contact_page',
  ];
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
      backgroundColor: Colors.transparent, // Menyatu dengan BackendWrapper
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // === GLOBAL HEADER TITLE ===
          Padding(
            padding: const EdgeInsets.only(bottom: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppHelper.translate("frontend_management"),
                  style: TextStyle(
                    fontSize: ResponsiveBuilder.isDesktop(context) ? 20 : 18,
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  AppHelper.translate("manage_customize_public_pages"),
                  style: TextStyle(fontSize: 13, color: Theme.of(context).disabledColor),
                ),
              ],
            ),
          ),

          // === MAIN CONTENT CARD ===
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
                child: ResponsiveBuilder.isMobile(context) ? _buildMobileLayout(primaryColor, isDark) : _buildDesktopLayout(primaryColor, isDark),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --- MOBILE LAYOUT: Top Scrollable Tabs ---
  Widget _buildMobileLayout(Color primaryColor, bool isDark) {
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
              HomeSettingScreen(),
              FeatureSettingScreen(),
              AboutSettingScreen(),
              ContactSettingScreen(),
            ],
          ),
        ),
      ],
    );
  }

  // --- DESKTOP LAYOUT: Left Vertical Menu ---
  Widget _buildDesktopLayout(Color primaryColor, bool isDark) {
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
                              color: isSelected ? primaryColor : (isDark ? Colors.grey.shade400 : const Color(0xFF6B7280)),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                AppHelper.translate(key).toTitleCase(),
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                                  color: isSelected ? primaryColor : (isDark ? Colors.grey.shade400 : const Color(0xFF6B7280)),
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
            physics: const NeverScrollableScrollPhysics(),
            controller: _tabController,
            children: const [
              HomeSettingScreen(),
              FeatureSettingScreen(),
              AboutSettingScreen(),
              ContactSettingScreen(),
            ],
          ),
        ),
      ],
    );
  }

  IconData _getIconForTab(String key) {
    return {
      'home_page': EvaIcons.homeOutline,
      'feature_page': EvaIcons.starOutline,
      'about_page': EvaIcons.infoOutline,
      'contact_page': EvaIcons.phoneOutline,
    }[key]!;
  }
}
