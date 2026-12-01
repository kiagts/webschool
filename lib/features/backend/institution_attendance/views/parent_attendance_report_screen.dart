import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_date_range_picker/flutter_date_range_picker.dart' as drp;
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/models/institution_attendance/institution_attendance_recap_model.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../controllers/parent_attendance_report_controller.dart';

class ParentAttendanceReportScreen extends StatefulWidget {
  const ParentAttendanceReportScreen({super.key});

  @override
  State<ParentAttendanceReportScreen> createState() => _ParentAttendanceReportScreenState();
}

class _ParentAttendanceReportScreenState extends State<ParentAttendanceReportScreen> {
  late final ParentAttendanceReportController controller;

  // --- MODERN MINIMALIST PALETTE ---
  final Color _primarySoft = const Color(0xFF4F46E5); // Indigo
  final Color _successSoft = const Color(0xFF10B981); // Emerald
  final Color _dangerSoft = const Color(0xFFF43F5E); // Rose
  final Color _warningSoft = const Color(0xFFF59E0B); // Amber
  final Color _infoSoft = const Color(0xFF3B82F6); // Blue

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _scaffoldBg => _isDark ? Theme.of(context).scaffoldBackgroundColor : const Color(0xFFF8FAFC);
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.07) : const Color(0xFFE2E8F0).withOpacity(0.85);
  Color get _textPrimary => Theme.of(context).colorScheme.onSurface;
  Color get _textSecondary => Theme.of(context).colorScheme.onSurface.withOpacity(0.52);

  @override
  void initState() {
    super.initState();
    controller = Get.put(ParentAttendanceReportController(context: context));
  }

  @override
  void dispose() {
    if (Get.isRegistered<ParentAttendanceReportController>()) {
      Get.delete<ParentAttendanceReportController>();
    }
    super.dispose();
  }

  Future<void> _showDateRangePicker() async {
    final initial =
        controller.selectedDateRange.value ??
        drp.DateRange(
          DateTime.now().subtract(const Duration(days: 30)),
          DateTime.now(),
        );

    final picked = await drp.showDateRangePickerModalDialog(
      context: context,
      builder: (context, onDateRangeChanged) => drp.DateRangePickerWidget(
        doubleMonth: ResponsiveBuilder.isDesktop(context),
        maxDate: DateTime.now(),
        initialDateRange: initial,
        onDateRangeChanged: (newRange) {
          if (newRange != null) onDateRangeChanged(newRange);
        },
      ),
    );

    if (picked != null) controller.updateDateRange(picked);
  }

  String _formatDateRange({bool short = false}) {
    final range = controller.selectedDateRange.value;
    if (range == null) return "Pilih Tanggal";
    final fmt = short ? DateFormat('d MMM') : DateFormat('dd MMM yyyy');
    return "${fmt.format(range.start)} - ${fmt.format(range.end)}";
  }

  @override
  Widget build(BuildContext context) {
    final bool isMobile = !ResponsiveBuilder.isDesktop(context);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Container(
        decoration: BoxDecoration(
          color: _cardBg,
          borderRadius: isMobile ? BorderRadius.zero : const BorderRadius.vertical(top: Radius.circular(24)),
          border: isMobile ? null : Border.all(color: _borderColor),
        ),
        child: ClipRRect(
          borderRadius: isMobile ? BorderRadius.zero : const BorderRadius.vertical(top: Radius.circular(24)),
          child: CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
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
                      _buildChildSelector(),
                      _buildCatchyChildAnalyticsCard(isMobile),
                      const SizedBox(height: 18),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            AppHelper.translate("attendance_history"),
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: _textPrimary,
                            ),
                          ),
                          Obx(() {
                            final count = controller.filteredHistoryList.length;
                            return Text(
                              "$count Sesi",
                              style: TextStyle(
                                fontSize: 11,
                                color: _textSecondary,
                              ),
                            );
                          }),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              _buildHistoryList(isMobile),
              const SliverToBoxAdapter(child: SizedBox(height: 80)),
            ],
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // TOP HEADER
  // ===========================================================================
  Widget _buildTopHeader(bool isMobile) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppHelper.translate("child_attendance"),
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w600,
                  color: _textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                AppHelper.translate("monitor_attendance_records"),
                style: TextStyle(fontSize: 11.5, color: _textSecondary),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        InkWell(
          onTap: _showDateRangePicker,
          borderRadius: BorderRadius.circular(9),
          child: Container(
            height: 34,
            padding: const EdgeInsets.symmetric(horizontal: 11),
            decoration: BoxDecoration(
              color: _scaffoldBg,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: _borderColor),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Remix.calendar_line, size: 13.5, color: _primarySoft),
                const SizedBox(width: 6),
                Obx(
                  () => Text(
                    _formatDateRange(short: isMobile),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: _textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ===========================================================================
  // MINIMALIST CHILD SELECTOR
  // ===========================================================================
  Widget _buildChildSelector() {
    return Obx(() {
      if (controller.isLoading.value || controller.linkedStudents.isEmpty) {
        return const SizedBox.shrink();
      }

      if (controller.linkedStudents.length == 1) {
        final child = controller.selectedStudent.value;
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
            decoration: BoxDecoration(
              color: _scaffoldBg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: _borderColor),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ImageWidget(
                  imageUrl: child?.studentImage,
                  height: 22,
                  width: 22,
                  borderRadius: 6,
                  initialFontSize: 10,
                  initial: AppHelper.getInitials(child?.name),
                  bgColor: _cardBg,
                ),
                const SizedBox(width: 8),
                Text(
                  child?.name ?? '-',
                  style: TextStyle(
                    fontWeight: FontWeight.w500,
                    fontSize: 12,
                    color: _textPrimary,
                  ),
                ),
                if (child?.className != null && child!.className!.isNotEmpty) ...[
                  const SizedBox(width: 6),
                  Text(
                    "• Kelas ${child.className}",
                    style: TextStyle(fontSize: 11, color: _textSecondary),
                  ),
                ],
              ],
            ),
          ),
        );
      }

      return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: SizedBox(
          height: 36,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: controller.linkedStudents.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              return Obx(() {
                final student = controller.linkedStudents[index];
                final isSelected = controller.selectedStudent.value?.id == student.id;
                return InkWell(
                  onTap: () => controller.changeSelectedStudent(student),
                  borderRadius: BorderRadius.circular(9),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 11),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: isSelected ? _primarySoft.withOpacity(0.10) : _scaffoldBg,
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(
                        color: isSelected ? _primarySoft.withOpacity(0.45) : _borderColor,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ImageWidget(
                          imageUrl: student.studentImage,
                          height: 20,
                          width: 20,
                          borderRadius: 6,
                          initialFontSize: 9.5,
                          initial: AppHelper.getInitials(student.name),
                          bgColor: _cardBg,
                        ),
                        const SizedBox(width: 7),
                        Text(
                          student.name ?? 'Unknown',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                            color: isSelected ? _primarySoft : _textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              });
            },
          ),
        ),
      );
    });
  }

  // ===========================================================================
  // CATCHY VISUAL ANALYTICS CARD (DONUT RING + TIMELINE GRAPH + FILTER PILLS)
  // ===========================================================================
  Widget _buildCatchyChildAnalyticsCard(bool isMobile) {
    return Obx(() {
      final double percent = controller.attendancePercentage;
      final Color rateColor = percent >= 80 ? _successSoft : (percent >= 50 ? _warningSoft : _dangerSoft);
      final String statusBadgeText = percent >= 80 ? "Sangat Baik" : (percent >= 50 ? "Perlu Perhatian" : "Perlu Evaluasi");

      final int p = controller.totalPresent.value;
      final int l = controller.totalLate.value + controller.totalLateAndEarly.value;
      final int e = controller.totalEarly.value;
      final int perm = controller.totalPermission.value;
      final int s = controller.totalSick.value;
      final int a = controller.totalAbsent.value;

      final int sp = controller.totalSlotPresent.value;
      final int sperm = controller.totalSlotPermission.value;
      final int ss = controller.totalSlotSick.value;
      final int sa = controller.totalSlotAbsent.value;
      final int totalSlots = sp + sperm + ss + sa;

      // Chronological recent sessions (up to 12) for the timeline chart
      final recentSessions = controller.historyList.length > 12 ? controller.historyList.sublist(0, 12).reversed.toList() : controller.historyList.reversed.toList();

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
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Radial Donut Ring
                SizedBox(
                  width: 68,
                  height: 68,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      CustomPaint(
                        size: const Size(68, 68),
                        painter: _AttendanceDonutPainter(
                          present: p + e + l,
                          permit: perm,
                          sick: s,
                          absent: a,
                          isDark: _isDark,
                        ),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            "${percent.toStringAsFixed(0)}%",
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: _textPrimary,
                              height: 1.0,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            "Hadir",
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
                const SizedBox(width: 15),

                // Right side: Status Header + Session Timeline Bars
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            "Tren Kehadiran (${controller.totalSessions.value} Sesi)",
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: _textSecondary,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2.5,
                            ),
                            decoration: BoxDecoration(
                              color: rateColor.withOpacity(0.10),
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Text(
                              statusBadgeText,
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w600,
                                color: rateColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (recentSessions.isEmpty)
                        Text(
                          "Belum ada riwayat sesi pada periode ini.",
                          style: TextStyle(
                            fontSize: 11,
                            color: _textSecondary,
                          ),
                        )
                      else
                        SizedBox(
                          height: 40,
                          width: double.infinity,
                          child: CustomPaint(
                            painter: _TimelineSessionBarsPainter(
                              sessions: recentSessions,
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

            // Per-Slot Summary Bar if slots exist
            if (totalSlots > 0) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7.5),
                decoration: BoxDecoration(
                  color: _cardBg,
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: _borderColor),
                ),
                child: Row(
                  children: [
                    Icon(Remix.time_line, size: 13, color: _primarySoft),
                    const SizedBox(width: 6),
                    Text(
                      "Jam Pelajaran (${controller.slotAttendancePercentage.toStringAsFixed(0)}%):",
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w500,
                        color: _textPrimary,
                      ),
                    ),
                    const Spacer(),
                    _buildMiniSlotCounter("Hadir", sp, _successSoft),
                    const SizedBox(width: 8),
                    _buildMiniSlotCounter("Izin", sperm, _infoSoft),
                    const SizedBox(width: 8),
                    _buildMiniSlotCounter("Sakit", ss, _warningSoft),
                    const SizedBox(width: 8),
                    _buildMiniSlotCounter("Alpa", sa, _dangerSoft),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 12),
            Divider(height: 1, color: _borderColor),
            const SizedBox(height: 10),

            // Interactive Filter Chips
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Row(
                children: [
                  _buildFilterPill("Semua", controller.totalSessions.value, null, 'all'),
                  const SizedBox(width: 6),
                  _buildFilterPill("Hadir", p, _successSoft, 'present'),
                  const SizedBox(width: 6),
                  _buildFilterPill("Telat", l, _warningSoft, 'late'),
                  const SizedBox(width: 6),
                  _buildFilterPill("Cepat", e, _infoSoft, 'early'),
                  const SizedBox(width: 6),
                  _buildFilterPill("Izin", perm, _primarySoft, 'permission'),
                  const SizedBox(width: 6),
                  _buildFilterPill("Sakit", s, Colors.amber, 'sick'),
                  const SizedBox(width: 6),
                  _buildFilterPill("Alpa", a, _dangerSoft, 'absent'),
                ],
              ),
            ),
          ],
        ),
      );
    });
  }

  Widget _buildMiniSlotCounter(String label, int count, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 5,
          height: 5,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 3.5),
        Text(
          "$count",
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w500,
            color: _textPrimary,
          ),
        ),
      ],
    );
  }

  Widget _buildFilterPill(
    String label,
    int count,
    Color? dotColor,
    String filterKey,
  ) {
    final bool active = controller.selectedStatusFilter.value == filterKey;
    final Color activeColor = dotColor ?? _textPrimary;

    return InkWell(
      onTap: () => controller.selectedStatusFilter.value = filterKey,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: active ? activeColor.withOpacity(0.10) : _cardBg,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: active ? activeColor.withOpacity(0.45) : _borderColor,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (dotColor != null) ...[
              Container(
                width: 5.5,
                height: 5.5,
                decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
              ),
              const SizedBox(width: 5),
            ],
            Text(
              "$label ($count)",
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                color: active ? activeColor : _textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // MINIMALIST HISTORY LIST WITH PER-SLOT CHIPS & ITALIC NOTES
  // ===========================================================================
  Widget _buildHistoryList(bool isMobile) {
    return SliverPadding(
      padding: EdgeInsets.symmetric(horizontal: isMobile ? 16 : 24),
      sliver: Obx(() {
        if (controller.isLoading.value || controller.isFetchingAttendance.value) {
          return const SliverToBoxAdapter(
            child: Center(
              child: Padding(
                padding: EdgeInsets.all(40.0),
                child: LoadingAnimationWidget(),
              ),
            ),
          );
        }

        if (controller.linkedStudents.isEmpty) {
          return SliverToBoxAdapter(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(40.0),
                child: Column(
                  children: [
                    Icon(
                      Remix.parent_line,
                      size: 36,
                      color: _textSecondary.withOpacity(0.35),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      AppHelper.translate("no_student_data_linked"),
                      style: TextStyle(color: _textSecondary, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        final list = controller.filteredHistoryList;
        if (list.isEmpty) {
          return SliverToBoxAdapter(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(40.0),
                child: Column(
                  children: [
                    Icon(
                      Remix.folder_history_line,
                      size: 36,
                      color: _textSecondary.withOpacity(0.35),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      "Tidak ada riwayat kehadiran pada kategori ini.",
                      style: TextStyle(color: _textSecondary, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        return SliverList(
          delegate: SliverChildBuilderDelegate(
            (context, index) => _buildHistoryRow(list[index]),
            childCount: list.length,
          ),
        );
      }),
    );
  }

  Widget _buildHistoryRow(SessionAttendanceDetail detail) {
    Color statusColor = _dangerSoft;
    String statusText = "Alpa";

    if (detail.finalStatus == 'present') {
      statusColor = _successSoft;
      statusText = "Hadir";
    } else if (detail.finalStatus == 'late') {
      statusColor = _warningSoft;
      statusText = "Telat";
    } else if (detail.finalStatus == 'early') {
      statusColor = _infoSoft;
      statusText = "Pulang Cepat";
    } else if (detail.finalStatus == 'late_and_early') {
      statusColor = Colors.deepOrange;
      statusText = "Telat & Cepat";
    } else if (detail.finalStatus == 'permission') {
      statusColor = _primarySoft;
      statusText = "Izin";
    } else if (detail.finalStatus == 'sick') {
      statusColor = Colors.amber;
      statusText = "Sakit";
    }

    final String dateStr = DateFormat('dd MMM yyyy').format(detail.date);
    final String inStr = detail.inTime != null ? DateFormat('HH:mm').format(detail.inTime!) : '--:--';
    final String outStr = detail.outTime != null ? DateFormat('HH:mm').format(detail.outTime!) : '--:--';
    final bool isEvent = detail.type == 'event';

    List<SlotAttendanceDetail> sortedSlots = [];
    if (detail.slots != null && detail.slots!.isNotEmpty) {
      sortedSlots = detail.slots!.values.toList()..sort((a, b) => a.slotNumber.compareTo(b.slotNumber));
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: _scaffoldBg,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: _cardBg,
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: _borderColor),
                ),
                child: Icon(
                  isEvent ? Remix.calendar_event_line : Remix.calendar_check_line,
                  size: 15,
                  color: isEvent ? _infoSoft : _primarySoft,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      detail.title,
                      style: TextStyle(
                        fontWeight: FontWeight.w500,
                        fontSize: 12.5,
                        color: _textPrimary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      "$dateStr • Masuk $inStr • Pulang $outStr",
                      style: TextStyle(fontSize: 10.5, color: _textSecondary),
                    ),
                    if (detail.notes != null && detail.notes!.trim().isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Text(
                          detail.notes!,
                          style: TextStyle(
                            fontSize: 9,
                            fontStyle: FontStyle.italic,
                            color: _primarySoft,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: _cardBg,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: _borderColor),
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
                        color: _textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (sortedSlots.isNotEmpty) ...[
            const SizedBox(height: 9),
            Divider(height: 1, color: _borderColor),
            const SizedBox(height: 7),
            Text(
              "Ket Slot: P = Present (Hadir)  •  I = Izin  •  S = Sakit  •  A = Absent (Alpa)",
              style: TextStyle(
                fontSize: 8.5,
                fontStyle: FontStyle.italic,
                color: _textSecondary,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 5,
              runSpacing: 5,
              children: sortedSlots.map((slotDetail) {
                final String eff = (slotDetail.status == 'none' || slotDetail.status == 'not_set' || slotDetail.status.isEmpty) ? detail.finalStatus : slotDetail.status;

                Color dotColor = _textSecondary;
                String code = '-';
                if (eff == 'present' || eff == 'late' || eff == 'early' || eff == 'late_and_early') {
                  dotColor = _successSoft;
                  code = 'P';
                } else if (eff == 'absent') {
                  dotColor = _dangerSoft;
                  code = 'A';
                } else if (eff == 'permission') {
                  dotColor = _infoSoft;
                  code = 'I';
                } else if (eff == 'sick') {
                  dotColor = _warningSoft;
                  code = 'S';
                }

                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3.5),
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
                          color: _textPrimary,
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
}

// =============================================================================
// CUSTOM PAINTERS: DONUT RING & SESSION TIMELINE BARS
// =============================================================================
class _AttendanceDonutPainter extends CustomPainter {
  final int present;
  final int permit;
  final int sick;
  final int absent;
  final bool isDark;

  _AttendanceDonutPainter({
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

    canvas.drawArc(
      rect,
      0,
      math.pi * 2,
      false,
      Paint()
        ..color = (isDark ? Colors.white : Colors.black).withOpacity(0.06)
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeW,
    );

    final int total = present + permit + sick + absent;
    if (total <= 0) return;

    final segments = [
      (present, const Color(0xFF10B981)),
      (permit, const Color(0xFF4F46E5)),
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
  bool shouldRepaint(covariant _AttendanceDonutPainter oldDelegate) => true;
}

class _TimelineSessionBarsPainter extends CustomPainter {
  final List<SessionAttendanceDetail> sessions;
  final Color textColor;
  final bool isDark;

  _TimelineSessionBarsPainter({
    required this.sessions,
    required this.textColor,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (sessions.isEmpty) return;

    const double labelH = 12.0;
    final double maxBarH = size.height - labelH - 3;
    final int n = sessions.length;
    final double slotW = size.width / n;
    final double barW = math.min(12.0, slotW * 0.48);

    for (int i = 0; i < n; i++) {
      final s = sessions[i];
      final double cx = (i + 0.5) * slotW;
      final Rect trackRect = Rect.fromLTWH(cx - barW / 2, 0, barW, maxBarH);

      canvas.drawRRect(
        RRect.fromRectAndRadius(trackRect, const Radius.circular(3.5)),
        Paint()..color = (isDark ? Colors.white : Colors.black).withOpacity(0.06),
      );

      Color barColor = const Color(0xFFF43F5E);
      double heightFactor = 0.25;

      if (s.finalStatus == 'present') {
        barColor = const Color(0xFF10B981);
        heightFactor = 1.0;
      } else if (s.finalStatus == 'late' || s.finalStatus == 'early' || s.finalStatus == 'late_and_early') {
        barColor = const Color(0xFFF59E0B);
        heightFactor = 0.78;
      } else if (s.finalStatus == 'permission' || s.finalStatus == 'sick') {
        barColor = const Color(0xFF3B82F6);
        heightFactor = 0.55;
      }

      final double barH = maxBarH * heightFactor;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(cx - barW / 2, maxBarH - barH, barW, barH),
          const Radius.circular(3.5),
        ),
        Paint()..color = barColor,
      );

      final String dLabel = DateFormat('dd').format(s.date);
      final tp = TextPainter(
        text: TextSpan(
          text: dLabel,
          style: TextStyle(
            fontSize: 8,
            fontWeight: FontWeight.w500,
            color: textColor,
          ),
        ),
        textDirection: ui.TextDirection.ltr,
      )..layout();

      tp.paint(canvas, Offset(cx - tp.width / 2, maxBarH + 2));
    }
  }

  @override
  bool shouldRepaint(covariant _TimelineSessionBarsPainter oldDelegate) => true;
}
