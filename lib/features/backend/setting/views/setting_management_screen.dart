// setting_management_screen.dart
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';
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
  final List<String> _tabKeys = ['general_setting', 'payment_setting'];
  final RxInt _activeTabIndex = 0.obs;

  // One accent colour per tab — drives the card highlight on mobile and
  // the icon / dot indicator on desktop.
  static const List<Color> _tabAccents = [
    Color(0xFF5B8DEF), // Soft blue  — General
    Color(0xFF8B5CF6), // Soft purple — Payment
  ];

  static const List<IconData> _tabIcons = [
    EvaIcons.settingsOutline,
    EvaIcons.creditCardOutline,
  ];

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
    final theme = Theme.of(context);
    final bool isMobile = !ResponsiveBuilder.isDesktop(context);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Container(
        decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor,
          borderRadius: isMobile ? BorderRadius.zero : const BorderRadius.vertical(top: Radius.circular(24)),
          border: isMobile ? null : Border.all(color: theme.dividerColor.withOpacity(0.06)),
          boxShadow: isMobile
              ? []
              : [
                  BoxShadow(
                    color: theme.shadowColor.withOpacity(0.02),
                    blurRadius: 15,
                    offset: const Offset(0, -2),
                  ),
                ],
        ),
        child: ClipRRect(
          borderRadius: isMobile ? BorderRadius.zero : const BorderRadius.vertical(top: Radius.circular(24)),
          child: Container(
            color: theme.cardColor,
            child: ResponsiveBuilder(
              mobileBuilder: (ctx, _) => _buildMobileLayout(theme),
              desktopBuilder: (ctx, _) => _buildDesktopLayout(theme),
            ),
          ),
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // MOBILE — card-style pill tab selector
  // ═══════════════════════════════════════════════════════════════════════════
  Widget _buildMobileLayout(ThemeData theme) {
    return Column(
      children: [
        // ── Tab selector header ──────────────────────────────────────────────
        Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
          decoration: BoxDecoration(
            color: theme.cardColor,
            boxShadow: [
              BoxShadow(
                color: theme.shadowColor.withOpacity(0.04),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Obx(
            () => Row(
              children: _tabKeys.asMap().entries.map((entry) {
                final index = entry.key;
                final key = entry.value;
                final isSelected = _activeTabIndex.value == index;
                final accentColor = _tabAccents[index];
                final icon = _tabIcons[index];
                final label = AppHelper.translate(key).toTitleCase();

                return Expanded(
                  child: GestureDetector(
                    onTap: () => _tabController.animateTo(index),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeInOut,
                      margin: EdgeInsets.only(
                        right: index < _tabKeys.length - 1 ? 8 : 0,
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                      decoration: BoxDecoration(
                        color: isSelected ? accentColor.withOpacity(0.08) : theme.scaffoldBackgroundColor.withOpacity(0.55),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isSelected ? accentColor.withOpacity(0.22) : theme.dividerColor.withOpacity(0.1),
                          width: 1.2,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            icon,
                            size: 14,
                            color: isSelected ? accentColor : theme.disabledColor,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                                color: isSelected ? accentColor : theme.disabledColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ),

        // ── Tab content ──────────────────────────────────────────────────────
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: const [
              GeneralSettingScreen(),
              PaymentGatewaySettingScreen(),
            ],
          ),
        ),
      ],
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // DESKTOP — left sidebar with icon badges and dot indicator
  // ═══════════════════════════════════════════════════════════════════════════
  Widget _buildDesktopLayout(ThemeData theme) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ── Sidebar ──────────────────────────────────────────────────────────
        Container(
          width: 210,
          decoration: BoxDecoration(
            color: theme.scaffoldBackgroundColor.withOpacity(0.35),
            border: Border(
              right: BorderSide(color: theme.dividerColor.withOpacity(0.08)),
            ),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 20),
          child: Obx(
            () => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Section label
                Padding(
                  padding: const EdgeInsets.only(left: 6, bottom: 10),
                  child: Text(
                    AppHelper.translate("preferences_caps"),
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.bold,
                      color: theme.disabledColor.withOpacity(0.6),
                      letterSpacing: 1.2,
                    ),
                  ),
                ),

                // Nav items
                ..._tabKeys.asMap().entries.map((entry) {
                  final index = entry.key;
                  final key = entry.value;
                  final label = AppHelper.translate(key).toTitleCase();
                  final icon = _tabIcons[index];
                  final isSelected = _activeTabIndex.value == index;
                  final accentColor = _tabAccents[index];

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () => _tabController.animateTo(index),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                        decoration: BoxDecoration(
                          color: isSelected ? accentColor.withOpacity(0.07) : Colors.transparent,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isSelected ? accentColor.withOpacity(0.12) : Colors.transparent,
                          ),
                        ),
                        child: Row(
                          children: [
                            // Icon badge
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: isSelected ? accentColor.withOpacity(0.12) : theme.scaffoldBackgroundColor.withOpacity(0.5),
                                borderRadius: BorderRadius.circular(7),
                              ),
                              child: Icon(
                                icon,
                                size: 14,
                                color: isSelected ? accentColor : theme.disabledColor,
                              ),
                            ),
                            const SizedBox(width: 10),

                            // Label
                            Expanded(
                              child: Text(
                                label,
                                style: TextStyle(
                                  color: isSelected ? accentColor : theme.colorScheme.onSurface.withOpacity(0.6),
                                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                                  fontSize: 12,
                                ),
                              ),
                            ),

                            // Active dot indicator
                            AnimatedOpacity(
                              duration: const Duration(milliseconds: 200),
                              opacity: isSelected ? 1.0 : 0.0,
                              child: Container(
                                width: 5,
                                height: 5,
                                decoration: BoxDecoration(
                                  color: accentColor,
                                  shape: BoxShape.circle,
                                ),
                              ),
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

        // ── Content area ─────────────────────────────────────────────────────
        Expanded(
          child: TabBarView(
            physics: const NeverScrollableScrollPhysics(),
            controller: _tabController,
            children: const [
              GeneralSettingScreen(),
              PaymentGatewaySettingScreen(),
            ],
          ),
        ),
      ],
    );
  }
}
