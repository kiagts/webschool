import 'dart:ui';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/features/backend/institution_attendance/views/institution_attendance_recap_screen.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import 'dynamic_qr_attendance_screen.dart';
import '../controllers/attendance_records_controller.dart';
import 'barcode_attendance_screen.dart';

import 'package:skulhub/controller/user_controller.dart';

class AttendanceRecordsScreen extends StatefulWidget {
  const AttendanceRecordsScreen({super.key});

  @override
  State<AttendanceRecordsScreen> createState() => _AttendanceRecordsScreenState();
}

class _AttendanceRecordsScreenState extends State<AttendanceRecordsScreen> {
  late AttendanceRecordsController controller;
  final userController = Get.find<UserController>();

  // --- FUTURISTIC SOFT PASTEL PALETTE ---
  final Color _primarySoft = const Color(0xFF5B8DEF);
  final Color _colorPresent = const Color(0xFF2DD4BF); // Mint Cyan
  final Color _colorAbsent = const Color(0xFFE56A63); // Soft Coral Red
  final Color _colorPerm = const Color(0xFF818CF8); // Soft Indigo
  final Color _colorSick = const Color(0xFFFBBF24); // Warm Amber
  final Color _colorLate = const Color(0xFFF9AC53); // Soft Orange

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _scaffoldBg => _isDark ? Theme.of(context).scaffoldBackgroundColor : const Color(0xFFF4F7FC);
  Color get _borderColor => Theme.of(context).dividerColor.withOpacity(0.08);
  Color get _textPrimary => Theme.of(context).colorScheme.onSurface;
  Color get _textSecondary => Theme.of(context).colorScheme.onSurface.withOpacity(0.5);

  @override
  void initState() {
    super.initState();
    controller = Get.put(AttendanceRecordsController(context: context));
  }

  @override
  void dispose() {
    Get.delete<AttendanceRecordsController>();
    super.dispose();
  }

  Future<void> _pickDate(BuildContext context) async {
    final now = DateTime.now();
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: controller.selectedDate.value,

      /// 1 tahun ke belakang
      firstDate: DateTime(now.year - 1, now.month, now.day),

      /// 1 minggu ke depan
      lastDate: now.add(const Duration(days: 7)),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(primary: Theme.of(context).primaryColor),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      controller.changeDate(picked);
    }
  }

  void _showClassFilterBottomSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: _cardBg,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      AppHelper.translate("select_class"),
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: _textPrimary),
                    ),
                    IconButton(
                      icon: Icon(Remix.close_line, color: _textSecondary),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: _borderColor),
              Flexible(
                child: Obx(
                  () => ListView.builder(
                    shrinkWrap: true,
                    physics: const BouncingScrollPhysics(),
                    itemCount: controller.availableClasses.length,
                    itemBuilder: (context, index) {
                      final className = controller.availableClasses[index];
                      final isSelected = controller.selectedClassFilter.value == className;

                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
                        title: Text(
                          className,
                          style: TextStyle(fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500, fontSize: 13, color: isSelected ? _primarySoft : _textPrimary),
                        ),
                        trailing: isSelected ? Icon(Remix.check_line, color: _primarySoft, size: 18) : null,
                        onTap: () {
                          controller.selectedClassFilter.value = className;
                          Navigator.pop(ctx);
                        },
                      );
                    },
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        );
      },
    );
  }

  void _showMethodsBottomSheet() {
    final isToday = controller.selectedDate.value.day == DateTime.now().day && controller.selectedDate.value.month == DateTime.now().month && controller.selectedDate.value.year == DateTime.now().year;

    showModalBottomSheet(
      context: context,
      backgroundColor: _cardBg,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) {
        return SafeArea(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: !isToday
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Remix.information_line, size: 48, color: _colorLate.withOpacity(0.8)),
                        const SizedBox(height: 16),
                        Text(
                          AppHelper.translate("only_available_today"),
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: _textPrimary),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          AppHelper.translate("operational_attendance_tool_only_today"),
                          textAlign: TextAlign.center,
                          style: TextStyle(color: _textSecondary, fontSize: 12),
                        ),
                        const SizedBox(height: 24),
                      ],
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppHelper.translate("select_attendance_method"),
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: _textPrimary),
                        ),
                        const SizedBox(height: 4),
                        Text(AppHelper.translate("use_methods_to_record_attendance"), style: TextStyle(color: _textSecondary, fontSize: 12)),
                        const SizedBox(height: 24),

                        _buildBottomSheetOption(
                          icon: Remix.qr_scan_2_line,
                          color: _primarySoft,
                          title: AppHelper.translate("scanner_station"),
                          subtitle: AppHelper.translate("admin_scans_id_card"),
                          onTap: () {
                            Navigator.pop(ctx);
                            final sessionTitle = controller.availableSessions.firstWhereOrNull((s) => s.id == controller.selectedSessionId.value)?.title;
                            AppRoutes.pushGlobalScreen(
                              child: BarcodeAttendanceScreen(
                                eventId: controller.selectedSessionId.value,
                                eventTitle: sessionTitle,
                              ),
                            ).then((_) => controller.changeSession(controller.selectedSessionId.value));
                          },
                        ),
                        const SizedBox(height: 12),
                        _buildBottomSheetOption(
                          icon: Remix.computer_line,
                          color: _colorPresent,
                          title: AppHelper.translate("qr_kiosk"),
                          subtitle: AppHelper.translate("open_fullscreen_qr_scan"),
                          onTap: () {
                            Navigator.pop(ctx);
                            AppRoutes.pushGlobalScreen(child: DynamicQrAttendanceScreen());
                          },
                        ),
                      ],
                    ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildBottomSheetOption({required IconData icon, required Color color, required String title, required String subtitle, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: color.withOpacity(0.05),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withOpacity(0.1)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: color.withOpacity(0.12), shape: BoxShape.circle),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: _textPrimary),
                  ),
                  const SizedBox(height: 2),
                  Text(subtitle, style: TextStyle(color: _textSecondary, fontSize: 11)),
                ],
              ),
            ),
            Icon(Remix.arrow_right_s_line, color: color.withOpacity(0.5), size: 18),
          ],
        ),
      ),
    );
  }

  Widget _buildPillFilter({required IconData icon, required String text, required VoidCallback onTap, bool isPrimary = false, Color? customColor}) {
    final color = customColor ?? _primarySoft;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(30),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: isPrimary ? color.withOpacity(0.1) : (_isDark ? Colors.white.withOpacity(0.05) : Colors.black.withOpacity(0.04)),
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: isPrimary ? color.withOpacity(0.3) : Colors.transparent, width: 1),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: isPrimary ? color : _textPrimary),
              const SizedBox(width: 6),
              Text(
                text,
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 11, color: isPrimary ? color : _textPrimary, letterSpacing: 0.3),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatusChip(String? rawStatus) {
    if (rawStatus == null) return Text("-", style: TextStyle(fontSize: 10, color: _textSecondary));

    String text = AppHelper.translate("on_time");
    Color color = _colorPresent;

    if (rawStatus == 'late') {
      text = AppHelper.translate("late_status");
      color = _colorLate;
    } else if (rawStatus == 'early') {
      text = AppHelper.translate("early_leave_status");
      color = _colorSick;
    } else if (rawStatus == 'late_checkout') {
      text = AppHelper.translate("overtime_status");
      color = _colorPerm;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(4)),
      child: Text(
        text,
        style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: color),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    bool isDesktop = ResponsiveBuilder.isDesktop(context);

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
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          AppHelper.translate("attendance_records_caps"),
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: _textSecondary, letterSpacing: 1.5),
        ),
      ),
      floatingActionButton: Obx(() {
        final isAdmin = userController.userData.value?.role == 'admin';
        final isOfficer = userController.isAttendanceOfficer;
        final currentSession = controller.availableSessions.firstWhereOrNull((s) => s.id == controller.selectedSessionId.value);
        final isCurrentSessionHoliday = controller.isHolidayState.value && currentSession?.type == 'daily';

        if (isCurrentSessionHoliday) return const SizedBox.shrink();

        if (isAdmin || isOfficer) {
          return FloatingActionButton.extended(
            onPressed: _showMethodsBottomSheet,
            backgroundColor: _primarySoft,
            elevation: 4,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            label: Row(
              children: [
                Icon(Remix.scan_2_line, color: Colors.white, size: 18),
                SizedBox(width: 6),
                Text(
                  AppHelper.translate("attendance_method"),
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 12),
                ),
              ],
            ),
          );
        }
        return const SizedBox.shrink();
      }),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000),
          child: Container(
            margin: EdgeInsets.symmetric(horizontal: isDesktop ? 24 : 0),
            decoration: BoxDecoration(
              color: _cardBg,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              boxShadow: [
                if (isDesktop && !_isDark) BoxShadow(color: _primarySoft.withOpacity(0.05), blurRadius: 40, spreadRadius: -5, offset: const Offset(0, 10)),
              ],
              border: Border.all(color: _isDark ? Colors.white10 : _borderColor, width: 1),
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              child: Obx(() {
                if (controller.isLoading.value) return const Center(child: LoadingAnimationWidget());

                final currentSession = controller.availableSessions.firstWhereOrNull((s) => s.id == controller.selectedSessionId.value);
                final isCurrentSessionHoliday = controller.isHolidayState.value && currentSession?.type == 'daily';

                return CustomScrollView(
                  physics: const BouncingScrollPhysics(),
                  slivers: [
                    // --- SECTION 1: HEADER & STATS ---
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.all(24.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              physics: const BouncingScrollPhysics(),
                              child: Row(
                                children: [
                                  _buildPillFilter(
                                    icon: Remix.calendar_event_line,
                                    text: DateFormat('dd MMM yyyy').format(controller.selectedDate.value),
                                    isPrimary: true,
                                    onTap: () => _pickDate(context),
                                  ),
                                  const SizedBox(width: 12),
                                  Obx(() {
                                    final isAdmin = userController.userData.value?.role == 'admin';
                                    final isOfficer = userController.isAttendanceOfficer;
                                    final canRecap = userController.officerData.value?.canRecapAttendance == true;

                                    if (isAdmin || (isOfficer && canRecap)) {
                                      return _buildPillFilter(
                                        icon: Remix.file_list_3_line,
                                        text: AppHelper.translate("institution_recap"),
                                        isPrimary: true,
                                        customColor: _colorLate,
                                        onTap: () => AppRoutes.pushGlobalScreen(child: InstitutionAttendanceRecapScreen()),
                                      );
                                    }
                                    return const SizedBox.shrink();
                                  }),
                                ],
                              ),
                            ),
                            const SizedBox(height: 24),

                            if (controller.availableSessions.length > 1) ...[
                              Text(
                                AppHelper.translate("session_event_schedule"),
                                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: _textPrimary),
                              ),
                              const SizedBox(height: 12),
                              SizedBox(
                                height: 36,
                                child: ListView.separated(
                                  scrollDirection: Axis.horizontal,
                                  itemCount: controller.availableSessions.length,
                                  separatorBuilder: (context, index) => const SizedBox(width: 8),
                                  itemBuilder: (context, index) {
                                    final session = controller.availableSessions[index];
                                    final isSelected = controller.selectedSessionId.value == session.id;
                                    return GestureDetector(
                                      onTap: () => controller.changeSession(session.id),
                                      child: AnimatedContainer(
                                        duration: const Duration(milliseconds: 200),
                                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                        decoration: BoxDecoration(
                                          color: isSelected ? _primarySoft : _borderColor,
                                          borderRadius: BorderRadius.circular(20),
                                          boxShadow: isSelected ? [BoxShadow(color: _primarySoft.withOpacity(0.3), blurRadius: 6, offset: const Offset(0, 3))] : [],
                                        ),
                                        alignment: Alignment.center,
                                        child: Text(
                                          session.title,
                                          style: TextStyle(fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500, color: isSelected ? Colors.white : _textSecondary, fontSize: 11),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                              const SizedBox(height: 24),
                            ],

                            if (isCurrentSessionHoliday) ...[
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
                                decoration: BoxDecoration(
                                  color: _colorPresent.withOpacity(0.05),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(color: _colorPresent.withOpacity(0.15)),
                                ),
                                child: Column(
                                  children: [
                                    Icon(Remix.emotion_laugh_line, size: 56, color: _colorPresent),
                                    const SizedBox(height: 16),
                                    Text(
                                      AppHelper.translate("holiday_label"),
                                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: _colorPresent),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      controller.holidayMessageState.value.isNotEmpty ? controller.holidayMessageState.value : AppHelper.translate("no_daily_attendance_holiday"),
                                      textAlign: TextAlign.center,
                                      style: TextStyle(fontSize: 12, color: _textSecondary, fontWeight: FontWeight.w500),
                                    ),
                                  ],
                                ),
                              ),
                            ] else ...[
                              LayoutBuilder(
                                builder: (context, constraints) {
                                  final double spacing = 12.0;
                                  final int crossAxisCount = isDesktop ? 6 : 3;
                                  final width = (constraints.maxWidth - (spacing * (crossAxisCount - 1))) / crossAxisCount;

                                  return Wrap(
                                    spacing: spacing,
                                    runSpacing: spacing,
                                    children: [
                                      _buildCompactStatCard(width, AppHelper.translate("check_in_verb"), controller.inPresentCount.value, Remix.login_circle_line, _colorPresent, 'in_present'),
                                      _buildCompactStatCard(width, AppHelper.translate("in_late"), controller.inLateCount.value, Remix.time_line, _colorLate, 'in_late'),
                                      _buildCompactStatCard(width, AppHelper.translate("absent_in"), controller.inAbsentCount.value, Remix.close_circle_line, _colorAbsent, 'in_absent'),

                                      _buildCompactStatCard(width, AppHelper.translate("check_out_verb"), controller.outPresentCount.value, Remix.logout_circle_line, _primarySoft, 'out_present'),
                                      _buildCompactStatCard(width, AppHelper.translate("out_early"), controller.outEarlyCount.value, Remix.history_line, _colorSick, 'out_early'),
                                      _buildCompactStatCard(width, AppHelper.translate("absent_out"), controller.outAbsentCount.value, Remix.close_circle_line, _colorAbsent, 'out_absent'),
                                    ],
                                  );
                                },
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),

                    // --- SECTION 2: STICKY FILTERS ---
                    if (!isCurrentSessionHoliday)
                      SliverPersistentHeader(
                        pinned: true,
                        delegate: _StickyFilterDelegate(
                          height: 120,
                          child: Container(
                            color: _cardBg,
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      AppHelper.translate("student_list"),
                                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: _textPrimary),
                                    ),
                                    const SizedBox(width: 10),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: _primarySoft.withOpacity(0.1),
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: Text(
                                        "${controller.totalStudents.value} ${AppHelper.translate("total_label")}",
                                        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: _primarySoft),
                                      ),
                                    ),
                                    const Spacer(),
                                    // --- TOMBOL RESET FILTER ---
                                    Obx(() {
                                      if (controller.activeFilters.isNotEmpty) {
                                        return InkWell(
                                          onTap: () => controller.toggleFilter('all'),
                                          borderRadius: BorderRadius.circular(20),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                            decoration: BoxDecoration(
                                              color: _colorAbsent.withOpacity(0.1),
                                              borderRadius: BorderRadius.circular(20),
                                              border: Border.all(color: _colorAbsent.withOpacity(0.3)),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(Remix.close_circle_line, size: 12, color: _colorAbsent),
                                                const SizedBox(width: 4),
                                                Text(
                                                  AppHelper.translate("reset_filter"),
                                                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: _colorAbsent),
                                                ),
                                              ],
                                            ),
                                          ),
                                        );
                                      }
                                      return const SizedBox.shrink();
                                    }),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Row(
                                  children: [
                                    Expanded(
                                      child: SizedBox(
                                        height: 38,
                                        child: TextField(
                                          onChanged: (val) => controller.searchQuery.value = val,
                                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
                                          decoration: InputDecoration(
                                            hintText: AppHelper.translate("search_student_name"),
                                            hintStyle: TextStyle(fontSize: 11, color: _textSecondary),
                                            prefixIcon: Icon(Remix.search_line, size: 16, color: _textSecondary),
                                            filled: true,
                                            fillColor: _scaffoldBg,
                                            contentPadding: const EdgeInsets.symmetric(vertical: 0),
                                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    InkWell(
                                      onTap: _showClassFilterBottomSheet,
                                      borderRadius: BorderRadius.circular(10),
                                      child: Obx(() {
                                        final isFiltered = controller.selectedClassFilter.value != controller.allClassesLabel;
                                        return Container(
                                          height: 38,
                                          width: 38,
                                          decoration: BoxDecoration(
                                            color: isFiltered ? _primarySoft.withOpacity(0.1) : _scaffoldBg,
                                            borderRadius: BorderRadius.circular(10),
                                            border: Border.all(color: isFiltered ? _primarySoft.withOpacity(0.3) : Colors.transparent),
                                          ),
                                          child: Icon(Remix.filter_3_line, size: 16, color: isFiltered ? _primarySoft : _textSecondary),
                                        );
                                      }),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),

                    // --- SECTION 3: LIST SISWA ---
                    if (!isCurrentSessionHoliday)
                      SliverPadding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        sliver: controller.isFetchingRecords.value
                            ? const SliverToBoxAdapter(
                                child: Padding(
                                  padding: EdgeInsets.all(40.0),
                                  child: Center(child: LoadingAnimationWidget()),
                                ),
                              )
                            : controller.filteredStudentRecords.isEmpty
                            ? SliverToBoxAdapter(
                                child: Center(
                                  child: Padding(
                                    padding: const EdgeInsets.all(40.0),
                                    child: Column(
                                      children: [
                                        Icon(Remix.inbox_archive_line, size: 40, color: _textSecondary.withOpacity(0.3)),
                                        const SizedBox(height: 12),
                                        Text(AppHelper.translate("no_student_found"), style: TextStyle(color: _textSecondary, fontSize: 12)),
                                      ],
                                    ),
                                  ),
                                ),
                              )
                            : SliverList(
                                delegate: SliverChildBuilderDelegate(
                                  (context, index) {
                                    final data = controller.filteredStudentRecords[index];
                                    return _buildCompactStudentRow(data);
                                  },
                                  childCount: controller.filteredStudentRecords.length,
                                ),
                              ),
                      ),

                    const SliverToBoxAdapter(child: SizedBox(height: 100)),
                  ],
                );
              }),
            ),
          ),
        ),
      ),
    );
  }

  // --- WIDGET BANTUAN ---

  Widget _buildCompactStatCard(double width, String label, int value, IconData icon, Color color, String filterKey) {
    final isSelected = controller.activeFilters.contains(filterKey);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => controller.toggleFilter(filterKey),
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: width,
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
          decoration: BoxDecoration(
            color: isSelected ? color.withOpacity(0.08) : (_isDark ? const Color(0xFF1E1E1E) : const Color(0xFFFAFAFA)),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: isSelected ? color : _borderColor, width: isSelected ? 1.5 : 1),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(color: color.withOpacity(0.12), borderRadius: BorderRadius.circular(8)),
                child: Icon(icon, color: color, size: 14),
              ),
              const SizedBox(height: 10),
              Text(
                value.toString(),
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: _textPrimary),
              ),
              Text(
                label,
                style: TextStyle(fontSize: 10, fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600, color: isSelected ? color : _textSecondary),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCompactStudentRow(Map<String, dynamic> data) {
    final status = data['status'];
    final bool isAbsent = status == 'absent';

    Color globalColor = _colorPresent;
    IconData globalIcon = Remix.check_line;

    if (isAbsent) {
      globalColor = _colorAbsent;
      globalIcon = Remix.close_line;
    } else if (status == 'late' || status == 'late_and_early') {
      globalColor = _colorLate;
      globalIcon = Remix.time_line;
    }

    final inTimeStr = data['check_in_time'] != null ? DateFormat('HH:mm').format((data['check_in_time'] as Timestamp).toDate()) : '--:--';

    final hasCheckedIn = data['check_in_time'] != null;
    final hasCheckedOut = data['check_out_time'] != null;
    final isNoCheckout = hasCheckedIn && !hasCheckedOut;

    final outTimeStr = hasCheckedOut ? DateFormat('HH:mm').format((data['check_out_time'] as Timestamp).toDate()) : (isNoCheckout ? AppHelper.translate("not_yet") : '--:--');

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: _borderColor)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: globalColor.withOpacity(0.12), shape: BoxShape.circle),
            child: Icon(globalIcon, color: globalColor, size: 16),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  data['name'],
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: _textPrimary),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Text(
                      data['class_name'],
                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.w500, color: _textSecondary),
                    ),
                    if (data['scanned_by'] != null) ...[
                      const SizedBox(width: 6),
                      Icon(Remix.user_location_line, size: 10, color: _textSecondary),
                      const SizedBox(width: 2),
                      Text("${AppHelper.translate("via_label")} ${data['scanned_by']}", style: TextStyle(fontSize: 9, color: _textSecondary)),
                    ],
                  ],
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Row(
                children: [
                  Icon(Remix.login_circle_line, size: 12, color: _textSecondary),
                  const SizedBox(width: 4),
                  Text(
                    inTimeStr,
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 11, color: _textPrimary),
                  ),
                  const SizedBox(width: 6),
                  _buildStatusChip(data['check_in_status']),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Icon(Remix.logout_circle_line, size: 12, color: _textSecondary),
                  const SizedBox(width: 4),
                  Text(
                    outTimeStr,
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 11, color: isNoCheckout ? _colorAbsent : _textPrimary),
                  ),
                  const SizedBox(width: 6),
                  _buildStatusChip(data['check_out_status']),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// --- DELEGATE UNTUK STICKY HEADER FILTER ---
class _StickyFilterDelegate extends SliverPersistentHeaderDelegate {
  final Widget child;
  final double height;

  _StickyFilterDelegate({required this.child, required this.height});

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12.0, sigmaY: 12.0),
        child: Container(
          height: height,
          color: Theme.of(context).cardColor.withOpacity(0.9),
          padding: const EdgeInsets.symmetric(horizontal: 24),
          alignment: Alignment.center,
          child: child,
        ),
      ),
    );
  }

  @override
  double get maxExtent => height;

  @override
  double get minExtent => height;

  @override
  bool shouldRebuild(covariant _StickyFilterDelegate oldDelegate) {
    return oldDelegate.height != height || oldDelegate.child != child;
  }
}
