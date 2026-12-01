import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';

import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/models/student/student_point_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../controllers/student_point_recap_controller.dart';
import 'student_point_form_screen.dart';

/// Halaman Rekap & Kelola Poin Siswa (`StudentPointRecapScreen`).
///
/// Memiliki `AppBar` bersih seperti `CustomAttendanceRecapScreen` dan dipanggil dari
/// `StudentPointReportScreen`, `InstitutionAttendanceRecapScreen`, atau `CustomAttendanceRecapScreen`
/// menggunakan `AppRoutes.pushGlobalScreen`.
/// Dari halaman ini, petugas/admin dapat:
/// - Menambahkan atau mengubah catatan poin siswa ke `StudentPointFormScreen` melalui `AppRoutes.pushGlobalScreen`
/// - Mengevaluasi & memberikan Reward Streak Kehadiran dengan dialog panduan konfirmasi
/// - Menghapus catatan poin (Pilih Siswa Tertentu, Hapus Sesuai Filter Aktif, atau Hapus Seluruh Periode)
/// - Memuat daftar siswa besar dengan **Smart Lazy Load** tanpa lag.
class StudentPointRecapScreen extends StatefulWidget {
  final String? initialClassId;
  final DateTime? initialDate;

  const StudentPointRecapScreen({
    super.key,
    this.initialClassId,
    this.initialDate,
  });

  @override
  State<StudentPointRecapScreen> createState() => _StudentPointRecapScreenState();
}

class _StudentPointRecapScreenState extends State<StudentPointRecapScreen> {
  late final StudentPointRecapController controller;
  late final TextEditingController _searchTextController;
  late final String _controllerTag;
  bool _hasPopped = false;
  Timer? _debounceTimer;

  final ValueNotifier<bool> _isFabVisible = ValueNotifier(true);

  // --- REFINED MINIMALIST SOLID PALETTE (Tanpa tombol opacity rendah) ---
  final Color _primarySoft = const Color(0xFF4F46E5);
  final Color _colorPositive = const Color(0xFF10B981);
  final Color _colorNegative = const Color(0xFFF43F5E);
  final Color _colorSkipping = const Color(0xFFF59E0B);
  final Color _colorAbsentSchool = const Color(0xFF64748B);
  final Color _colorCounseling = const Color(0xFF8B5CF6);

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _scaffoldBg => _isDark ? Theme.of(context).scaffoldBackgroundColor : const Color(0xFFF8FAFC);
  Color get _borderColor => _isDark ? const Color(0xFF2D3748) : const Color(0xFFE2E8F0);
  Color get _textPrimary => Theme.of(context).colorScheme.onSurface;
  Color get _textSecondary => _isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

  @override
  void initState() {
    super.initState();
    _controllerTag = 'student_point_recap_${DateTime.now().microsecondsSinceEpoch}_$hashCode';
    controller = Get.put(
      StudentPointRecapController(
        context: context,
        initialClassId: widget.initialClassId,
        initialDate: widget.initialDate,
      ),
      tag: _controllerTag,
    );
    _searchTextController = TextEditingController(
      text: controller.searchQuery.value,
    );
  }

  void _safePop() {
    if (_hasPopped || !mounted) return;
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) return;
    if (Navigator.of(context).canPop()) {
      _hasPopped = true;
      FocusScope.of(context).unfocus();
      Navigator.of(context).pop();
    }
  }

  @override
  void dispose() {
    final tag = _controllerTag;
    _debounceTimer?.cancel();
    _searchTextController.dispose();
    _isFabVisible.dispose();
    super.dispose();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (Get.isRegistered<StudentPointRecapController>(tag: tag)) {
        Get.delete<StudentPointRecapController>(tag: tag, force: true);
      }
    });
  }

  void _onSearchTextChanged(String text) {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 220), () {
      controller.searchQuery.value = text;
    });
  }

  String _fmtNum(double v) {
    return v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);
  }

  Color _statusTierColor(String code) {
    switch (code) {
      case 'exemplary':
      case 'discipline_star':
        return _colorPositive;
      case 'sp3':
      case 'sp2':
        return _colorNegative;
      case 'sp1':
        return _colorSkipping;
      case 'warning':
      case 'counseling':
        return _colorCounseling;
      default:
        return _primarySoft;
    }
  }

  String _pointModeLabel(String mode) {
    switch (mode) {
      case 'credit_score':
        return AppHelper.translate('point_mode_credit_score');
      case 'net_offset':
        return AppHelper.translate('point_mode_net_offset');
      default:
        return AppHelper.translate('point_mode_separate');
    }
  }

  String _typeLabel(StudentPointType type) {
    switch (type) {
      case StudentPointType.attendance:
        return AppHelper.translate('point_type_attendance');
      case StudentPointType.achievement:
        return AppHelper.translate('point_type_achievement');
      case StudentPointType.sanction:
        return AppHelper.translate('point_type_sanction');
      case StudentPointType.academic:
        return AppHelper.translate('point_type_academic');
      case StudentPointType.extracurricular:
        return AppHelper.translate('point_type_extracurricular');
      case StudentPointType.competition:
        return AppHelper.translate('point_type_competition');
      case StudentPointType.custom:
        return AppHelper.translate('point_type_custom');
    }
  }

  /// Membuka `StudentPointFormScreen` menggunakan `AppRoutes.pushGlobalScreen`
  Future<void> _openPointForm({
    StudentPointDirection initialDirection = StudentPointDirection.positive,
    StudentPointType? initialType,
    String? preselectedStudentId,
    String? initialClassId,
    StudentPointModel? existingPointRecord,
  }) async {
    final saved = await AppRoutes.pushGlobalScreen<bool>(
      child: StudentPointFormScreen(
        initialDirection: initialDirection,
        initialType: initialType,
        initialClassId: initialClassId ?? controller.selectedClassId.value,
        initialDate: controller.endDate.value,
        preselectedStudentId: preselectedStudentId,
        existingPointRecord: existingPointRecord,
      ),
    );
    if (saved == true && mounted) {
      await controller.fetchPointRecords();
    }
  }

  // ===========================================================================
  // 1. MAIN BUILD DENGAN APPBAR SEPERTI CUSTOM ATTENDANCE RECAP SCREEN
  // ===========================================================================
  @override
  Widget build(BuildContext context) {
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final bool isMobile = !isDesktop;

    return Scaffold(
      backgroundColor: _scaffoldBg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(color: _textPrimary),
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Remix.arrow_left_s_line, size: 22),
          onPressed: _safePop,
        ),
        title: Obx(() {
          final modeLabel = _pointModeLabel(
            controller.globalPolicy.value.pointCalculationMode,
          );
          final clsLabel = controller.selectedClassNameLabel ?? AppHelper.translate('all_classes');
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                AppHelper.translate('student_point_recap_title'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: _textPrimary,
                ),
              ),
              Text(
                "$clsLabel • $modeLabel",
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: _primarySoft,
                ),
              ),
            ],
          );
        }),
        actions: [
          if (controller.canManagePoints)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Center(
                child: DynamicButton(
                  onTap: () => _openPointForm(),
                  backgroundColor: _primarySoft,
                  borderRadius: BorderRadius.circular(8),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  builder: (_) => Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(EvaIcons.plus, size: 14, color: Colors.white),
                      const SizedBox(width: 4),
                      Text(
                        AppHelper.translate('give_student_point_btn'),
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
      floatingActionButton: isMobile && controller.canManagePoints
          ? ValueListenableBuilder<bool>(
              valueListenable: _isFabVisible,
              builder: (context, isVisible, child) {
                return AnimatedSlide(
                  offset: isVisible ? Offset.zero : const Offset(0, 2.5),
                  duration: const Duration(milliseconds: 260),
                  curve: Curves.easeOutCubic,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 16.0),
                    child: FloatingActionButton.extended(
                      onPressed: () => _openPointForm(),
                      backgroundColor: _primarySoft,
                      foregroundColor: Colors.white,
                      elevation: 2,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      icon: const Icon(EvaIcons.plus, size: 17),
                      label: Text(
                        AppHelper.translate('give_student_point_btn'),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                );
              },
            )
          : null,
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000),
          child: Container(
            height: double.infinity,
            margin: EdgeInsets.symmetric(horizontal: isDesktop ? 24 : 0),
            decoration: BoxDecoration(
              color: _cardBg,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(24),
              ),
              border: Border.all(color: _borderColor, width: 1),
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(24),
              ),
              child: Obx(() {
                final visibleList = controller.displayedStudentSummaries.toList();
                final totalSummariesCount = controller.studentSummaries.length;
                final hasMore = totalSummariesCount > visibleList.length;
                final isGroupedMode = controller.smartViewMode.value == 'by_class';

                return NotificationListener<ScrollNotification>(
                  onNotification: (notification) {
                    if (notification.metrics.axis != Axis.vertical) {
                      return false;
                    }

                    if (notification is UserScrollNotification) {
                      if (notification.direction == ScrollDirection.reverse) {
                        if (_isFabVisible.value) _isFabVisible.value = false;
                      } else if (notification.direction == ScrollDirection.forward) {
                        if (!_isFabVisible.value) _isFabVisible.value = true;
                      }
                    }

                    // Big Data Smart Lazy Load Trigger
                    if (notification.metrics.pixels >= notification.metrics.maxScrollExtent - 240) {
                      controller.loadMoreSummaries();
                    }
                    return false;
                  },
                  child: CustomScrollView(
                    physics: const BouncingScrollPhysics(),
                    slivers: [
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            isMobile ? 16 : 24,
                            18,
                            isMobile ? 16 : 24,
                            12,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildTopActionRow(isMobile),
                              const SizedBox(height: 14),
                              _buildCatchyAnalyticsSection(isMobile),
                              const SizedBox(height: 12),
                              _buildSmartToolbarAndFilters(isMobile),
                              if (controller.isSelectionMode.value) ...[
                                const SizedBox(height: 12),
                                _buildMultiSelectBanner(),
                              ],
                            ],
                          ),
                        ),
                      ),
                      if (!isMobile && !isGroupedMode)
                        SliverPersistentHeader(
                          pinned: true,
                          delegate: _StickyTableHeaderDelegate(
                            height: 40.0,
                            child: _buildTableHeader(),
                          ),
                        ),
                      if (controller.isLoading.value)
                        const SliverToBoxAdapter(
                          child: Padding(
                            padding: EdgeInsets.all(40),
                            child: LoadingAnimationWidget(),
                          ),
                        )
                      else if (visibleList.isEmpty)
                        SliverToBoxAdapter(child: _buildEmptyState())
                      else if (isGroupedMode)
                        _buildSmartGroupedClassSliver(isMobile)
                      else
                        SliverList(
                          delegate: SliverChildBuilderDelegate(
                            (context, index) {
                              final item = visibleList[index];
                              return isMobile ? _buildMobileRow(item) : _buildDesktopTableRow(item);
                            },
                            childCount: visibleList.length,
                          ),
                        ),
                      if (!controller.isLoading.value && hasMore)
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: EdgeInsets.fromLTRB(
                              isMobile ? 16 : 24,
                              12,
                              isMobile ? 16 : 24,
                              4,
                            ),
                            child: Center(
                              child: InkWell(
                                onTap: controller.loadMoreSummaries,
                                borderRadius: BorderRadius.circular(10),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _scaffoldBg,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: _borderColor),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Remix.arrow_down_circle_line,
                                        size: 15,
                                        color: _primarySoft,
                                      ),
                                      const SizedBox(width: 7),
                                      Text(
                                        "${AppHelper.translate('load_more_students_btn')} (${visibleList.length}/$totalSummariesCount)",
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w600,
                                          color: _primarySoft,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      if (controller.isLoadingMore.value)
                        const SliverToBoxAdapter(
                          child: Padding(
                            padding: EdgeInsets.symmetric(vertical: 16),
                            child: Center(child: LoadingAnimationWidget()),
                          ),
                        ),
                      SliverToBoxAdapter(
                        child: SizedBox(
                          height: isMobile ? MediaQuery.of(context).padding.bottom + 72 : 32,
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ),
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // 2. TOP ACTION ROW (PENCARIAN, EVALUASI STREAK, & HAPUS POIN - SOLID BUTTONS)
  // ===========================================================================
  Widget _buildTopActionRow(bool isMobile) {
    final theme = Theme.of(context);
    final hasRecords = controller.totalPeriodRecordsCount > 0;

    return Row(
      children: [
        Expanded(
          child: SizedBox(
            height: 36,
            child: TextField(
              controller: _searchTextController,
              onChanged: _onSearchTextChanged,
              decoration: AppDecoration.customInputDecoration(
                context,
                prefixIcon: Icon(
                  EvaIcons.searchOutline,
                  size: 15,
                  color: theme.disabledColor,
                ),
                suffixIcon: (_searchTextController.text.isNotEmpty)
                    ? InkWell(
                        onTap: () {
                          _searchTextController.clear();
                          controller.searchQuery.value = '';
                        },
                        child: Icon(
                          EvaIcons.closeCircle,
                          size: 14,
                          color: theme.disabledColor,
                        ),
                      )
                    : null,
                hintText: AppHelper.translate('search_student_or_nisn'),
              ),
              style: TextStyle(
                color: theme.colorScheme.onSurface,
                fontSize: 12,
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),

        // Tombol Evaluasi Streak (Solid Emerald)
        DynamicButton(
          onTap: controller.isEvaluatingStreaks.value ? null : () => _showStreakEvaluationConfirmDialog(),
          backgroundColor: _colorPositive,
          borderRadius: BorderRadius.circular(9),
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
          builder: (_) => Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 5,
            children: [
              const Icon(
                Remix.sparkling_2_line,
                size: 14,
                color: Colors.white,
              ),
              Text(
                isMobile ? "Streak" : AppHelper.translate('evaluate_streak_btn'),
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 11.5,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),

        // Tombol Kelola Hapus Poin (Solid Rose)
        if (controller.canDeletePoints && hasRecords) ...[
          const SizedBox(width: 6),
          DynamicButton(
            onTap: () => _showDeleteManagementBottomSheet(),
            backgroundColor: _colorNegative,
            borderRadius: BorderRadius.circular(9),
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
            builder: (_) => Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 5,
              children: [
                const Icon(
                  Remix.delete_bin_6_line,
                  size: 14,
                  color: Colors.white,
                ),
                if (!isMobile)
                  Text(
                    AppHelper.translate('delete'),
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 11.5,
                      color: Colors.white,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  // ===========================================================================
  // 3. CATCHY ANALYTICS GRAPH SECTION
  // ===========================================================================
  Widget _buildCatchyAnalyticsSection(bool isMobile) {
    final posPts = controller.grandTotalPositivePoints;
    final negPts = controller.grandTotalNegativePoints;
    final skippingCount = controller.totalSkippingActivityIncidents;
    final absentSchoolDays = controller.totalAbsentFromSchoolDays;
    final trend = controller.last7DaysPointTrend;

    return Container(
      padding: EdgeInsets.all(isMobile ? 14 : 18),
      decoration: BoxDecoration(
        color: _scaffoldBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: _buildMiniStatTile(
                  label: AppHelper.translate('positive_point_short'),
                  value: "+${_fmtNum(posPts)}",
                  color: _colorPositive,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildMiniStatTile(
                  label: AppHelper.translate('negative_point_short'),
                  value: "-${_fmtNum(negPts)}",
                  color: _colorNegative,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildMiniStatTile(
                  label: AppHelper.translate('filter_skipping_activity'),
                  value: "$skippingCount",
                  color: _colorSkipping,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildMiniStatTile(
                  label: AppHelper.translate('filter_absent_from_school'),
                  value: "$absentSchoolDays",
                  color: _colorAbsentSchool,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                AppHelper.translate('point_7days_trend_title'),
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: _textSecondary,
                ),
              ),
              Row(
                children: [
                  _buildLegendDot(
                    _colorPositive,
                    AppHelper.translate('positive_point_short'),
                  ),
                  const SizedBox(width: 10),
                  _buildLegendDot(
                    _colorNegative,
                    AppHelper.translate('negative_point_short'),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: isMobile ? 76 : 92,
            width: double.infinity,
            child: CustomPaint(
              painter: _PointTrendSplineChartPainter(
                points: trend,
                posColor: _colorPositive,
                negColor: _colorNegative,
                textColor: _textSecondary,
                isDark: _isDark,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMiniStatTile({
    required String label,
    required String value,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 5,
                height: 5,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w500,
                    color: _textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w700,
              color: _textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLegendDot(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w500,
            color: _textSecondary,
          ),
        ),
      ],
    );
  }

  // ===========================================================================
  // 4. SMART VIEW TOOLBAR (MODE RINGKAS VS PER KELAS, FILTER KELAS, TANGGAL & CHIP)
  // ===========================================================================
  Widget _buildSmartToolbarAndFilters(bool isMobile) {
    return Obx(() {
      final isGrouped = controller.smartViewMode.value == 'by_class';
      final dirFilter = controller.selectedDirectionFilter.value;
      final subFilter = controller.selectedSubTypeFilter.value;

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(2.5),
                decoration: BoxDecoration(
                  color: _scaffoldBg,
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: _borderColor),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildViewModeChip(
                      icon: Remix.list_check_2,
                      label: AppHelper.translate('smart_view_compact'),
                      active: !isGrouped,
                      onTap: () => controller.smartViewMode.value = 'compact',
                    ),
                    _buildViewModeChip(
                      icon: Remix.folder_3_line,
                      label: AppHelper.translate('smart_view_by_class'),
                      active: isGrouped,
                      onTap: () => controller.smartViewMode.value = 'by_class',
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Container(
                  height: 32,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: _scaffoldBg,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(color: _borderColor),
                  ),
                  child: Builder(
                    builder: (_) {
                      final seenIds = <String>{};
                      final uniqueClasses = controller.availableClasses.where((c) {
                        final id = (c.id ?? '').trim();
                        if (id.isEmpty || seenIds.contains(id)) return false;
                        seenIds.add(id);
                        return true;
                      }).toList();
                      final rawVal = controller.selectedClassId.value;
                      final String? safeVal = (rawVal != null && seenIds.contains(rawVal)) ? rawVal : null;

                      return DropdownButtonHideUnderline(
                        child: DropdownButton<String?>(
                          isExpanded: true,
                          dropdownColor: _cardBg,
                          borderRadius: BorderRadius.circular(10),
                          value: safeVal,
                          hint: Text(
                            AppHelper.translate('all_classes'),
                            style: TextStyle(fontSize: 11, color: _textSecondary),
                          ),
                          icon: Icon(
                            Remix.arrow_down_s_line,
                            size: 14,
                            color: _textSecondary,
                          ),
                          items: [
                            DropdownMenuItem<String?>(
                              value: null,
                              child: Text(
                                AppHelper.translate('all_classes'),
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: _textPrimary,
                                ),
                              ),
                            ),
                            ...uniqueClasses.map(
                              (c) => DropdownMenuItem<String?>(
                                value: c.id,
                                child: Text(
                                  c.name ?? '-',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w500,
                                    color: _textPrimary,
                                  ),
                                ),
                              ),
                            ),
                          ],
                          onChanged: controller.setClassFilter,
                        ),
                      );
                    },
                  ),
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                onTap: () => _pickDateRange(context),
                borderRadius: BorderRadius.circular(9),
                child: Container(
                  height: 32,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: _scaffoldBg,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(color: _borderColor),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Remix.calendar_2_line,
                        size: 13.5,
                        color: _primarySoft,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        controller.formattedDateRangeLabel,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: _textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: [
                _buildFilterPill(
                  label: AppHelper.translate('today'),
                  isSelected: controller.dateRangePreset.value == 'today',
                  onTap: () => controller.setDateRangePreset('today'),
                ),
                _buildFilterPill(
                  label: AppHelper.translate('last_7_days'),
                  isSelected: controller.dateRangePreset.value == '7_days',
                  onTap: () => controller.setDateRangePreset('7_days'),
                ),
                _buildFilterPill(
                  label: AppHelper.translate('last_30_days'),
                  isSelected: controller.dateRangePreset.value == '30_days',
                  onTap: () => controller.setDateRangePreset('30_days'),
                ),
                Container(
                  height: 16,
                  width: 1,
                  margin: const EdgeInsets.only(right: 6),
                  color: _borderColor,
                ),
                _buildFilterPill(
                  label: AppHelper.translate('all_students_filter_pill'),
                  isSelected: dirFilter == null && subFilter == 'all' && controller.showAllActiveStudents.value,
                  onTap: () {
                    controller.showAllActiveStudents.value = true;
                    controller.setDirectionFilter(null);
                    controller.setSubTypeFilter('all');
                  },
                ),
                _buildFilterPill(
                  label: AppHelper.translate('only_students_with_points_pill'),
                  isSelected: dirFilter == null && subFilter == 'all' && !controller.showAllActiveStudents.value,
                  onTap: () {
                    controller.showAllActiveStudents.value = false;
                    controller.setDirectionFilter(null);
                    controller.setSubTypeFilter('all');
                  },
                ),
                _buildFilterPill(
                  label: "+ ${AppHelper.translate('positive_point_short')}",
                  isSelected: dirFilter == StudentPointDirection.positive,
                  onTap: () => controller.setDirectionFilter(
                    dirFilter == StudentPointDirection.positive ? null : StudentPointDirection.positive,
                  ),
                ),
                _buildFilterPill(
                  label: "- ${AppHelper.translate('negative_point_short')}",
                  isSelected: dirFilter == StudentPointDirection.negative,
                  onTap: () => controller.setDirectionFilter(
                    dirFilter == StudentPointDirection.negative ? null : StudentPointDirection.negative,
                  ),
                ),
                _buildFilterPill(
                  label: AppHelper.translate('filter_skipping_activity'),
                  isSelected: subFilter == 'activity_skipped',
                  onTap: () => controller.setSubTypeFilter(
                    subFilter == 'activity_skipped' ? 'all' : 'activity_skipped',
                  ),
                ),
                _buildFilterPill(
                  label: AppHelper.translate('filter_absent_from_school'),
                  isSelected: subFilter == 'absent_from_school',
                  onTap: () => controller.setSubTypeFilter(
                    subFilter == 'absent_from_school' ? 'all' : 'absent_from_school',
                  ),
                ),
                _buildFilterPill(
                  label: AppHelper.translate('filter_streak_reward'),
                  isSelected: subFilter == 'streak_reward',
                  onTap: () => controller.setSubTypeFilter(
                    subFilter == 'streak_reward' ? 'all' : 'streak_reward',
                  ),
                ),
                if (controller.hasActiveFilter)
                  DynamicButton(
                    onTap: () {
                      _searchTextController.clear();
                      controller.resetAllFilters();
                    },
                    backgroundColor: _colorNegative,
                    borderRadius: BorderRadius.circular(8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    builder: (_) => Text(
                      AppHelper.translate('reset_filter'),
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      );
    });
  }

  Widget _buildFilterPill({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: isSelected ? _textPrimary : _scaffoldBg,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isSelected ? _textPrimary : _borderColor,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
              color: isSelected ? _cardBg : _textSecondary,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildViewModeChip({
    required IconData icon,
    required String label,
    required bool active,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: active ? _cardBg : Colors.transparent,
          borderRadius: BorderRadius.circular(7),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 12, color: active ? _textPrimary : _textSecondary),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                color: active ? _textPrimary : _textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickDateRange(BuildContext context) async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2023),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      initialDateRange: DateTimeRange(
        start: controller.startDate.value,
        end: controller.endDate.value,
      ),
    );
    if (picked != null) {
      await controller.setCustomDateRange(picked.start, picked.end);
    }
  }

  // ===========================================================================
  // 5. MULTI-SELECT BANNER
  // ===========================================================================
  Widget _buildMultiSelectBanner() {
    final selectedCount = controller.selectedStudentIdsForDelete.length;
    final recordsCount = controller.selectedStudentsRecordsCount;
    final allSelected = controller.isAllFilteredStudentsSelected;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: _scaffoldBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _borderColor),
      ),
      child: Row(
        children: [
          InkWell(
            onTap: controller.selectAllFilteredStudentsForDelete,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  allSelected ? Remix.checkbox_fill : Remix.checkbox_blank_line,
                  size: 16,
                  color: allSelected ? _colorNegative : _textSecondary,
                ),
                const SizedBox(width: 8),
                Text(
                  "$selectedCount ${AppHelper.translate('students')} ($recordsCount ${AppHelper.translate('point_records_suffix')})",
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: _textPrimary,
                  ),
                ),
              ],
            ),
          ),
          const Spacer(),
          DynamicButton(
            onTap: () => controller.toggleSelectionMode(force: false),
            backgroundColor: _cardBg,
            borderRadius: BorderRadius.circular(8),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            builder: (_) => Text(
              AppHelper.translate('cancel'),
              style: TextStyle(
                color: _textPrimary,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 6),
          DynamicButton(
            onTap: selectedCount > 0 ? () => _confirmDeleteSelectedStudentsDialog() : null,
            backgroundColor: _colorNegative,
            borderRadius: BorderRadius.circular(8),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            builder: (_) => Text(
              AppHelper.translate('delete_selected_points_btn'),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // 6. SMART GROUPED BY CLASS SLIVER & DESKTOP/MOBILE ROWS
  // ===========================================================================
  Widget _buildSmartGroupedClassSliver(bool isMobile) {
    final grouped = controller.groupedByClass;
    final classKeys = grouped.keys.toList();

    return SliverPadding(
      padding: EdgeInsets.symmetric(horizontal: isMobile ? 16 : 24),
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            final clsName = classKeys[index];
            final items = grouped[clsName]!;

            return Obx(() {
              final bool isExpanded = controller.expandedClassGroups.contains(
                clsName,
              );
              final classPos = items.fold<double>(
                0.0,
                (s, e) => s + e.totalPositivePoints,
              );
              final classNeg = items.fold<double>(
                0.0,
                (s, e) => s + e.totalNegativePoints,
              );

              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(
                  color: _cardBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: _borderColor),
                ),
                child: Column(
                  children: [
                    InkWell(
                      onTap: () => controller.toggleClassGroup(clsName),
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 11,
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: _scaffoldBg,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: _borderColor),
                              ),
                              child: Text(
                                clsName,
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 11.5,
                                  color: _textPrimary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              "${items.length} ${AppHelper.translate('students')}",
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w500,
                                color: _textSecondary,
                              ),
                            ),
                            const Spacer(),
                            _buildMinimalStatusPill(
                              "+${_fmtNum(classPos)}",
                              _colorPositive,
                            ),
                            const SizedBox(width: 6),
                            _buildMinimalStatusPill(
                              "-${_fmtNum(classNeg)}",
                              _colorNegative,
                            ),
                            const SizedBox(width: 8),
                            Icon(
                              isExpanded ? Remix.arrow_up_s_line : Remix.arrow_down_s_line,
                              size: 16,
                              color: _textSecondary,
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (isExpanded) ...[
                      Divider(height: 1, color: _borderColor),
                      ...items.map(
                        (st) => _buildMobileRow(st, insideGroup: true),
                      ),
                    ],
                  ],
                ),
              );
            });
          },
          childCount: classKeys.length,
        ),
      ),
    );
  }

  Widget _buildTableHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      decoration: BoxDecoration(
        color: _scaffoldBg,
        border: Border(
          top: BorderSide(color: _borderColor),
          bottom: BorderSide(color: _borderColor),
        ),
      ),
      child: Row(
        children: [
          if (controller.isSelectionMode.value) const SizedBox(width: 28),
          Expanded(
            flex: 3,
            child: _tableCellHeader(
              AppHelper.translate('student_name').toUpperCase(),
            ),
          ),
          Expanded(
            flex: 2,
            child: _tableCellHeader(
              AppHelper.translate('positive_points_col').toUpperCase(),
            ),
          ),
          Expanded(
            flex: 2,
            child: _tableCellHeader(
              AppHelper.translate('negative_points_col').toUpperCase(),
            ),
          ),
          Expanded(
            flex: 3,
            child: _tableCellHeader(
              AppHelper.translate('attendance_cross_check_col').toUpperCase(),
            ),
          ),
          Expanded(
            flex: 2,
            child: _tableCellHeader(
              AppHelper.translate('net_score_and_status_col').toUpperCase(),
            ),
          ),
          SizedBox(
            width: 68,
            child: Align(
              alignment: Alignment.centerRight,
              child: _tableCellHeader(AppHelper.translate('action').toUpperCase()),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tableCellHeader(String text) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 10.5,
        fontWeight: FontWeight.w600,
        color: _textSecondary,
        letterSpacing: 0.4,
      ),
    );
  }

  Widget _buildDesktopTableRow(StudentPointSummaryItem item) {
    final statusColor = _statusTierColor(item.statusCode);
    final isSelected = controller.selectedStudentIdsForDelete.contains(
      item.studentId,
    );

    String crossCheckText = "-";
    if (item.skippingActivityCount > 0 && item.absentFromSchoolDaysCount > 0) {
      crossCheckText = "${item.skippingActivityCount}x ${AppHelper.translate('skipping_activity_short')} • ${item.absentFromSchoolDaysCount} ${AppHelper.translate('days_absent_school_short')}";
    } else if (item.skippingActivityCount > 0) {
      crossCheckText = "${item.skippingActivityCount}x ${AppHelper.translate('skipping_activity_short')}";
    } else if (item.absentFromSchoolDaysCount > 0) {
      crossCheckText = "${item.absentFromSchoolDaysCount} ${AppHelper.translate('days_absent_school_short')}";
    }

    return Container(
      decoration: BoxDecoration(
        color: isSelected ? _scaffoldBg : Colors.transparent,
        border: Border(bottom: BorderSide(color: _borderColor)),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          hoverColor: _scaffoldBg,
          onTap: () {
            if (controller.isSelectionMode.value) {
              controller.toggleSelectStudentForDelete(item.studentId);
            } else {
              _showStudentPointDetailBottomSheet(item);
            }
          },
          onLongPress: controller.canDeletePoints
              ? () {
                  controller.toggleSelectionMode(force: true);
                  controller.toggleSelectStudentForDelete(item.studentId);
                }
              : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 11),
            child: Row(
              children: [
                if (controller.isSelectionMode.value)
                  Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: Icon(
                      isSelected ? Remix.checkbox_fill : Remix.checkbox_blank_line,
                      size: 16,
                      color: isSelected ? _colorNegative : _textSecondary,
                    ),
                  ),
                Expanded(
                  flex: 3,
                  child: Row(
                    children: [
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: _scaffoldBg,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: _borderColor),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          item.studentName.isNotEmpty ? item.studentName[0].toUpperCase() : '?',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                            color: _textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.studentName,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: _textPrimary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              "${item.className} • ${item.records.length} ${AppHelper.translate('records_label')}",
                              style: TextStyle(
                                fontSize: 11,
                                color: _textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: _buildMinimalStatusPill(
                      "+${_fmtNum(item.totalPositivePoints)}",
                      item.totalPositivePoints > 0 ? _colorPositive : _textSecondary,
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: _buildMinimalStatusPill(
                      "-${_fmtNum(item.totalNegativePoints)}",
                      item.totalNegativePoints > 0 ? _colorNegative : _textSecondary,
                    ),
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: Text(
                      crossCheckText,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: item.skippingActivityCount > 0 ? FontWeight.w600 : FontWeight.w400,
                        color: item.skippingActivityCount > 0 ? _colorSkipping : _textSecondary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: _buildMinimalStatusPill(
                      "${_fmtNum(item.netScore)} • ${item.statusLabel}",
                      statusColor,
                    ),
                  ),
                ),
                SizedBox(
                  width: 68,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (controller.canManagePoints)
                        IconButton(
                          icon: Icon(
                            EvaIcons.plusCircleOutline,
                            size: 16,
                            color: _primarySoft,
                          ),
                          tooltip: AppHelper.translate(
                            'give_student_point_btn',
                          ),
                          onPressed: () => _openPointForm(
                            preselectedStudentId: item.studentId,
                            initialClassId: item.classroomId,
                          ),
                          visualDensity: VisualDensity.compact,
                        ),
                      IconButton(
                        icon: Icon(
                          Remix.file_list_3_line,
                          size: 15,
                          color: _textSecondary,
                        ),
                        onPressed: () => _showStudentPointDetailBottomSheet(item),
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMobileRow(
    StudentPointSummaryItem item, {
    bool insideGroup = false,
  }) {
    final statusColor = _statusTierColor(item.statusCode);
    final isSelected = controller.selectedStudentIdsForDelete.contains(
      item.studentId,
    );

    return InkWell(
      onTap: () {
        if (controller.isSelectionMode.value) {
          controller.toggleSelectStudentForDelete(item.studentId);
        } else {
          _showStudentPointDetailBottomSheet(item);
        }
      },
      onLongPress: controller.canDeletePoints
          ? () {
              controller.toggleSelectionMode(force: true);
              controller.toggleSelectStudentForDelete(item.studentId);
            }
          : null,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: insideGroup ? 14 : 16,
          vertical: 11,
        ),
        decoration: BoxDecoration(
          color: isSelected ? _scaffoldBg : Colors.transparent,
          border: Border(bottom: BorderSide(color: _borderColor)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (controller.isSelectionMode.value)
              Padding(
                padding: const EdgeInsets.only(right: 10),
                child: Icon(
                  isSelected ? Remix.checkbox_fill : Remix.checkbox_blank_line,
                  size: 16,
                  color: isSelected ? _colorNegative : _textSecondary,
                ),
              ),
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: _scaffoldBg,
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: _borderColor),
              ),
              alignment: Alignment.center,
              child: Text(
                item.studentName.isNotEmpty ? item.studentName[0].toUpperCase() : '?',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  color: _textPrimary,
                ),
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.studentName,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: _textPrimary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    insideGroup ? "+${_fmtNum(item.totalPositivePoints)} • -${_fmtNum(item.totalNegativePoints)} • ${item.records.length} ${AppHelper.translate('records_label')}" : "${item.className} • +${_fmtNum(item.totalPositivePoints)} / -${_fmtNum(item.totalNegativePoints)}",
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      color: _textSecondary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  if (item.skippingActivityCount > 0 || item.absentFromSchoolDaysCount > 0) ...[
                    const SizedBox(height: 2),
                    Text(
                      "${item.skippingActivityCount > 0 ? '${item.skippingActivityCount}x ${AppHelper.translate("skipping_activity_short")}' : ''}${item.skippingActivityCount > 0 && item.absentFromSchoolDaysCount > 0 ? ' • ' : ''}${item.absentFromSchoolDaysCount > 0 ? '${item.absentFromSchoolDaysCount} ${AppHelper.translate("days_absent_school_short")}' : ''}",
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10.5,
                        color: item.skippingActivityCount > 0 ? _colorSkipping : _textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            _buildMinimalStatusPill(
              "${_fmtNum(item.netScore)} • ${item.statusLabel}",
              statusColor,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMinimalStatusPill(String label, Color dotColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: _scaffoldBg,
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: _borderColor),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: _textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40.0),
        child: Column(
          children: [
            Icon(
              EvaIcons.inboxOutline,
              size: 40,
              color: Theme.of(context).disabledColor,
            ),
            const SizedBox(height: 10),
            Text(
              AppHelper.translate('no_student_point_records_title'),
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: Theme.of(context).disabledColor,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              AppHelper.translate('no_student_point_records_desc'),
              style: TextStyle(fontSize: 11.5, color: _textSecondary),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // 7. DIALOG INTERAKTIF 2-TAHAP EVALUASI STREAK & KONFIRMASI DAFTAR SISWA
  // ===========================================================================
  void _showStreakEvaluationConfirmDialog() {
    controller.loadAvailableStreakSources();
    final RxBool isPreviewStep = false.obs;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => Obx(() {
        final bool inPreview = isPreviewStep.value;
        final bool isBusy = controller.isLoadingStreakSources.value || controller.isEvaluatingStreaks.value;
        final classScope = controller.selectedClassNameLabel ?? AppHelper.translate('all_classes');
        final dateScope = controller.formattedDateRangeLabel;

        return AlertDialog(
          backgroundColor: _cardBg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          titlePadding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
          contentPadding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
          actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: _colorPositive,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Remix.sparkling_2_line,
                  color: Colors.white,
                  size: 18,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      inPreview
                          ? AppHelper.translate(
                              'streak_confirm_students_dialog_title',
                            )
                          : AppHelper.translate(
                              'streak_eval_confirm_dialog_title',
                            ),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: _textPrimary,
                      ),
                    ),
                    Text(
                      inPreview
                          ? AppHelper.translate(
                              'streak_confirm_students_dialog_subtitle',
                            )
                          : AppHelper.translate(
                              'streak_eval_confirm_dialog_subtitle',
                            ),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w400,
                        color: _textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: isBusy ? null : () => Navigator.pop(ctx),
                icon: Icon(Remix.close_line, size: 18, color: _textSecondary),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520, maxHeight: 520),
            child: isBusy
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 40),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const LoadingAnimationWidget(),
                        const SizedBox(height: 12),
                        Text(
                          controller.isLoadingStreakSources.value
                              ? AppHelper.translate(
                                  'loading_active_attendance_sources_msg',
                                )
                              : AppHelper.translate(
                                  'calculating_student_streak_candidates_msg',
                                ),
                          style: TextStyle(
                            fontSize: 11.5,
                            color: _textSecondary,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  )
                : (inPreview
                      ? _buildStreakCandidatesPreviewContent(
                          dateScope: dateScope,
                          classScope: classScope,
                        )
                      : _buildStreakSetupSourcesContent(
                          dateScope: dateScope,
                          classScope: classScope,
                        )),
          ),
          actions: [
            if (inPreview) ...[
              TextButton(
                onPressed: isBusy ? null : () => isPreviewStep.value = false,
                child: Text(
                  AppHelper.translate('back_to_source_selection_btn'),
                  style: TextStyle(
                    color: _textSecondary,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              DynamicButton(
                onTap: (isBusy || controller.selectedCandidateDocIds.isEmpty)
                    ? null
                    : () async {
                        final granted = await controller.confirmAndGrantStreakRewards();
                        if (ctx.mounted) {
                          Navigator.pop(ctx);
                        }
                        if (granted > 0 && mounted) {
                          setState(() {});
                        }
                      },
                backgroundColor: controller.selectedCandidateDocIds.isEmpty ? _borderColor : _colorPositive,
                borderRadius: BorderRadius.circular(10),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 9,
                ),
                builder: (_) => Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 6,
                  children: [
                    const Icon(
                      Remix.check_double_line,
                      size: 14,
                      color: Colors.white,
                    ),
                    Text(
                      "${AppHelper.translate('confirm_grant_streak_points_btn')} (${controller.selectedCandidateDocIds.length})",
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
            ] else ...[
              TextButton(
                onPressed: isBusy ? null : () => Navigator.pop(ctx),
                child: Text(
                  AppHelper.translate('cancel'),
                  style: TextStyle(color: _textSecondary, fontSize: 12),
                ),
              ),
              DynamicButton(
                onTap: (isBusy || controller.selectedStreakSourceIds.isEmpty)
                    ? null
                    : () async {
                        await controller.computeStreakEvaluationPreview();
                        isPreviewStep.value = true;
                      },
                backgroundColor: controller.selectedStreakSourceIds.isEmpty ? _borderColor : _colorPositive,
                borderRadius: BorderRadius.circular(10),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 9,
                ),
                builder: (_) => Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 6,
                  children: [
                    const Icon(
                      Remix.search_eye_line,
                      size: 14,
                      color: Colors.white,
                    ),
                    Text(
                      AppHelper.translate('preview_streak_students_btn'),
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        );
      }),
    );
  }

  /// Tahap 1 Dialog: Pilih Sumber Kehadiran (Daily Attendance & Custom Attendance Aktif) + Mode Evaluasi
  Widget _buildStreakSetupSourcesContent({
    required String dateScope,
    required String classScope,
  }) {
    final sources = controller.availableStreakSources;
    final selectedIds = controller.selectedStreakSourceIds;
    final isRolling = controller.streakEvaluationMode.value == 'rolling';
    final allSelected = sources.isNotEmpty && sources.every((s) => selectedIds.contains(s.id));

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Banner Cakupan Filter Tanggal & Kelas
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: _scaffoldBg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: _borderColor),
            ),
            child: Row(
              children: [
                Icon(
                  Remix.calendar_check_line,
                  size: 15,
                  color: _primarySoft,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    "${AppHelper.translate('streak_eval_scope_label')}: $dateScope • $classScope",
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: _textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Pilihan Mode Evaluasi Streak (Menjawab Kasus Tanggal 1-10 & 11-20 -> Bagaimana Nasib 9-15?)
          Text(
            AppHelper.translate('streak_evaluation_period_mode_label'),
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: _textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          _buildStreakModeOptionCard(
            active: isRolling,
            icon: Remix.links_line,
            title: AppHelper.translate('streak_mode_rolling_continuous_title'),
            desc: AppHelper.translate('streak_mode_rolling_continuous_desc'),
            onTap: () => controller.streakEvaluationMode.value = 'rolling',
          ),
          const SizedBox(height: 6),
          _buildStreakModeOptionCard(
            active: !isRolling,
            icon: Remix.calendar_todo_line,
            title: AppHelper.translate('streak_mode_strict_monthly_title'),
            desc: AppHelper.translate('streak_mode_strict_monthly_desc'),
            onTap: () => controller.streakEvaluationMode.value = 'strict_range',
          ),
          const SizedBox(height: 14),

          // Header Pilih Sumber Kehadiran (Daily Attendance & Custom Attendance Aktif)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  "${AppHelper.translate('select_attendance_sources_for_streak_label')} (${selectedIds.length}/${sources.length})",
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: _textPrimary,
                  ),
                ),
              ),
              InkWell(
                onTap: () => controller.selectAllStreakSources(!allSelected),
                borderRadius: BorderRadius.circular(6),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 3,
                  ),
                  child: Text(
                    allSelected ? AppHelper.translate('clear_all') : AppHelper.translate('select_all'),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: _primarySoft,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),

          if (sources.isEmpty)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: _scaffoldBg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: _borderColor),
              ),
              child: Text(
                AppHelper.translate('no_active_streak_sources_found'),
                style: TextStyle(fontSize: 11.5, color: _textSecondary),
              ),
            )
          else
            ...sources.map((src) {
              final isSelected = selectedIds.contains(src.id);
              final accent = src.isDaily ? _colorPositive : _primarySoft;
              return Padding(
                padding: const EdgeInsets.only(bottom: 7),
                child: InkWell(
                  onTap: () => controller.toggleStreakSourceSelection(src.id),
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: isSelected ? accent.withAlpha(18) : _scaffoldBg,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isSelected ? accent : _borderColor,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          isSelected ? Remix.checkbox_circle_fill : Remix.checkbox_blank_circle_line,
                          size: 17,
                          color: isSelected ? accent : _textSecondary,
                        ),
                        const SizedBox(width: 9),
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: _cardBg,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: _borderColor),
                          ),
                          child: Icon(
                            src.isDaily ? Remix.sun_line : Remix.calendar_event_line,
                            size: 14,
                            color: accent,
                          ),
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      src.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: _textPrimary,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: _colorPositive.withAlpha(24),
                                      borderRadius: BorderRadius.circular(5),
                                    ),
                                    child: Text(
                                      "+${_fmtNum(src.rewardPoints)} ${AppHelper.translate('points_short')}",
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w600,
                                        color: _colorPositive,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                src.subtitle,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  color: _textSecondary,
                                ),
                              ),
                              const SizedBox(height: 1.5),
                              Text(
                                "${AppHelper.translate('streak_point_setting_ref_label')}: ${src.settingOriginLabel}",
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w500,
                                  color: accent,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),

          const SizedBox(height: 6),
          // Catatan Aturan Ketat Hadir vs Izin/Freeze vs Alpha
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: _scaffoldBg,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: _borderColor),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Remix.shield_check_line,
                  size: 14,
                  color: _colorPositive,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    AppHelper.translate('streak_strict_freeze_and_absent_rule_note'),
                    style: TextStyle(
                      fontSize: 10.5,
                      color: _textSecondary,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStreakModeOptionCard({
    required bool active,
    required IconData icon,
    required String title,
    required String desc,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
        decoration: BoxDecoration(
          color: active ? _primarySoft.withAlpha(18) : _scaffoldBg,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: active ? _primarySoft : _borderColor,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(
                active ? Remix.radio_button_line : Remix.checkbox_blank_circle_line,
                size: 15,
                color: active ? _primarySoft : _textSecondary,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(icon, size: 13, color: _primarySoft),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          title,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: _textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    desc,
                    style: TextStyle(
                      fontSize: 10.5,
                      color: _textSecondary,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Tahap 2 Dialog: Pratinjau & Konfirmasi Daftar Siswa Penerima Streak
  Widget _buildStreakCandidatesPreviewContent({
    required String dateScope,
    required String classScope,
  }) {
    final candidates = controller.previewStreakCandidates;
    final selectedDocIds = controller.selectedCandidateDocIds;
    final alreadyClaimed = controller.alreadyClaimedStreakCount.value;
    final allSelected = candidates.isNotEmpty && candidates.every((c) => selectedDocIds.contains(c.deterministicDocId));

    final double totalPointsToGrant = candidates.where((c) => selectedDocIds.contains(c.deterministicDocId)).fold(0.0, (sum, item) => sum + item.rewardPoints);

    if (candidates.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Remix.award_line,
              size: 38,
              color: Theme.of(context).disabledColor,
            ),
            const SizedBox(height: 10),
            Text(
              AppHelper.translate('no_new_streak_rewards_found_msg'),
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: _textPrimary,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            Text(
              alreadyClaimed > 0
                  ? AppHelper.translate(
                      'streak_already_claimed_info_msg',
                      args: [alreadyClaimed.toString()],
                    )
                  : AppHelper.translate(
                      'no_students_reached_streak_target_desc',
                    ),
              style: TextStyle(
                fontSize: 11,
                color: _textSecondary,
                height: 1.35,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Ringkasan Total Siswa & Poin yang Akan Diberikan
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
          decoration: BoxDecoration(
            color: _scaffoldBg,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: _borderColor),
          ),
          child: Row(
            children: [
              InkWell(
                onTap: () => controller.toggleSelectAllStreakCandidates(!allSelected),
                borderRadius: BorderRadius.circular(6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      allSelected ? Remix.checkbox_fill : Remix.checkbox_blank_line,
                      size: 16,
                      color: allSelected ? _colorPositive : _textSecondary,
                    ),
                    const SizedBox(width: 7),
                    Text(
                      "${selectedDocIds.length}/${candidates.length} ${AppHelper.translate('students')}",
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: _textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: _colorPositive.withAlpha(24),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  "Total +${_fmtNum(totalPointsToGrant)} ${AppHelper.translate('points_short')}",
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: _colorPositive,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (alreadyClaimed > 0) ...[
          const SizedBox(height: 6),
          Text(
            AppHelper.translate(
              'streak_already_claimed_info_msg',
              args: [alreadyClaimed.toString()],
            ),
            style: TextStyle(fontSize: 10.5, color: _textSecondary),
          ),
        ],
        const SizedBox(height: 8),

        // Daftar Siswa Calon Penerima Streak
        Flexible(
          child: Container(
            decoration: BoxDecoration(
              color: _scaffoldBg,
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: _borderColor),
            ),
            child: ListView.separated(
              shrinkWrap: true,
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.all(8),
              itemCount: candidates.length,
              separatorBuilder: (_, __) => Divider(height: 1, color: _borderColor),
              itemBuilder: (_, idx) {
                final item = candidates[idx];
                final isSel = selectedDocIds.contains(item.deterministicDocId);
                final badgeColor = item.isDaily ? _colorPositive : _primarySoft;

                return InkWell(
                  onTap: () => controller.toggleStreakCandidateSelection(
                    item.deterministicDocId,
                  ),
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 8,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Icon(
                            isSel ? Remix.checkbox_circle_fill : Remix.checkbox_blank_circle_line,
                            size: 16,
                            color: isSel ? _colorPositive : _textSecondary,
                          ),
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      item.studentName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: _textPrimary,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: _cardBg,
                                      borderRadius: BorderRadius.circular(5),
                                      border: Border.all(color: _borderColor),
                                    ),
                                    child: Text(
                                      item.className,
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w500,
                                        color: _textSecondary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 3),
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 1.5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: badgeColor.withAlpha(22),
                                      borderRadius: BorderRadius.circular(5),
                                    ),
                                    child: Text(
                                      item.sourceTitle,
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w600,
                                        color: badgeColor,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    "${item.presentStreakCount}/${item.targetCount} ${item.isDaily ? AppHelper.translate('days_present_short') : AppHelper.translate('sessions_present_short')}",
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w600,
                                      color: _colorPositive,
                                    ),
                                  ),
                                  if (item.frozenExcusedCount > 0)
                                    Text(
                                      "• ❄️ ${item.frozenExcusedCount} Freeze",
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: _textSecondary,
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                "${AppHelper.translate('streak_period_window_label')}: ${item.formattedWindowLabel}${item.formattedLastClaimedLabel != null ? ' • ${AppHelper.translate("last_streak_cutoff_label")}: ${item.formattedLastClaimedLabel}' : ''}",
                                style: TextStyle(
                                  fontSize: 10,
                                  color: _textSecondary,
                                ),
                              ),
                              const SizedBox(height: 1),
                              Text(
                                "${AppHelper.translate('streak_point_setting_ref_label')}: ${item.settingOriginLabel}",
                                style: TextStyle(
                                  fontSize: 9.5,
                                  color: _textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        _buildMinimalStatusPill(
                          "+${_fmtNum(item.rewardPoints)}",
                          _colorPositive,
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  // ===========================================================================
  // 8. MANAJEMEN HAPUS POIN (PILIH SISWA, HAPUS FILTER, HAPUS SEMUA PERIODE)
  // ===========================================================================
  void _showDeleteManagementBottomSheet() {
    final filteredCount = controller.filteredRecordsCount;
    final totalPeriodCount = controller.totalPeriodRecordsCount;
    final hasFilter = controller.hasActiveFilter;

    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: EdgeInsets.fromLTRB(
          20,
          14,
          20,
          MediaQuery.of(context).padding.bottom + 20,
        ),
        decoration: BoxDecoration(
          color: _cardBg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        constraints: const BoxConstraints(maxWidth: 520),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: _borderColor,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              Text(
                AppHelper.translate('manage_delete_points_title'),
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: _textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                AppHelper.translate('manage_delete_points_subtitle'),
                style: TextStyle(fontSize: 11.5, color: _textSecondary),
              ),
              const SizedBox(height: 14),
              _buildDeleteOptionTile(
                icon: Remix.check_double_line,
                color: _primarySoft,
                title: AppHelper.translate('select_specific_students_to_delete'),
                subtitle: AppHelper.translate(
                  'select_specific_students_to_delete_desc',
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  controller.toggleSelectionMode(force: true);
                },
              ),
              const SizedBox(height: 8),
              _buildDeleteOptionTile(
                icon: Remix.filter_3_line,
                color: _colorSkipping,
                title: "${AppHelper.translate('delete_all_filtered_points_title')} ($filteredCount ${AppHelper.translate('point_records_suffix')})",
                subtitle: hasFilter ? AppHelper.translate('delete_all_filtered_points_desc') : AppHelper.translate('delete_all_filtered_no_filter_notice'),
                enabled: filteredCount > 0,
                onTap: () {
                  Navigator.pop(ctx);
                  _confirmBulkDeleteDialog(onlyFiltered: true);
                },
              ),
              const SizedBox(height: 8),
              _buildDeleteOptionTile(
                icon: Remix.delete_bin_6_line,
                color: _colorNegative,
                title: "${AppHelper.translate('delete_all_period_points_title')} ($totalPeriodCount ${AppHelper.translate('point_records_suffix')})",
                subtitle: "${AppHelper.translate('delete_all_period_points_desc')} (${controller.formattedDateRangeLabel})",
                enabled: totalPeriodCount > 0,
                onTap: () {
                  Navigator.pop(ctx);
                  _confirmBulkDeleteDialog(onlyFiltered: false);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDeleteOptionTile({
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    bool enabled = true,
  }) {
    return InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(11),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: _scaffoldBg,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: _borderColor),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: enabled ? color : _borderColor,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, size: 16, color: Colors.white),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: enabled ? _textPrimary : _textSecondary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(fontSize: 11, color: _textSecondary),
                  ),
                ],
              ),
            ),
            Icon(Remix.arrow_right_s_line, size: 16, color: _textSecondary),
          ],
        ),
      ),
    );
  }

  void _confirmBulkDeleteDialog({required bool onlyFiltered}) {
    final count = onlyFiltered ? controller.filteredRecordsCount : controller.totalPeriodRecordsCount;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _cardBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          onlyFiltered ? AppHelper.translate('delete_all_filtered_points_title') : AppHelper.translate('delete_all_period_points_title'),
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 15,
            color: _textPrimary,
          ),
        ),
        content: Text(
          onlyFiltered
              ? AppHelper.translate(
                  'confirm_delete_filtered_points_body',
                  args: [count.toString()],
                )
              : AppHelper.translate(
                  'confirm_delete_all_period_points_body',
                  args: [
                    count.toString(),
                    controller.formattedDateRangeLabel,
                  ],
                ),
          style: TextStyle(fontSize: 12.5, color: _textSecondary, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              AppHelper.translate('cancel'),
              style: TextStyle(color: _textSecondary),
            ),
          ),
          DynamicButton(
            onTap: () {
              Navigator.pop(ctx);
              controller.deleteAllOrFilteredPoints(onlyFiltered: onlyFiltered);
            },
            backgroundColor: _colorNegative,
            borderRadius: BorderRadius.circular(10),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            builder: (_) => Text(
              AppHelper.translate('delete'),
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _confirmDeleteSelectedStudentsDialog() {
    final studentCount = controller.selectedStudentIdsForDelete.length;
    final recCount = controller.selectedStudentsRecordsCount;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _cardBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          AppHelper.translate('delete_selected_points_btn'),
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 15,
            color: _textPrimary,
          ),
        ),
        content: Text(
          AppHelper.translate(
            'confirm_delete_selected_students_points_body',
            args: [recCount.toString(), studentCount.toString()],
          ),
          style: TextStyle(fontSize: 12.5, color: _textSecondary, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              AppHelper.translate('cancel'),
              style: TextStyle(color: _textSecondary),
            ),
          ),
          DynamicButton(
            onTap: () {
              Navigator.pop(ctx);
              controller.deleteSelectedStudentsPoints();
            },
            backgroundColor: _colorNegative,
            borderRadius: BorderRadius.circular(10),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            builder: (_) => Text(
              AppHelper.translate('delete'),
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // 9. MINIMALIST DETAIL BOTTOM SHEET RIWAYAT POIN SISWA
  // ===========================================================================
  void _showStudentPointDetailBottomSheet(StudentPointSummaryItem item) {
    final statusColor = _statusTierColor(item.statusCode);

    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: EdgeInsets.fromLTRB(
          22,
          14,
          22,
          MediaQuery.of(context).padding.bottom + 22,
        ),
        decoration: BoxDecoration(
          color: _cardBg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.86,
          maxWidth: 560,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(bottom: 18),
                decoration: BoxDecoration(
                  color: _borderColor,
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: _scaffoldBg,
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(color: _borderColor),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    item.studentName.isNotEmpty ? item.studentName[0].toUpperCase() : '?',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                      color: _textPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.studentName,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                          color: _textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        "${item.className} • +${_fmtNum(item.totalPositivePoints)} / -${_fmtNum(item.totalNegativePoints)}",
                        style: TextStyle(
                          color: _textSecondary,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                _buildMinimalStatusPill(
                  "${_fmtNum(item.netScore)} • ${item.statusLabel}",
                  statusColor,
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  "${AppHelper.translate('student_point_history_title')} (${item.records.length})",
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                    color: _textSecondary,
                  ),
                ),
                if (controller.canManagePoints)
                  DynamicButton(
                    onTap: () {
                      Navigator.pop(ctx);
                      _openPointForm(
                        preselectedStudentId: item.studentId,
                        initialClassId: item.classroomId,
                      );
                    },
                    backgroundColor: _primarySoft,
                    borderRadius: BorderRadius.circular(8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    builder: (_) => Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 4,
                      children: [
                        const Icon(
                          EvaIcons.plus,
                          size: 13,
                          color: Colors.white,
                        ),
                        Text(
                          AppHelper.translate('give_student_point_btn'),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                physics: const BouncingScrollPhysics(),
                itemCount: item.records.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (_, i) {
                  final rec = item.records[i];
                  final isPos = rec.isPositive;
                  final c = isPos ? _colorPositive : _colorNegative;

                  return Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: _scaffoldBg,
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(color: _borderColor),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildMinimalStatusPill(
                          "${isPos ? '+' : '-'}${_fmtNum(rec.points)}",
                          c,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                rec.title,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: _textPrimary,
                                ),
                              ),
                              if (rec.reason.isNotEmpty && rec.reason != rec.title) ...[
                                const SizedBox(height: 2),
                                Text(
                                  rec.reason,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: _textSecondary,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 4),
                              if (rec.isStreakReward && rec.formattedStreakWindow != null) ...[
                                const SizedBox(height: 3),
                                Text(
                                  "${AppHelper.translate('streak_period_window_label')}: ${rec.formattedStreakWindow}${rec.settingOrigin != null && rec.settingOrigin!.isNotEmpty ? ' • ${rec.settingOrigin}' : ''}",
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w500,
                                    color: _colorPositive,
                                  ),
                                ),
                              ],
                              Text(
                                "${DateFormat('dd MMM yyyy').format(rec.date.toDate())} • ${_typeLabel(rec.type)}${rec.recordedByName != null ? ' • ${rec.recordedByName}' : ''}",
                                style: TextStyle(
                                  fontSize: 10.5,
                                  color: _textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (controller.canManagePoints)
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: Icon(
                              Remix.edit_line,
                              size: 15,
                              color: _textSecondary,
                            ),
                            onPressed: () {
                              Navigator.pop(ctx);
                              _openPointForm(existingPointRecord: rec);
                            },
                          ),
                        if (controller.canDeletePoints)
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: Icon(
                              Remix.delete_bin_6_line,
                              size: 15,
                              color: _colorNegative,
                            ),
                            onPressed: () {
                              Navigator.pop(ctx);
                              controller.deletePointRecord(rec);
                            },
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PointTrendSplineChartPainter extends CustomPainter {
  final List<({String label, DateTime date, double posPoints, double negPoints})> points;
  final Color posColor;
  final Color negColor;
  final Color textColor;
  final bool isDark;

  _PointTrendSplineChartPainter({
    required this.points,
    required this.posColor,
    required this.negColor,
    required this.textColor,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;

    const double bottomLabelHeight = 18.0;
    const double topPad = 14.0;
    final double chartHeight = size.height - bottomLabelHeight - topPad;
    final double chartWidth = size.width;

    double maxVal = 1.0;
    for (final p in points) {
      if (p.posPoints > maxVal) maxVal = p.posPoints;
      if (p.negPoints > maxVal) maxVal = p.negPoints;
    }

    final Paint gridPaint = Paint()
      ..color = isDark ? const Color(0xFF2D3748) : const Color(0xFFE2E8F0)
      ..strokeWidth = 1.0;
    canvas.drawLine(Offset(0, topPad), Offset(chartWidth, topPad), gridPaint);
    canvas.drawLine(
      Offset(0, topPad + chartHeight * 0.5),
      Offset(chartWidth, topPad + chartHeight * 0.5),
      gridPaint,
    );
    canvas.drawLine(
      Offset(0, topPad + chartHeight),
      Offset(chartWidth, topPad + chartHeight),
      gridPaint,
    );

    final int n = points.length;
    final double stepX = n > 1 ? chartWidth / (n - 1) : chartWidth;

    final List<Offset> posCoords = [];
    final List<Offset> negCoords = [];

    for (int i = 0; i < n; i++) {
      final double x = i * stepX;
      final double normPos = points[i].posPoints / maxVal;
      final double normNeg = points[i].negPoints / maxVal;

      posCoords.add(Offset(x, topPad + chartHeight * (1.0 - normPos)));
      negCoords.add(Offset(x, topPad + chartHeight * (1.0 - normNeg)));
    }

    Path buildSmoothPath(List<Offset> pts) {
      final path = Path()..moveTo(pts.first.dx, pts.first.dy);
      for (int i = 0; i < pts.length - 1; i++) {
        final p0 = pts[i];
        final p1 = pts[i + 1];
        final midX = (p0.dx + p1.dx) * 0.5;
        path.cubicTo(midX, p0.dy, midX, p1.dy, p1.dx, p1.dy);
      }
      return path;
    }

    final Path posCurve = buildSmoothPath(posCoords);
    final Path posArea = Path.from(posCurve)
      ..lineTo(posCoords.last.dx, topPad + chartHeight)
      ..lineTo(posCoords.first.dx, topPad + chartHeight)
      ..close();

    canvas.drawPath(
      posArea,
      Paint()
        ..shader = ui.Gradient.linear(
          const Offset(0, topPad),
          Offset(0, topPad + chartHeight),
          [
            posColor.withAlpha(isDark ? 55 : 38),
            posColor.withAlpha(0),
          ],
        ),
    );

    canvas.drawPath(
      posCurve,
      Paint()
        ..color = posColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round,
    );

    final Path negCurve = buildSmoothPath(negCoords);
    canvas.drawPath(
      negCurve,
      Paint()
        ..color = negColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round,
    );

    for (int i = 0; i < n; i++) {
      final Offset pt = posCoords[i];
      canvas.drawCircle(
        pt,
        3.0,
        Paint()..color = isDark ? const Color(0xFF141B26) : Colors.white,
      );
      canvas.drawCircle(pt, 2.0, Paint()..color = posColor);

      if (points[i].posPoints > 0 || points[i].negPoints > 0) {
        final topVal = math.max(points[i].posPoints, points[i].negPoints);
        final isPosHigher = points[i].posPoints >= points[i].negPoints;
        final anchorPt = isPosHigher ? posCoords[i] : negCoords[i];
        final valTp = TextPainter(
          text: TextSpan(
            text: topVal == topVal.roundToDouble() ? '${topVal.toInt()}' : topVal.toStringAsFixed(1),
            style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w600,
              color: isPosHigher ? posColor : negColor,
            ),
          ),
          textDirection: ui.TextDirection.ltr,
        )..layout();
        valTp.paint(
          canvas,
          Offset(
            (anchorPt.dx - valTp.width * 0.5).clamp(
              0.0,
              chartWidth - valTp.width,
            ),
            math.max(0.0, anchorPt.dy - 12),
          ),
        );
      }

      final tp = TextPainter(
        text: TextSpan(
          text: points[i].label,
          style: TextStyle(
            fontSize: 9.5,
            fontWeight: i == n - 1 ? FontWeight.w600 : FontWeight.w500,
            color: i == n - 1 ? posColor : textColor,
          ),
        ),
        textDirection: ui.TextDirection.ltr,
      )..layout();

      tp.paint(
        canvas,
        Offset(
          (pt.dx - tp.width * 0.5).clamp(0.0, chartWidth - tp.width),
          topPad + chartHeight + 4,
        ),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _PointTrendSplineChartPainter oldDelegate) => true;
}

class _StickyTableHeaderDelegate extends SliverPersistentHeaderDelegate {
  final Widget child;
  final double height;
  _StickyTableHeaderDelegate({required this.child, this.height = 40.0});

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Container(
      height: height,
      color: Theme.of(context).cardColor,
      alignment: Alignment.center,
      child: child,
    );
  }

  @override
  double get maxExtent => height;
  @override
  double get minExtent => height;
  @override
  bool shouldRebuild(covariant _StickyTableHeaderDelegate oldDelegate) => oldDelegate.child != child || oldDelegate.height != height;
}
