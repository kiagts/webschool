import 'dart:ui' as ui;
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_date_range_picker/flutter_date_range_picker.dart' as drp;
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';

import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/models/student/student_point_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../controllers/student_point_report_controller.dart';
import 'student_point_recap_screen.dart';

/// Halaman Laporan Poin & Kedisiplinan Siswa (`StudentPointReportScreen`).
///
/// Berada di dalam `BackendWrapper` (tanpa `AppBar`, seragam dengan `InstitutionAttendanceReportScreen`
/// dan `CustomAttendanceReportScreen`).
/// Dari halaman ini, pengguna dapat:
/// - Melihat analitik poin siswa (Donut Ring, Trend Bars, Filter Kategori/Status, Ringkas / Per Kelas / Teladan & Pembinaan)
/// - Mencetak Laporan PDF Vektor maupun Export Spreadsheet Excel Multi-Sheet
/// - Menekan tombol **Rekap Poin** untuk membuka `StudentPointRecapScreen` melalui `AppRoutes.pushGlobalScreen`
///   (dan dari `StudentPointRecapScreen` dapat menambahkan/mengedit poin ke `StudentPointFormScreen`).
class StudentPointReportScreen extends StatefulWidget {
  const StudentPointReportScreen({super.key});

  @override
  State<StudentPointReportScreen> createState() => _StudentPointReportScreenState();
}

class _StudentPointReportScreenState extends State<StudentPointReportScreen> {
  late final StudentPointReportController controller;
  late final TextEditingController _searchCtrl;

  final ValueNotifier<bool> _isFabVisible = ValueNotifier(true);

  // --- MODERN MINIMALIST SOLID PALETTE (Sama dengan Institution & Custom Report) ---
  final Color _primarySoft = const Color(0xFF4F46E5); // Indigo
  final Color _successSoft = const Color(0xFF10B981); // Emerald
  final Color _dangerSoft = const Color(0xFFF43F5E); // Rose
  final Color _warningSoft = const Color(0xFFF59E0B); // Amber
  final Color _infoSoft = const Color(0xFF3B82F6); // Blue
  final Color _lateEarlySoft = const Color(0xFFF97316); // Orange

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _scaffoldBg => _isDark ? Theme.of(context).scaffoldBackgroundColor : const Color(0xFFF8FAFC);
  Color get _borderColor => _isDark ? const Color(0xFF2D3748) : const Color(0xFFE2E8F0);
  Color get _textPrimary => Theme.of(context).colorScheme.onSurface;
  Color get _textSecondary => _isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

  @override
  void initState() {
    super.initState();
    if (Get.isRegistered<StudentPointReportController>()) {
      Get.delete<StudentPointReportController>();
    }
    controller = Get.put(StudentPointReportController(context: context));
    _searchCtrl = TextEditingController(text: controller.searchQuery.value);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _isFabVisible.dispose();
    if (Get.isRegistered<StudentPointReportController>()) {
      Get.delete<StudentPointReportController>();
    }
    super.dispose();
  }

  String _fmtNum(double v) {
    return v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);
  }

  Color _statusTierColor(String code) {
    switch (code) {
      case 'exemplary':
      case 'discipline_star':
        return _successSoft;
      case 'sp3':
      case 'sp2':
        return _dangerSoft;
      case 'sp1':
        return _lateEarlySoft;
      case 'warning':
      case 'counseling':
        return _warningSoft;
      default:
        return _primarySoft;
    }
  }

  Future<void> _showDateRangePicker() async {
    final initial = controller.selectedDateRange.value ?? drp.DateRange(DateTime.now(), DateTime.now());

    final picked = await drp.showDateRangePickerModalDialog(
      context: context,
      builder: (context, onDateRangeChanged) => drp.DateRangePickerWidget(
        doubleMonth: ResponsiveBuilder.isDesktop(context),
        initialDateRange: initial,
        onDateRangeChanged: (newRange) {
          if (newRange != null) onDateRangeChanged(newRange);
        },
      ),
    );

    if (picked != null) controller.updateDateRange(picked);
  }

  String _formatDateRange(drp.DateRange? range) {
    if (range == null) return AppHelper.translate('select_date');
    if (range.start.year == range.end.year && range.start.month == range.end.month && range.start.day == range.end.day) {
      return DateFormat('dd MMM yyyy').format(range.start);
    }
    return "${DateFormat('d MMM').format(range.start)} - ${DateFormat('d MMM yyyy').format(range.end)}";
  }

  Future<void> _openPointRecapScreen() async {
    await AppRoutes.pushGlobalScreen(
      child: StudentPointRecapScreen(
        initialClassId: controller.selectedClassroomId,
        initialDate: controller.selectedDateRange.value?.end,
      ),
    );
    await controller.fetchReportData();
  }

  void _showExportOptionsModal() {
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
          ),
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
                AppHelper.translate('print_and_export_point_report'),
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: _textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                AppHelper.translate('print_and_export_point_report_subtitle'),
                style: TextStyle(fontSize: 11.5, color: _textSecondary),
              ),
              const SizedBox(height: 16),
              _buildExportOptionTile(
                icon: Remix.printer_line,
                color: _primarySoft,
                title: AppHelper.translate('print_download_pdf'),
                subtitle: AppHelper.translate('pdf_point_report_subtitle'),
                onTap: () {
                  Navigator.pop(ctx);
                  controller.exportToPdf();
                },
              ),
              const SizedBox(height: 10),
              _buildExportOptionTile(
                icon: Remix.file_excel_2_line,
                color: _successSoft,
                title: AppHelper.translate('export_excel_spreadsheet'),
                subtitle: AppHelper.translate('excel_point_report_subtitle'),
                onTap: () {
                  Navigator.pop(ctx);
                  controller.exportToExcel();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildExportOptionTile({
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: _scaffoldBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _borderColor),
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: Colors.white, size: 19),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: _textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(fontSize: 10.5, color: _textSecondary),
                  ),
                ],
              ),
            ),
            Icon(Remix.arrow_right_s_line, size: 18, color: _textSecondary),
          ],
        ),
      ),
    );
  }

  void _showDatesSummaryBottomSheet() {
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: Container(
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.80,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(top: 14, bottom: 16),
                  decoration: BoxDecoration(
                    color: _borderColor,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      AppHelper.translate('daily_point_distribution_sheet'),
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                        color: _textPrimary,
                      ),
                    ),
                    InkWell(
                      onTap: () => Navigator.pop(ctx),
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: _scaffoldBg,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: _borderColor),
                        ),
                        child: Icon(
                          Remix.close_line,
                          color: _textSecondary,
                          size: 16,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Divider(height: 1, color: _borderColor),
              Flexible(
                child: Obx(() {
                  if (controller.summarizedDates.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.all(32),
                      child: Center(
                        child: Text(
                          AppHelper.translate('no_student_point_records_title'),
                          style: TextStyle(
                            fontSize: 12.5,
                            color: _textSecondary,
                          ),
                        ),
                      ),
                    );
                  }
                  return ListView.separated(
                    shrinkWrap: true,
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.all(20),
                    itemCount: controller.summarizedDates.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (_, idx) {
                      final d = controller.summarizedDates[idx];
                      final pos = d['pos_points'] as double? ?? 0.0;
                      final neg = d['neg_points'] as double? ?? 0.0;
                      final skip = d['skipping_count'] as int? ?? 0;
                      final absS = d['absent_school_count'] as int? ?? 0;
                      return Container(
                        padding: const EdgeInsets.all(13),
                        decoration: BoxDecoration(
                          color: _scaffoldBg,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: _borderColor),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Remix.calendar_check_line,
                                  size: 15,
                                  color: _primarySoft,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    d['date']?.toString() ?? '-',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 12.5,
                                      color: _textPrimary,
                                    ),
                                  ),
                                ),
                                Text(
                                  "${d['records_count'] ?? 0} ${AppHelper.translate('records_label')}",
                                  style: TextStyle(
                                    color: _textSecondary,
                                    fontSize: 10.5,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                if (pos > 0)
                                  _buildDotCounter(
                                    AppHelper.translate('positive_point_short'),
                                    "+${_fmtNum(pos)}",
                                    _successSoft,
                                  ),
                                if (neg > 0)
                                  _buildDotCounter(
                                    AppHelper.translate('negative_point_short'),
                                    "-${_fmtNum(neg)}",
                                    _dangerSoft,
                                  ),
                                if (skip > 0)
                                  _buildDotCounter(
                                    AppHelper.translate(
                                      'filter_skipping_activity',
                                    ),
                                    "$skip",
                                    _lateEarlySoft,
                                  ),
                                if (absS > 0)
                                  _buildDotCounter(
                                    AppHelper.translate(
                                      'filter_absent_from_school',
                                    ),
                                    "$absS",
                                    _warningSoft,
                                  ),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  );
                }),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDotCounter(String label, String val, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: _borderColor),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 5,
            height: 5,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 4),
          Text(
            "$label: $val",
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w500,
              color: _textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isMobile = ResponsiveBuilder.isMobile(context);

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: isMobile
          ? ValueListenableBuilder<bool>(
              valueListenable: _isFabVisible,
              builder: (context, isVisible, child) {
                return AnimatedSlide(
                  offset: isVisible ? Offset.zero : const Offset(0, 2.5),
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeOutCubic,
                  child: Padding(
                    padding: EdgeInsets.only(bottom: isMobile ? 80.0 : 16.0),
                    child: Obx(() {
                      final busy = controller.isExporting.value || controller.isExportingPdf.value;
                      return FloatingActionButton.extended(
                        onPressed: busy ? null : _showExportOptionsModal,
                        backgroundColor: _primarySoft,
                        elevation: 2,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        icon: busy
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: LoadingAnimationWidget(),
                              )
                            : const Icon(
                                Remix.download_2_line,
                                color: Colors.white,
                                size: 16,
                              ),
                        label: Text(
                          AppHelper.translate('pdf_or_excel'),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      );
                    }),
                  ),
                );
              },
            )
          : null,
      body: Stack(
        children: [
          Container(
            decoration: BoxDecoration(
              color: _cardBg,
              borderRadius: isMobile ? BorderRadius.zero : const BorderRadius.vertical(top: Radius.circular(24)),
              border: isMobile ? null : Border.all(color: _borderColor),
            ),
            child: ClipRRect(
              borderRadius: isMobile ? BorderRadius.zero : const BorderRadius.vertical(top: Radius.circular(24)),
              child: NotificationListener<ScrollNotification>(
                onNotification: (notification) {
                  if (notification is UserScrollNotification) {
                    if (notification.direction == ScrollDirection.reverse) {
                      if (_isFabVisible.value) _isFabVisible.value = false;
                    } else if (notification.direction == ScrollDirection.forward) {
                      if (!_isFabVisible.value) _isFabVisible.value = true;
                    }
                  }
                  if (notification.metrics.axis == Axis.vertical && notification.metrics.pixels >= notification.metrics.maxScrollExtent - 240) {
                    controller.loadMoreStudents();
                  }
                  return false;
                },
                child: CustomScrollView(
                  physics: const BouncingScrollPhysics(),
                  slivers: [
                    // --- SECTION 1: TOP HEADER & CATCHY ANALYTICS CARD ---
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          isMobile ? 16 : 24,
                          16,
                          isMobile ? 16 : 24,
                          12,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildTopHeader(isMobile),
                            const SizedBox(height: 14),
                            _buildCatchyReportAnalyticsCard(isMobile),
                          ],
                        ),
                      ),
                    ),

                    // --- SECTION 2: STICKY CLASS PILLS, SEARCH & SMART VIEW ---
                    SliverPersistentHeader(
                      pinned: true,
                      delegate: _StickyHeaderDelegate(
                        height: 92.0,
                        child: Container(
                          color: _cardBg,
                          padding: EdgeInsets.symmetric(
                            horizontal: isMobile ? 16 : 24,
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Obx(() {
                                if (controller.availableClassrooms.isEmpty) {
                                  return const SizedBox.shrink();
                                }
                                return SizedBox(
                                  height: 30,
                                  child: ListView.separated(
                                    scrollDirection: Axis.horizontal,
                                    physics: const BouncingScrollPhysics(),
                                    itemCount: controller.availableClassrooms.length,
                                    separatorBuilder: (_, __) => const SizedBox(width: 6),
                                    itemBuilder: (context, idx) {
                                      return Obx(() {
                                        final cls = controller.availableClassrooms[idx];
                                        final active = controller.selectedClassroom.value == cls;
                                        return GestureDetector(
                                          onTap: () => controller.updateClassFilter(cls),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 11,
                                            ),
                                            alignment: Alignment.center,
                                            decoration: BoxDecoration(
                                              color: active ? _textPrimary : _scaffoldBg,
                                              borderRadius: BorderRadius.circular(8),
                                              border: Border.all(
                                                color: active ? _textPrimary : _borderColor,
                                              ),
                                            ),
                                            child: Text(
                                              cls,
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                                                color: active ? _cardBg : _textSecondary,
                                              ),
                                            ),
                                          ),
                                        );
                                      });
                                    },
                                  ),
                                );
                              }),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Expanded(
                                    child: SizedBox(
                                      height: 34,
                                      child: TextField(
                                        controller: _searchCtrl,
                                        onChanged: (v) => controller.searchQuery.value = v,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: _textPrimary,
                                        ),
                                        decoration: InputDecoration(
                                          hintText: AppHelper.translate(
                                            'search_student_or_nisn',
                                          ),
                                          hintStyle: TextStyle(
                                            fontSize: 11,
                                            color: _textSecondary,
                                          ),
                                          prefixIcon: Icon(
                                            Remix.search_line,
                                            size: 14,
                                            color: _textSecondary,
                                          ),
                                          suffixIcon: Obx(
                                            () => controller.searchQuery.value.isNotEmpty
                                                ? IconButton(
                                                    padding: EdgeInsets.zero,
                                                    icon: Icon(
                                                      Remix.close_circle_fill,
                                                      size: 14,
                                                      color: _textSecondary,
                                                    ),
                                                    onPressed: () {
                                                      _searchCtrl.clear();
                                                      controller.searchQuery.value = '';
                                                    },
                                                  )
                                                : const SizedBox.shrink(),
                                          ),
                                          filled: true,
                                          fillColor: _scaffoldBg,
                                          contentPadding: EdgeInsets.zero,
                                          border: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                            borderSide: BorderSide(
                                              color: _borderColor,
                                            ),
                                          ),
                                          enabledBorder: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                            borderSide: BorderSide(
                                              color: _borderColor,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Obx(() {
                                    final mode = controller.smartViewMode.value;
                                    return Container(
                                      height: 34,
                                      padding: const EdgeInsets.all(2.5),
                                      decoration: BoxDecoration(
                                        color: _scaffoldBg,
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(color: _borderColor),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          _buildSmartViewPill(
                                            icon: Remix.list_check_2,
                                            label: AppHelper.translate(
                                              'smart_view_compact',
                                            ),
                                            active: mode == 'compact',
                                            isMobile: isMobile,
                                            onTap: () => controller.smartViewMode.value = 'compact',
                                          ),
                                          _buildSmartViewPill(
                                            icon: Remix.folder_3_line,
                                            label: AppHelper.translate(
                                              'smart_view_by_class',
                                            ),
                                            active: mode == 'by_class',
                                            isMobile: isMobile,
                                            onTap: () => controller.smartViewMode.value = 'by_class',
                                          ),
                                          _buildSmartViewPill(
                                            icon: Remix.medal_line,
                                            label: AppHelper.translate(
                                              'exemplary_and_coaching_tab',
                                            ),
                                            active: mode == 'insights',
                                            isMobile: isMobile,
                                            onTap: () => controller.smartViewMode.value = 'insights',
                                          ),
                                        ],
                                      ),
                                    );
                                  }),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),

                    // --- SECTION 3: STUDENT POINT LIST ---
                    _buildStudentPointList(isMobile),
                    SliverToBoxAdapter(
                      child: SizedBox(height: isMobile ? 80 : 40),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // --- LOADING OVERLAY SAAT EXPORT PDF / EXCEL ---
          Obx(() {
            final isBusy = controller.isExporting.value || controller.isExportingPdf.value;
            if (!isBusy) return const SizedBox.shrink();

            return Positioned.fill(
              child: Container(
                color: Colors.black54,
                alignment: Alignment.center,
                child: Container(
                  width: 285,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 22,
                    vertical: 20,
                  ),
                  decoration: BoxDecoration(
                    color: _cardBg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: _borderColor),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(
                        width: 36,
                        height: 36,
                        child: LoadingAnimationWidget(),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        controller.isExportingPdf.value
                            ? AppHelper.translate('preparing_pdf_document')
                            : AppHelper.translate(
                                'preparing_excel_spreadsheet',
                              ),
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: _textPrimary,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        controller.exportStatusMessage.value.isNotEmpty ? controller.exportStatusMessage.value : AppHelper.translate('please_wait_a_moment'),
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 11, color: _textSecondary),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildSmartViewPill({
    required IconData icon,
    required String label,
    required bool active,
    required bool isMobile,
    required VoidCallback onTap,
  }) {
    final pill = GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: EdgeInsets.symmetric(
          horizontal: isMobile ? 9 : 9,
          vertical: 4.5,
        ),
        decoration: BoxDecoration(
          color: active ? _primarySoft : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
        ),
        alignment: Alignment.center,
        child: isMobile
            ? Icon(
                icon,
                size: 14.5,
                color: active ? Colors.white : _textSecondary,
              )
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    icon,
                    size: 13.5,
                    color: active ? Colors.white : _textSecondary,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                      color: active ? Colors.white : _textSecondary,
                    ),
                  ),
                ],
              ),
      ),
    );
    return isMobile ? Tooltip(message: label, child: pill) : pill;
  }

  // ===========================================================================
  // TOP HEADER (DATE RANGE, TOMBOL REKAP POIN, LOG TANGGAL, PDF & EXCEL)
  // ===========================================================================
  Widget _buildTopHeader(bool isMobile) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppHelper.translate('student_point_report_title'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w600,
                  color: _textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Obx(
                () => Text(
                  "${AppHelper.translate('period_label')}: ${_formatDateRange(controller.selectedDateRange.value)}",
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11, color: _textSecondary),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),

        // Date Range Picker Button
        InkWell(
          onTap: _showDateRangePicker,
          borderRadius: BorderRadius.circular(9),
          child: Container(
            height: 34,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: _scaffoldBg,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: _borderColor),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Remix.calendar_line, size: 14, color: _primarySoft),
                if (!isMobile) ...[
                  const SizedBox(width: 6),
                  Obx(
                    () => Text(
                      _formatDateRange(controller.selectedDateRange.value),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: _textPrimary,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(width: 6),

        // Tombol Menuju StudentPointRecapScreen (Khusus Admin, Principal, atau Guru/Staf BK)
        Obx(() {
          if (!controller.canManagePoints) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.only(right: 6),
            child: DynamicButton(
              onTap: _openPointRecapScreen,
              backgroundColor: _primarySoft,
              borderRadius: BorderRadius.circular(9),
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
              builder: (_) => Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Remix.award_line, size: 14, color: Colors.white),
                  const SizedBox(width: 5),
                  Text(
                    isMobile ? AppHelper.translate('recap_short_btn') : AppHelper.translate('student_point_recap_btn'),
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          );
        }),

        // Tombol Ringkasan Tanggal
        InkWell(
          onTap: _showDatesSummaryBottomSheet,
          borderRadius: BorderRadius.circular(9),
          child: Container(
            height: 34,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: _scaffoldBg,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: _borderColor),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Remix.file_list_3_line, size: 14, color: _textPrimary),
                if (!isMobile) ...[
                  const SizedBox(width: 5),
                  Text(
                    AppHelper.translate('point_logs_sheet_btn'),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: _textPrimary,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),

        if (!isMobile) ...[
          const SizedBox(width: 6),
          Obx(() {
            final isBusy = controller.isExporting.value || controller.isExportingPdf.value;
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                DynamicButton(
                  onTap: isBusy ? null : () => controller.exportToPdf(),
                  backgroundColor: _primarySoft,
                  borderRadius: BorderRadius.circular(9),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 8,
                  ),
                  builder: (_) => Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Remix.printer_line,
                        color: Colors.white,
                        size: 14,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        controller.isExportingPdf.value ? "PDF..." : AppHelper.translate('print_pdf'),
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                DynamicButton(
                  onTap: isBusy ? null : () => controller.exportToExcel(),
                  backgroundColor: _successSoft,
                  borderRadius: BorderRadius.circular(9),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 8,
                  ),
                  builder: (_) => Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Remix.file_excel_2_line,
                        color: Colors.white,
                        size: 14,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        controller.isExporting.value ? "Excel..." : AppHelper.translate('export_excel'),
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          }),
        ],
      ],
    );
  }

  // ===========================================================================
  // CATCHY REPORT ANALYTICS CARD (DONUT RING + TREND BARS + FILTER CHIPS)
  // ===========================================================================
  Widget _buildCatchyReportAnalyticsCard(bool isMobile) {
    return Obx(() {
      final scope = controller.analyticsScopeMode.value;
      final rate = controller.overallDisciplineHealthRate;
      final posVal = controller.totalPositivePoints.value;
      final negVal = controller.totalNegativePoints.value;
      final skipVal = controller.totalSkippingIncidents.value;
      final absSchoolVal = controller.totalAbsentSchoolDays.value;
      final exempCount = controller.totalExemplaryStudents.value;
      final coachSpCount = controller.totalCoachingSpStudents.value;
      final safeCount = controller.totalSafeStudents.value;
      final trendBars = controller.dateTrendBars;

      return Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: _scaffoldBg,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: _borderColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Mode Switcher (Semua Poin | Kehadiran & Bolos | Prestasi & Sanksi)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    child: Container(
                      padding: const EdgeInsets.all(2.5),
                      decoration: BoxDecoration(
                        color: _cardBg,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: _borderColor),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _buildModeTogglePill(
                            label: AppHelper.translate('all_points_scope_tab'),
                            active: scope == 'all',
                            onTap: () => controller.setAnalyticsScopeMode('all'),
                          ),
                          _buildModeTogglePill(
                            label: AppHelper.translate(
                              'attendance_points_scope_tab',
                            ),
                            active: scope == 'attendance',
                            onTap: () => controller.setAnalyticsScopeMode('attendance'),
                          ),
                          _buildModeTogglePill(
                            label: AppHelper.translate(
                              'achievement_sanction_scope_tab',
                            ),
                            active: scope == 'achievement_sanction',
                            onTap: () => controller.setAnalyticsScopeMode(
                              'achievement_sanction',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (controller.activeFilters.isNotEmpty)
                  InkWell(
                    onTap: () => controller.toggleFilter('all'),
                    child: Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: Text(
                        AppHelper.translate('reset_filter'),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: _dangerSoft,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),

            // Middle: Radial Donut Ring + Trend Bars
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                SizedBox(
                  width: 66,
                  height: 66,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      CustomPaint(
                        size: const Size(66, 66),
                        painter: _PointReportDonutRingPainter(
                          exemplaryCount: exempCount,
                          safeCount: safeCount,
                          coachingSpCount: coachSpCount,
                          isDark: _isDark,
                        ),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            "${rate.toStringAsFixed(0)}%",
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: _textPrimary,
                              height: 1.0,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            AppHelper.translate('safe_and_good_short'),
                            style: TextStyle(
                              fontSize: 8.5,
                              color: _textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: trendBars.isEmpty
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppHelper.translate(
                                'point_summary_statistics_title',
                              ),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: _textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              "+${_fmtNum(posVal)} ${AppHelper.translate('positive_point_short')} • -${_fmtNum(negVal)} ${AppHelper.translate('negative_point_short')}",
                              style: TextStyle(
                                fontSize: 11,
                                color: _textSecondary,
                              ),
                            ),
                          ],
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Flexible(
                                  child: Text(
                                    AppHelper.translate(
                                      'point_summary_statistics_title',
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w600,
                                      color: _textPrimary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 6,
                                      height: 6,
                                      decoration: BoxDecoration(
                                        color: _successSoft,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 3.5),
                                    Text(
                                      AppHelper.translate('positive_point_short'),
                                      style: TextStyle(
                                        fontSize: 9.5,
                                        color: _textSecondary,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      width: 6,
                                      height: 6,
                                      decoration: BoxDecoration(
                                        color: _dangerSoft,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 3.5),
                                    Text(
                                      AppHelper.translate('negative_point_short'),
                                      style: TextStyle(
                                        fontSize: 9.5,
                                        color: _textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            SizedBox(
                              height: isMobile ? 74 : 84,
                              width: double.infinity,
                              child: CustomPaint(
                                painter: _PointTrendSplinePainter(
                                  bars: trendBars,
                                  posColor: _successSoft,
                                  negColor: _dangerSoft,
                                  textColor: _textSecondary,
                                  isDark: _isDark,
                                ),
                              ),
                            ),
                          ],
                        ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Bottom: Interactive Metric & Filter Chips
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Row(
                children: [
                  _buildMetricFilterChip(
                    filterKey: 'positive',
                    label: AppHelper.translate('positive_point_short'),
                    value: "+${_fmtNum(posVal)}",
                    color: _successSoft,
                  ),
                  const SizedBox(width: 6),
                  _buildMetricFilterChip(
                    filterKey: 'negative',
                    label: AppHelper.translate('negative_point_short'),
                    value: "-${_fmtNum(negVal)}",
                    color: _dangerSoft,
                  ),
                  const SizedBox(width: 6),
                  _buildMetricFilterChip(
                    filterKey: 'skipping_activity',
                    label: AppHelper.translate('filter_skipping_activity'),
                    value: "$skipVal",
                    color: _lateEarlySoft,
                  ),
                  const SizedBox(width: 6),
                  _buildMetricFilterChip(
                    filterKey: 'absent_school',
                    label: AppHelper.translate('filter_absent_from_school'),
                    value: "$absSchoolVal",
                    color: _warningSoft,
                  ),
                  const SizedBox(width: 6),
                  _buildMetricFilterChip(
                    filterKey: 'exemplary',
                    label: AppHelper.translate('exemplary_students_short'),
                    value: "$exempCount",
                    color: _infoSoft,
                  ),
                  const SizedBox(width: 6),
                  _buildMetricFilterChip(
                    filterKey: 'coaching_sp',
                    label: AppHelper.translate('coaching_and_sp_short'),
                    value: "$coachSpCount",
                    color: _dangerSoft,
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    });
  }

  Widget _buildModeTogglePill({
    required String label,
    required bool active,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: active ? _textPrimary : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: active ? FontWeight.w600 : FontWeight.w400,
            color: active ? _cardBg : _textSecondary,
          ),
        ),
      ),
    );
  }

  Widget _buildMetricFilterChip({
    required String filterKey,
    required String label,
    required String value,
    required Color color,
  }) {
    final active = controller.activeFilters.contains(filterKey);
    return GestureDetector(
      onTap: () => controller.toggleFilter(filterKey),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: active ? color : _cardBg,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: active ? color : _borderColor),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: active ? Colors.white : color,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              "$label: $value",
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: active ? Colors.white : _textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // SECTION 3: STUDENT POINT LIST (COMPACT LAZY LOAD / BY CLASS / TELADAN & SP)
  // ===========================================================================
  Widget _buildStudentPointList(bool isMobile) {
    return Obx(() {
      if (controller.isLoading.value) {
        return const SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.all(40),
            child: Center(child: LoadingAnimationWidget()),
          ),
        );
      }

      if (controller.filteredStudentSummaries.isEmpty) {
        return SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(40),
            child: Center(
              child: Column(
                children: [
                  Icon(
                    Remix.award_line,
                    size: 38,
                    color: Theme.of(context).disabledColor,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    AppHelper.translate('no_student_point_records_title'),
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: _textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }

      final mode = controller.smartViewMode.value;
      if (mode == 'by_class') {
        return _buildByClassSliver(isMobile);
      }
      if (mode == 'insights') {
        return _buildInsightsSliver(isMobile);
      }

      final visible = controller.displayedStudentSummaries.toList();
      final totalCount = controller.filteredStudentSummaries.length;
      final hasMore = totalCount > visible.length;
      return SliverPadding(
        padding: EdgeInsets.symmetric(horizontal: isMobile ? 16 : 24),
        sliver: SliverList(
          delegate: SliverChildBuilderDelegate(
            (context, index) {
              if (index == visible.length) {
                return Padding(
                  padding: const EdgeInsets.only(top: 10, bottom: 8),
                  child: Center(
                    child: InkWell(
                      onTap: controller.loadMoreStudents,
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
                              "${AppHelper.translate('load_more_students_btn')} (${visible.length}/$totalCount)",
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
                );
              }
              return _buildStudentPointCard(visible[index], isMobile);
            },
            childCount: visible.length + (hasMore ? 1 : 0),
          ),
        ),
      );
    });
  }

  Widget _buildByClassSliver(bool isMobile) {
    final grouped = controller.groupedByClass;
    final keys = grouped.keys.toList();

    return SliverPadding(
      padding: EdgeInsets.symmetric(horizontal: isMobile ? 16 : 24),
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, idx) {
            final clsName = keys[idx];
            final entries = grouped[clsName]!;
            final summary = controller.computeClassSummary(clsName, entries);

            return Obx(() {
              final expanded = controller.expandedClassGroups.contains(clsName);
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
                            const SizedBox(width: 8),
                            Text(
                              "${summary.studentCount} ${AppHelper.translate('students')}",
                              style: TextStyle(
                                fontSize: 11,
                                color: _textSecondary,
                              ),
                            ),
                            const Spacer(),
                            _buildDotCounter(
                              "+",
                              _fmtNum(summary.totalPositivePoints),
                              _successSoft,
                            ),
                            const SizedBox(width: 6),
                            _buildDotCounter(
                              "-",
                              _fmtNum(summary.totalNegativePoints),
                              _dangerSoft,
                            ),
                            const SizedBox(width: 8),
                            Icon(
                              expanded ? Remix.arrow_up_s_line : Remix.arrow_down_s_line,
                              size: 16,
                              color: _textSecondary,
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (expanded) ...[
                      Divider(height: 1, color: _borderColor),
                      Padding(
                        padding: const EdgeInsets.all(10),
                        child: Column(
                          children: entries.map((s) => _buildStudentPointCard(s, isMobile)).toList(),
                        ),
                      ),
                    ],
                  ],
                ),
              );
            });
          },
          childCount: keys.length,
        ),
      ),
    );
  }

  Widget _buildInsightsSliver(bool isMobile) {
    final exemplary = controller.exemplaryStudentsList.take(25).toList();
    final coaching = controller.coachingNeededStudentsList.take(25).toList();

    return SliverPadding(
      padding: EdgeInsets.symmetric(horizontal: isMobile ? 16 : 24),
      sliver: SliverToBoxAdapter(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "${AppHelper.translate('exemplary_students_section_title')} (${exemplary.length})",
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: _successSoft,
              ),
            ),
            const SizedBox(height: 8),
            if (exemplary.isEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Text(
                  "-",
                  style: TextStyle(fontSize: 11.5, color: _textSecondary),
                ),
              )
            else
              ...exemplary.map((s) => _buildStudentPointCard(s, isMobile)),
            const SizedBox(height: 16),
            Text(
              "${AppHelper.translate('coaching_needed_section_title')} (${coaching.length})",
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: _dangerSoft,
              ),
            ),
            const SizedBox(height: 8),
            if (coaching.isEmpty)
              Text(
                "-",
                style: TextStyle(fontSize: 11.5, color: _textSecondary),
              )
            else
              ...coaching.map((s) => _buildStudentPointCard(s, isMobile)),
          ],
        ),
      ),
    );
  }

  Widget _buildStudentPointCard(StudentPointSummaryItem item, bool isMobile) {
    final statusColor = _statusTierColor(item.statusCode);

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: _borderColor),
      ),
      child: InkWell(
        onTap: () => _showStudentPointDetailBottomSheet(item),
        borderRadius: BorderRadius.circular(11),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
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
                    fontSize: 12.5,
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
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: _textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      "${item.className} • +${_fmtNum(item.totalPositivePoints)} / -${_fmtNum(item.totalNegativePoints)}${item.skippingActivityCount > 0 ? ' • ${item.skippingActivityCount}x ${AppHelper.translate("skipping_activity_short")}' : ''}${item.absentFromSchoolDaysCount > 0 ? ' • ${item.absentFromSchoolDaysCount} ${AppHelper.translate("days_absent_school_short")}' : ''}",
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11, color: _textSecondary),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _buildDotCounter(
                item.statusLabel,
                _fmtNum(item.netScore),
                statusColor,
              ),
            ],
          ),
        ),
      ),
    );
  }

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
          maxHeight: MediaQuery.of(context).size.height * 0.84,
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
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: _borderColor,
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            Row(
              children: [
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
                        style: TextStyle(fontSize: 11.5, color: _textSecondary),
                      ),
                    ],
                  ),
                ),
                _buildDotCounter(
                  item.statusLabel,
                  _fmtNum(item.netScore),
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
                      _openPointRecapScreen();
                    },
                    backgroundColor: _primarySoft,
                    borderRadius: BorderRadius.circular(8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    builder: (_) => Text(
                      AppHelper.translate('student_point_recap_btn'),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            if (item.records.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Center(
                  child: Text(
                    AppHelper.translate('no_student_point_records_desc'),
                    style: TextStyle(fontSize: 11.5, color: _textSecondary),
                  ),
                ),
              )
            else
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  physics: const BouncingScrollPhysics(),
                  itemCount: item.records.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (_, i) {
                    final r = item.records[i];
                    final isPos = r.isPositive;
                    final c = isPos ? _successSoft : _dangerSoft;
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
                          _buildDotCounter(
                            isPos ? "+" : "-",
                            _fmtNum(r.points),
                            c,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  r.title,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: _textPrimary,
                                  ),
                                ),
                                if (r.reason.isNotEmpty && r.reason != r.title) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    r.reason,
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: _textSecondary,
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 4),
                                Text(
                                  "${r.formattedDate} • ${r.typeLabel}",
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    color: _textSecondary,
                                  ),
                                ),
                              ],
                            ),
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

class _PointReportDonutRingPainter extends CustomPainter {
  final int exemplaryCount;
  final int safeCount;
  final int coachingSpCount;
  final bool isDark;

  _PointReportDonutRingPainter({
    required this.exemplaryCount,
    required this.safeCount,
    required this.coachingSpCount,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - 8) / 2;
    const strokeW = 7.0;

    final bgPaint = Paint()
      ..color = isDark ? const Color(0xFF2D3748) : const Color(0xFFE2E8F0)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeW;
    canvas.drawCircle(center, radius, bgPaint);

    final total = exemplaryCount + safeCount + coachingSpCount;
    if (total <= 0) return;

    double startAngle = -math.pi / 2;
    final segments = [
      (exemplaryCount, const Color(0xFF10B981)),
      (safeCount, const Color(0xFF4F46E5)),
      (coachingSpCount, const Color(0xFFF43F5E)),
    ];

    for (final seg in segments) {
      if (seg.$1 <= 0) continue;
      final sweep = (seg.$1 / total) * 2 * math.pi;
      final paint = Paint()
        ..color = seg.$2
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeW
        ..strokeCap = StrokeCap.butt;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startAngle,
        sweep,
        false,
        paint,
      );
      startAngle += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _PointReportDonutRingPainter oldDelegate) => true;
}

class _StickyHeaderDelegate extends SliverPersistentHeaderDelegate {
  final Widget child;
  final double height;

  _StickyHeaderDelegate({required this.child, required this.height});

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return SizedBox.expand(child: child);
  }

  @override
  double get maxExtent => height;

  @override
  double get minExtent => height;

  @override
  bool shouldRebuild(covariant _StickyHeaderDelegate oldDelegate) => oldDelegate.height != height || oldDelegate.child != child;
}

class _PointTrendSplinePainter extends CustomPainter {
  final List<
    ({
      String label,
      double posRatio,
      double negRatio,
    })
  >
  bars;
  final Color posColor;
  final Color negColor;
  final Color textColor;
  final bool isDark;

  _PointTrendSplinePainter({
    required this.bars,
    required this.posColor,
    required this.negColor,
    required this.textColor,
    required this.isDark,
  });

  Path _buildSmoothSpline(List<Offset> pts) {
    final path = Path();
    if (pts.isEmpty) return path;
    path.moveTo(pts.first.dx, pts.first.dy);
    if (pts.length == 1) {
      path.lineTo(pts.first.dx + 1, pts.first.dy);
      return path;
    }
    for (int i = 0; i < pts.length - 1; i++) {
      final p0 = pts[i];
      final p1 = pts[i + 1];
      final midX = (p0.dx + p1.dx) / 2;
      path.cubicTo(midX, p0.dy, midX, p1.dy, p1.dx, p1.dy);
    }
    return path;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (bars.isEmpty) return;

    const double topPad = 14.0;
    const double labelH = 15.0;
    final double chartH = math.max(24.0, size.height - topPad - labelH);
    final int n = bars.length;

    final gridPaint = Paint()
      ..color = (isDark ? Colors.white : Colors.black).withOpacity(0.06)
      ..strokeWidth = 1.0;

    for (final r in [0.0, 0.5, 1.0]) {
      final y = topPad + chartH * (1.0 - r);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final List<Offset> posPts = [];
    final List<Offset> negPts = [];

    if (n == 1) {
      final b = bars.first;
      final py = topPad + chartH * (1.0 - b.posRatio.clamp(0.0, 1.0));
      final ny = topPad + chartH * (1.0 - b.negRatio.clamp(0.0, 1.0));
      posPts.addAll([
        Offset(8, py + 2),
        Offset(size.width * 0.5, py),
        Offset(size.width - 8, py + 2),
      ]);
      negPts.addAll([
        Offset(8, ny + 1),
        Offset(size.width * 0.5, ny),
        Offset(size.width - 8, ny + 1),
      ]);
    } else {
      final double padX = math.min(18.0, size.width * 0.06);
      final double usableW = math.max(10.0, size.width - padX * 2);
      for (int i = 0; i < n; i++) {
        final b = bars[i];
        final cx = padX + (i / (n - 1)) * usableW;
        posPts.add(
          Offset(cx, topPad + chartH * (1.0 - b.posRatio.clamp(0.0, 1.0))),
        );
        negPts.add(
          Offset(cx, topPad + chartH * (1.0 - b.negRatio.clamp(0.0, 1.0))),
        );
      }
    }

    final baselineY = topPad + chartH;

    // Negative Points Spline
    final negSpline = _buildSmoothSpline(negPts);
    final negArea = Path.from(negSpline)
      ..lineTo(negPts.last.dx, baselineY)
      ..lineTo(negPts.first.dx, baselineY)
      ..close();
    canvas.drawPath(
      negArea,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(0, topPad),
          Offset(0, baselineY),
          [negColor.withOpacity(0.18), negColor.withOpacity(0.0)],
        ),
    );
    canvas.drawPath(
      negSpline,
      Paint()
        ..color = negColor.withOpacity(0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.9
        ..strokeCap = StrokeCap.round,
    );

    // Positive Points Spline
    final posSpline = _buildSmoothSpline(posPts);
    final posArea = Path.from(posSpline)
      ..lineTo(posPts.last.dx, baselineY)
      ..lineTo(posPts.first.dx, baselineY)
      ..close();
    canvas.drawPath(
      posArea,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(0, topPad),
          Offset(0, baselineY),
          [posColor.withOpacity(0.28), posColor.withOpacity(0.02)],
        ),
    );
    canvas.drawPath(
      posSpline,
      Paint()
        ..color = posColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round,
    );

    final int step = n > 8 ? ((n / 6).ceil()) : 1;
    for (int i = 0; i < n; i++) {
      final b = bars[i];
      final pt = n == 1 ? posPts[1] : posPts[i];
      final npt = n == 1 ? negPts[1] : negPts[i];

      canvas.drawCircle(pt, 3.8, Paint()..color = posColor);
      canvas.drawCircle(
        pt,
        1.8,
        Paint()..color = isDark ? const Color(0xFF1E293B) : Colors.white,
      );

      if (b.negRatio > 0) {
        canvas.drawCircle(npt, 3.2, Paint()..color = negColor);
      }

      if (i % step == 0 || i == n - 1) {
        final lTp = TextPainter(
          text: TextSpan(
            text: b.label,
            style: TextStyle(
              fontSize: 8.5,
              fontWeight: FontWeight.w500,
              color: textColor,
            ),
          ),
          textDirection: ui.TextDirection.ltr,
        )..layout();
        final lx = (pt.dx - lTp.width / 2).clamp(0.0, size.width - lTp.width);
        lTp.paint(canvas, Offset(lx, baselineY + 3));
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PointTrendSplinePainter oldDelegate) => true;
}
