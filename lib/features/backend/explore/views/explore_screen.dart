import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:shimmer/shimmer.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/config/themes/app_theme.dart';
import 'package:skulhub/models/marketplace/addon/addon_model.dart';
import 'package:skulhub/models/marketplace/competition/public_competition_model.dart';
import 'package:skulhub/models/marketplace/ebook/public_ebook_model.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../addon/services/addon_manager.dart';
import '../addon/views/addon_host_screen.dart';
import '../addon/views/addon_store_screen.dart';
import '../addon/views/my_addons_screen.dart';
import '../addon/widgets/addon_card.dart';
import '../competition/views/public_competition_screen.dart';
import '../controllers/explore_controller.dart';
import '../ebook/views/public_ebook_screen.dart';

class ExploreScreen extends StatefulWidget {
  const ExploreScreen({super.key});

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  late final ExploreController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.put(ExploreController());
  }

  @override
  void dispose() {
    Get.delete<ExploreController>();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: ResponsiveBuilder(
        mobileBuilder: (context, constraints) => _buildBody(isMobile: true),
        desktopBuilder: (context, constraints) => _buildDesktopWrapper(),
      ),
    );
  }

  Widget _buildDesktopWrapper() {
    final theme = Theme.of(context);

    return Container(
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border.all(color: theme.dividerColor.withOpacity(0.06)),
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: _buildBody(isMobile: false)),
            _buildDesktopSidebar(),
          ],
        ),
      ),
    );
  }

  Widget _buildBody({required bool isMobile}) {
    final theme = Theme.of(context);

    return RefreshIndicator(
      onRefresh: () async => controller.fetchExploreItems(),
      color: theme.primaryColor,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          // 1. Header bersih (tanpa banner)
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(isMobile ? 16 : 28, 24, isMobile ? 16 : 28, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppHelper.translate("global_explore"),
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.5,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Lab & game interaktif, kompetisi, dan e-book untuk belajar lebih seru',
                    style: TextStyle(fontSize: 12, color: theme.disabledColor, height: 1.4),
                  ),
                  const SizedBox(height: 18),
                ],
              ),
            ),
          ),

          // 2. Main Showcase Sections (Kompetisi & Ebook)
          SliverPadding(
            padding: EdgeInsets.symmetric(horizontal: isMobile ? 16 : 28),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                _buildContent(isMobile: isMobile),
                const SizedBox(height: 60),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContent({required bool isMobile}) {
    // Setiap bagian punya Obx sendiri → ganti filter Lab tidak membangun ulang kompetisi/e-book.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildMyAddonsShelf(isMobile: isMobile),
        _buildArenaSection(isMobile: isMobile),
        _buildAddonSection(isMobile: isMobile),
        _buildShowcase(isMobile: isMobile),
      ],
    );
  }

  // ===========================================================================
  // LAB & GAME — ajakan + lab unggulan + semua addon
  // ===========================================================================
  /// Penyaring mapel sederhana (chip lembut), hanya mapel yang ada di daftar.
  Widget _subjectFilter(List<AddonModel> items) {
    final AddonUi ui = AddonUi.of(context);
    final Map<String, String> subs = <String, String>{};
    for (final AddonModel a in items) {
      final String k = a.subject ?? '';
      if (k.isNotEmpty) subs[k] = a.subjectLabel;
    }
    if (subs.length < 2) return const SizedBox.shrink();
    final String cur = controller.addonSubject.value;
    Widget chip(String label, bool sel, Color c, VoidCallback onTap) => Padding(
          padding: const EdgeInsets.only(right: 6),
          child: GestureDetector(
            onTap: onTap,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(color: sel ? ui.soft(c, 0.20) : ui.surface3, borderRadius: BorderRadius.circular(12)),
              child: Text(label, style: TextStyle(fontSize: 12, fontWeight: sel ? FontWeight.w600 : FontWeight.w400, color: sel ? ui.onSoft(c) : ui.sub)),
            ),
          ),
        );
    return SizedBox(
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        padding: const EdgeInsets.symmetric(vertical: 4),
        children: [
          chip('Semua mapel', cur == 'all', const Color(0xFF6366F1), () => controller.addonSubject.value = 'all'),
          for (final MapEntry<String, String> e in subs.entries) chip(e.value, cur == e.key, AddonSubjectStyle.color(e.key), () => controller.addonSubject.value = e.key),
        ],
      ),
    );
  }

  Widget _buildAddonSection({required bool isMobile}) {
    return Obx(() {
      if (controller.firstLoading.value) return Padding(padding: const EdgeInsets.only(bottom: 38), child: _buildShimmer(isMobile));
      final List<AddonModel> all = controller.addonItems;
      if (all.isEmpty) return const SizedBox.shrink();
      final List<AddonModel> list = filterAddons(all, controller.addonSubject.value);
      // unggulan otomatis: lab dulu, lalu yang paling banyak dipakai
      final List<AddonModel> featured = (List<AddonModel>.from(all)
            ..sort((a, b) {
              final int la = a.type == 'lab' ? 0 : 1, lb = b.type == 'lab' ? 0 : 1;
              if (la != lb) return la.compareTo(lb);
              return b.totalInstalls.compareTo(a.totalInstalls);
            }))
          .take(6)
          .toList();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildLabInvite(all.length, isMobile: isMobile),
          const SizedBox(height: 14),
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
          const SizedBox(height: 26),
          _buildSectionHeader(
            title: 'Jelajahi',
            icon: Icons.apps_rounded,
            color: const Color(0xFF6366F1),
            onShowAll: () => AppRoutes.pushGlobalScreen(child: AddonStoreScreen(initialSubject: controller.addonSubject.value)),
          ),
          _subjectFilter(all),
          const SizedBox(height: 12),
          if (list.isEmpty)
            Padding(padding: const EdgeInsets.all(20), child: Text('Belum ada untuk kategori ini.', style: TextStyle(fontSize: 12, color: Theme.of(context).disabledColor)))
          else
            StaggeredGrid.count(
              crossAxisCount: isMobile ? 2 : 4,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              children: list.take(isMobile ? 4 : 8).map((e) => AddonCard(item: e)).toList(),
            ),
          const SizedBox(height: 34),
        ],
      );
    });
  }

  /// Kartu ajakan: kalimat mengundang + tombol, ilustrasi ikon mapel di kanan.
  Widget _buildLabInvite(int total, {required bool isMobile}) {
    final AddonUi ui = AddonUi.of(context);
    const Color accent = Color(0xFF6366F1);
    const List<(IconData, Color)> bubbles = [
      (Icons.science_rounded, Color(0xFF10B981)),
      (Icons.speed_rounded, Color(0xFF3B82F6)),
      (Icons.eco_rounded, Color(0xFF22C55E)),
      (Icons.functions_rounded, Color(0xFF6366F1)),
      (Icons.translate_rounded, Color(0xFFF43F5E)),
      (Icons.sports_esports_rounded, Color(0xFFF59E0B)),
    ];
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: ui.card(radius: 16),
      child: Stack(children: [
        // sentuhan warna halus di pojok
        Positioned(
          right: -60,
          top: -70,
          child: Container(width: 220, height: 220, decoration: BoxDecoration(shape: BoxShape.circle, color: ui.soft(accent, 0.07))),
        ),
        Padding(
          padding: EdgeInsets.all(isMobile ? 16 : 20),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(color: ui.soft(accent, 0.12), borderRadius: BorderRadius.circular(6)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.auto_awesome_rounded, size: 11, color: ui.onSoft(accent)),
                    const SizedBox(width: 4),
                    Text('LAB INTERAKTIF', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w600, letterSpacing: 0.5, color: ui.onSoft(accent))),
                  ]),
                ),
                const SizedBox(height: 10),
                Text('Belajar lewat eksperimen', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, letterSpacing: -0.4, color: ui.text)),
                const SizedBox(height: 4),
                Text(
                  'Coba simulasi fisika, kimia, biologi, matematika & game edukatif — langsung dari HP-mu, kapan saja.',
                  style: TextStyle(fontSize: 12, height: 1.45, color: ui.sub),
                ),
                const SizedBox(height: 14),
                Row(children: [
                  SizedBox(
                    width: 150,
                    child: AddonPrimaryButton(
                      text: 'Mulai jelajah',
                      icon: Icons.arrow_forward_rounded,
                      color: accent,
                      height: 38,
                      onTap: () => AppRoutes.pushGlobalScreen(child: const AddonStoreScreen()),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Flexible(child: Text('$total lab & game', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: ui.faint))),
                ]),
              ]),
            ),
            if (!isMobile || MediaQuery.of(context).size.width > 380) ...[
              const SizedBox(width: 12),
              SizedBox(
                width: isMobile ? 96 : 150,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    for (final (IconData, Color) b in bubbles.take(isMobile ? 4 : 6))
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(color: ui.soft(b.$2, 0.14), borderRadius: BorderRadius.circular(12)),
                        child: Icon(b.$1, size: 20, color: b.$2),
                      ),
                  ],
                ),
              ),
            ],
          ]),
        ),
      ]),
    );
  }

  /// Rak "Lanjutkan belajar": addon terpasang (kecuali Arena) + progresnya.
  /// Paket Materi yang punya materi berikutnya langsung dibuka di materi itu.
  Widget _buildMyAddonsShelf({required bool isMobile}) {
    final AddonManager mgr = AddonManager.to;
    return Obx(() {
      if (mgr.installed.isEmpty) return const SizedBox.shrink();
      final Map<String, AddonModel> byId = {for (final AddonModel a in controller.addonItems) if (a.id != null) a.id!: a};
      final Map<String, AddonProgress> prog = Map<String, AddonProgress>.from(mgr.learnProgress);
      final List<InstalledAddon> items = mgr.installed.values.where((i) => i.engine != 'arena').toList()
        ..sort((a, b) {
          // yang terakhir dipelajari di depan
          final int ta = prog[a.id]?.at ?? a.installedAtMs, tb = prog[b.id]?.at ?? b.installedAtMs;
          return tb.compareTo(ta);
        });
      if (items.isEmpty) return const SizedBox.shrink();
      final AddonUi ui = AddonUi.of(context);
      return Padding(
        padding: const EdgeInsets.only(bottom: 26),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _buildSectionHeader(
            title: 'Lanjutkan belajar',
            icon: Icons.history_rounded,
            color: AppTheme.successColor,
            onShowAll: () => AppRoutes.pushGlobalScreen(child: const MyAddonsScreen()),
          ),
          SizedBox(
            height: 96,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              padding: const EdgeInsets.symmetric(vertical: 4),
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (ctx, i) {
                final InstalledAddon ins = items[i];
                final AddonModel? a = byId[ins.id];
                final AddonProgress? p = prog[ins.id];
                final Color c = AddonSubjectStyle.color(a?.subject);
                final String line = p == null
                    ? (a != null ? '${AddonKind.short(a.type)} · ${a.subjectLabel}' : 'Buka lagi')
                    : (p.next.isEmpty ? 'Selesai · ${p.pct}%' : [if (p.label.isNotEmpty) p.label, '${p.pct}%'].join(' · '));
                return GestureDetector(
                  onTap: () => _continue(ins.id, a, p),
                  child: Container(
                    width: isMobile ? 236 : 264,
                    padding: const EdgeInsets.all(10),
                    decoration: ui.card(radius: 16, shadowStrength: 0.4),
                    child: Row(children: [
                      SizedBox(
                        width: 50,
                        height: 50,
                        child: a != null
                            ? AddonCover(item: a, radius: 13, iconSize: 20)
                            : Container(decoration: BoxDecoration(color: ui.soft(c, 0.16), borderRadius: BorderRadius.circular(13)), child: Icon(Icons.extension_rounded, color: ui.onSoft(c), size: 20)),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                          Text(ins.title ?? a?.title ?? ins.id, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500, color: ui.text)),
                          const SizedBox(height: 2),
                          Text(line, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: ui.sub)),
                          if (p != null) ...[
                            const SizedBox(height: 6),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(value: p.pct / 100, minHeight: 4, color: AppTheme.successColor, backgroundColor: ui.surface3),
                            ),
                            if (p.nextTitle.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text('Berikutnya: ${p.nextTitle}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 10.5, color: ui.faint)),
                            ],
                          ],
                        ]),
                      ),
                    ]),
                  ),
                );
              },
            ),
          ),
        ]),
      );
    });
  }

  /// Sekali ketuk: Paket Materi langsung ke materi berikutnya; lainnya buka addon/detail.
  void _continue(String id, AddonModel? a, AddonProgress? p) {
    final AddonManager mgr = AddonManager.to;
    if (a != null && mgr.isReady(a)) {
      AppRoutes.pushGlobalScreen(child: AddonHostScreen(addon: a, initialItem: (p?.next ?? '').isEmpty ? null : p!.next));
    } else {
      openAddonDetailById(id, context);
    }
  }

  // ===========================================================================
  // ARENA — "Ayo bertanding" + poin minggu ini
  // ===========================================================================
  Widget _buildArenaSection({required bool isMobile}) {
    return Obx(() {
      final List<AddonModel> arenas = controller.addonItems.where((a) => a.type == AddonKind.arena).toList();
      if (controller.firstLoading.value || arenas.isEmpty) return const SizedBox.shrink();
      final AddonUi ui = AddonUi.of(context);
      return Padding(
        padding: const EdgeInsets.only(bottom: 26),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _buildSectionHeader(
            title: 'Ayo bertanding',
            icon: Icons.emoji_events_rounded,
            color: const Color(0xFFE879A8),
            onShowAll: () => AppRoutes.pushGlobalScreen(child: const AddonStoreScreen()),
          ),
          SizedBox(
            height: 112,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              padding: const EdgeInsets.symmetric(vertical: 4),
              itemCount: arenas.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (ctx, i) {
                final AddonModel a = arenas[i];
                const List<List<Color>> tones = [
                  [Color(0xFFEDE9FE), Color(0xFFE0F2FE)],
                  [Color(0xFFFCE7F3), Color(0xFFFFEDD5)],
                  [Color(0xFFDCFCE7), Color(0xFFE0F2FE)],
                ];
                final List<Color> g = tones[i % tones.length];
                final bool dark = Theme.of(ctx).brightness == Brightness.dark;
                return GestureDetector(
                  onTap: () {
                    if (AddonManager.to.isReady(a)) {
                      AppRoutes.pushGlobalScreen(child: AddonHostScreen(addon: a));
                    } else {
                      openAddonDetailById(a.id ?? '', context);
                    }
                  },
                  child: Container(
                    width: isMobile ? 232 : 260,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: dark ? [g[0].withOpacity(0.14), g[1].withOpacity(0.10)] : g),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(color: Colors.white.withOpacity(dark ? 0.10 : 0.7), borderRadius: BorderRadius.circular(11)),
                          child: Icon(Icons.emoji_events_rounded, size: 18, color: dark ? const Color(0xFFF9A8D4) : const Color(0xFFBE4B83)),
                        ),
                        const SizedBox(width: 10),
                        Expanded(child: Text(a.title ?? 'Arena', maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: ui.text))),
                      ]),
                      const Spacer(),
                      Row(children: [
                        Expanded(
                          child: Text(a.subjectLabel, style: TextStyle(fontSize: 11, color: ui.sub)),
                        ),
                        Text('Main', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: dark ? const Color(0xFFF9A8D4) : const Color(0xFFBE4B83))),
                        Icon(Icons.chevron_right_rounded, size: 18, color: dark ? const Color(0xFFF9A8D4) : const Color(0xFFBE4B83)),
                      ]),
                    ]),
                  ),
                );
              },
            ),
          ),
        ]),
      );
    });
  }

  // ===========================================================================
  // KOMPETISI & E-BOOK (seperti sebelumnya)
  // ===========================================================================
  Widget _buildShowcase({required bool isMobile}) {
    return Obx(() {
      if (controller.firstLoading.value) {
        return _buildShimmer(isMobile);
      }

      final comps = controller.competitionItems;
      final ebooks = controller.ebookItems;

      if (comps.isEmpty && ebooks.isEmpty && controller.addonItems.isEmpty) {
        return const Center(
          child: Padding(
            padding: EdgeInsets.all(40),
            child: Text('Belum ada konten publik yang tersedia.'),
          ),
        );
      }

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Section 1: Kompetisi Pilihan
          if (comps.isNotEmpty) ...[
            _buildSectionHeader(
              title: 'Kompetisi',
              icon: Remix.trophy_line,
              color: AppTheme.orange,
              onShowAll: () => AppRoutes.pushGlobalScreen(child: const PublicCompetitionScreen()),
            ),
            StaggeredGrid.count(
              crossAxisCount: isMobile ? 2 : 3, // Mobile 2 Kolom, Desktop 3 Kolom
              mainAxisSpacing: 14,
              crossAxisSpacing: 14,
              children: comps.take(isMobile ? 4 : 6).map((e) => _CompetitionCard(item: e, isCompact: isMobile)).toList(),
            ),
            const SizedBox(height: 38),
          ],

          // Section 2: Perpustakaan E-Book
          if (ebooks.isNotEmpty) ...[
            _buildSectionHeader(
              title: 'E-Book',
              icon: Remix.book_open_line,
              color: AppTheme.successColor,
              onShowAll: () => AppRoutes.pushGlobalScreen(child: const PublicEbookScreen()),
            ),
            StaggeredGrid.count(
              crossAxisCount: isMobile ? 2 : 4, // Mobile 2 Kolom, Desktop 4 Kolom
              mainAxisSpacing: 14,
              crossAxisSpacing: 14,
              children: ebooks.take(isMobile ? 4 : 8).map((e) => _ModernEbookCard(item: e)).toList(),
            ),
          ],
        ],
      );
    });
  }

  // 🔹 Header Section dengan tombol "Lihat Semua" Modern Pill Style
  Widget _buildSectionHeader({
    required String title,
    required IconData icon,
    required Color color,
    required VoidCallback onShowAll,
  }) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.center,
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
          // 🔹 Tombol "Lihat Semua" Modern Pill
          InkWell(
            onTap: onShowAll,
            borderRadius: BorderRadius.circular(20),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: const Color(0xFF6C91F2).withOpacity(0.08),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Lihat semua',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFF6C91F2),
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(
                    Remix.arrow_right_s_line,
                    size: 14,
                    color: Color(0xFF6C91F2),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildShimmer(bool isMobile) {
    return StaggeredGrid.count(
      crossAxisCount: isMobile ? 2 : 4,
      mainAxisSpacing: 14,
      crossAxisSpacing: 14,
      children: List.generate(
        6,
        (_) => Shimmer.fromColors(
          baseColor: Theme.of(context).dividerColor.withOpacity(0.06),
          highlightColor: Theme.of(context).cardColor,
          child: Container(
            height: 200,
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
          ),
        ),
      ),
    );
  }

  Widget _buildDesktopSidebar() {
    final theme = Theme.of(context);

    return Container(
      width: 280,
      decoration: BoxDecoration(
        border: Border(left: BorderSide(color: theme.dividerColor.withOpacity(0.06))),
        color: theme.scaffoldBackgroundColor.withOpacity(0.3),
      ),
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(EvaIcons.trendingUpOutline, size: 17, color: AppTheme.orange),
              const SizedBox(width: 8),
              const Text('Trending Sekarang', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
            ],
          ),
          const SizedBox(height: 16),
          Obx(() {
            final List<AddonModel> top = (List<AddonModel>.from(controller.addonItems)..sort((a, b) => b.totalInstalls.compareTo(a.totalInstalls))).take(4).toList();
            if (top.isEmpty) return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsets.only(bottom: 18),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                for (final AddonModel a in top)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: InkWell(
                      onTap: () => openAddonDetail(a, context),
                      borderRadius: BorderRadius.circular(8),
                      child: Row(children: [
                        Icon(AddonSubjectStyle.typeIcon(a), size: 16, color: AddonSubjectStyle.color(a.subject)),
                        const SizedBox(width: 10),
                        Expanded(child: Text(a.title ?? '-', maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: theme.colorScheme.onSurface))),
                      ]),
                    ),
                  ),
                Divider(color: theme.dividerColor.withOpacity(0.1)),
              ]),
            );
          }),
          Obx(() {
            return Column(
              children: controller.popularCompetitions.asMap().entries.map((entry) {
                final item = entry.value;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: InkWell(
                    onTap: () => context.push('${AppUrl.explore}/competition?id=${item.id}'),
                    borderRadius: BorderRadius.circular(8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 22,
                          height: 22,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: theme.primaryColor.withOpacity(0.08),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            "${entry.key + 1}",
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: theme.primaryColor,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            item.title ?? '-',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: theme.colorScheme.onSurface),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            );
          }),
        ],
      ),
    );
  }
}

String _fmtCurrency(num? value) {
  if (value == null) return '0';
  return value.toStringAsFixed(0).replaceAll(RegExp(r'\B(?=(\d{3})+(?!\d))'), '.');
}

// =============================================================================
// 1. KARTU KOMPETISI (2 KOLOM MOBILE & DESKTOP RESPONSIF)
// =============================================================================
class _CompetitionCard extends StatelessWidget {
  final PublicCompetitionModel item;
  final bool isCompact;

  const _CompetitionCard({required this.item, this.isCompact = false});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => context.push('${AppUrl.explore}/competition?id=${item.id}'),
        borderRadius: BorderRadius.circular(14),
        child: Container(
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: theme.dividerColor.withOpacity(0.08)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.02),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
                child: AspectRatio(
                  aspectRatio: 16 / 9,
                  child: ImageWidget(
                    imageUrl: item.bannerImage,
                    borderRadius: 0,
                    initial: 'LOMBA',
                    bgColor: theme.primaryColor.withOpacity(0.05),
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.all(isCompact ? 10 : 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title ?? 'Untitled Competition',
                      style: TextStyle(fontSize: isCompact ? 11 : 13, fontWeight: FontWeight.w600),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: item.isFree == true ? AppTheme.successColor.withOpacity(0.12) : theme.scaffoldBackgroundColor,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            item.isFree == true ? 'GRATIS' : 'Rp ${_fmtCurrency(item.fee)}',
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w600,
                              color: item.isFree == true ? AppTheme.successColor : theme.colorScheme.onSurface,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'TOTAL HADIAH',
                              style: TextStyle(fontSize: 7, color: theme.disabledColor, fontWeight: FontWeight.w600),
                            ),
                            Text(
                              'Rp ${_fmtCurrency(item.prizePool)}',
                              style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: AppTheme.successColor),
                            ),
                          ],
                        ),
                        Icon(Remix.arrow_right_s_line, size: 16, color: theme.primaryColor),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// 2. KARTU E-BOOK MODERN
// =============================================================================
class _ModernEbookCard extends StatelessWidget {
  final PublicEbookModel item;

  const _ModernEbookCard({required this.item});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => context.push('${AppUrl.explore}/ebook?id=${item.id}'),
        borderRadius: BorderRadius.circular(14),
        child: Container(
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: theme.dividerColor.withOpacity(0.08)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.02),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(
                children: [
                  AspectRatio(
                    aspectRatio: 3 / 4,
                    child: ImageWidget(
                      imageUrl: item.coverImage,
                      borderRadius: 14,
                      initial: 'EBOOK',
                      bgColor: AppTheme.successColor.withOpacity(0.06),
                    ),
                  ),
                  if (item.format != null && item.format!.isNotEmpty)
                    Positioned(
                      top: 8,
                      left: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.65),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          item.format!.toUpperCase(),
                          style: const TextStyle(fontSize: 8, color: Colors.white, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                  if (item.isPremium == true)
                    Positioned(
                      top: 8,
                      right: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppTheme.orange,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Remix.vip_crown_2_fill, size: 9, color: Colors.white),
                            SizedBox(width: 3),
                            Text(
                              'PREMIUM',
                              style: TextStyle(fontSize: 8, color: Colors.white, fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title ?? 'Untitled E-Book',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: theme.colorScheme.onSurface),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item.author ?? 'Unknown Author',
                      style: TextStyle(fontSize: 10, color: theme.disabledColor),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          item.isFree == true ? 'GRATIS' : 'Rp ${_fmtCurrency(item.price)}',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.successColor,
                          ),
                        ),
                        if ((item.averageRating ?? 0) > 0)
                          Row(
                            children: [
                              Icon(Remix.star_fill, size: 10, color: AppTheme.orange),
                              const SizedBox(width: 2),
                              Text(
                                item.averageRating!.toStringAsFixed(1),
                                style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
