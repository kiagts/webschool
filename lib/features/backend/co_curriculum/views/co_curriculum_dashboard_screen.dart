import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/themes/app_theme.dart';
import 'package:skulhub/features/backend/co_curriculum/views/co_curriculum_detail_screen.dart';
import 'package:skulhub/features/backend/co_curriculum/views/co_curriculum_form_screen.dart';
import 'package:skulhub/features/backend/co_curriculum/views/co_curriculum_management_screen.dart';
import 'package:skulhub/models/co_curriculum/co_curriculum_extended_model.dart';
import 'package:skulhub/models/co_curriculum/co_curriculum_model.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import '../controllers/co_curriculum_certificate_pdf_builder.dart';
import '../controllers/co_curriculum_dashboard_controller.dart';

class CoCurriculumDashboardScreen extends StatefulWidget {
  const CoCurriculumDashboardScreen({super.key});

  @override
  State<CoCurriculumDashboardScreen> createState() => _CoCurriculumDashboardScreenState();
}

class _CoCurriculumDashboardScreenState extends State<CoCurriculumDashboardScreen> {
  late final CoCurriculumDashboardController controller;
  final TextEditingController _searchTX = TextEditingController();
  final TextEditingController _certSearchTX = TextEditingController();

  static const Color _blueAccent = Color(0xFF5B8DEF);
  static const Color _emeraldAccent = Color(0xFF10B981);
  static const Color _amberAccent = Color(0xFFF59E0B);
  static const Color _roseAccent = Color(0xFFEF4444);
  static const Color _violetAccent = Color(0xFF8B5CF6);
  static const Color _tealAccent = Color(0xFF14B8A6);
  static const Color _slateAccent = Color(0xFF64748B);

  @override
  void initState() {
    super.initState();
    controller = Get.isRegistered<CoCurriculumDashboardController>() ? Get.find<CoCurriculumDashboardController>() : Get.put(CoCurriculumDashboardController());
  }

  @override
  void dispose() {
    _searchTX.dispose();
    _certSearchTX.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final bool isTablet = ResponsiveBuilder.isTablet(context);
    final bool isMobile = ResponsiveBuilder.isMobile(context);
    final theme = Theme.of(context);
    final double pagePadding = isDesktop ? 24 : (isTablet ? 20 : 16);
    final double bottomClearance = MediaQuery.of(context).padding.bottom + (isMobile ? 108 : 36);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SizedBox.expand(
        child: Container(
          width: double.infinity,
          height: double.infinity,
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            border: isDesktop ? Border.all(color: theme.dividerColor.withOpacity(0.04), width: 1.0) : null,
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
            child: Obx(() {
              if (controller.isLoading.value) {
                return const Center(child: LoadingAnimationWidget());
              }

              return RefreshIndicator(
                color: _blueAccent,
                onRefresh: () => controller.loadDashboardData(forceRefresh: true),
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                  padding: EdgeInsets.fromLTRB(pagePadding, pagePadding, pagePadding, bottomClearance),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildCompactHeader(context, isMobile: isMobile),
                      const SizedBox(height: 16),
                      _buildKpiGrid(context, isMobile: isMobile),
                      const SizedBox(height: 16),
                      _buildTabStrip(context),
                      const SizedBox(height: 14),
                      _buildActiveTabContent(context, isDesktop: isDesktop, isMobile: isMobile),
                    ],
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // 1. COMPACT HEADER (TANPA LEADING ICON + TOMBOL RINGKAS SATU BARIS DI MOBILE)
  // ===========================================================================
  Widget _buildCompactHeader(BuildContext context, {required bool isMobile}) {
    final titleBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppHelper.translate('cc_hub_title'),
          style: TextStyle(
            fontSize: isMobile ? 15.5 : 17.5,
            fontWeight: FontWeight.w600,
            color: AppTheme.textMain(context),
            letterSpacing: -0.2,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          AppHelper.translate('cc_hub_subtitle'),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 11.5, color: AppTheme.textSub(context)),
        ),
      ],
    );

    if (isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: titleBlock),
              const SizedBox(width: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildTintedIconBtn(
                    context,
                    icon: Remix.qr_scan_2_line,
                    tooltip: AppHelper.translate('cc_verify_cert_btn'),
                    accent: _violetAccent,
                    onTap: () => _showVerifyCertificateDialog(context),
                  ),
                  if (controller.isAdmin) ...[
                    const SizedBox(width: 5),
                    _buildTintedIconBtn(
                      context,
                      icon: Remix.settings_4_line,
                      tooltip: AppHelper.translate('cc_manage_all_btn'),
                      accent: _tealAccent,
                      onTap: () async {
                        await AppRoutes.pushGlobalScreen(child: const CoCurriculumManagementScreen());
                        controller.loadDashboardData(forceRefresh: true);
                      },
                    ),
                    const SizedBox(width: 5),
                    _buildTintedIconBtn(
                      context,
                      icon: Remix.add_line,
                      tooltip: AppHelper.translate('cc_add_program'),
                      filledColor: _blueAccent,
                      onTap: () async {
                        await AppRoutes.pushGlobalScreen(child: const CoCurriculumFormScreen());
                        controller.loadDashboardData(forceRefresh: true);
                      },
                    ),
                  ],
                  const SizedBox(width: 5),
                  _buildIconOnlyBtn(
                    context,
                    icon: Remix.refresh_line,
                    tooltip: AppHelper.translate('refresh'),
                    onTap: () => controller.loadDashboardData(forceRefresh: true),
                  ),
                ],
              ),
            ],
          ),
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: titleBlock),
        const SizedBox(width: 12),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            _buildCompactBtn(
              context,
              icon: Remix.qr_scan_2_line,
              label: AppHelper.translate('cc_verify_cert_btn'),
              accent: _violetAccent,
              onTap: () => _showVerifyCertificateDialog(context),
            ),
            if (controller.isAdmin) ...[
              _buildCompactBtn(
                context,
                icon: Remix.settings_4_line,
                label: AppHelper.translate('cc_manage_all_btn'),
                accent: _tealAccent,
                onTap: () async {
                  await AppRoutes.pushGlobalScreen(child: const CoCurriculumManagementScreen());
                  controller.loadDashboardData(forceRefresh: true);
                },
              ),
              _buildCompactBtn(
                context,
                icon: Remix.add_line,
                label: AppHelper.translate('cc_add_program'),
                filledColor: _blueAccent,
                onTap: () async {
                  await AppRoutes.pushGlobalScreen(child: const CoCurriculumFormScreen());
                  controller.loadDashboardData(forceRefresh: true);
                },
              ),
            ],
            _buildIconOnlyBtn(
              context,
              icon: Remix.refresh_line,
              tooltip: AppHelper.translate('refresh'),
              onTap: () => controller.loadDashboardData(forceRefresh: true),
            ),
          ],
        ),
      ],
    );
  }

  // ===========================================================================
  // 2. COMPACT KPI GRID (2x2 MOBILE / 4-COL DESKTOP)
  // ===========================================================================
  Widget _buildKpiGrid(BuildContext context, {required bool isMobile}) {
    final cards = [
      _buildKpiCard(
        context,
        title: AppHelper.translate('cc_total_programs'),
        value: '${controller.totalActivities.value}',
        subtitle: '${controller.activeActivitiesCount.value} ${AppHelper.translate("active")}',
        icon: Remix.award_line,
        accent: _blueAccent,
        onTap: () => controller.activeTab.value = 0,
      ),
      _buildKpiCard(
        context,
        title: AppHelper.translate('cc_total_participants'),
        value: '${controller.totalParticipants.value}',
        subtitle: '${controller.uniqueCategories.length} ${AppHelper.translate("category")}',
        icon: Remix.group_line,
        accent: _emeraldAccent,
        onTap: () => controller.activeTab.value = 2,
      ),
      _buildKpiCard(
        context,
        title: AppHelper.translate('cc_total_steps'),
        value: '${controller.totalStepsCount.value}',
        subtitle: AppHelper.translate('cc_syllabus_modules'),
        icon: Remix.book_open_line,
        accent: _amberAccent,
        onTap: () => controller.activeTab.value = 0,
      ),
      _buildKpiCard(
        context,
        title: controller.isStudent ? AppHelper.translate('cc_my_certificates') : AppHelper.translate('cc_issued_certificates'),
        value: '${controller.totalCertificatesCount.value}',
        subtitle: AppHelper.translate('cc_verified_digital_certs'),
        icon: Remix.shield_check_line,
        accent: _violetAccent,
        onTap: () => controller.activeTab.value = 1,
      ),
    ];

    if (isMobile) {
      return Column(
        children: [
          Row(
            children: [
              Expanded(child: cards[0]),
              const SizedBox(width: 8),
              Expanded(child: cards[1]),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: cards[2]),
              const SizedBox(width: 8),
              Expanded(child: cards[3]),
            ],
          ),
        ],
      );
    }

    return Row(
      children: [
        for (int i = 0; i < cards.length; i++) ...[
          if (i > 0) const SizedBox(width: 10),
          Expanded(child: cards[i]),
        ],
      ],
    );
  }

  Widget _buildKpiCard(
    BuildContext context, {
    required String title,
    required String value,
    required String subtitle,
    required IconData icon,
    required Color accent,
    VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        decoration: BoxDecoration(
          color: AppTheme.subtleBg(context),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppTheme.borderColor(context), width: 0.85),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(5.5),
                  decoration: BoxDecoration(color: accent.withOpacity(0.11), borderRadius: BorderRadius.circular(7)),
                  child: Icon(icon, size: 14, color: accent),
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: AppTheme.textSub(context)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              value,
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: AppTheme.textMain(context), letterSpacing: -0.3),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 10.5, color: AppTheme.textSub(context)),
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // 3. HORIZONTAL PILL TAB STRIP
  // ===========================================================================
  Widget _buildTabStrip(BuildContext context) {
    final tabs = [
      (idx: 0, icon: Remix.apps_2_line, label: '${AppHelper.translate("cc_tab_programs")} (${controller.filteredActivities.length})'),
      (idx: 1, icon: Remix.medal_line, label: '${controller.isStudent ? AppHelper.translate("cc_my_certificates") : AppHelper.translate("cc_tab_certificates")} (${controller.filteredCertificates.length})'),
      (idx: 2, icon: Remix.pie_chart_2_line, label: AppHelper.translate('cc_tab_analytics')),
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        children: tabs.map((t) {
          final isSel = controller.activeTab.value == t.idx;
          return Padding(
            padding: const EdgeInsets.only(right: 6),
            child: InkWell(
              borderRadius: BorderRadius.circular(9),
              onTap: () => controller.activeTab.value = t.idx,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7.5),
                decoration: BoxDecoration(
                  color: isSel ? _blueAccent : AppTheme.cardBg(context),
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(
                    color: isSel ? _blueAccent : AppTheme.borderColor(context),
                    width: 0.85,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(t.icon, size: 13.5, color: isSel ? Colors.white : AppTheme.textSub(context)),
                    const SizedBox(width: 6),
                    Text(
                      t.label,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: isSel ? FontWeight.w600 : FontWeight.w500,
                        color: isSel ? Colors.white : AppTheme.textMain(context),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildActiveTabContent(BuildContext context, {required bool isDesktop, required bool isMobile}) {
    switch (controller.activeTab.value) {
      case 1:
        return _buildCertificatesTab(context, isDesktop: isDesktop);
      case 2:
        return _buildAnalyticsTab(context, isDesktop: isDesktop);
      default:
        return _buildProgramsTab(context, isDesktop: isDesktop, isMobile: isMobile);
    }
  }

  // ===========================================================================
  // TAB 0: DAFTAR PROGRAM / EKSTRAKURIKULER / SCHOOL CLUBS
  // ===========================================================================
  Widget _buildProgramsTab(BuildContext context, {required bool isDesktop, required bool isMobile}) {
    final list = controller.filteredActivities;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Compact Filter Card
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: AppTheme.cardBg(context),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppTheme.borderColor(context), width: 0.85),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _searchTX,
                onChanged: (v) {
                  controller.searchQuery.value = v;
                  controller.applyFilters();
                },
                style: TextStyle(fontSize: 12, color: AppTheme.textMain(context)),
                decoration: _compactSearchDeco(context, AppHelper.translate('cc_search_programs_hint')),
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Row(
                  children: [
                    _buildSelectablePill(
                      context,
                      label: AppHelper.translate('all'),
                      selected: controller.selectedCategory.value == 'all',
                      onTap: () {
                        controller.selectedCategory.value = 'all';
                        controller.applyFilters();
                      },
                    ),
                    for (final cat in controller.uniqueCategories) ...[
                      const SizedBox(width: 6),
                      _buildSelectablePill(
                        context,
                        label: cat,
                        selected: controller.selectedCategory.value == cat,
                        onTap: () {
                          controller.selectedCategory.value = cat;
                          controller.applyFilters();
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (list.isEmpty)
          _buildEmptyStateCard(context, icon: Remix.award_line, text: AppHelper.translate('cc_empty_programs'))
        else if (isDesktop)
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 430,
              mainAxisExtent: 158,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
            ),
            itemCount: list.length,
            itemBuilder: (context, idx) => _buildProgramCard(context, list[idx]),
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: list.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, idx) => _buildProgramCard(context, list[idx]),
          ),
      ],
    );
  }

  Widget _buildProgramCard(BuildContext context, CoCurriculumModel item) {
    final int stepsCnt = controller.stepsCountByProgram[item.id ?? ''] ?? 0;
    final int certsCnt = controller.certsCountByProgram[item.id ?? ''] ?? 0;
    final bool isJoined = controller.isJoinedByCurrentStudent(item.id);
    final bool isSup = controller.isSupervisedByCurrentUser(item);

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () async {
        if (item.id == null) return;
        await AppRoutes.pushGlobalScreen(child: CoCurriculumDetailScreen(coCurriculumId: item.id!));
        controller.loadDashboardData(forceRefresh: true);
      },
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppTheme.subtleBg(context),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppTheme.borderColor(context), width: 0.85),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: AppHelper.getBgImageColor(item.id),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Center(
                    child: Text(
                      AppHelper.getInitials(item.name),
                      style: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.textMain(context)),
                      ),
                      const SizedBox(height: 3),
                      Wrap(
                        spacing: 5,
                        runSpacing: 4,
                        children: [
                          _buildBadge(item.category, _blueAccent),
                          _buildBadge(
                            item.isActive ? AppHelper.translate('active') : AppHelper.translate('inactive'),
                            item.isActive ? _emeraldAccent : _slateAccent,
                          ),
                          if (isJoined) _buildBadge(AppHelper.translate('cc_joined_badge'), _tealAccent),
                          if (!controller.isStudent && isSup) _buildBadge(AppHelper.translate('cc_mentor_badge'), _violetAccent),
                        ],
                      ),
                    ],
                  ),
                ),
                Icon(Remix.arrow_right_s_line, size: 18, color: AppTheme.textSub(context)),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Icon(Remix.time_line, size: 12.5, color: AppTheme.textSub(context)),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    '${item.schedule?.isNotEmpty == true ? item.schedule : "-"}  •  ${item.location?.isNotEmpty == true ? item.location : "-"}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, color: AppTheme.textSub(context)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Divider(height: 1, color: AppTheme.borderColor(context)),
            const SizedBox(height: 8),
            Row(
              children: [
                _buildMiniMetric(context, Remix.group_line, '${item.participantsCount} ${AppHelper.translate("cc_members_short")}'),
                const SizedBox(width: 12),
                _buildMiniMetric(context, Remix.book_open_line, '$stepsCnt ${AppHelper.translate("cc_steps_short")}'),
                const SizedBox(width: 12),
                _buildMiniMetric(context, Remix.shield_check_line, '$certsCnt ${AppHelper.translate("cc_certs_short")}'),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMiniMetric(BuildContext context, IconData icon, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 12.5, color: AppTheme.textSub(context)),
        const SizedBox(width: 4),
        Text(
          text,
          style: TextStyle(fontSize: 10.8, fontWeight: FontWeight.w500, color: AppTheme.textMain(context)),
        ),
      ],
    );
  }

  // ===========================================================================
  // TAB 1: SERTIFIKAT TERPERCAYA (DOWNLOAD SISWA + REGISTRY + VERIFIKASI QR)
  // ===========================================================================
  Widget _buildCertificatesTab(BuildContext context, {required bool isDesktop}) {
    final certs = controller.filteredCertificates;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: AppTheme.cardBg(context),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppTheme.borderColor(context), width: 0.85),
          ),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _certSearchTX,
                  onChanged: (v) {
                    controller.certSearchQuery.value = v;
                    controller.applyCertFilters();
                  },
                  style: TextStyle(fontSize: 12, color: AppTheme.textMain(context)),
                  decoration: _compactSearchDeco(context, AppHelper.translate('cc_search_certs_hint')),
                ),
              ),
              const SizedBox(width: 8),
              _buildCompactBtn(
                context,
                icon: Remix.qr_scan_2_line,
                label: AppHelper.translate('cc_verify_cert_btn'),
                accent: _violetAccent,
                onTap: () => _showVerifyCertificateDialog(context),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        if (certs.isEmpty)
          _buildEmptyStateCard(context, icon: Remix.medal_line, text: AppHelper.translate('cc_empty_certificates'))
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: certs.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, idx) => _buildCertificateRowCard(context, certs[idx]),
          ),
      ],
    );
  }

  Widget _buildCertificateRowCard(BuildContext context, CoCurriculumCertificateModel cert) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.cardBg(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: cert.isValid ? AppTheme.borderColor(context) : _roseAccent.withOpacity(0.4),
          width: 0.85,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 5,
            runSpacing: 5,
            children: [
              _buildBadge(cert.certificateNumber, _blueAccent),
              _buildBadge(cert.verificationCode, _violetAccent),
              _buildBadge(
                cert.isValid ? AppHelper.translate('cc_cert_valid') : AppHelper.translate('cc_cert_revoked_badge'),
                cert.isValid ? _emeraldAccent : _roseAccent,
              ),
              _buildBadge(cert.predicate, _amberAccent),
            ],
          ),
          const SizedBox(height: 7),
          Text(
            '${cert.studentName}${cert.studentClass.isNotEmpty ? " (${cert.studentClass})" : ""}',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.textMain(context)),
          ),
          const SizedBox(height: 2),
          Text(
            '${cert.coCurriculumName} • ${AppHelper.translate("cc_attendance_short")}: ${cert.attendanceRatePct}% • ${AppHelper.translate("cc_issued_date")}: ${controller.formatDateMs(cert.issueDateMs)}',
            style: TextStyle(fontSize: 11, color: AppTheme.textSub(context)),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              if (cert.isValid)
                Obx(
                  () => _buildSmallChipAction(
                    context,
                    icon: Remix.download_2_line,
                    label: controller.isDownloadingCert.value ? 'PDF...' : AppHelper.translate('cc_download_pdf'),
                    color: _emeraldAccent,
                    onTap: controller.isDownloadingCert.value ? null : () => controller.downloadCertificatePdf(context, cert),
                  ),
                ),
              _buildSmallChipAction(
                context,
                icon: Remix.shield_check_line,
                label: AppHelper.translate('cc_view_trust_proof'),
                color: _violetAccent,
                onTap: () => _showCertificateTrustDialog(context, cert),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // TAB 2: ANALITIK CO-CURRICULUM
  // ===========================================================================
  Widget _buildAnalyticsTab(BuildContext context, {required bool isDesktop}) {
    final catMap = controller.participationByCategory;
    final palette = [_blueAccent, _emeraldAccent, _amberAccent, _violetAccent, _tealAccent, _roseAccent];
    final entries = catMap.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final int totalP = entries.fold(0, (s, e) => s + e.value);

    final donutCard = Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.cardBg(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.borderColor(context), width: 0.85),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppHelper.translate('cc_participation_by_category'),
            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppTheme.textMain(context)),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              SizedBox(
                width: 132,
                height: 132,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    PieChart(
                      PieChartData(
                        sectionsSpace: 2,
                        centerSpaceRadius: 42,
                        sections: totalP == 0
                            ? [PieChartSectionData(value: 1, color: AppTheme.subtleBg(context), radius: 18, showTitle: false)]
                            : [
                                for (int i = 0; i < entries.length; i++)
                                  PieChartSectionData(
                                    value: entries[i].value.toDouble(),
                                    color: palette[i % palette.length],
                                    radius: 18,
                                    showTitle: false,
                                  ),
                              ],
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '$totalP',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppTheme.textMain(context)),
                        ),
                        Text(AppHelper.translate('cc_members_short'), style: TextStyle(fontSize: 10, color: AppTheme.textSub(context))),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (entries.isEmpty)
                      Text(AppHelper.translate('cc_empty_programs'), style: TextStyle(fontSize: 11, color: AppTheme.textSub(context)))
                    else
                      for (int i = 0; i < entries.length; i++)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 7),
                          child: Row(
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(color: palette[i % palette.length], borderRadius: BorderRadius.circular(2.5)),
                              ),
                              const SizedBox(width: 7),
                              Expanded(
                                child: Text(
                                  entries[i].key,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 11, color: AppTheme.textMain(context)),
                                ),
                              ),
                              Text(
                                '${entries[i].value}',
                                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppTheme.textMain(context)),
                              ),
                            ],
                          ),
                        ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );

    final topProgs = controller.filteredActivities.toList()..sort((a, b) => b.participantsCount.compareTo(a.participantsCount));
    final int maxMembers = topProgs.isNotEmpty && topProgs.first.participantsCount > 0 ? topProgs.first.participantsCount : 1;

    final rankingCard = Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.cardBg(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.borderColor(context), width: 0.85),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppHelper.translate('cc_top_programs'),
            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppTheme.textMain(context)),
          ),
          const SizedBox(height: 12),
          if (topProgs.isEmpty)
            Text(AppHelper.translate('cc_empty_programs'), style: TextStyle(fontSize: 11, color: AppTheme.textSub(context)))
          else
            for (final p in topProgs.take(6)) ...[
              Row(
                children: [
                  Expanded(
                    child: Text(
                      p.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11, color: AppTheme.textMain(context)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${p.participantsCount} ${AppHelper.translate("cc_members_short")}',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppTheme.textMain(context)),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: (p.participantsCount / maxMembers).clamp(0.0, 1.0),
                  minHeight: 5.5,
                  backgroundColor: AppTheme.subtleBg(context),
                  valueColor: const AlwaysStoppedAnimation<Color>(_blueAccent),
                ),
              ),
              const SizedBox(height: 8),
            ],
        ],
      ),
    );

    if (isDesktop) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: donutCard),
          const SizedBox(width: 12),
          Expanded(child: rankingCard),
        ],
      );
    }
    return Column(children: [donutCard, const SizedBox(height: 10), rankingCard]);
  }

  // ===========================================================================
  // DIALOG VERIFIKASI KEASLIAN SERTIFIKAT (SCAN QR ATAU INPUT KODE)
  // ===========================================================================
  void _showVerifyCertificateDialog(BuildContext context) {
    final codeTX = TextEditingController();
    final useCamVN = ValueNotifier<bool>(false);
    final resultVN = ValueNotifier<CoCurriculumCertificateModel?>(null);
    final checkedVN = ValueNotifier<bool>(false);

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.cardBg(ctx),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: Text(AppHelper.translate('cc_verify_cert_title'), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
        content: SizedBox(
          width: 410,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: codeTX,
                  style: TextStyle(fontSize: 12, color: AppTheme.textMain(ctx)),
                  decoration: _compactSearchDeco(ctx, AppHelper.translate('cc_verify_code_hint'), icon: Remix.shield_check_line),
                  onSubmitted: (val) async {
                    resultVN.value = await controller.verifyCertificateAsync(val);
                    checkedVN.value = true;
                  },
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    _buildCompactBtn(
                      ctx,
                      icon: Remix.search_line,
                      label: AppHelper.translate('cc_verify_now_btn'),
                      filledColor: _blueAccent,
                      onTap: () async {
                        resultVN.value = await controller.verifyCertificateAsync(codeTX.text);
                        checkedVN.value = true;
                      },
                    ),
                    const SizedBox(width: 6),
                    ValueListenableBuilder<bool>(
                      valueListenable: useCamVN,
                      builder: (_, camOn, __) => _buildCompactBtn(
                        ctx,
                        icon: camOn ? Remix.camera_off_line : Remix.camera_line,
                        label: camOn ? AppHelper.translate('close') : AppHelper.translate('cc_scan_qr_btn'),
                        accent: _violetAccent,
                        onTap: () => useCamVN.value = !camOn,
                      ),
                    ),
                  ],
                ),
                ValueListenableBuilder<bool>(
                  valueListenable: useCamVN,
                  builder: (_, camOn, __) {
                    if (!camOn) return const SizedBox.shrink();
                    return Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: SizedBox(
                        height: 200,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: MobileScanner(
                            onDetect: (cap) async {
                              final raw = cap.barcodes.firstOrNull?.rawValue ?? '';
                              if (raw.isNotEmpty) {
                                codeTX.text = raw;
                                useCamVN.value = false;
                                resultVN.value = await controller.verifyCertificateAsync(raw);
                                checkedVN.value = true;
                              }
                            },
                          ),
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 12),
                ValueListenableBuilder<bool>(
                  valueListenable: checkedVN,
                  builder: (_, checked, __) {
                    if (!checked) return const SizedBox.shrink();
                    return ValueListenableBuilder<CoCurriculumCertificateModel?>(
                      valueListenable: resultVN,
                      builder: (_, cert, __) {
                        if (cert == null) {
                          return Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: _roseAccent.withOpacity(0.10),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: _roseAccent.withOpacity(0.35)),
                            ),
                            child: Text(
                              AppHelper.translate('cc_cert_not_found'),
                              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500, color: _roseAccent),
                            ),
                          );
                        }
                        final ok = cert.isValid;
                        final col = ok ? _emeraldAccent : _roseAccent;
                        return Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(11),
                          decoration: BoxDecoration(
                            color: col.withOpacity(0.08),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: col.withOpacity(0.35)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(ok ? Remix.ri_verified_badge_line : Remix.close_circle_line, size: 16, color: col),
                                  const SizedBox(width: 6),
                                  Text(
                                    ok ? AppHelper.translate('cc_cert_authentic') : AppHelper.translate('cc_cert_revoked_badge'),
                                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: col),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '${cert.studentName} • ${cert.coCurriculumName}',
                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppTheme.textMain(ctx)),
                              ),
                              Text('No: ${cert.certificateNumber} • ${cert.predicate}', style: TextStyle(fontSize: 11, color: AppTheme.textSub(ctx))),
                              Text('Hash: ${cert.integrityHash}', style: TextStyle(fontSize: 10.5, color: AppTheme.textSub(ctx))),
                              Text('${AppHelper.translate("cc_issued_date")}: ${controller.formatDateMs(cert.issueDateMs)} (${cert.issuedByName})', style: TextStyle(fontSize: 10.5, color: AppTheme.textSub(ctx))),
                            ],
                          ),
                        );
                      },
                    );
                  },
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(AppHelper.translate('close'), style: const TextStyle(fontSize: 11.5)),
          ),
        ],
      ),
    );
  }

  void _showCertificateTrustDialog(BuildContext context, CoCurriculumCertificateModel cert) {
    final matrix = CoCurriculumQrEncoder.encode(cert.qrPayload);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.cardBg(ctx),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: Text(AppHelper.translate('cc_view_trust_proof'), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
        content: SizedBox(
          width: 360,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppTheme.borderColor(ctx)),
                ),
                child: SizedBox(
                  width: 140,
                  height: 140,
                  child: CustomPaint(painter: _DashCertQrPainter(matrix)),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                cert.studentName,
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: AppTheme.textMain(ctx)),
              ),
              Text(cert.coCurriculumName, style: TextStyle(fontSize: 11.5, color: AppTheme.textSub(ctx))),
              const SizedBox(height: 8),
              _buildBadge(cert.certificateNumber, _blueAccent),
              const SizedBox(height: 4),
              Text(
                'Verify: ${cert.verificationCode}',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppTheme.textMain(ctx)),
              ),
              Text('Hash: ${cert.integrityHash}', style: TextStyle(fontSize: 10.5, color: AppTheme.textSub(ctx))),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(AppHelper.translate('close'), style: const TextStyle(fontSize: 11.5)),
          ),
          if (cert.isValid)
            _buildCompactBtn(
              ctx,
              icon: Remix.download_2_line,
              label: AppHelper.translate('cc_download_pdf'),
              filledColor: _emeraldAccent,
              onTap: () {
                Navigator.pop(ctx);
                controller.downloadCertificatePdf(context, cert);
              },
            ),
        ],
      ),
    );
  }

  // ===========================================================================
  // COMPACT UI HELPERS (IDENTIK DENGAN SCHOOL FACILITY SCREEN)
  // ===========================================================================
  InputDecoration _compactSearchDeco(BuildContext context, String hint, {IconData icon = Remix.search_line}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w400, color: AppTheme.textSub(context)),
      prefixIcon: Icon(icon, size: 14.5, color: AppTheme.textSub(context)),
      isDense: true,
      filled: true,
      fillColor: AppTheme.subtleBg(context),
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(9),
        borderSide: BorderSide(color: AppTheme.borderColor(context), width: 0.85),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(9),
        borderSide: BorderSide(color: AppTheme.borderColor(context), width: 0.85),
      ),
    );
  }

  Widget _buildSelectablePill(BuildContext context, {required String label, required bool selected, required VoidCallback onTap}) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? _blueAccent.withOpacity(0.12) : AppTheme.subtleBg(context),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: selected ? _blueAccent.withOpacity(0.5) : AppTheme.borderColor(context), width: 0.85),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            color: selected ? _blueAccent : AppTheme.textSub(context),
          ),
        ),
      ),
    );
  }

  Widget _buildCompactBtn(
    BuildContext context, {
    required IconData icon,
    required String label,
    Color? accent,
    Color? filledColor,
    VoidCallback? onTap,
  }) {
    final bool isFilled = filledColor != null;
    final Color fg = isFilled ? Colors.white : (accent ?? AppTheme.textMain(context));
    final Color bg = isFilled ? filledColor : (accent?.withOpacity(0.09) ?? AppTheme.cardBg(context));
    final Color bd = isFilled ? filledColor : (accent?.withOpacity(0.32) ?? AppTheme.borderColor(context));
    return InkWell(
      borderRadius: BorderRadius.circular(9),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: bd, width: 0.85),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13.5, color: fg),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500, color: fg),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTintedIconBtn(
    BuildContext context, {
    required IconData icon,
    required String tooltip,
    Color? accent,
    Color? filledColor,
    required VoidCallback onTap,
  }) {
    final bool isFilled = filledColor != null;
    final Color fg = isFilled ? Colors.white : (accent ?? AppTheme.textMain(context));
    final Color bg = isFilled ? filledColor : (accent?.withOpacity(0.10) ?? AppTheme.cardBg(context));
    final Color bd = isFilled ? filledColor : (accent?.withOpacity(0.32) ?? AppTheme.borderColor(context));
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(9),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(7.5),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: bd, width: 0.85),
          ),
          child: Icon(icon, size: 15, color: fg),
        ),
      ),
    );
  }

  Widget _buildIconOnlyBtn(BuildContext context, {required IconData icon, required String tooltip, required VoidCallback onTap}) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(9),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(7.5),
          decoration: BoxDecoration(
            color: AppTheme.cardBg(context),
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: AppTheme.borderColor(context), width: 0.85),
          ),
          child: Icon(icon, size: 14.5, color: AppTheme.textSub(context)),
        ),
      ),
    );
  }

  Widget _buildSmallChipAction(BuildContext context, {required IconData icon, required String label, required Color color, VoidCallback? onTap}) {
    return InkWell(
      borderRadius: BorderRadius.circular(7),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: color.withOpacity(0.09),
          borderRadius: BorderRadius.circular(7),
          border: Border.all(color: color.withOpacity(0.28), width: 0.8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w500, color: color),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBadge(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6.5, vertical: 2.5),
      decoration: BoxDecoration(color: color.withOpacity(0.11), borderRadius: BorderRadius.circular(6)),
      child: Text(
        label,
        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: color),
      ),
    );
  }

  Widget _buildEmptyStateCard(BuildContext context, {required IconData icon, required String text}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 34, horizontal: 16),
      decoration: BoxDecoration(
        color: AppTheme.cardBg(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.borderColor(context), width: 0.85),
      ),
      child: Column(
        children: [
          Icon(icon, size: 30, color: AppTheme.textSub(context).withOpacity(0.55)),
          const SizedBox(height: 8),
          Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 11.5, color: AppTheme.textSub(context)),
          ),
        ],
      ),
    );
  }
}

class _DashCertQrPainter extends CustomPainter {
  final List<List<bool>> matrix;
  const _DashCertQrPainter(this.matrix);

  @override
  void paint(Canvas canvas, Size size) {
    final int n = matrix.length;
    if (n == 0) return;
    final double cell = size.width / n;
    final paint = Paint()..color = Colors.black;
    for (int r = 0; r < n; r++) {
      for (int c = 0; c < n; c++) {
        if (matrix[r][c]) {
          canvas.drawRect(Rect.fromLTWH(c * cell, r * cell, cell + 0.2, cell + 0.2), paint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashCertQrPainter oldDelegate) => oldDelegate.matrix != matrix;
}
