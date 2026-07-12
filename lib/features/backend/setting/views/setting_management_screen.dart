// setting_management_screen.dart
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/features/backend/payment_setting/views/payment_gateway_setting_screen.dart';
import 'package:skulhub/features/backend/setting/views/general_setting_screen.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

class SettingManagementScreen extends StatefulWidget {
  const SettingManagementScreen({super.key});

  @override
  State<SettingManagementScreen> createState() => _SettingManagementScreenState();
}

class _SettingManagementScreenState extends State<SettingManagementScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final List<String> _tabKeys = [
    'general_setting',
    'payment_setting',
  ];
  final RxInt _activeTabIndex = 0.obs;

  // Pastel Color Palette Harmony matching PackageListPage
  final Color _primarySoft = const Color(0xFF5B8DEF);
  final Color _tableHeaderBg = const Color(0xFFF1F4F8);

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _tabKeys.length, vsync: this);
    _tabController.addListener(_handleTabChange);
  }

  void _handleTabChange() {
    if (_tabController.indexIsChanging || _tabController.index != _activeTabIndex.value) {
      _activeTabIndex.value = _tabController.index;
    }
  }

  @override
  void dispose() {
    _tabController.removeListener(_handleTabChange);
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent, // Fluid integration with BackendWrapper
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 20),

          // === HEADER ===
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: _buildHeader(),
          ),
          const SizedBox(height: 20),

          // === MAIN CONTENT CARD ===
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey.shade200, width: 1.5),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.015),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: ResponsiveBuilder(
                  mobileBuilder: (context, constraints) => _buildMobileLayout(),
                  desktopBuilder: (context, constraints) => _buildDesktopLayout(),
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Settings Management',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: Colors.black87,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          'Manage general configurations and payment gateways',
          style: TextStyle(fontSize: 12, color: Colors.grey.shade500),
        ),
      ],
    );
  }

  // ==========================================
  // MOBILE LAYOUT (Top Tabs)
  // ==========================================
  Widget _buildMobileLayout() {
    return Column(
      children: [
        // Tab Bar as Card Header
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: _tableHeaderBg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(10.5)),
            border: Border(bottom: BorderSide(color: Colors.grey.shade200)),
          ),
          child: TabBar(
            controller: _tabController,
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            indicatorSize: TabBarIndicatorSize.tab,
            indicatorColor: _primarySoft,
            indicatorWeight: 3,
            dividerColor: Colors.transparent,
            labelColor: _primarySoft,
            unselectedLabelColor: Colors.grey.shade600,
            labelStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13),
            tabs: _tabKeys.map((key) {
              final icon = {
                'general_setting': EvaIcons.settingsOutline,
                'payment_setting': EvaIcons.creditCardOutline,
              }[key]!;
              return Tab(
                height: 45,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(icon, size: 16),
                      const SizedBox(width: 8),
                      Text(AppHelper.translate(key).toTitleCase()),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ),

        // Tab Content Views
        Expanded(
          child: ClipRRect(
            borderRadius: const BorderRadius.vertical(bottom: Radius.circular(10.5)),
            child: TabBarView(
              controller: _tabController,
              children: const [
                GeneralSettingScreen(),
                PaymentGatewaySettingScreen(),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ==========================================
  // DESKTOP LAYOUT (Left Sidebar Tabs)
  // ==========================================
  Widget _buildDesktopLayout() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(10.5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Left Sidebar Settings Menu
          Container(
            width: 240,
            color: _tableHeaderBg.withOpacity(0.5),
            padding: const EdgeInsets.all(16),
            child: Obx(
              () => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(left: 8, bottom: 16, top: 4),
                    child: Text(
                      'Preferences',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey.shade500, letterSpacing: 0.5),
                    ),
                  ),
                  ..._tabKeys.asMap().entries.map((entry) {
                    final index = entry.key;
                    final key = entry.value;
                    final label = AppHelper.translate(key).toTitleCase();
                    final icon = {
                      'general_setting': EvaIcons.settingsOutline,
                      'payment_setting': EvaIcons.creditCardOutline,
                    }[key]!;
                    final isSelected = _activeTabIndex.value == index;

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () => _tabController.animateTo(index),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          decoration: BoxDecoration(
                            color: isSelected ? _primarySoft.withOpacity(0.1) : Colors.transparent,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: isSelected ? _primarySoft.withOpacity(0.2) : Colors.transparent,
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                icon,
                                size: 18,
                                color: isSelected ? _primarySoft : Colors.grey.shade500,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  label,
                                  style: TextStyle(
                                    color: isSelected ? _primarySoft : Colors.black87,
                                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                              if (isSelected)
                                Icon(
                                  EvaIcons.arrowIosForward,
                                  size: 16,
                                  color: _primarySoft,
                                ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ),
          ),

          // Divider
          Container(width: 1, color: Colors.grey.shade200),

          // Right Content Area
          Expanded(
            child: TabBarView(
              physics: const NeverScrollableScrollPhysics(), // Nonaktifkan swipe di desktop
              controller: _tabController,
              children: const [
                GeneralSettingScreen(),
                PaymentGatewaySettingScreen(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
