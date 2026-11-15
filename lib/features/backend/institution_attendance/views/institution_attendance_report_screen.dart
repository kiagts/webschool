import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_date_range_picker/flutter_date_range_picker.dart' as drp;
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';

import 'package:skulhub/models/institution_attendance/institution_attendance_recap_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import 'package:skulhub/config/routes/app_routes.dart';

import '../controllers/institution_attendance_report_controller.dart';
import 'attendance_records_screen.dart';
import 'institution_attendance_recap_screen.dart';

class InstitutionAttendanceReportScreen extends StatefulWidget {
  const InstitutionAttendanceReportScreen({super.key});

  @override
  State<InstitutionAttendanceReportScreen> createState() => _InstitutionAttendanceReportScreenState();
}

class _InstitutionAttendanceReportScreenState extends State<InstitutionAttendanceReportScreen> {
  late final InstitutionAttendanceReportController controller;
  late final TextEditingController _searchCtrl;

  final ValueNotifier<bool> _isFabVisible = ValueNotifier(true);
  final RxBool _isSlotMode = false.obs;

  // --- MODERN MINIMALIST PALETTE ---
  final Color _primarySoft = const Color(0xFF4F46E5); // Indigo
  final Color _successSoft = const Color(0xFF10B981); // Emerald
  final Color _dangerSoft = const Color(0xFFF43F5E); // Rose
  final Color _warningSoft = const Color(0xFFF59E0B); // Amber
  final Color _infoSoft = const Color(0xFF3B82F6); // Blue
  final Color _lateEarlySoft = const Color(0xFFF97316); // Orange

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _scaffoldBg => _isDark ? Theme.of(context).scaffoldBackgroundColor : const Color(0xFFF8FAFC);
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.07) : const Color(0xFFE2E8F0).withOpacity(0.85);
  Color get _textPrimary => Theme.of(context).colorScheme.onSurface;
  Color get _textSecondary => Theme.of(context).colorScheme.onSurface.withOpacity(0.52);

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      InstitutionAttendanceReportController(context: context),
    );
    _searchCtrl = TextEditingController(text: controller.searchQuery.value);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _isFabVisible.dispose();
    if (Get.isRegistered<InstitutionAttendanceReportController>()) {
      Get.delete<InstitutionAttendanceReportController>();
    }
    super.dispose();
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
    if (range == null) return AppHelper.translate("select_date");
    if (range.start.year == range.end.year && range.start.month == range.end.month && range.start.day == range.end.day) {
      return DateFormat('dd MMM yyyy').format(range.start);
    }
    return "${DateFormat('d MMM').format(range.start)} - ${DateFormat('d MMM yyyy').format(range.end)}";
  }

  // Menggunakan useRootNavigator: true sesuai permintaan
  void _showExportOptionsModal() {
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: _cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: _borderColor,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    AppHelper.translate("print_and_export_attendance_report"),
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
                        size: 16,
                        color: _textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                AppHelper.translate("export_inst_report_modal_subtitle"),
                style: TextStyle(fontSize: 11, color: _textSecondary),
              ),
              const SizedBox(height: 16),
              _buildExportOptionTile(
                icon: Remix.printer_line,
                color: _primarySoft,
                title: AppHelper.translate("print_download_pdf"),
                subtitle: AppHelper.translate("export_inst_pdf_option_subtitle"),
                onTap: () {
                  Navigator.pop(ctx);
                  controller.exportToPdf();
                },
              ),
              const SizedBox(height: 10),
              _buildExportOptionTile(
                icon: Remix.file_excel_2_line,
                color: _successSoft,
                title: AppHelper.translate("export_excel_spreadsheet"),
                subtitle: AppHelper.translate("export_inst_excel_option_subtitle"),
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
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: color.withOpacity(0.10),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(icon, color: color, size: 18),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 12.5,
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
            Icon(Remix.arrow_right_s_line, size: 17, color: _textSecondary),
          ],
        ),
      ),
    );
  }

  void _showSessionsBottomSheet() {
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
            maxHeight: MediaQuery.of(context).size.height * 0.82,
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
                      AppHelper.translate("attendance_sheets"),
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
                child: ListView.separated(
                  shrinkWrap: true,
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.all(20),
                  itemCount: controller.summarizedSessions.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final s = controller.summarizedSessions[index];
                    final stats = s['stats'] as Map<String, dynamic>;
                    final slotStats = s['slot_stats'] as Map<String, dynamic>;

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
                                  s['title'],
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 12.5,
                                    color: _textPrimary,
                                  ),
                                ),
                              ),
                              Text(
                                s['date'],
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
                              if (stats['present'] > 0) _buildDotCounter(AppHelper.translate("present"), stats['present'], _successSoft),
                              if (stats['early'] > 0) _buildDotCounter(AppHelper.translate("early_short"), stats['early'], _infoSoft),
                              if (stats['late'] > 0) _buildDotCounter(AppHelper.translate("late_short"), stats['late'], _warningSoft),
                              if (stats['late_and_early'] > 0) _buildDotCounter("T&C", stats['late_and_early'], _lateEarlySoft),
                              if (stats['permission'] > 0) _buildDotCounter(AppHelper.translate("permission"), stats['permission'], _primarySoft),
                              if (stats['sick'] > 0) _buildDotCounter(AppHelper.translate("sick"), stats['sick'], Colors.amber),
                              if (stats['absent'] > 0) _buildDotCounter(AppHelper.translate("absent"), stats['absent'], _dangerSoft),
                            ],
                          ),
                          if (slotStats['present'] > 0 || slotStats['sick'] > 0 || slotStats['permission'] > 0 || slotStats['absent'] > 0) ...[
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                if (slotStats['present'] > 0) _buildDotCounter(AppHelper.translate("slot_present_label"), slotStats['present'], _successSoft),
                                if (slotStats['permission'] > 0) _buildDotCounter(AppHelper.translate("slot_permit_label"), slotStats['permission'], _primarySoft),
                                if (slotStats['sick'] > 0) _buildDotCounter(AppHelper.translate("slot_sick_label"), slotStats['sick'], Colors.amber),
                                if (slotStats['absent'] > 0) _buildDotCounter(AppHelper.translate("slot_absent_label"), slotStats['absent'], _dangerSoft),
                              ],
                            ),
                          ],
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDotCounter(String label, int count, Color color) {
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
            "$label: $count",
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
                          AppHelper.translate("pdf_or_excel"),
                          style: TextStyle(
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
              child: NotificationListener<UserScrollNotification>(
                onNotification: (notification) {
                  if (notification.direction == ScrollDirection.reverse) {
                    if (_isFabVisible.value) _isFabVisible.value = false;
                  } else if (notification.direction == ScrollDirection.forward) {
                    if (!_isFabVisible.value) _isFabVisible.value = true;
                  }
                  return false;
                },
                child: CustomScrollView(
                  physics: const BouncingScrollPhysics(),
                  slivers: [
                    // --- SECTION 1: HEADER & CATCHY ANALYTICS GRAPH ---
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

                    // --- SECTION 2: STICKY CLASS PILLS, SMART VIEW & SEARCH ---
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
                              // Horizontal Class Selector Pills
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

                              // Search Bar & Smart View Mode Toggle (Ringkas | Per Kelas | Rajin & Bolos)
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
                                          hintText: AppHelper.translate('search_student_or_class_hint'),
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
                                            borderRadius: BorderRadius.circular(8),
                                            borderSide: BorderSide(color: _borderColor),
                                          ),
                                          enabledBorder: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(8),
                                            borderSide: BorderSide(color: _borderColor),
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
                                            label: AppHelper.translate('smart_view_compact'),
                                            active: mode == 'compact',
                                            isMobile: isMobile,
                                            onTap: () => controller.smartViewMode.value = 'compact',
                                          ),
                                          _buildSmartViewPill(
                                            icon: Remix.folder_3_line,
                                            label: AppHelper.translate('smart_view_by_class'),
                                            active: mode == 'by_class',
                                            isMobile: isMobile,
                                            onTap: () => controller.smartViewMode.value = 'by_class',
                                          ),
                                          _buildSmartViewPill(
                                            icon: Remix.medal_line,
                                            label: AppHelper.translate('diligent_and_truant_tab'),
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

                    // --- SECTION 3: STUDENT LIST (COMPACT / BY CLASS / RAJIN & BOLOS) ---
                    _buildStudentList(isMobile),
                    SliverToBoxAdapter(
                      child: SizedBox(height: isMobile ? 80 : 40),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // --- LOADING INDICATOR OVERLAY SAAT EXPORT EXCEL ATAU PDF ---
          Obx(() {
            final isBusy = controller.isExporting.value || controller.isExportingPdf.value;
            if (!isBusy) return const SizedBox.shrink();

            return Positioned.fill(
              child: Container(
                color: Colors.black.withOpacity(0.38),
                alignment: Alignment.center,
                child: Container(
                  width: 290,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 22,
                    vertical: 20,
                  ),
                  decoration: BoxDecoration(
                    color: _cardBg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: _borderColor),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.12),
                        blurRadius: 24,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(
                        width: 38,
                        height: 38,
                        child: LoadingAnimationWidget(),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        controller.isExportingPdf.value ? AppHelper.translate("preparing_pdf_document") : AppHelper.translate("preparing_excel_spreadsheet"),
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: _textPrimary,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        controller.exportStatusMessage.value.isNotEmpty ? controller.exportStatusMessage.value : AppHelper.translate("please_wait_a_moment"),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 11,
                          color: _textSecondary,
                          height: 1.3,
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
  // TOP HEADER (DATE RANGE, SESSIONS SHEET, PDF & EXCEL EXPORT)
  // ===========================================================================
  Widget _buildTopHeader(bool isMobile) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppHelper.translate("attendance_report_label"),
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
                  style: TextStyle(fontSize: 11, color: _textSecondary),
                ),
              ),
            ],
          ),
        ),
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
        InkWell(
          onTap: () async {
            await AppRoutes.pushGlobalScreen(
              child: AttendanceRecordsScreen(
                isEventMode: false,
                initialDate: controller.selectedDateRange.value?.start,
              ),
            );
            await controller.fetchReportData();
          },
          borderRadius: BorderRadius.circular(9),
          child: Container(
            height: 34,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: _primarySoft,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Remix.qr_scan_2_line, size: 14, color: Colors.white),
                if (!isMobile) ...[
                  const SizedBox(width: 5),
                  Text(
                    AppHelper.translate("attendance_records"),
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(width: 6),
        InkWell(
          onTap: () async {
            await AppRoutes.pushGlobalScreen(
              child: InstitutionAttendanceRecapScreen(
                initialDate: controller.selectedDateRange.value?.start,
              ),
            );
            await controller.fetchReportData();
          },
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
                Icon(Remix.file_list_3_line, size: 14, color: _primarySoft),
                if (!isMobile) ...[
                  const SizedBox(width: 5),
                  Text(
                    AppHelper.translate("daily_attendance_recap"),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: _textPrimary,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(width: 6),
        InkWell(
          onTap: _showSessionsBottomSheet,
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
                    AppHelper.translate("session"),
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
          Obx(
            () => DynamicButton(
              onTap: (controller.isExportingPdf.value || controller.isExporting.value) ? null : () => controller.exportToPdf(),
              backgroundColor: _primarySoft,
              borderRadius: BorderRadius.circular(9),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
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
                    controller.isExportingPdf.value ? "PDF..." : AppHelper.translate("print_pdf"),
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 6),
          Obx(
            () => DynamicButton(
              onTap: (controller.isExporting.value || controller.isExportingPdf.value) ? null : () => controller.exportToExcel(),
              backgroundColor: _successSoft,
              borderRadius: BorderRadius.circular(9),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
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
                    controller.isExporting.value ? "Excel..." : "Excel + Slot",
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  // ===========================================================================
  // CATCHY REPORT ANALYTICS CARD (RADIAL DONUT + TREND BARS + FILTER CHIPS)
  // ===========================================================================
  Widget _buildCatchyReportAnalyticsCard(bool isMobile) {
    return Obx(() {
      final bool slotMode = _isSlotMode.value;
      final double rate = slotMode ? controller.overallSlotRate : controller.overallGlobalRate;

      final int presentVal = slotMode ? controller.totalSlotPresent.value : (controller.totalPresent.value + controller.totalEarly.value + controller.totalLate.value + controller.totalLateAndEarly.value);
      final int permitVal = slotMode ? controller.totalSlotPermission.value : controller.totalPermission.value;
      final int sickVal = slotMode ? controller.totalSlotSick.value : controller.totalSick.value;
      final int absentVal = slotMode ? controller.totalSlotAbsent.value : controller.totalAbsent.value;

      final trendBars = controller.sessionTrendBars;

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
            // Top bar: Mode Switcher (Harian Global vs Per-Slot Mapel) + Reset Filter
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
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
                        label: AppHelper.translate("global_daily"),
                        active: !slotMode,
                        onTap: () {
                          _isSlotMode.value = false;
                          controller.toggleFilter('all');
                        },
                      ),
                      _buildModeTogglePill(
                        label: AppHelper.translate("per_subject_slot_tab"),
                        active: slotMode,
                        onTap: () {
                          _isSlotMode.value = true;
                          controller.toggleFilter('all');
                        },
                      ),
                    ],
                  ),
                ),
                if (controller.activeFilters.isNotEmpty)
                  InkWell(
                    onTap: () => controller.toggleFilter('all'),
                    child: Text(
                      AppHelper.translate("reset_filter"),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: _dangerSoft,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),

            // Middle: Radial Donut Ring + Trend Graph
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
                        painter: _ReportDonutRingPainter(
                          present: presentVal,
                          permit: permitVal,
                          sick: sickVal,
                          absent: absentVal,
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
                            slotMode ? "Slot" : AppHelper.translate("present"),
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
                              slotMode ? AppHelper.translate("slot_attendance_summary_title") : AppHelper.translate("daily_attendance_summary_title"),
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w500,
                                color: _textPrimary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              AppHelper.translate("select_date_or_tap_chip_hint"),
                              style: TextStyle(
                                fontSize: 10.5,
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
                                    slotMode ? "${AppHelper.translate('slot_attendance_trend')} (${trendBars.length} ${AppHelper.translate('session')})" : "${AppHelper.translate('daily_attendance_trend')} (${trendBars.length} ${AppHelper.translate('session')})",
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
                                      AppHelper.translate('present'),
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
                                        color: _infoSoft,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 3.5),
                                    Text(
                                      AppHelper.translate('permit_or_sick_col'),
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
                                painter: _SessionTrendBarPainter(
                                  bars: trendBars,
                                  isSlotMode: slotMode,
                                  presentColor: _successSoft,
                                  permitColor: _infoSoft,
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

            const SizedBox(height: 12),
            Divider(height: 1, color: _borderColor),
            const SizedBox(height: 10),

            // Bottom: Interactive Filter Chips
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Row(
                children: slotMode
                    ? [
                        _buildFilterStatPill(
                          AppHelper.translate("slot_present_label"),
                          controller.totalSlotPresent.value,
                          _successSoft,
                          'slot_present',
                        ),
                        const SizedBox(width: 6),
                        _buildFilterStatPill(
                          AppHelper.translate("slot_permit_label"),
                          controller.totalSlotPermission.value,
                          _infoSoft,
                          'slot_permission',
                        ),
                        const SizedBox(width: 6),
                        _buildFilterStatPill(
                          AppHelper.translate("slot_sick_label"),
                          controller.totalSlotSick.value,
                          _warningSoft,
                          'slot_sick',
                        ),
                        const SizedBox(width: 6),
                        _buildFilterStatPill(
                          AppHelper.translate("slot_absent_label"),
                          controller.totalSlotAbsent.value,
                          _dangerSoft,
                          'slot_absent',
                        ),
                      ]
                    : [
                        _buildFilterStatPill(
                          AppHelper.translate("present"),
                          controller.totalPresent.value,
                          _successSoft,
                          'present',
                        ),
                        const SizedBox(width: 6),
                        _buildFilterStatPill(
                          AppHelper.translate("late_short"),
                          controller.totalLate.value,
                          _warningSoft,
                          'late',
                        ),
                        const SizedBox(width: 6),
                        _buildFilterStatPill(
                          AppHelper.translate("early_leave"),
                          controller.totalEarly.value,
                          _infoSoft,
                          'early',
                        ),
                        const SizedBox(width: 6),
                        _buildFilterStatPill(
                          AppHelper.translate("late_and_early_short"),
                          controller.totalLateAndEarly.value,
                          _lateEarlySoft,
                          'late_and_early',
                        ),
                        const SizedBox(width: 6),
                        _buildFilterStatPill(
                          AppHelper.translate("permission"),
                          controller.totalPermission.value,
                          _primarySoft,
                          'permission',
                        ),
                        const SizedBox(width: 6),
                        _buildFilterStatPill(
                          AppHelper.translate("sick"),
                          controller.totalSick.value,
                          Colors.amber,
                          'sick',
                        ),
                        const SizedBox(width: 6),
                        _buildFilterStatPill(
                          AppHelper.translate("absent"),
                          controller.totalAbsent.value,
                          _dangerSoft,
                          'absent',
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
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4.5),
        decoration: BoxDecoration(
          color: active ? _primarySoft : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: active ? FontWeight.w600 : FontWeight.w400,
            color: active ? Colors.white : _textSecondary,
          ),
        ),
      ),
    );
  }

  Widget _buildFilterStatPill(
    String label,
    int value,
    Color color,
    String filterKey,
  ) {
    final bool isSelected = controller.activeFilters.contains(filterKey);

    return InkWell(
      onTap: () => controller.toggleFilter(filterKey),
      borderRadius: BorderRadius.circular(8),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: isSelected ? color.withOpacity(0.10) : _cardBg,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? color.withOpacity(0.5) : _borderColor,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 5.5,
              height: 5.5,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 5),
            Text(
              "$label ($value)",
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                color: isSelected ? color : _textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // STUDENT LIST (COMPACT / BY CLASS / ANALITIK RAJIN & BOLOS)
  // ===========================================================================
  Widget _buildStudentList(bool isMobile) {
    return SliverPadding(
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 16 : 24,
        vertical: 8,
      ),
      sliver: Obx(() {
        if (controller.isLoading.value) {
          return const SliverToBoxAdapter(
            child: Center(
              child: Padding(
                padding: EdgeInsets.all(40.0),
                child: LoadingAnimationWidget(),
              ),
            ),
          );
        }
        if (controller.filteredStudentDetails.isEmpty) {
          return SliverToBoxAdapter(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(40.0),
                child: Column(
                  children: [
                    Icon(
                      Remix.folder_user_line,
                      size: 36,
                      color: _textSecondary.withOpacity(0.35),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      AppHelper.translate("no_students_found_2"),
                      style: TextStyle(color: _textSecondary, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        // MODE 3: LAPORAN ANALITIK SISWA RAJIN & RAWAN BOLOS
        if (controller.smartViewMode.value == 'insights') {
          return SliverToBoxAdapter(
            child: _buildDiligentAndTruantInsightsView(isMobile),
          );
        }

        // MODE 2: SMART VIEW GROUPING PER KELAS (+ RATA-RATA KELAS)
        if (controller.smartViewMode.value == 'by_class') {
          final grouped = controller.groupedByClass;
          final classKeys = grouped.keys.toList();

          return SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                final cls = classKeys[index];
                final items = grouped[cls]!;
                return _buildClassGroupAccordion(cls, items, isMobile);
              },
              childCount: classKeys.length,
            ),
          );
        }

        // MODE 1: DAFTAR RINGKAS
        return SliverList(
          delegate: SliverChildBuilderDelegate(
            (context, index) {
              final entry = controller.filteredStudentDetails[index];
              return _StudentCompactCard(
                student: entry.key,
                stats: entry.value,
                isSlotMode: _isSlotMode.value,
                borderColor: _borderColor,
                primaryColor: _primarySoft,
                lateEarlyColor: _lateEarlySoft,
              );
            },
            childCount: controller.filteredStudentDetails.length,
          ),
        );
      }),
    );
  }

  // ===========================================================================
  // TAMPILAN LAPORAN ANALITIK SISWA RAJIN (TELADAN) VS SERING BOLOS / RAWAN
  // ===========================================================================
  Widget _buildDiligentAndTruantInsightsView(bool isMobile) {
    final diligent = controller.diligentStudentsList;
    final truant = controller.truantStudentsList;

    if (!isMobile) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: _buildInsightSectionCard(
              title: AppHelper.translate("diligent_exemplary_students_title"),
              subtitle: "${AppHelper.translate("zero_daily_and_slot_absent_subtitle")} (${diligent.length} ${AppHelper.translate("students")})",
              accentColor: _successSoft,
              icon: Remix.medal_line,
              entries: diligent,
              isTruantCard: false,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: _buildInsightSectionCard(
              title: AppHelper.translate("truant_at_risk_students_title"),
              subtitle: "${AppHelper.translate("has_daily_or_slot_absent_subtitle")} (${truant.length} ${AppHelper.translate("students")})",
              accentColor: _dangerSoft,
              icon: Remix.error_warning_line,
              entries: truant,
              isTruantCard: true,
            ),
          ),
        ],
      );
    }

    return Column(
      children: [
        _buildInsightSectionCard(
          title: AppHelper.translate("diligent_exemplary_students_title"),
          subtitle: "${AppHelper.translate("zero_daily_and_slot_absent_subtitle")} (${diligent.length} ${AppHelper.translate("students")})",
          accentColor: _successSoft,
          icon: Remix.medal_line,
          entries: diligent,
          isTruantCard: false,
        ),
        const SizedBox(height: 14),
        _buildInsightSectionCard(
          title: AppHelper.translate("truant_at_risk_students_title"),
          subtitle: "${AppHelper.translate("has_daily_or_slot_absent_subtitle")} (${truant.length} ${AppHelper.translate("students")})",
          accentColor: _dangerSoft,
          icon: Remix.error_warning_line,
          entries: truant,
          isTruantCard: true,
        ),
      ],
    );
  }

  Widget _buildInsightSectionCard({
    required String title,
    required String subtitle,
    required Color accentColor,
    required IconData icon,
    required List<MapEntry<StudentAdmissionModel, StudentInstStats>> entries,
    required bool isTruantCard,
  }) {
    final displayList = entries.take(25).toList();

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: accentColor.withOpacity(0.10),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, size: 16, color: accentColor),
              ),
              const SizedBox(width: 10),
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
                    Text(
                      subtitle,
                      style: TextStyle(fontSize: 10.5, color: _textSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Divider(height: 1, color: _borderColor),
          if (displayList.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Text(
                  isTruantCard ? AppHelper.translate("no_truant_students_in_period") : AppHelper.translate("no_exemplary_students_in_period"),
                  style: TextStyle(fontSize: 11, color: _textSecondary),
                ),
              ),
            )
          else
            ...List.generate(displayList.length, (idx) {
              final st = displayList[idx].key;
              final s = displayList[idx].value;
              final String tagText = isTruantCard
                  ? ((s.absent >= 3 || s.slotAbsent >= 6) ? AppHelper.translate("bk_call_tag") : (s.absent >= 1 ? AppHelper.translate("homeroom_teacher_tag") : AppHelper.translate("monitoring_tag")))
                  : ((s.totalLateCombined == 0 && s.percent == 100) ? AppHelper.translate("exemplary_100_tag") : AppHelper.translate("predicate_very_diligent"));

              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    SizedBox(
                      width: 22,
                      child: Text(
                        "${idx + 1}",
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: _textSecondary,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  st.name ?? '-',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                    color: _textPrimary,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                "• ${st.className ?? '-'}",
                                style: TextStyle(
                                  fontSize: 10,
                                  color: _textSecondary,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            isTruantCard
                                ? "${AppHelper.translate("daily_absent_a_col")}: ${s.absent}x • ${AppHelper.translate("slot_absent_label")}: ${s.slotAbsent}x • ${AppHelper.translate("late_short")}: ${s.totalLateCombined}x"
                                : "${AppHelper.translate("on_time_present")}: ${s.present}x • ${AppHelper.translate("slot_present_label")}: ${s.slotPresent}x • ${AppHelper.translate("score_label")}: ${s.diligenceScore.toStringAsFixed(0)}",
                            style: TextStyle(
                              fontSize: 9.5,
                              color: isTruantCard ? _dangerSoft.withOpacity(0.85) : _textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: accentColor.withOpacity(0.09),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        tagText,
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w500,
                          color: accentColor,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildClassGroupAccordion(
    String className,
    List<MapEntry<StudentAdmissionModel, StudentInstStats>> entries,
    bool isMobile,
  ) {
    return Obx(() {
      final bool isExpanded = controller.expandedClassGroups.contains(className);
      final bool slotMode = _isSlotMode.value;
      final summary = controller.computeClassSummary(className, entries);

      final double avgRate = slotMode ? summary.avgSlotPercent : summary.avgDailyPercent;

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
              onTap: () => controller.toggleClassGroup(className),
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 11,
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3.5,
                          ),
                          decoration: BoxDecoration(
                            color: _scaffoldBg,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: _borderColor),
                          ),
                          child: Text(
                            className,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: _textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          "${summary.studentCount} ${AppHelper.translate("students")}",
                          style: TextStyle(fontSize: 11, color: _textSecondary),
                        ),
                        const Spacer(),
                        Text(
                          "${AppHelper.translate("average_short")} ${avgRate.toStringAsFixed(1)}%",
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: avgRate >= 80 ? _successSoft : (avgRate >= 60 ? _warningSoft : _dangerSoft),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Icon(
                          isExpanded ? Remix.arrow_up_s_line : Remix.arrow_down_s_line,
                          size: 16,
                          color: _textSecondary,
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    // Minimalist Progress Bar for Class Average
                    ClipRRect(
                      borderRadius: BorderRadius.circular(3),
                      child: LinearProgressIndicator(
                        value: (avgRate / 100.0).clamp(0.0, 1.0),
                        minHeight: 4,
                        backgroundColor: _scaffoldBg,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          avgRate >= 80 ? _successSoft : (avgRate >= 60 ? _warningSoft : _dangerSoft),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (isExpanded) ...[
              Divider(height: 1, color: _borderColor),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                child: Column(
                  children: entries
                      .map(
                        (e) => _StudentCompactCard(
                          student: e.key,
                          stats: e.value,
                          isSlotMode: slotMode,
                          borderColor: _borderColor,
                          primaryColor: _primarySoft,
                          lateEarlyColor: _lateEarlySoft,
                        ),
                      )
                      .toList(),
                ),
              ),
            ],
          ],
        ),
      );
    });
  }
}

// ============================================================================
// MINIMALIST STUDENT ROW & HISTORY BOTTOM SHEET
// ============================================================================
class _StudentCompactCard extends StatelessWidget {
  final StudentAdmissionModel student;
  final StudentInstStats stats;
  final bool isSlotMode;
  final Color borderColor;
  final Color primaryColor;
  final Color lateEarlyColor;

  const _StudentCompactCard({
    required this.student,
    required this.stats,
    required this.isSlotMode,
    required this.borderColor,
    required this.primaryColor,
    required this.lateEarlyColor,
  });

  void _showHistoryBottomSheet(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final scaffoldBg = isDark ? theme.scaffoldBackgroundColor : const Color(0xFFF8FAFC);
    final textPrimary = theme.colorScheme.onSurface;
    final textSecondary = theme.colorScheme.onSurface.withOpacity(0.52);

    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => SafeArea(
        child: Container(
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.82,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(top: 12, bottom: 14),
                  decoration: BoxDecoration(
                    color: borderColor,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: scaffoldBg,
                        borderRadius: BorderRadius.circular(9),
                        border: Border.all(color: borderColor),
                      ),
                      child: Text(
                        student.name?.isNotEmpty == true ? student.name![0].toUpperCase() : '?',
                        style: TextStyle(
                          color: textPrimary,
                          fontWeight: FontWeight.w600,
                          fontSize: 13.5,
                        ),
                      ),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            student.name ?? 'Unknown',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                              color: textPrimary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            "${AppHelper.translate("class_label")} ${student.className ?? '-'} • ${AppHelper.translate("daily_short")} ${stats.percent.toStringAsFixed(0)}% | Slot ${stats.slotPercent.toStringAsFixed(0)}%",
                            style: TextStyle(fontSize: 11, color: textSecondary),
                          ),
                        ],
                      ),
                    ),
                    InkWell(
                      onTap: () => Navigator.pop(ctx),
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: scaffoldBg,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: borderColor),
                        ),
                        child: Icon(
                          Remix.close_line,
                          color: textSecondary,
                          size: 16,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Divider(height: 1, color: borderColor),
              Flexible(
                child: stats.history.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.all(32),
                        child: Center(
                          child: Text(
                            AppHelper.translate("no_attendance_history"),
                            style: TextStyle(color: textSecondary, fontSize: 12),
                          ),
                        ),
                      )
                    : ListView.builder(
                        shrinkWrap: true,
                        physics: const BouncingScrollPhysics(),
                        padding: const EdgeInsets.all(20),
                        itemCount: stats.history.length,
                        itemBuilder: (context, index) => _buildHistoryRow(
                          context,
                          stats.history[index],
                          scaffoldBg,
                          textPrimary,
                          textSecondary,
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHistoryRow(
    BuildContext context,
    SessionAttendanceDetail detail,
    Color scaffoldBg,
    Color textPrimary,
    Color textSecondary,
  ) {
    Color statusColor = const Color(0xFFF43F5E);
    String statusText = AppHelper.translate("absent");

    if (detail.finalStatus == 'present') {
      statusColor = const Color(0xFF10B981);
      statusText = AppHelper.translate("present");
    } else if (detail.finalStatus == 'late') {
      statusColor = const Color(0xFFF59E0B);
      statusText = AppHelper.translate("late_short");
    } else if (detail.finalStatus == 'early') {
      statusColor = const Color(0xFF3B82F6);
      statusText = AppHelper.translate("early_leave");
    } else if (detail.finalStatus == 'late_and_early') {
      statusColor = lateEarlyColor;
      statusText = AppHelper.translate("late_and_early_short");
    } else if (detail.finalStatus == 'permission') {
      statusColor = primaryColor;
      statusText = AppHelper.translate("permission");
    } else if (detail.finalStatus == 'sick') {
      statusColor = Colors.amber;
      statusText = AppHelper.translate("sick");
    }

    final dateStr = DateFormat('dd MMM yyyy').format(detail.date);
    final inStr = detail.inTime != null ? DateFormat('HH:mm').format(detail.inTime!) : '--:--';
    final outStr = detail.outTime != null ? DateFormat('HH:mm').format(detail.outTime!) : '--:--';

    List<SlotAttendanceDetail> sortedSlots = [];
    if (detail.slots != null && detail.slots!.isNotEmpty) {
      sortedSlots = detail.slots!.values.toList()..sort((a, b) => a.slotNumber.compareTo(b.slotNumber));
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: scaffoldBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      detail.title,
                      style: TextStyle(
                        fontWeight: FontWeight.w500,
                        fontSize: 12.5,
                        color: textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      "$dateStr • ${AppHelper.translate("check_in_short")} $inStr • ${AppHelper.translate("check_out_short")} $outStr",
                      style: TextStyle(fontSize: 10.5, color: textSecondary),
                    ),
                    if (detail.notes != null && detail.notes!.trim().isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Text(
                          detail.notes!,
                          style: TextStyle(
                            fontSize: 9,
                            fontStyle: FontStyle.italic,
                            color: primaryColor,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: borderColor),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 5.5,
                      height: 5.5,
                      decoration: BoxDecoration(
                        color: statusColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      statusText,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w500,
                        color: textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (sortedSlots.isNotEmpty) ...[
            const SizedBox(height: 9),
            Divider(height: 1, color: borderColor),
            const SizedBox(height: 7),
            Text(
              AppHelper.translate("slot_legend_short"),
              style: TextStyle(
                fontSize: 8.5,
                fontStyle: FontStyle.italic,
                color: textSecondary,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 5,
              runSpacing: 5,
              children: sortedSlots.map((slotDetail) {
                final String effStatus = (slotDetail.status == 'none' || slotDetail.status == 'not_set' || slotDetail.status.isEmpty) ? detail.finalStatus : slotDetail.status;

                Color dotColor = textSecondary;
                String code = '-';
                if (effStatus == 'present' || effStatus == 'late' || effStatus == 'early' || effStatus == 'late_and_early') {
                  dotColor = const Color(0xFF10B981);
                  code = 'P';
                } else if (effStatus == 'absent') {
                  dotColor = const Color(0xFFF43F5E);
                  code = 'A';
                } else if (effStatus == 'permission') {
                  dotColor = const Color(0xFF3B82F6);
                  code = 'I';
                } else if (effStatus == 'sick') {
                  dotColor = const Color(0xFFF59E0B);
                  code = 'S';
                }

                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3.5),
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardColor,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: borderColor),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 5,
                        height: 5,
                        decoration: BoxDecoration(
                          color: dotColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        "J${slotDetail.slotNumber}: $code",
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w500,
                          color: textPrimary,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final scaffoldBg = isDark ? theme.scaffoldBackgroundColor : const Color(0xFFF8FAFC);
    final textPrimary = theme.colorScheme.onSurface;
    final textSecondary = theme.colorScheme.onSurface.withOpacity(0.52);

    final double displayPercent = isSlotMode ? stats.slotPercent : stats.percent;
    final Color rateColor = displayPercent >= 80 ? const Color(0xFF10B981) : (displayPercent >= 50 ? const Color(0xFFF59E0B) : const Color(0xFFF43F5E));

    return InkWell(
      onTap: () => _showHistoryBottomSheet(context),
      borderRadius: BorderRadius.circular(11),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: borderColor)),
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: scaffoldBg,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: borderColor),
              ),
              child: Text(
                student.name?.isNotEmpty == true ? student.name![0].toUpperCase() : '?',
                style: TextStyle(
                  color: textPrimary,
                  fontWeight: FontWeight.w600,
                  fontSize: 12.5,
                ),
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          student.name ?? 'Unknown',
                          style: TextStyle(
                            fontWeight: FontWeight.w500,
                            fontSize: 12.5,
                            color: textPrimary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        "• ${student.className ?? '-'}",
                        style: TextStyle(
                          fontSize: 10.5,
                          color: textSecondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: isSlotMode
                        ? [
                            _buildInlineMetric("Slot H", stats.slotPresent, const Color(0xFF10B981), textSecondary),
                            if (stats.slotPermit > 0) _buildInlineMetric("Slot I", stats.slotPermit, const Color(0xFF3B82F6), textSecondary),
                            if (stats.slotSick > 0) _buildInlineMetric("Slot S", stats.slotSick, const Color(0xFFF59E0B), textSecondary),
                            if (stats.slotAbsent > 0) _buildInlineMetric("Slot A", stats.slotAbsent, const Color(0xFFF43F5E), textSecondary),
                          ]
                        : [
                            _buildInlineMetric("H", stats.present, const Color(0xFF10B981), textSecondary),
                            if (stats.late > 0) _buildInlineMetric("T", stats.late, const Color(0xFFF59E0B), textSecondary),
                            if (stats.early > 0) _buildInlineMetric("C", stats.early, const Color(0xFF3B82F6), textSecondary),
                            if (stats.lateAndEarly > 0) _buildInlineMetric("T&C", stats.lateAndEarly, lateEarlyColor, textSecondary),
                            if (stats.permit > 0) _buildInlineMetric("I", stats.permit, primaryColor, textSecondary),
                            if (stats.sick > 0) _buildInlineMetric("S", stats.sick, Colors.amber, textSecondary),
                            if (stats.absent > 0) _buildInlineMetric("A", stats.absent, const Color(0xFFF43F5E), textSecondary),
                          ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: scaffoldBg,
                borderRadius: BorderRadius.circular(7),
                border: Border.all(color: borderColor),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 5,
                    height: 5,
                    decoration: BoxDecoration(
                      color: rateColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    "${displayPercent.toStringAsFixed(0)}%",
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: textPrimary,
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

  Widget _buildInlineMetric(
    String label,
    int count,
    Color dotColor,
    Color textColor,
  ) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 4.5,
          height: 4.5,
          decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
        ),
        const SizedBox(width: 3.5),
        Text(
          "$label: $count",
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w400,
            color: textColor,
          ),
        ),
      ],
    );
  }
}

// =============================================================================
// CUSTOM PAINTERS: DONUT RING & SESSION TREND BARS
// =============================================================================
class _ReportDonutRingPainter extends CustomPainter {
  final int present;
  final int permit;
  final int sick;
  final int absent;
  final bool isDark;

  _ReportDonutRingPainter({
    required this.present,
    required this.permit,
    required this.sick,
    required this.absent,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const double strokeW = 5.5;
    final Rect rect = const Offset(strokeW / 2, strokeW / 2) & Size(size.width - strokeW, size.height - strokeW);

    final Paint trackPaint = Paint()
      ..color = (isDark ? Colors.white : Colors.black).withOpacity(0.06)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeW;

    canvas.drawArc(rect, 0, math.pi * 2, false, trackPaint);

    final int total = present + permit + sick + absent;
    if (total <= 0) return;

    final segments = [
      (present, const Color(0xFF10B981)),
      (permit, const Color(0xFF3B82F6)),
      (sick, const Color(0xFFF59E0B)),
      (absent, const Color(0xFFF43F5E)),
    ];

    double startAngle = -math.pi / 2;
    for (final seg in segments) {
      if (seg.$1 <= 0) continue;
      final sweep = (seg.$1 / total) * math.pi * 2;
      canvas.drawArc(
        rect,
        startAngle,
        sweep,
        false,
        Paint()
          ..color = seg.$2
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeW
          ..strokeCap = StrokeCap.butt,
      );
      startAngle += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _ReportDonutRingPainter oldDelegate) => true;
}

class _SessionTrendBarPainter extends CustomPainter {
  final List<
    ({
      String label,
      double globalPresentRatio,
      double globalPermitSickRatio,
      double slotPresentRatio,
      double slotPermitSickRatio,
    })
  >
  bars;
  final bool isSlotMode;
  final Color presentColor;
  final Color permitColor;
  final Color textColor;
  final bool isDark;

  _SessionTrendBarPainter({
    required this.bars,
    required this.isSlotMode,
    required this.presentColor,
    required this.permitColor,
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

    // Horizontal reference lines (0%, 50%, 100%)
    for (final r in [0.0, 0.5, 1.0]) {
      final y = topPad + chartH * (1.0 - r);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final List<Offset> presentPts = [];
    final List<Offset> permitPts = [];

    if (n == 1) {
      final b = bars.first;
      final pRatio = (isSlotMode ? b.slotPresentRatio : b.globalPresentRatio).clamp(0.0, 1.0);
      final psRatio = (isSlotMode ? b.slotPermitSickRatio : b.globalPermitSickRatio).clamp(0.0, 1.0);
      final py = topPad + chartH * (1.0 - pRatio);
      final psy = topPad + chartH * (1.0 - psRatio);
      presentPts.addAll([
        Offset(8, py + 2),
        Offset(size.width * 0.5, py),
        Offset(size.width - 8, py + 2),
      ]);
      permitPts.addAll([
        Offset(8, psy + 1),
        Offset(size.width * 0.5, psy),
        Offset(size.width - 8, psy + 1),
      ]);
    } else {
      final double padX = math.min(18.0, size.width * 0.06);
      final double usableW = math.max(10.0, size.width - padX * 2);
      for (int i = 0; i < n; i++) {
        final b = bars[i];
        final pRatio = (isSlotMode ? b.slotPresentRatio : b.globalPresentRatio).clamp(0.0, 1.0);
        final psRatio = (isSlotMode ? b.slotPermitSickRatio : b.globalPermitSickRatio).clamp(0.0, 1.0);
        final cx = padX + (i / (n - 1)) * usableW;
        presentPts.add(Offset(cx, topPad + chartH * (1.0 - pRatio)));
        permitPts.add(Offset(cx, topPad + chartH * (1.0 - psRatio)));
      }
    }

    final baselineY = topPad + chartH;

    // 1. Secondary Spline (Permit + Sick)
    final permitSpline = _buildSmoothSpline(permitPts);
    final permitArea = Path.from(permitSpline)
      ..lineTo(permitPts.last.dx, baselineY)
      ..lineTo(permitPts.first.dx, baselineY)
      ..close();
    canvas.drawPath(
      permitArea,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(0, topPad),
          Offset(0, baselineY),
          [permitColor.withOpacity(0.16), permitColor.withOpacity(0.0)],
        ),
    );
    canvas.drawPath(
      permitSpline,
      Paint()
        ..color = permitColor.withOpacity(0.75)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.7
        ..strokeCap = StrokeCap.round,
    );

    // 2. Primary Spline (Present)
    final presentSpline = _buildSmoothSpline(presentPts);
    final presentArea = Path.from(presentSpline)
      ..lineTo(presentPts.last.dx, baselineY)
      ..lineTo(presentPts.first.dx, baselineY)
      ..close();
    canvas.drawPath(
      presentArea,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(0, topPad),
          Offset(0, baselineY),
          [presentColor.withOpacity(0.28), presentColor.withOpacity(0.02)],
        ),
    );
    canvas.drawPath(
      presentSpline,
      Paint()
        ..color = presentColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round,
    );

    // 3. Data Nodes, Value Callouts & X-Axis Labels
    final int step = n > 8 ? ((n / 6).ceil()) : 1;
    for (int i = 0; i < n; i++) {
      final b = bars[i];
      final pRatio = (isSlotMode ? b.slotPresentRatio : b.globalPresentRatio).clamp(0.0, 1.0);
      final pt = n == 1 ? presentPts[1] : presentPts[i];

      // Node dot
      canvas.drawCircle(pt, 4.0, Paint()..color = presentColor);
      canvas.drawCircle(
        pt,
        2.0,
        Paint()..color = isDark ? const Color(0xFF1E293B) : Colors.white,
      );

      if (i % step == 0 || i == n - 1) {
        final pctText = "${(pRatio * 100).round()}%";
        final vTp = TextPainter(
          text: TextSpan(
            text: pctText,
            style: TextStyle(
              fontSize: 8.2,
              fontWeight: FontWeight.w600,
              color: presentColor,
            ),
          ),
          textDirection: ui.TextDirection.ltr,
        )..layout();
        final vx = (pt.dx - vTp.width / 2).clamp(0.0, size.width - vTp.width);
        vTp.paint(canvas, Offset(vx, math.max(0.0, pt.dy - 12)));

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
  bool shouldRepaint(covariant _SessionTrendBarPainter oldDelegate) => true;
}

class _StickyHeaderDelegate extends SliverPersistentHeaderDelegate {
  final Widget child;
  final double height;

  _StickyHeaderDelegate({
    required this.child,
    this.height = 92.0,
  });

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
  bool shouldRebuild(covariant _StickyHeaderDelegate oldDelegate) {
    return oldDelegate.child != child || oldDelegate.height != height;
  }
}
