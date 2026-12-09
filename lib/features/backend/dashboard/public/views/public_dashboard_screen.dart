// public_dashboard_screen.dart

import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';

import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/backend/explore/addon/services/addon_manager.dart';
import 'package:skulhub/features/backend/explore/addon/views/addon_store_screen.dart';
import 'package:skulhub/features/backend/explore/addon/views/my_addons_screen.dart';
import 'package:skulhub/features/backend/explore/addon/widgets/addon_card.dart';
import 'package:skulhub/features/backend/explore/competition/views/public_competition_screen.dart';
import 'package:skulhub/features/backend/explore/ebook/views/public_ebook_screen.dart';
import 'package:skulhub/features/backend/subscriptions/views/user_subscription_screen.dart';
import 'package:skulhub/features/backend/user/views/user_profile_screen.dart';
import 'package:skulhub/models/marketplace/addon/addon_model.dart';
import 'package:skulhub/models/marketplace/competition/public_competition_model.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import '../controllers/public_dashboard_controller.dart';

class PublicDashboardScreen extends StatefulWidget {
  const PublicDashboardScreen({super.key});

  @override
  State<PublicDashboardScreen> createState() => _PublicDashboardScreenState();
}

class _PublicDashboardScreenState extends State<PublicDashboardScreen> {
  final UserController _userController = Get.find<UserController>();
  late final PublicDashboardController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.put(PublicDashboardController());
  }

  @override
  void dispose() {
    if (Get.isRegistered<PublicDashboardController>()) {
      Get.delete<PublicDashboardController>();
    }
    super.dispose();
  }

  Future<void> _onRefresh() async {
    await controller.fetchDashboardData();
  }

  @override
  Widget build(BuildContext context) {
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Container(
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: isDesktop
              ? Border.all(
                  color: theme.dividerColor.withOpacity(0.04),
                  width: 1.0,
                )
              : null,
          boxShadow: !isDesktop
              ? [
                  BoxShadow(
                    color: theme.shadowColor.withOpacity(0.015),
                    blurRadius: 15,
                    offset: const Offset(0, -2),
                  ),
                ]
              : null,
        ),
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          child: RefreshIndicator(
            onRefresh: _onRefresh,
            color: theme.primaryColor,
            child: ResponsiveBuilder(
              mobileBuilder: (context, constraints) => _mobileBuilder(),
              tabletBuilder: (context, constraints) => _tabletBuilder(),
              desktopBuilder: (context, constraints) => _desktopBuilder(),
            ),
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // LAYOUT BUILDERS (Mengacu pada struktur AdminDashboardScreen)
  // ===========================================================================

  Widget _mobileBuilder() {
    return CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildWelcomeHeader(context),
                const SizedBox(height: 16),
                _buildSummaryGrid(crossAxisCount: 2),
                const SizedBox(height: 24),
                _buildQuickMenuGrid(context),
                const SizedBox(height: 24),
                _buildMyAddonsShelf(isMobile: true),
                _buildFeaturedAddonsSection(isMobile: true),
                _buildPopularCompetitionsSection(isMobile: true),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _tabletBuilder() {
    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildWelcomeHeader(context),
          const SizedBox(height: 20),
          _buildSummaryGrid(crossAxisCount: 4),
          const SizedBox(height: 24),
          _buildQuickMenuGrid(context),
          const SizedBox(height: 24),
          _buildMyAddonsShelf(isMobile: false),
          _buildFeaturedAddonsSection(isMobile: false),
          _buildPopularCompetitionsSection(isMobile: false),
        ],
      ),
    );
  }

  Widget _desktopBuilder() {
    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionTitle(context),
          const SizedBox(height: 20),
          _buildWelcomeHeader(context),
          const SizedBox(height: 20),
          _buildSummaryGrid(crossAxisCount: 4),
          const SizedBox(height: 24),
          _buildQuickMenuGrid(context),
          const SizedBox(height: 24),
          _buildMyAddonsShelf(isMobile: false),
          _buildFeaturedAddonsSection(isMobile: false),
          _buildPopularCompetitionsSection(isMobile: false),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(BuildContext context) {
    final theme = Theme.of(context);
    const softAccent = Color(0xFF6C91F2);

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppHelper.translate("dashboard_overview"),
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.5,
                  color: theme.colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Jelajahi lab interaktif, kompetisi, e-book, dan forum komunitas',
                style: TextStyle(
                  fontSize: 12,
                  color: theme.disabledColor,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
        Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: _onRefresh,
            borderRadius: BorderRadius.circular(8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: softAccent.withOpacity(0.08),
                border: Border.all(color: softAccent.withOpacity(0.25), width: 1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Remix.refresh_line, color: softAccent, size: 13),
                  SizedBox(width: 6),
                  Text(
                    'Refresh',
                    style: TextStyle(
                      color: softAccent,
                      fontWeight: FontWeight.w600,
                      fontSize: 11,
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

  // ===========================================================================
  // WELCOME & STATUS HEADER (Gaya kartu operasional AdminDashboardScreen)
  // ===========================================================================

  Widget _buildWelcomeHeader(BuildContext context) {
    final theme = Theme.of(context);
    final now = DateTime.now();
    final dayString = DateFormat('EEEE', 'en_US').format(now);
    final dateString = DateFormat('dd MMMM yyyy').format(now);
    const softAccent = Color(0xFF6C91F2);

    return Obx(() {
      final user = _userController.userData.value;
      final String displayName = (user?.name ?? 'Public User').trim();
      final bool isPremium = user?.isPremiumActive ?? false;
      final String planLabel = isPremium ? (user?.subscriptionDetails?.packageName ?? 'Premium') : 'Free Plan';

      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          image: DecorationImage(
            image: AssetImage("assets/images/raster/${dayString.toLowerCase()}.png"),
            fit: BoxFit.cover,
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: softAccent.withOpacity(0.12),
            width: 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: theme.shadowColor.withOpacity(0.02),
              blurRadius: 16,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: softAccent.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Remix.global_line, color: softAccent, size: 11),
                        SizedBox(width: 4),
                        Text(
                          'PUBLIC ACCESS',
                          style: TextStyle(
                            color: softAccent,
                            fontSize: 9,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Halo, $displayName',
                    style: TextStyle(
                      color: theme.colorScheme.onSurface,
                      fontSize: ResponsiveBuilder.isDesktop(context) ? 24 : 20,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.4,
                      height: 1.15,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '$dayString • $dateString',
                    style: TextStyle(
                      color: theme.disabledColor,
                      fontSize: 12,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => AppRoutes.pushGlobalScreen(
                  child: const UserSubscriptionScreen(),
                  type: TransitionType.slideFromBottom,
                ),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: (isPremium ? const Color(0xFFE56A63) : softAccent).withOpacity(0.10),
                    border: Border.all(
                      color: (isPremium ? const Color(0xFFE56A63) : softAccent).withOpacity(0.30),
                      width: 1,
                    ),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isPremium ? Remix.vip_diamond_line : Remix.shield_user_line,
                        color: isPremium ? const Color(0xFFE56A63) : softAccent,
                        size: 14,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        planLabel,
                        style: TextStyle(
                          color: isPremium ? const Color(0xFFE56A63) : softAccent,
                          fontWeight: FontWeight.w600,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    });
  }

  // ===========================================================================
  // SUMMARY KPI STATS GRID
  // ===========================================================================

  Widget _buildSummaryGrid({required int crossAxisCount}) {
    return Obx(() {
      final int installedCount = AddonManager.to.installed.length;
      final int totalAddons = controller.addonItems.length;
      final int totalCompetitions = controller.competitionItems.length;
      final int totalEbooks = controller.ebookItems.length;

      final stats = [
        _PublicStatData(
          'Addon Terpasang',
          installedCount.toString(),
          'Tersedia offline',
          Remix.apps_2_line,
          const Color(0xFF6C91F2),
          onTap: () => AppRoutes.pushGlobalScreen(child: const MyAddonsScreen()),
        ),
        _PublicStatData(
          'Lab & Game',
          totalAddons.toString(),
          'Katalog interaktif',
          Remix.flask_line,
          const Color(0xFF51C790),
          onTap: () => AppRoutes.pushGlobalScreen(child: const AddonStoreScreen()),
        ),
        _PublicStatData(
          'Kompetisi',
          totalCompetitions.toString(),
          'Event terbuka',
          Remix.trophy_line,
          const Color(0xFFF9AC53),
          onTap: () => AppRoutes.pushGlobalScreen(child: const PublicCompetitionScreen()),
        ),
        _PublicStatData(
          'E-Book',
          totalEbooks.toString(),
          'Perpustakaan publik',
          Remix.book_open_line,
          const Color(0xFFA17AF2),
          onTap: () => AppRoutes.pushGlobalScreen(child: const PublicEbookScreen()),
        ),
      ];

      return LayoutBuilder(
        builder: (context, constraints) {
          final isMobile = ResponsiveBuilder.isMobile(context);
          final double spacing = isMobile ? 10 : 16;
          final double totalSpacing = spacing * (crossAxisCount - 1);
          final double itemWidth = (constraints.maxWidth - totalSpacing) / crossAxisCount;

          return Wrap(
            spacing: spacing,
            runSpacing: spacing,
            children: stats.map((stat) => _buildStatCard(stat, itemWidth)).toList(),
          );
        },
      );
    });
  }

  Widget _buildStatCard(_PublicStatData stat, double width) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: stat.onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          width: width,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: isDark ? Colors.white.withOpacity(0.025) : theme.scaffoldBackgroundColor.withOpacity(0.55),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isDark ? Colors.white.withOpacity(0.06) : theme.dividerColor.withOpacity(0.08),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: stat.color.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Icon(stat.icon, size: 16, color: stat.color),
                  ),
                  Icon(Remix.arrow_right_up_line, size: 14, color: theme.hintColor.withOpacity(0.6)),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                stat.value,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.onSurface,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                stat.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: theme.colorScheme.onSurface.withOpacity(0.8),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                stat.subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10.5,
                  color: theme.hintColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // QUICK MENU GRID (Gaya pastel identik dengan AdminDashboardScreen)
  // ===========================================================================

  Widget _buildQuickMenuGrid(BuildContext context) {
    final userId = _userController.userData.value?.id ?? 'xxx';

    final List<_PublicQuickMenu> menus = [
      _PublicQuickMenu(
        title: AppHelper.translate('explore').toTitleCase(),
        icon: Remix.global_line,
        color: const Color(0xFF6C91F2),
        onTap: () => context.go(AppUrl.explore),
      ),
      _PublicQuickMenu(
        title: AppHelper.translate('forum').toTitleCase(),
        icon: Remix.message_2_line,
        color: const Color(0xFFFF7E84),
        onTap: () => context.go(AppUrl.forum),
      ),
      _PublicQuickMenu(
        title: 'Lab & Game',
        icon: Remix.flask_line,
        color: const Color(0xFF51C790),
        onTap: () => AppRoutes.pushGlobalScreen(child: const AddonStoreScreen()),
      ),
      _PublicQuickMenu(
        title: 'Addon Saya',
        icon: Remix.apps_2_line,
        color: const Color(0xFF38B2AC),
        onTap: () => AppRoutes.pushGlobalScreen(child: const MyAddonsScreen()),
      ),
      _PublicQuickMenu(
        title: 'Kompetisi',
        icon: Remix.trophy_line,
        color: const Color(0xFFF9AC53),
        onTap: () => AppRoutes.pushGlobalScreen(child: const PublicCompetitionScreen()),
      ),
      _PublicQuickMenu(
        title: 'E-Book',
        icon: Remix.book_open_line,
        color: const Color(0xFFA17AF2),
        onTap: () => AppRoutes.pushGlobalScreen(child: const PublicEbookScreen()),
      ),
      _PublicQuickMenu(
        title: 'Langganan',
        icon: Remix.vip_diamond_line,
        color: const Color(0xFFF282B9),
        onTap: () => AppRoutes.pushGlobalScreen(
          child: const UserSubscriptionScreen(),
          type: TransitionType.slideFromBottom,
        ),
      ),
      _PublicQuickMenu(
        title: AppHelper.translate('my_profile').toTitleCase(),
        icon: Remix.user_line,
        color: const Color(0xFF5B8DEF),
        onTap: () => AppRoutes.pushGlobalScreen(
          child: UserProfileScreen(userId: userId),
        ),
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final bool isDesktop = ResponsiveBuilder.isDesktop(context);
        final bool isTablet = ResponsiveBuilder.isTablet(context);

        final int crossAxisCount = isDesktop ? 4 : (isTablet ? 3 : 2);
        const double gridSpacing = 12.0;
        final double itemWidth = (constraints.maxWidth - (gridSpacing * (crossAxisCount - 1))) / crossAxisCount;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppHelper.translate("quick_menu"),
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: gridSpacing,
              runSpacing: gridSpacing,
              children: menus
                  .map(
                    (m) => _buildMenuCard(
                      title: m.title,
                      icon: m.icon,
                      color: m.color,
                      width: itemWidth,
                      onTap: m.onTap,
                    ),
                  )
                  .toList(),
            ),
          ],
        );
      },
    );
  }

  Widget _buildMenuCard({
    required String title,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
    double? width,
  }) {
    final theme = Theme.of(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: width,
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
          decoration: BoxDecoration(
            color: color.withOpacity(0.08),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color.withOpacity(0.15), width: 1.0),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: theme.cardColor,
                  borderRadius: BorderRadius.circular(8),
                  boxShadow: [
                    BoxShadow(
                      color: color.withOpacity(0.2),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Icon(icon, color: color, size: 16),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.w500,
                    fontSize: 11.5,
                    color: theme.colorScheme.onSurface,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // RAK ADDON TERPASANG (LANGSUNG BUKA OFFLINE DARI DASHBOARD)
  // ===========================================================================

  Widget _buildMyAddonsShelf({required bool isMobile}) {
    return Obx(() {
      final List<InstalledAddon> items = AddonManager.to.installed.values.toList()
        ..sort((a, b) => b.installedAtMs.compareTo(a.installedAtMs));
      if (items.isEmpty) return const SizedBox.shrink();

      final Map<String, AddonModel> byId = {
        for (final a in controller.addonItems)
          if (a.id != null) a.id!: a,
      };
      final AddonUi ui = AddonUi.of(context);

      return Padding(
        padding: const EdgeInsets.only(bottom: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildSectionHeader(
              title: 'Addon Saya',
              icon: Remix.apps_2_line,
              color: const Color(0xFF38B2AC),
              onShowAll: () => AppRoutes.pushGlobalScreen(child: const MyAddonsScreen()),
            ),
            SizedBox(
              height: 76,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                clipBehavior: Clip.none,
                padding: const EdgeInsets.symmetric(vertical: 4),
                itemCount: items.length,
                separatorBuilder: (_, __) => const SizedBox(width: 10),
                itemBuilder: (ctx, i) {
                  final InstalledAddon ins = items[i];
                  final AddonModel? a = byId[ins.id];
                  final Color c = AddonSubjectStyle.color(a?.subject);
                  return Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () => openAddonDetailById(ins.id, context),
                      borderRadius: BorderRadius.circular(16),
                      child: Ink(
                        width: isMobile ? 210 : 240,
                        padding: const EdgeInsets.all(10),
                        decoration: ui.card(radius: 16, shadowStrength: 0.5),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 46,
                              height: 46,
                              child: a != null
                                  ? AddonCover(item: a, radius: 12, iconSize: 18)
                                  : Container(
                                      decoration: BoxDecoration(
                                        color: ui.soft(c, 0.16),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Icon(Icons.extension_rounded, color: ui.onSoft(c), size: 20),
                                    ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    ins.title ?? a?.title ?? ins.id,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500, color: ui.text),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    a != null ? '${AddonKind.short(a.type)} · ${a.subjectLabel}' : 'Lanjutkan belajar',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(fontSize: 10.5, color: ui.sub),
                                  ),
                                ],
                              ),
                            ),
                            Icon(Icons.chevron_right_rounded, color: ui.faint, size: 20),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      );
    });
  }

  // ===========================================================================
  // LAB & GAME UNGGULAN
  // ===========================================================================

  Widget _buildFeaturedAddonsSection({required bool isMobile}) {
    return Obx(() {
      final List<AddonModel> featured = controller.featuredAddons;
      if (featured.isEmpty) return const SizedBox.shrink();

      return Padding(
        padding: const EdgeInsets.only(bottom: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildSectionHeader(
              title: 'Lab & Game Unggulan',
              icon: Remix.flask_line,
              color: const Color(0xFF6366F1),
              onShowAll: () => AppRoutes.pushGlobalScreen(child: const AddonStoreScreen()),
            ),
            SizedBox(
              height: isMobile ? 196 : 214,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                clipBehavior: Clip.none,
                itemCount: featured.length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (_, i) => AddonFeatureCard(item: featured[i], width: isMobile ? 220 : 250),
              ),
            ),
          ],
        ),
      );
    });
  }

  // ===========================================================================
  // KOMPETISI POPULER
  // ===========================================================================

  Widget _buildPopularCompetitionsSection({required bool isMobile}) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Obx(() {
      final List<PublicCompetitionModel> comps = controller.displayCompetitions;
      if (comps.isEmpty) return const SizedBox.shrink();

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionHeader(
            title: 'Kompetisi Populer',
            icon: Remix.trophy_line,
            color: const Color(0xFFF9AC53),
            onShowAll: () => AppRoutes.pushGlobalScreen(child: const PublicCompetitionScreen()),
          ),
          ...comps.take(4).map((item) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () => context.push('${AppUrl.explore}/competition?id=${item.id}'),
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white.withOpacity(0.025) : theme.scaffoldBackgroundColor.withOpacity(0.55),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isDark ? Colors.white.withOpacity(0.06) : theme.dividerColor.withOpacity(0.08),
                      ),
                    ),
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: SizedBox(
                            width: 52,
                            height: 52,
                            child: (item.bannerImage != null && item.bannerImage!.isNotEmpty)
                                ? ImageWidget(
                                    imageUrl: item.bannerImage,
                                    borderRadius: 0,
                                    initial: 'LOMBA',
                                    bgColor: const Color(0xFFF9AC53).withOpacity(0.12),
                                  )
                                : Container(
                                    color: const Color(0xFFF9AC53).withOpacity(0.12),
                                    child: const Icon(Remix.trophy_line, color: Color(0xFFF9AC53), size: 22),
                                  ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.title ?? '-',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: theme.colorScheme.onSurface,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                item.isFree == true ? 'Gratis • Kompetisi Terbuka' : 'Kompetisi Terbuka',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: item.isFree == true ? const Color(0xFF10B981) : theme.hintColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(Remix.arrow_right_s_line, size: 18, color: theme.hintColor),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }),
        ],
      );
    });
  }

  Widget _buildSectionHeader({
    required String title,
    required IconData icon,
    required Color color,
    required VoidCallback onShowAll,
  }) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, size: 14, color: color),
              ),
              const SizedBox(width: 10),
              Text(
                title,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.2,
                  color: theme.colorScheme.onSurface,
                ),
              ),
            ],
          ),
          InkWell(
            onTap: onShowAll,
            borderRadius: BorderRadius.circular(8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: const Color(0xFF6C91F2).withOpacity(0.08),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Lihat semua',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFF6C91F2),
                    ),
                  ),
                  SizedBox(width: 4),
                  Icon(Remix.arrow_right_s_line, size: 14, color: Color(0xFF6C91F2)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PublicStatData {
  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _PublicStatData(
    this.title,
    this.value,
    this.subtitle,
    this.icon,
    this.color,
    {required this.onTap}
  );
}

class _PublicQuickMenu {
  final String title;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _PublicQuickMenu({
    required this.title,
    required this.icon,
    required this.color,
    required this.onTap,
  });
}
