import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/models/institution_attendance/institution_attendance_recap_model.dart';
import 'package:skulhub/models/student/student_point_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../../student_point/views/student_point_recap_screen.dart';
import '../controllers/institution_attendance_recap_controller.dart';

class InstitutionAttendanceRecapScreen extends StatefulWidget {
  final DateTime? initialDate;
  final String? initialClassId;

  const InstitutionAttendanceRecapScreen({
    super.key,
    this.initialDate,
    this.initialClassId,
  });

  @override
  State<InstitutionAttendanceRecapScreen> createState() => _InstitutionAttendanceRecapScreenState();
}

class _InstitutionAttendanceRecapScreenState extends State<InstitutionAttendanceRecapScreen> {
  late InstitutionAttendanceRecapController controller;

  /// Smart View Toggle: `true` = Tampilkan slot mapel di bawah baris, `false` = Mode Ringkas (1 baris per siswa)
  final RxBool _showInlineSlots = true.obs;

  // --- REFINED MINIMALIST PALETTE ---
  final Color _primarySoft = const Color(0xFF4F46E5);
  final Color _colorPresent = const Color(0xFF10B981);
  final Color _colorAbsent = const Color(0xFFF43F5E);
  final Color _colorPerm = const Color(0xFF3B82F6);
  final Color _colorSick = const Color(0xFFF59E0B);
  final Color _colorLate = const Color(0xFFF97316);

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _scaffoldBg => _isDark ? Theme.of(context).scaffoldBackgroundColor : const Color(0xFFF8FAFC);
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.07) : const Color(0xFFE2E8F0).withOpacity(0.85);
  Color get _textPrimary => Theme.of(context).colorScheme.onSurface;
  Color get _textSecondary => Theme.of(context).colorScheme.onSurface.withOpacity(0.50);

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      InstitutionAttendanceRecapController(
        context: context,
        initialDate: widget.initialDate,
        initialClassId: widget.initialClassId,
      ),
    );
  }

  @override
  void dispose() {
    Get.delete<InstitutionAttendanceRecapController>();
    super.dispose();
  }

  Future<void> _pickDate(BuildContext context) async {
    final now = DateTime.now();
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: controller.selectedDate.value,
      firstDate: DateTime(now.year - 1, now.month, now.day),
      lastDate: now.add(const Duration(days: 7)),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: Theme.of(context).primaryColor,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      controller.changeDate(picked);
    }
  }

  void _showEditStatusBottomSheet(
    String studentId,
    AttendanceStudentDetail detail,
  ) {
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      constraints: const BoxConstraints(maxWidth: 560),
      builder: (ctx) => _EditStatusBottomSheet(
        studentId: studentId,
        detail: detail,
        controller: controller,
      ),
    );
  }

  void _showSyncOptionsBottomSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: _cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppHelper.translate('sync_options'),
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: _textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                AppHelper.translate('select_sync_method'),
                style: TextStyle(color: _textSecondary, fontSize: 12),
              ),
              const SizedBox(height: 18),
              _buildSyncOptionTile(
                title: controller.isAllClassesMode.value ? "${AppHelper.translate('soft_sync')} (${AppHelper.translate('all_classes')})" : AppHelper.translate('soft_sync'),
                subtitle: AppHelper.translate('soft_sync_desc'),
                icon: Remix.refresh_line,
                color: _primarySoft,
                onTap: () {
                  Navigator.pop(ctx);
                  controller.compileAndSaveRecap(
                    isFinal: false,
                    isHardSync: false,
                  );
                },
              ),
              const SizedBox(height: 10),
              _buildSyncOptionTile(
                title: controller.isAllClassesMode.value ? "${AppHelper.translate('hard_sync')} (${AppHelper.translate('all_classes')})" : AppHelper.translate('hard_sync'),
                subtitle: AppHelper.translate('hard_sync_desc'),
                icon: Remix.refresh_fill,
                color: _colorAbsent,
                onTap: () {
                  Navigator.pop(ctx);
                  controller.compileAndSaveRecap(
                    isFinal: false,
                    isHardSync: true,
                  );
                },
              ),
              if (!controller.isAllClassesMode.value && controller.availableClasses.length > 1) ...[
                const SizedBox(height: 10),
                _buildSyncOptionTile(
                  title: AppHelper.translate('recap_and_finalize_all_classes_btn'),
                  subtitle: AppHelper.translate(
                    'recap_and_finalize_all_classes_desc',
                  ),
                  icon: Remix.stack_line,
                  color: _colorPresent,
                  onTap: () {
                    Navigator.pop(ctx);
                    controller.compileAndSaveAllClassesRecap(
                      isFinal: true,
                      isHardSync: false,
                    );
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSyncOptionTile({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: _scaffoldBg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _borderColor),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: color.withOpacity(0.10),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: color, size: 18),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                      color: _textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(color: _textSecondary, fontSize: 11),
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

  // ===========================================================================
  // HELPER LABEL & WARNA STATUS KEHADIRAN GURU & SISWA
  // ===========================================================================
  ({String label, IconData icon, Color color}) _teacherPresenceBadgeInfo(
    String status, {
    String arrivalTime = '',
    String substituteName = '',
  }) {
    switch (status) {
      case 'present':
        return (
          label: arrivalTime.isNotEmpty ? "Guru Hadir ($arrivalTime)" : "Guru Hadir",
          icon: Remix.checkbox_circle_fill,
          color: _colorPresent,
        );
      case 'late':
        return (
          label: arrivalTime.isNotEmpty ? "Guru Terlambat ($arrivalTime)" : "Guru Terlambat",
          icon: Remix.time_line,
          color: _colorLate,
        );
      case 'substitute':
        return (
          label: substituteName.isNotEmpty ? "Pengganti: $substituteName" : "Guru Pengganti",
          icon: Remix.user_shared_line,
          color: _colorPerm,
        );
      case 'assignment_only':
        return (
          label: "Tugas Mandiri",
          icon: Remix.task_line,
          color: const Color(0xFF8B5CF6),
        );
      case 'absent_no_info':
        return (
          label: "Guru Tanpa Ket.",
          icon: Remix.close_circle_line,
          color: _colorAbsent,
        );
      default:
        return (
          label: "Jurnal Belum Diisi",
          icon: Remix.book_2_line,
          color: _textSecondary,
        );
    }
  }

  String _formatStudentSlotStatusLabel(String status) {
    switch (status.trim().toLowerCase()) {
      case 'present':
        return AppHelper.translate('present');
      case 'sick':
        return AppHelper.translate('sick');
      case 'permission':
        return AppHelper.translate('permission');
      case 'absent':
      case 'alpha':
        return 'Alpa';
      default:
        return 'Belum Diisi';
    }
  }

  Color _colorForSlotStatus(String status) {
    switch (status.trim().toLowerCase()) {
      case 'present':
        return _colorPresent;
      case 'sick':
        return _colorSick;
      case 'permission':
        return _colorPerm;
      case 'absent':
      case 'alpha':
        return _colorAbsent;
      default:
        return _textSecondary;
    }
  }

  // ===========================================================================
  // 1. CATCHY RECAP ANALYTICS GRAPH + SIMPLE MODERN CLASS JOURNAL & TEACHER STRIP
  // ===========================================================================
  Widget _buildRecapVisualAnalyticsCard(
    InstitutionAttendanceRecapModel? recap,
  ) {
    final int total = recap?.totalStudents ?? 0;
    final int present = recap?.presentCount ?? 0;
    final int lateCount = recap?.lateCount ?? 0;
    final int earlyCount = recap?.earlyCount ?? 0;
    final int permit = recap?.permitCount ?? 0;
    final int sick = recap?.sickCount ?? 0;
    final int absent = recap?.absentCount ?? 0;

    final int effectivePresent = present + lateCount + earlyCount;
    final int rate = total > 0 ? ((effectivePresent / total) * 100).clamp(0, 100).round() : 0;

    final List<({String label, double presentRatio, double permRatio})> slotBars = [];
    if (recap != null && recap.slotMetadata.isNotEmpty) {
      final sortedSlotNums = recap.slotMetadata.keys.map((k) => int.tryParse(k) ?? 0).where((n) => n > 0).toList()..sort();

      for (final sNum in sortedSlotNums) {
        final key = sNum.toString();
        int sPresent = 0;
        int sPermSick = 0;
        for (final st in recap.attendanceData.values) {
          final sd = st.slots[key];
          if (sd != null) {
            if (sd.status == 'present') {
              sPresent++;
            } else if (sd.status == 'permission' || sd.status == 'sick') {
              sPermSick++;
            }
          }
        }
        final double pRatio = total > 0 ? (sPresent / total) : 0.0;
        final double iRatio = total > 0 ? (sPermSick / total) : 0.0;
        slotBars.add((
          label: 'J$sNum',
          presentRatio: pRatio.clamp(0.0, 1.0),
          permRatio: iRatio.clamp(0.0, 1.0),
        ));
      }
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _scaffoldBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SizedBox(
                width: 72,
                height: 72,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CustomPaint(
                      size: const Size(72, 72),
                      painter: _RecapDonutChartPainter(
                        presentCount: present,
                        lateEarlyCount: lateCount + earlyCount,
                        permSickCount: permit + sick,
                        absentCount: absent,
                        presentColor: _colorPresent,
                        lateColor: _colorLate,
                        permColor: _colorPerm,
                        absentColor: _colorAbsent,
                        isDark: _isDark,
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          "$rate%",
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                            color: _textPrimary,
                            height: 1.1,
                          ),
                        ),
                        Text(
                          "Hadir",
                          style: TextStyle(
                            fontSize: 8.5,
                            fontWeight: FontWeight.w600,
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
                child: slotBars.isNotEmpty
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Flexible(
                                child: Text(
                                  "Kehadiran Per Jam (Guru › Jurnal)",
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: _textSecondary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                "$total Siswa",
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: _primarySoft,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          SizedBox(
                            height: 54,
                            width: double.infinity,
                            child: CustomPaint(
                              painter: _RecapSlotBarChartPainter(
                                bars: slotBars,
                                presentColor: _colorPresent,
                                permColor: _colorPerm,
                                textColor: _textSecondary,
                                isDark: _isDark,
                              ),
                            ),
                          ),
                        ],
                      )
                    : Wrap(
                        spacing: 12,
                        runSpacing: 8,
                        children: [
                          _buildMiniLegendMetric("Hadir", present, _colorPresent),
                          _buildMiniLegendMetric("Telat/Cepat", lateCount + earlyCount, _colorLate),
                          _buildMiniLegendMetric("Izin/Sakit", permit + sick, _colorPerm),
                          _buildMiniLegendMetric("Alpa", absent, _colorAbsent),
                        ],
                      ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Filter Chips + Filter Anomali Jurnal
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Obx(() {
              final r = controller.currentRecap.value;
              final lateAndEarlyCount = r?.attendanceData.values.where((d) => d.finalStatus == 'late_and_early').length ?? 0;
              final anomalyCount = controller.totalStudentsWithJournalAnomaly.value;

              final filterItems = [
                ('present', 'Hadir', r?.presentCount ?? 0, _colorPresent),
                ('late', 'Telat', r?.lateCount ?? 0, _colorLate),
                ('early', 'Pulang Cepat', r?.earlyCount ?? 0, Colors.blue),
                ('late_and_early', 'Telat & Cepat', lateAndEarlyCount, Colors.deepOrange),
                ('permission', 'Izin', r?.permitCount ?? 0, _colorPerm),
                ('sick', 'Sakit', r?.sickCount ?? 0, _colorSick),
                ('absent', 'Alpa', r?.absentCount ?? 0, _colorAbsent),
                if (anomalyCount > 0 || controller.activeFilters.contains('journal_anomaly')) ('journal_anomaly', '⚠️ Beda Guru vs Jurnal', anomalyCount, _colorAbsent),
              ];

              return Row(
                children: filterItems.map((item) {
                  final bool isSelected = controller.activeFilters.contains(item.$1);
                  final bool isAnomalyChip = item.$1 == 'journal_anomaly';
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: InkWell(
                      onTap: () => controller.toggleFilter(item.$1),
                      borderRadius: BorderRadius.circular(8),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected ? (isAnomalyChip ? _colorAbsent : _textPrimary) : (isAnomalyChip ? _colorAbsent.withOpacity(0.08) : _cardBg),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: isSelected ? (isAnomalyChip ? _colorAbsent : _textPrimary) : (isAnomalyChip ? _colorAbsent.withOpacity(0.35) : _borderColor),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (!isAnomalyChip) ...[
                              Container(
                                width: 6,
                                height: 6,
                                decoration: BoxDecoration(
                                  color: item.$4,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 6),
                            ],
                            Text(
                              "${item.$2} (${item.$3})",
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: isSelected || isAnomalyChip ? FontWeight.w600 : FontWeight.w500,
                                color: isSelected ? Colors.white : (isAnomalyChip ? _colorAbsent : _textPrimary),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }).toList(),
              );
            }),
          ),

          // --- STRIP MODERN: JURNAL KELAS & KEHADIRAN GURU PER JAM PELAJARAN ---
          Obx(() {
            final slotSummaries = controller.currentSlotJournalSummaries;
            if (slotSummaries.isEmpty) return const SizedBox.shrink();

            final int filledJournals = slotSummaries.where((s) => s.hasClassJournal).length;
            final int filledTeachers = slotSummaries.where((s) => s.hasTeacherAttendance).length;
            final int totalMismatches = slotSummaries.fold(
              0,
              (sum, s) => sum + s.discrepancyCount,
            );

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 14),
                Divider(height: 1, color: _borderColor),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Icon(
                      Remix.book_read_line,
                      size: 14,
                      color: _primarySoft,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        "Jurnal Kelas & Kehadiran Guru Per Jam",
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: _textPrimary,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2.5,
                      ),
                      decoration: BoxDecoration(
                        color: _cardBg,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: _borderColor),
                      ),
                      child: Text(
                        "Guru: $filledTeachers • Jurnal: $filledJournals/${slotSummaries.length}",
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w600,
                          color: _textSecondary,
                        ),
                      ),
                    ),
                    if (totalMismatches > 0) ...[
                      const SizedBox(width: 6),
                      InkWell(
                        onTap: () => controller.toggleFilter('journal_anomaly'),
                        borderRadius: BorderRadius.circular(6),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2.5,
                          ),
                          decoration: BoxDecoration(
                            color: _colorAbsent.withOpacity(0.10),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: _colorAbsent.withOpacity(0.35),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Remix.error_warning_fill,
                                size: 11,
                                color: _colorAbsent,
                              ),
                              const SizedBox(width: 3),
                              Text(
                                "$totalMismatches Beda",
                                style: TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w600,
                                  color: _colorAbsent,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 9),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  child: Row(
                    children: slotSummaries.map((s) {
                      return _buildCompactSlotJournalCard(s);
                    }).toList(),
                  ),
                ),
              ],
            );
          }),
        ],
      ),
    );
  }

  Widget _buildCompactSlotJournalCard(SlotTeacherJournalSummary s) {
    final tBadge = _teacherPresenceBadgeInfo(
      s.teacherPresenceStatus,
      arrivalTime: s.teacherArrivalTime,
      substituteName: s.substituteTeacherName,
    );

    final bool isUsingTeacher = s.effectiveSource == 'teacher';
    final bool isUsingJournal = s.effectiveSource == 'journal';
    final Color sourceColor = isUsingTeacher ? _colorPresent : (isUsingJournal ? _primarySoft : _textSecondary);
    final String sourceLabel = isUsingTeacher ? "Pakai: Guru" : (isUsingJournal ? "Pakai: Jurnal" : "Belum Absen");

    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: InkWell(
        onTap: () => _showPeriodJournalComparisonDialog(s),
        borderRadius: BorderRadius.circular(11),
        child: Container(
          width: 215,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: BorderRadius.circular(11),
            border: Border.all(
              color: s.discrepancyCount > 0 ? _colorAbsent.withOpacity(0.45) : _borderColor,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Row 1: Slot + Subject + Source Badge
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: _primarySoft.withOpacity(0.10),
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Text(
                      controller.isAllClassesMode.value ? "${s.className} • J${s.slotNumber}" : "J${s.slotNumber}",
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w600,
                        color: _primarySoft,
                      ),
                    ),
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      s.subjectName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: _textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5.5,
                      vertical: 1.5,
                    ),
                    decoration: BoxDecoration(
                      color: sourceColor.withOpacity(0.10),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      sourceLabel,
                      style: TextStyle(
                        fontSize: 8.5,
                        fontWeight: FontWeight.w600,
                        color: sourceColor,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),

              // Row 2: Teacher Name + Teacher Presence Status in Class Journal
              Row(
                children: [
                  Icon(tBadge.icon, size: 12, color: tBadge.color),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      s.hasClassJournal ? tBadge.label : (s.hasTeacherAttendance ? "Guru Absen (Jurnal Kosong)" : "Jurnal Belum Diisi"),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: s.hasClassJournal ? tBadge.color : (s.hasTeacherAttendance ? _colorPresent : _textSecondary),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                s.teacherName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 9.5,
                  color: _textSecondary,
                ),
              ),
              const SizedBox(height: 6),

              // Row 3: Journal Student Stats & Discrepancy Badge
              Row(
                children: [
                  Expanded(
                    child: Text(
                      s.hasClassJournal ? "Jurnal: ${s.journalPresentCount}H • ${s.journalSickCount}S • ${s.journalPermCount}I • ${s.journalAbsentCount}A" : (s.timeRange.isNotEmpty ? s.timeRange : "Ketuk untuk detail"),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w500,
                        color: _textSecondary,
                      ),
                    ),
                  ),
                  if (s.discrepancyCount > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1.5,
                      ),
                      decoration: BoxDecoration(
                        color: _colorAbsent.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        "⚠️ ${s.discrepancyCount} Beda",
                        style: TextStyle(
                          fontSize: 8.5,
                          fontWeight: FontWeight.w600,
                          color: _colorAbsent,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showPeriodJournalComparisonDialog(SlotTeacherJournalSummary s) {
    final tBadge = _teacherPresenceBadgeInfo(
      s.teacherPresenceStatus,
      arrivalTime: s.teacherArrivalTime,
      substituteName: s.substituteTeacherName,
    );

    // Kumpulkan siswa yang memiliki perbedaan status atau tidak hadir pada jam ini
    final List<
      ({
        String name,
        StudentSlotComparatorInfo comp,
      })
    >
    periodDiscrepancies = [];

    final recap = controller.isAllClassesMode.value ? controller.allClassRecapsMap[s.classroomId] : controller.currentRecap.value;

    if (recap != null) {
      recap.attendanceData.forEach((studentId, detail) {
        final comp = controller.getSlotComparator(studentId, s.slotNumber);
        if (comp != null && comp.hasAnyAnomaly) {
          periodDiscrepancies.add((name: detail.name, comp: comp));
        }
      });
    }

    showDialog(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => AlertDialog(
        constraints: const BoxConstraints(maxWidth: 460, minWidth: 290),
        insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
        backgroundColor: _cardBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        contentPadding: const EdgeInsets.all(20),
        content: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: _primarySoft.withOpacity(0.10),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Remix.book_read_line,
                      color: _primarySoft,
                      size: 19,
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "Jam ${s.slotNumber} • ${s.subjectName}",
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 14.5,
                            color: _textPrimary,
                          ),
                        ),
                        Text(
                          "${s.className} • ${s.timeRange.isNotEmpty ? s.timeRange : s.teacherName}",
                          style: TextStyle(
                            color: _textSecondary,
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Sumber Data Efektif di Rekap
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: _scaffoldBg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: _borderColor),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          s.effectiveSource == 'teacher' ? Remix.shield_check_line : Remix.file_list_3_line,
                          size: 14,
                          color: s.effectiveSource == 'teacher' ? _colorPresent : _primarySoft,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            s.effectiveSource == 'teacher' ? "Sumber Aktif Rekap: Absensi Guru Mapel" : (s.effectiveSource == 'journal' ? "Sumber Aktif Rekap: Jurnal Kelas (Guru Belum Absen)" : "Belum Ada Absensi Guru maupun Jurnal Kelas"),
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: _textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      s.effectiveSource == 'teacher' ? "Guru sudah mengisi absensi, sehingga status rekap menggunakan data Guru dan Jurnal Kelas menjadi pembanding." : "Guru belum mengisi absensi pada jam ini, sehingga status rekap otomatis menggunakan data Jurnal Kelas.",
                      style: TextStyle(fontSize: 10.5, color: _textSecondary),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // Detail Kehadiran Guru & Jurnal Kelas
              _buildDetailRow(
                Remix.user_location_line,
                AppHelper.translate('teacher_in_charge'),
                s.teacherName,
              ),
              const SizedBox(height: 8),
              _buildDetailRow(
                tBadge.icon,
                "Status Kehadiran Guru (Jurnal Kelas)",
                s.hasClassJournal ? tBadge.label : "Jurnal Kelas Belum Diisi",
              ),
              if (s.hasClassJournal) ...[
                const SizedBox(height: 8),
                _buildDetailRow(
                  Remix.file_text_line,
                  "Topik / Materi Pelajaran",
                  s.lessonTopic.isNotEmpty ? s.lessonTopic : "-",
                ),
                if (s.teacherJournalNote.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  _buildDetailRow(
                    Remix.sticky_note_line,
                    "Catatan Jurnal",
                    s.teacherJournalNote,
                  ),
                ],
                const SizedBox(height: 8),
                _buildDetailRow(
                  Remix.user_settings_line,
                  "Dicatat Oleh Petugas Jurnal",
                  "${s.journalOfficerName.isNotEmpty ? s.journalOfficerName : '-'} (${s.journalOfficerRole.isNotEmpty ? s.journalOfficerRole : 'Petugas'})",
                ),
                const SizedBox(height: 8),
                _buildDetailRow(
                  Remix.bar_chart_horizontal_line,
                  "Rekap Kehadiran Siswa di Jurnal",
                  "Hadir: ${s.journalPresentCount} • Sakit: ${s.journalSickCount} • Izin: ${s.journalPermCount} • Alpa: ${s.journalAbsentCount}",
                ),
              ],

              if (periodDiscrepancies.isNotEmpty) ...[
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: _colorAbsent.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: _colorAbsent.withOpacity(0.35)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Remix.error_warning_fill,
                            size: 14,
                            color: _colorAbsent,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              "Perbedaan Status Guru vs Jurnal (${periodDiscrepancies.length} Siswa)",
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: _colorAbsent,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      ...periodDiscrepancies.map((item) {
                        final c = item.comp;
                        final desc = c.hasTeacherVsJournalMismatch ? "Guru: ${_formatStudentSlotStatusLabel(c.teacherStatus)} ≠ Jurnal: ${_formatStudentSlotStatusLabel(c.journalStatus)}" : "Belum Tap Gerbang, tapi Jurnal: ${_formatStudentSlotStatusLabel(c.journalStatus)}";
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  "• ${item.name}",
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: _textPrimary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                desc,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: _colorAbsent,
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: DynamicButton(
                  onTap: () => Navigator.pop(ctx),
                  backgroundColor: _primarySoft,
                  borderRadius: BorderRadius.circular(10),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  builder: (_) => Text(
                    AppHelper.translate('close'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMiniLegendMetric(String label, int count, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          "$label: $count",
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: _textPrimary,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isMobile = ResponsiveBuilder.isMobile(context);
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);

    return Scaffold(
      backgroundColor: _scaffoldBg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(color: _textPrimary),
        centerTitle: true,
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Remix.arrow_left_s_line, size: 22),
        ),
        title: Obx(() {
          final isFinalized = controller.currentRecap.value?.isFinalized ?? false;
          final hasData = controller.currentRecap.value != null;
          final clsName = controller.isAllClassesMode.value ? AppHelper.translate('all_classes') : controller.selectedClass.value?.name;

          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  clsName != null ? "${AppHelper.translate('daily_recap')} • $clsName" : AppHelper.translate('daily_attendance_recap_title'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: _textPrimary,
                  ),
                ),
              ),
              if (hasData) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: _scaffoldBg,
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
                          color: isFinalized ? _colorPresent : _colorLate,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        isFinalized ? "Final" : "Draft",
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w600,
                          color: _textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          );
        }),
        actions: [
          Obx(() {
            final hasData = controller.currentRecap.value != null;
            final hasUnsavedChanges = controller.hasUnsavedChanges.value;
            if (controller.isLoading.value) return const SizedBox.shrink();

            return Row(
              children: [
                if (hasData)
                  IconButton(
                    icon: Icon(
                      Remix.delete_bin_6_line,
                      color: _textSecondary,
                      size: 17,
                    ),
                    tooltip: AppHelper.translate('delete_recap'),
                    onPressed: _showDeleteConfirmationDialog,
                  ),
                if (hasUnsavedChanges)
                  Padding(
                    padding: const EdgeInsets.only(right: 16, left: 4),
                    child: Center(
                      child: DynamicButton(
                        onTap: () => controller.saveLocalChanges(),
                        backgroundColor: _primarySoft,
                        borderRadius: BorderRadius.circular(8),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        builder: (_) => Row(
                          children: [
                            const Icon(
                              Remix.save_3_line,
                              size: 14,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              AppHelper.translate('save'),
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                if (!hasUnsavedChanges) const SizedBox(width: 12),
              ],
            );
          }),
        ],
      ),
      floatingActionButton: Obx(() {
        if (controller.isLoading.value || !isMobile || !controller.hasClassOrAllSelected) {
          return const SizedBox.shrink();
        }
        final isFinalized = controller.currentRecap.value?.isFinalized == true;
        final isCurrentSessionHoliday = controller.isHolidayState.value;

        if (isFinalized || isCurrentSessionHoliday) {
          return const SizedBox.shrink();
        }

        return FloatingActionButton.extended(
          onPressed: _showSyncOptionsBottomSheet,
          backgroundColor: _primarySoft,
          elevation: 2,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          icon: const Icon(Remix.refresh_line, color: Colors.white, size: 17),
          label: Text(
            AppHelper.translate('sync'),
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w600,
              fontSize: 12,
            ),
          ),
        );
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
              border: Border.all(color: _borderColor, width: 1),
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              child: Obx(() {
                if (controller.isLoading.value) {
                  return const Center(child: LoadingAnimationWidget());
                }

                return CustomScrollView(
                  physics: const BouncingScrollPhysics(),
                  slivers: [
                    // --- SECTION 1: MINIMALIST HEADER, CLASS CHIPS & ANALYTICS GRAPH ---
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          isMobile ? 16 : 24,
                          18,
                          isMobile ? 16 : 24,
                          14,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Top Bar: Date Picker + Finalize/Sync Actions
                            Row(
                              children: [
                                InkWell(
                                  onTap: () => _pickDate(context),
                                  borderRadius: BorderRadius.circular(9),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 11,
                                      vertical: 7,
                                    ),
                                    decoration: BoxDecoration(
                                      color: _scaffoldBg,
                                      borderRadius: BorderRadius.circular(9),
                                      border: Border.all(color: _borderColor),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Remix.calendar_line,
                                          size: 14,
                                          color: _primarySoft,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          DateFormat('dd MMM yyyy').format(controller.selectedDate.value),
                                          style: TextStyle(
                                            fontWeight: FontWeight.w600,
                                            fontSize: 11.5,
                                            color: _textPrimary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const Spacer(),
                                Obx(() {
                                  final isFinalized = controller.currentRecap.value?.isFinalized == true;
                                  final hasData = controller.currentRecap.value != null;
                                  final classSelected = controller.hasClassOrAllSelected;
                                  final isCurrentSessionHoliday = controller.isHolidayState.value;

                                  if (!classSelected || isCurrentSessionHoliday) {
                                    return const SizedBox.shrink();
                                  }

                                  return Row(
                                    children: [
                                      if (isFinalized)
                                        DynamicButton(
                                          onTap: () => controller.unfinalizeRecap(),
                                          backgroundColor: _scaffoldBg,
                                          borderRadius: BorderRadius.circular(9),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 11,
                                            vertical: 7,
                                          ),
                                          builder: (_) => Row(
                                            children: [
                                              Icon(
                                                Remix.lock_unlock_line,
                                                size: 13,
                                                color: _textSecondary,
                                              ),
                                              const SizedBox(width: 4),
                                              Text(
                                                AppHelper.translate('unfinalize'),
                                                style: TextStyle(
                                                  color: _textSecondary,
                                                  fontWeight: FontWeight.w600,
                                                  fontSize: 11,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      if (!isFinalized && hasData) ...[
                                        DynamicButton(
                                          onTap: () => controller.finalizeRecap(),
                                          backgroundColor: _colorPresent,
                                          borderRadius: BorderRadius.circular(9),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 11,
                                            vertical: 7,
                                          ),
                                          builder: (_) => Row(
                                            children: [
                                              const Icon(
                                                Remix.lock_2_line,
                                                size: 13,
                                                color: Colors.white,
                                              ),
                                              const SizedBox(width: 4),
                                              Text(
                                                AppHelper.translate('finalize'),
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontWeight: FontWeight.w600,
                                                  fontSize: 11,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                      ],
                                      if (!isFinalized && !isMobile)
                                        DynamicButton(
                                          onTap: _showSyncOptionsBottomSheet,
                                          backgroundColor: _primarySoft,
                                          borderRadius: BorderRadius.circular(9),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 11,
                                            vertical: 7,
                                          ),
                                          builder: (_) => Row(
                                            children: [
                                              Icon(
                                                hasData ? Remix.refresh_line : Remix.download_cloud_2_line,
                                                size: 13,
                                                color: Colors.white,
                                              ),
                                              const SizedBox(width: 4),
                                              Text(
                                                hasData ? AppHelper.translate('sync') : AppHelper.translate('pull_data'),
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontWeight: FontWeight.w600,
                                                  fontSize: 11,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                    ],
                                  );
                                }),
                              ],
                            ),
                            const SizedBox(height: 14),

                            // Classroom Selector Strip (Semua Kelas + Per Kelas)
                            if (controller.availableClasses.isNotEmpty) ...[
                              SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                physics: const BouncingScrollPhysics(),
                                child: Row(
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.only(right: 6.0),
                                      child: InkWell(
                                        onTap: () => controller.changeClass(null),
                                        borderRadius: BorderRadius.circular(8),
                                        child: AnimatedContainer(
                                          duration: const Duration(milliseconds: 150),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 6.5,
                                          ),
                                          decoration: BoxDecoration(
                                            color: controller.isAllClassesMode.value ? _primarySoft : _scaffoldBg,
                                            borderRadius: BorderRadius.circular(8),
                                            border: Border.all(
                                              color: controller.isAllClassesMode.value ? _primarySoft : _borderColor,
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                Remix.stack_line,
                                                size: 12.5,
                                                color: controller.isAllClassesMode.value ? Colors.white : _textSecondary,
                                              ),
                                              const SizedBox(width: 5),
                                              Text(
                                                "${AppHelper.translate('all_classes')} (${controller.availableClasses.length})",
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: controller.isAllClassesMode.value ? FontWeight.w600 : FontWeight.w500,
                                                  color: controller.isAllClassesMode.value ? Colors.white : _textSecondary,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                    ...controller.availableClasses.map((cls) {
                                      final isSelected = !controller.isAllClassesMode.value && controller.selectedClass.value?.id == cls.id;
                                      return Padding(
                                        padding: const EdgeInsets.only(right: 6.0),
                                        child: InkWell(
                                          onTap: () => controller.changeClass(cls),
                                          borderRadius: BorderRadius.circular(8),
                                          child: AnimatedContainer(
                                            duration: const Duration(milliseconds: 150),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 12,
                                              vertical: 6.5,
                                            ),
                                            decoration: BoxDecoration(
                                              color: isSelected ? _textPrimary : _scaffoldBg,
                                              borderRadius: BorderRadius.circular(8),
                                              border: Border.all(
                                                color: isSelected ? _textPrimary : _borderColor,
                                              ),
                                            ),
                                            child: Text(
                                              cls.name ?? AppHelper.translate('unknown'),
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                                                color: isSelected ? _cardBg : _textSecondary,
                                              ),
                                            ),
                                          ),
                                        ),
                                      );
                                    }),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),
                            ],

                            // Catchy Visual Analytics & Class Journal Card
                            Obx(() {
                              final isCurrentSessionHoliday = controller.isHolidayState.value;

                              if (controller.hasClassOrAllSelected && !isCurrentSessionHoliday) {
                                return _buildRecapVisualAnalyticsCard(
                                  controller.currentRecap.value,
                                );
                              }
                              return const SizedBox.shrink();
                            }),
                          ],
                        ),
                      ),
                    ),

                    // --- SECTION 2: STICKY SEARCH & SMART VIEW HEADER ---
                    Obx(() {
                      final isCurrentSessionHoliday = controller.isHolidayState.value;

                      if (controller.hasClassOrAllSelected && !isCurrentSessionHoliday) {
                        return SliverPersistentHeader(
                          pinned: true,
                          delegate: _StickyFilterDelegate(
                            height: 92,
                            child: Container(
                              color: _cardBg,
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          "${AppHelper.translate('student_list_label')} (${controller.filteredStudentDetails.length})",
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontWeight: FontWeight.w600,
                                            fontSize: 12.5,
                                            color: _textPrimary,
                                          ),
                                        ),
                                      ),
                                      if (controller.canAccessStudentPointRecap) ...[
                                        const SizedBox(width: 8),
                                        InkWell(
                                          onTap: () {
                                            AppRoutes.pushGlobalScreen(
                                              child: StudentPointRecapScreen(
                                                initialClassId: controller.selectedClass.value?.id,
                                                initialDate: controller.selectedDate.value,
                                              ),
                                            );
                                          },
                                          borderRadius: BorderRadius.circular(9),
                                          child: Container(
                                            padding: EdgeInsets.symmetric(
                                              horizontal: isMobile ? 8 : 10,
                                              vertical: 6,
                                            ),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFF8B5CF6).withOpacity(0.10),
                                              borderRadius: BorderRadius.circular(9),
                                              border: Border.all(
                                                color: const Color(0xFF8B5CF6).withOpacity(0.35),
                                              ),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                const Icon(
                                                  Remix.medal_2_line,
                                                  size: 13.5,
                                                  color: Color(0xFF8B5CF6),
                                                ),
                                                const SizedBox(width: 4),
                                                Text(
                                                  isMobile
                                                      ? AppHelper.translate(
                                                          'points_short',
                                                        )
                                                      : AppHelper.translate(
                                                          'point_recap_btn',
                                                        ),
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.w600,
                                                    fontSize: 11,
                                                    color: Color(0xFF8B5CF6),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ],
                                      const SizedBox(width: 6),
                                      Obx(() {
                                        final showSlots = _showInlineSlots.value;
                                        return InkWell(
                                          onTap: () => _showInlineSlots.value = !showSlots,
                                          borderRadius: BorderRadius.circular(7),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 4,
                                            ),
                                            decoration: BoxDecoration(
                                              color: _scaffoldBg,
                                              borderRadius: BorderRadius.circular(7),
                                              border: Border.all(color: _borderColor),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  showSlots ? Remix.layout_grid_line : Remix.list_check_2,
                                                  size: 12,
                                                  color: _textSecondary,
                                                ),
                                                const SizedBox(width: 4),
                                                Text(
                                                  showSlots ? "Detail Jam" : "Ringkas",
                                                  style: TextStyle(
                                                    fontSize: 10.5,
                                                    fontWeight: FontWeight.w600,
                                                    color: _textPrimary,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        );
                                      }),
                                      Obx(() {
                                        if (controller.activeFilters.isNotEmpty) {
                                          return Padding(
                                            padding: const EdgeInsets.only(left: 6),
                                            child: InkWell(
                                              onTap: () => controller.toggleFilter('all'),
                                              child: Text(
                                                "Reset",
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w600,
                                                  color: _colorAbsent,
                                                ),
                                              ),
                                            ),
                                          );
                                        }
                                        return const SizedBox.shrink();
                                      }),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  SizedBox(
                                    height: 36,
                                    child: TextField(
                                      onChanged: (val) => controller.searchQuery.value = val,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500,
                                      ),
                                      decoration: InputDecoration(
                                        hintText: AppHelper.translate('search_student_name'),
                                        hintStyle: TextStyle(
                                          fontSize: 11.5,
                                          color: _textSecondary,
                                        ),
                                        prefixIcon: Icon(
                                          Remix.search_line,
                                          size: 15,
                                          color: _textSecondary,
                                        ),
                                        filled: true,
                                        fillColor: _scaffoldBg,
                                        contentPadding: EdgeInsets.zero,
                                        border: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(9),
                                          borderSide: BorderSide(color: _borderColor),
                                        ),
                                        enabledBorder: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(9),
                                          borderSide: BorderSide(color: _borderColor),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }
                      return const SliverToBoxAdapter(child: SizedBox.shrink());
                    }),

                    // --- SECTION 3: MINIMALIST STUDENT LIST ---
                    SliverPadding(
                      padding: EdgeInsets.symmetric(horizontal: isMobile ? 16 : 24),
                      sliver: Obx(() {
                        if (controller.isFetchingData.value || controller.isProcessingRecap.value) {
                          return const SliverToBoxAdapter(
                            child: Center(
                              child: Padding(
                                padding: EdgeInsets.all(40.0),
                                child: LoadingAnimationWidget(),
                              ),
                            ),
                          );
                        }

                        final isCurrentSessionHoliday = controller.isHolidayState.value;

                        if (isCurrentSessionHoliday) {
                          return SliverToBoxAdapter(
                            child: Container(
                              margin: const EdgeInsets.only(top: 16),
                              padding: const EdgeInsets.symmetric(
                                vertical: 36,
                                horizontal: 20,
                              ),
                              decoration: BoxDecoration(
                                color: _scaffoldBg,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: _borderColor),
                              ),
                              child: Column(
                                children: [
                                  Icon(
                                    Remix.calendar_check_line,
                                    size: 40,
                                    color: _colorPresent,
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    AppHelper.translate('today_is_free'),
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                      color: _textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    controller.holidayMessageState.value.isNotEmpty ? controller.holidayMessageState.value : AppHelper.translate('no_daily_attendance_for_holiday'),
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: _textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }

                        if (!controller.hasClassOrAllSelected) {
                          return SliverToBoxAdapter(
                            child: Center(
                              child: Padding(
                                padding: const EdgeInsets.all(50.0),
                                child: Column(
                                  children: [
                                    Icon(
                                      Remix.stack_line,
                                      size: 36,
                                      color: _textSecondary.withOpacity(0.3),
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      AppHelper.translate('select_class_filter'),
                                      style: TextStyle(
                                        color: _textSecondary,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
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
                                      Remix.inbox_archive_line,
                                      size: 36,
                                      color: _textSecondary.withOpacity(0.3),
                                    ),
                                    const SizedBox(height: 10),
                                    Text(
                                      controller.currentRecap.value == null ? AppHelper.translate('pull_data') : AppHelper.translate('data_not_found'),
                                      style: TextStyle(
                                        color: _textSecondary,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }

                        return SliverList(
                          delegate: SliverChildBuilderDelegate(
                            (context, index) {
                              final entry = controller.filteredStudentDetails[index];
                              return _buildMinimalistStudentRow(
                                entry.key,
                                entry.value,
                              );
                            },
                            childCount: controller.filteredStudentDetails.length,
                          ),
                        );
                      }),
                    ),
                    const SliverToBoxAdapter(child: SizedBox(height: 90)),
                  ],
                );
              }),
            ),
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // 2. MINIMALIST STUDENT ROW (DENGAN PEMBANDING GURU VS JURNAL & DETEKSI ANOMALI)
  // ===========================================================================
  Widget _buildMinimalistStudentRow(
    String studentId,
    AttendanceStudentDetail detail,
  ) {
    Color statusColor = _colorAbsent;
    if (detail.finalStatus == 'present') {
      statusColor = _colorPresent;
    } else if (detail.finalStatus == 'late') {
      statusColor = _colorLate;
    } else if (detail.finalStatus == 'early') {
      statusColor = Colors.blue;
    } else if (detail.finalStatus == 'permission') {
      statusColor = _colorPerm;
    } else if (detail.finalStatus == 'sick') {
      statusColor = _colorSick;
    } else if (detail.finalStatus == 'late_and_early') {
      statusColor = Colors.deepOrange;
    }

    final inTime = detail.checkIn.time != null ? DateFormat('HH:mm').format(detail.checkIn.time!.toDate()) : '--:--';
    final outTime = detail.checkOut.time != null ? DateFormat('HH:mm').format(detail.checkOut.time!.toDate()) : '--:--';
    final isFinalized = controller.currentRecap.value?.isFinalized == true;
    final sortedSlots = detail.slots.values.toList()..sort((a, b) => a.slotNumber.compareTo(b.slotNumber));

    final String statusLabel = detail.finalStatus == 'late_and_early' ? AppHelper.translate('late_and_early') : AppHelper.translate(detail.finalStatus);

    return Obx(() {
      final bool showSlots = _showInlineSlots.value;
      final int anomalyCount = controller.getStudentAnomalyCount(studentId);

      return InkWell(
        onTap: isFinalized ? null : () => _showEditStatusBottomSheet(studentId, detail),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: _borderColor)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: _scaffoldBg,
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(
                    color: anomalyCount > 0 ? _colorAbsent.withOpacity(0.5) : _borderColor,
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  detail.name.isNotEmpty ? detail.name[0].toUpperCase() : '?',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 12.5,
                    color: anomalyCount > 0 ? _colorAbsent : _textPrimary,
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
                        Expanded(
                          child: Text(
                            detail.name,
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                              color: _textPrimary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (anomalyCount > 0) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2.5,
                            ),
                            decoration: BoxDecoration(
                              color: _colorAbsent.withOpacity(0.10),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: _colorAbsent.withOpacity(0.35),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Remix.error_warning_fill,
                                  size: 10.5,
                                  color: _colorAbsent,
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  "$anomalyCount Beda",
                                  style: TextStyle(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w600,
                                    color: _colorAbsent,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: _scaffoldBg,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: _borderColor),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 6,
                                height: 6,
                                decoration: BoxDecoration(
                                  color: statusColor,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                statusLabel,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: _textPrimary,
                                ),
                              ),
                              if (detail.isManualOverride) ...[
                                const SizedBox(width: 4),
                                Icon(
                                  Remix.edit_2_fill,
                                  size: 8.5,
                                  color: _textSecondary,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        if (controller.isAllClassesMode.value && detail.className.isNotEmpty) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 5.5,
                              vertical: 1.5,
                            ),
                            margin: const EdgeInsets.only(right: 6),
                            decoration: BoxDecoration(
                              color: _primarySoft.withOpacity(0.08),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              detail.className,
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w600,
                                color: _primarySoft,
                              ),
                            ),
                          ),
                        ],
                        Text(
                          "$inTime → $outTime",
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: _textSecondary,
                          ),
                        ),
                        if (detail.notes != null && detail.notes!.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              "• ${detail.notes}",
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                color: _primarySoft,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),

                    Builder(
                      builder: (_) {
                        final double earnedPts = controller.studentDailyPointsMap[studentId] ?? 0.0;
                        final StudentPointDirection ptDir = controller.studentDailyPointDirectionsMap[studentId] ?? (detail.finalStatus == 'present' ? StudentPointDirection.positive : StudentPointDirection.negative);
                        final bool isNegativePt = ptDir == StudentPointDirection.negative;
                        final Color ptColor = isNegativePt ? _colorAbsent : _colorPresent;
                        final String ptPrefix = isNegativePt ? '-' : '+';
                        final IconData ptIcon = isNegativePt ? Remix.indeterminate_circle_line : Remix.medal_2_line;
                        final String ptReason = controller.studentDailyPointReasonsMap[studentId] ?? '';
                        if (earnedPts <= 0 && ptReason.isEmpty) {
                          return const SizedBox.shrink();
                        }
                        return Padding(
                          padding: const EdgeInsets.only(top: 5),
                          child: Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              if (earnedPts > 0)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 2.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: ptColor.withOpacity(0.12),
                                    borderRadius: BorderRadius.circular(5),
                                    border: Border.all(
                                      color: ptColor.withOpacity(0.35),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        ptIcon,
                                        size: 11,
                                        color: ptColor,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        "$ptPrefix${earnedPts.toStringAsFixed(1)} ${AppHelper.translate('points_short')}",
                                        style: TextStyle(
                                          fontSize: 9.5,
                                          fontWeight: FontWeight.w600,
                                          color: ptColor,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              if (ptReason.isNotEmpty)
                                Text(
                                  ptReason,
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w500,
                                    color: isNegativePt ? _colorAbsent.withOpacity(0.85) : _textSecondary,
                                  ),
                                ),
                            ],
                          ),
                        );
                      },
                    ),

                    if (showSlots && sortedSlots.isNotEmpty) ...[
                      const SizedBox(height: 7),
                      Wrap(
                        spacing: 5,
                        runSpacing: 5,
                        children: sortedSlots.map((slotDetail) {
                          Color dotColor = _textSecondary.withOpacity(0.3);
                          IconData dialogIcon = Remix.subtract_line;
                          bool isSet = true;

                          if (slotDetail.status == 'present') {
                            dotColor = _colorPresent;
                            dialogIcon = Remix.check_line;
                          } else if (slotDetail.status == 'absent') {
                            dotColor = _colorAbsent;
                            dialogIcon = Remix.close_line;
                          } else if (slotDetail.status == 'permission') {
                            dotColor = _colorPerm;
                            dialogIcon = Remix.mail_check_line;
                          } else if (slotDetail.status == 'sick') {
                            dotColor = _colorSick;
                            dialogIcon = Remix.heart_pulse_line;
                          } else {
                            isSet = false;
                          }

                          final classRecap = controller.isAllClassesMode.value ? controller.allClassRecapsMap[detail.classroomId] : controller.currentRecap.value;
                          final meta = classRecap?.slotMetadata[slotDetail.slotNumber.toString()] ?? controller.currentRecap.value?.slotMetadata[slotDetail.slotNumber.toString()];
                          final subjName = meta?.subjectName ?? '-';

                          final comp = controller.getSlotComparator(
                            studentId,
                            slotDetail.slotNumber,
                          );
                          final bool hasMismatch = comp?.hasAnyAnomaly == true;

                          // Label pembanding ringkas di dalam pil jam pelajaran
                          String compBadgeText = '';
                          Color compBadgeColor = _textSecondary;
                          if (comp != null) {
                            final String tShort = StudentSlotComparatorInfo.shortCode(comp.teacherStatus);
                            final String jShort = StudentSlotComparatorInfo.shortCode(comp.journalStatus);
                            if (comp.hasTeacherVsJournalMismatch) {
                              compBadgeText = "⚠️ G:$tShort≠J:$jShort";
                              compBadgeColor = _colorAbsent;
                            } else if (comp.hasGateVsJournalMismatch) {
                              compBadgeText = "⚠️ J:$jShort (No Tap)";
                              compBadgeColor = _colorAbsent;
                            } else if (comp.teacherStatus != 'none' && comp.journalStatus != 'none') {
                              compBadgeText = "G•J:$tShort";
                              compBadgeColor = _colorPresent;
                            } else if (comp.effectiveSource == 'journal' && comp.journalStatus != 'none') {
                              compBadgeText = "Jurnal:$jShort";
                              compBadgeColor = _primarySoft;
                            } else if (comp.effectiveSource == 'teacher' && comp.teacherStatus != 'none') {
                              compBadgeText = "Guru:$tShort";
                              compBadgeColor = _colorPresent;
                            }
                          }

                          return GestureDetector(
                            onTap: () => _showSlotDetailDialog(
                              studentId,
                              detail.name,
                              slotDetail,
                              meta,
                              dotColor,
                              dialogIcon,
                              comp,
                            ),
                            child: Opacity(
                              opacity: (isSet || hasMismatch) ? 1.0 : 0.45,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2.5,
                                ),
                                decoration: BoxDecoration(
                                  color: hasMismatch ? _colorAbsent.withOpacity(0.08) : _scaffoldBg,
                                  borderRadius: BorderRadius.circular(5),
                                  border: Border.all(
                                    color: hasMismatch ? _colorAbsent.withOpacity(0.45) : _borderColor,
                                  ),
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
                                      "J${slotDetail.slotNumber} • $subjName",
                                      style: TextStyle(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w500,
                                        color: _textPrimary,
                                      ),
                                    ),
                                    if (compBadgeText.isNotEmpty) ...[
                                      const SizedBox(width: 4),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 4,
                                          vertical: 1,
                                        ),
                                        decoration: BoxDecoration(
                                          color: compBadgeColor.withOpacity(0.12),
                                          borderRadius: BorderRadius.circular(3.5),
                                        ),
                                        child: Text(
                                          compBadgeText,
                                          style: TextStyle(
                                            fontSize: 8.5,
                                            fontWeight: FontWeight.w600,
                                            color: compBadgeColor,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    });
  }

  void _showSlotDetailDialog(
    String studentId,
    String studentName,
    SlotAttendanceDetail slotDetail,
    ClassSlotMetadata? meta,
    Color color,
    IconData icon,
    StudentSlotComparatorInfo? comp,
  ) {
    String statusText = AppHelper.translate('not_yet_attended');
    if (slotDetail.status == 'present') {
      statusText = AppHelper.translate('present');
    } else if (slotDetail.status == 'absent') {
      statusText = AppHelper.translate('absent_without_reason');
    } else if (slotDetail.status == 'permission') {
      statusText = AppHelper.translate('permission');
    } else if (slotDetail.status == 'sick') {
      statusText = AppHelper.translate('sick');
    }

    final String sourceText = slotDetail.isManualOverride ? "Override Manual Admin / Perizinan" : (comp?.effectiveSource == 'teacher' ? "Absensi Guru Mapel (Prioritas Utama)" : (comp?.effectiveSource == 'journal' ? "Jurnal Kelas (Karena Guru Belum Absen)" : "Belum Tercatat"));

    final tPresenceBadge = _teacherPresenceBadgeInfo(
      comp?.teacherPresenceStatus ?? 'not_recorded',
    );

    showDialog(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => AlertDialog(
        constraints: const BoxConstraints(maxWidth: 440, minWidth: 280),
        insetPadding: const EdgeInsets.symmetric(horizontal: 20),
        backgroundColor: _cardBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        contentPadding: const EdgeInsets.all(22),
        content: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: _scaffoldBg,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: _borderColor),
                    ),
                    child: Icon(icon, color: color, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "$studentName • $statusText",
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 14.5,
                            color: _textPrimary,
                          ),
                        ),
                        Text(
                          "Jam ${slotDetail.slotNumber} • ${meta?.timeRange ?? '-'}",
                          style: TextStyle(color: _textSecondary, fontSize: 11.5),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // KOTAK PEMBANDING: ABSENSI GURU MAPEL VS JURNAL KELAS SEKRETARIS
              if (comp != null) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: comp.hasAnyAnomaly ? _colorAbsent.withOpacity(0.06) : _scaffoldBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: comp.hasAnyAnomaly ? _colorAbsent.withOpacity(0.4) : _borderColor,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            comp.hasAnyAnomaly ? Remix.error_warning_fill : Remix.scales_3_line,
                            size: 14,
                            color: comp.hasAnyAnomaly ? _colorAbsent : _primarySoft,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              "Pembanding: Absensi Guru vs Jurnal Kelas",
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: comp.hasAnyAnomaly ? _colorAbsent : _textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.all(9),
                              decoration: BoxDecoration(
                                color: _cardBg,
                                borderRadius: BorderRadius.circular(9),
                                border: Border.all(color: _borderColor),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    "Absensi Guru Mapel",
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      color: _textSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Row(
                                    children: [
                                      Container(
                                        width: 6,
                                        height: 6,
                                        decoration: BoxDecoration(
                                          color: _colorForSlotStatus(comp.teacherStatus),
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                      const SizedBox(width: 5),
                                      Expanded(
                                        child: Text(
                                          _formatStudentSlotStatusLabel(comp.teacherStatus),
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w600,
                                            color: _textPrimary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (comp.teacherNote != null && comp.teacherNote!.isNotEmpty) ...[
                                    const SizedBox(height: 3),
                                    Text(
                                      comp.teacherNote!,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 9.5,
                                        color: _textSecondary,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.all(9),
                              decoration: BoxDecoration(
                                color: _cardBg,
                                borderRadius: BorderRadius.circular(9),
                                border: Border.all(color: _borderColor),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    "Jurnal Kelas (Sekretaris)",
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      color: _textSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Row(
                                    children: [
                                      Container(
                                        width: 6,
                                        height: 6,
                                        decoration: BoxDecoration(
                                          color: _colorForSlotStatus(comp.journalStatus),
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                      const SizedBox(width: 5),
                                      Expanded(
                                        child: Text(
                                          _formatStudentSlotStatusLabel(comp.journalStatus),
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w600,
                                            color: _textPrimary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (comp.journalOfficerName.isNotEmpty) ...[
                                    const SizedBox(height: 3),
                                    Text(
                                      "Oleh: ${comp.journalOfficerName}",
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 9.5,
                                        color: _textSecondary,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (comp.hasTeacherVsJournalMismatch) ...[
                        const SizedBox(height: 8),
                        Text(
                          "⚠️ Terdeteksi perbedaan status! Guru mencatat ${_formatStudentSlotStatusLabel(comp.teacherStatus)}, sedangkan Petugas Jurnal (${comp.journalOfficerName.isNotEmpty ? comp.journalOfficerName : 'Sekretaris'}) mencatat ${_formatStudentSlotStatusLabel(comp.journalStatus)}.",
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: _colorAbsent,
                          ),
                        ),
                      ] else if (comp.hasGateVsJournalMismatch) ...[
                        const SizedBox(height: 8),
                        Text(
                          "⚠️ Siswa belum tap masuk gerbang & tanpa izin resmi, namun tercatat Hadir di Jurnal Kelas oleh ${comp.journalOfficerName.isNotEmpty ? comp.journalOfficerName : 'Sekretaris'}.",
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: _colorAbsent,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 14),
              ],

              _buildDetailRow(
                Remix.database_2_line,
                "Sumber Status Rekap Aktif",
                sourceText,
              ),
              const SizedBox(height: 10),
              _buildDetailRow(
                Remix.book_open_line,
                AppHelper.translate('subject'),
                meta?.subjectName ?? '-',
              ),
              const SizedBox(height: 10),
              _buildDetailRow(
                Remix.user_location_line,
                AppHelper.translate('teacher_in_charge'),
                meta?.teacherName ?? '-',
              ),
              if (comp != null && comp.teacherPresenceStatus != 'not_recorded') ...[
                const SizedBox(height: 10),
                _buildDetailRow(
                  tPresenceBadge.icon,
                  "Kehadiran Guru (di Jurnal Kelas)",
                  "${tPresenceBadge.label}${comp.lessonTopic.isNotEmpty ? ' • ${comp.lessonTopic}' : ''}",
                ),
              ],
              if (slotDetail.isManualOverride) ...[
                const SizedBox(height: 10),
                _buildDetailRow(
                  Remix.user_settings_line,
                  AppHelper.translate("edited_by_label"),
                  slotDetail.editedByName ?? 'Admin',
                ),
              ],
              if (slotDetail.notes != null && slotDetail.notes!.isNotEmpty) ...[
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _scaffoldBg,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: _borderColor),
                  ),
                  child: Text(
                    slotDetail.notes!,
                    style: TextStyle(fontSize: 12, color: _textPrimary),
                  ),
                ),
              ],
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: DynamicButton(
                  onTap: () => Navigator.pop(ctx),
                  backgroundColor: _primarySoft,
                  borderRadius: BorderRadius.circular(10),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  builder: (_) => Text(
                    AppHelper.translate('close'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDetailRow(IconData icon, String title, String value) {
    return Row(
      children: [
        Icon(icon, size: 15, color: _textSecondary),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(fontSize: 10, color: _textSecondary),
              ),
              Text(
                value,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: _textPrimary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _showDeleteConfirmationDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _cardBg,
        constraints: const BoxConstraints(maxWidth: 440),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          AppHelper.translate('delete_recap_question'),
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15.5),
        ),
        content: Text(
          AppHelper.translate('delete_recap_desc'),
          style: TextStyle(fontSize: 13, color: _textSecondary),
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
              controller.deleteRecap();
            },
            backgroundColor: Colors.redAccent,
            borderRadius: BorderRadius.circular(10),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            builder: (_) => Text(
              AppHelper.translate('delete_recap'),
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// CUSTOM PAINTER 1: RECAP DONUT CHART
// =============================================================================
class _RecapDonutChartPainter extends CustomPainter {
  final int presentCount;
  final int lateEarlyCount;
  final int permSickCount;
  final int absentCount;
  final Color presentColor;
  final Color lateColor;
  final Color permColor;
  final Color absentColor;
  final bool isDark;

  _RecapDonutChartPainter({
    required this.presentCount,
    required this.lateEarlyCount,
    required this.permSickCount,
    required this.absentCount,
    required this.presentColor,
    required this.lateColor,
    required this.permColor,
    required this.absentColor,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const double strokeWidth = 7.5;
    final Rect rect = Offset(strokeWidth / 2, strokeWidth / 2) & Size(size.width - strokeWidth, size.height - strokeWidth);

    final int total = presentCount + lateEarlyCount + permSickCount + absentCount;
    final Paint bgPaint = Paint()
      ..color = (isDark ? Colors.white : Colors.black).withOpacity(0.07)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;

    canvas.drawArc(rect, 0, math.pi * 2, false, bgPaint);
    if (total <= 0) return;

    final segments = [
      (presentCount, presentColor),
      (lateEarlyCount, lateColor),
      (permSickCount, permColor),
      (absentCount, absentColor),
    ];

    double startAngle = -math.pi / 2;
    for (final seg in segments) {
      if (seg.$1 <= 0) continue;
      final double sweep = (seg.$1 / total) * math.pi * 2;
      canvas.drawArc(
        rect,
        startAngle,
        sweep,
        false,
        Paint()
          ..color = seg.$2
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..strokeCap = StrokeCap.butt,
      );
      startAngle += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _RecapDonutChartPainter oldDelegate) => true;
}

// =============================================================================
// CUSTOM PAINTER 2: PER-SLOT ATTENDANCE BAR CHART
// =============================================================================
class _RecapSlotBarChartPainter extends CustomPainter {
  final List<({String label, double presentRatio, double permRatio})> bars;
  final Color presentColor;
  final Color permColor;
  final Color textColor;
  final bool isDark;

  _RecapSlotBarChartPainter({
    required this.bars,
    required this.presentColor,
    required this.permColor,
    required this.textColor,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (bars.isEmpty) return;

    const double labelH = 14.0;
    final double maxBarH = size.height - labelH - 4;
    final int n = bars.length;
    final double slotW = size.width / n;
    final double barW = math.min(14.0, slotW * 0.48);

    for (int i = 0; i < n; i++) {
      final b = bars[i];
      final double cx = (i + 0.5) * slotW;
      final Rect trackRect = Rect.fromLTWH(
        cx - barW / 2,
        0,
        barW,
        maxBarH,
      );

      canvas.drawRRect(
        RRect.fromRectAndRadius(trackRect, const Radius.circular(4)),
        Paint()..color = (isDark ? Colors.white : Colors.black).withOpacity(0.06),
      );

      final double totalRatio = (b.presentRatio + b.permRatio).clamp(0.0, 1.0);
      if (totalRatio > 0) {
        final double totalH = maxBarH * totalRatio;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(cx - barW / 2, maxBarH - totalH, barW, totalH),
            const Radius.circular(4),
          ),
          Paint()..color = permColor.withOpacity(0.75),
        );
      }

      if (b.presentRatio > 0) {
        final double pH = maxBarH * b.presentRatio;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(cx - barW / 2, maxBarH - pH, barW, pH),
            const Radius.circular(4),
          ),
          Paint()..color = presentColor,
        );
      }

      final tp = TextPainter(
        text: TextSpan(
          text: b.label,
          style: TextStyle(
            fontSize: 9,
            fontWeight: FontWeight.w600,
            color: textColor,
          ),
        ),
        textDirection: ui.TextDirection.ltr,
      )..layout();

      tp.paint(canvas, Offset(cx - tp.width / 2, maxBarH + 3));
    }
  }

  @override
  bool shouldRepaint(covariant _RecapSlotBarChartPainter oldDelegate) => true;
}

// =============================================================================
// BOTTOM SHEET EDIT STATUS RECAP (100% VALUE NOTIFIER, TANPA SETSTATE)
// =============================================================================
class _EditStatusBottomSheet extends StatefulWidget {
  final String studentId;
  final AttendanceStudentDetail detail;
  final InstitutionAttendanceRecapController controller;

  const _EditStatusBottomSheet({
    required this.studentId,
    required this.detail,
    required this.controller,
  });

  @override
  State<_EditStatusBottomSheet> createState() => _EditStatusBottomSheetState();
}

class _EditStatusBottomSheetState extends State<_EditStatusBottomSheet> {
  final ValueNotifier<int> currentTabVN = ValueNotifier<int>(0);
  final ValueNotifier<bool> isFetchingRawVN = ValueNotifier<bool>(false);
  final ValueNotifier<int> formRevisionVN = ValueNotifier<int>(0);

  late String localGlobalStatus;
  late TextEditingController globalNoteController;
  late bool localIsGlobalOverride;

  List<SlotAttendanceDetail> sortedSlots = [];
  Map<int, String> slotStatusUpdates = {};
  Map<int, TextEditingController> slotNoteControllers = {};
  Map<int, bool> localSlotOverrides = {};

  final Color _primarySoft = const Color(0xFF4F46E5);
  final Color _colorPresent = const Color(0xFF10B981);
  final Color _colorAbsent = const Color(0xFFF43F5E);
  final Color _colorPerm = const Color(0xFF3B82F6);
  final Color _colorSick = const Color(0xFFF59E0B);
  final Color _colorLate = const Color(0xFFF97316);

  @override
  void initState() {
    super.initState();
    localGlobalStatus = widget.detail.finalStatus;
    localIsGlobalOverride = widget.detail.isManualOverride;
    globalNoteController = TextEditingController(text: widget.detail.notes ?? '');

    sortedSlots = widget.detail.slots.values.toList()..sort((a, b) => a.slotNumber.compareTo(b.slotNumber));

    for (var slot in sortedSlots) {
      slotStatusUpdates[slot.slotNumber] = slot.status;
      localSlotOverrides[slot.slotNumber] = slot.isManualOverride;
      slotNoteControllers[slot.slotNumber] = TextEditingController(text: slot.notes ?? '');
    }
  }

  @override
  void dispose() {
    currentTabVN.dispose();
    isFetchingRawVN.dispose();
    formRevisionVN.dispose();
    globalNoteController.dispose();
    for (var ctrl in slotNoteControllers.values) {
      ctrl.dispose();
    }
    super.dispose();
  }

  void _notifyFormChanged() {
    formRevisionVN.value++;
  }

  Future<void> _handleResetGlobal() async {
    isFetchingRawVN.value = true;
    final rawData = await widget.controller.fetchRawStudentStatus(widget.studentId, isGlobal: true);
    if (!mounted) return;
    localGlobalStatus = rawData['status'];
    globalNoteController.text = rawData['note'] ?? '';
    localIsGlobalOverride = false;
    isFetchingRawVN.value = false;
    _notifyFormChanged();
  }

  Future<void> _handleResetSlot(int slotNumber) async {
    isFetchingRawVN.value = true;
    final rawData = await widget.controller.fetchRawStudentStatus(widget.studentId, slotNumber: slotNumber);
    if (!mounted) return;
    slotStatusUpdates[slotNumber] = rawData['status'];
    slotNoteControllers[slotNumber]!.text = rawData['note'] ?? '';
    localSlotOverrides[slotNumber] = false;
    isFetchingRawVN.value = false;
    _notifyFormChanged();
  }

  void _onApply() {
    final Map<int, String> changedSlotStatus = {};
    final Map<int, String> changedSlotNotes = {};
    final Map<int, bool> changedSlotOverrides = {};

    for (var slot in sortedSlots) {
      final currentStatus = slotStatusUpdates[slot.slotNumber];
      final currentNote = slotNoteControllers[slot.slotNumber]!.text.trim();
      final originalNote = slot.notes ?? '';

      bool slotChanged = false;
      if (currentStatus != slot.status) {
        changedSlotStatus[slot.slotNumber] = currentStatus!;
        slotChanged = true;
      }
      if (currentNote != originalNote) {
        changedSlotNotes[slot.slotNumber] = currentNote;
        slotChanged = true;
      }
      if (slotChanged || localSlotOverrides[slot.slotNumber] != slot.isManualOverride) {
        changedSlotOverrides[slot.slotNumber] = localSlotOverrides[slot.slotNumber]!;
      }
    }

    final bool isGlobalChanged = (localGlobalStatus != widget.detail.finalStatus) || (globalNoteController.text.trim() != (widget.detail.notes ?? '')) || (localIsGlobalOverride != widget.detail.isManualOverride);

    widget.controller.updateStudentStatus(
      widget.studentId,
      localGlobalStatus,
      globalNoteController.text,
      isGlobalChanged: isGlobalChanged,
      isGlobalManualOverride: localIsGlobalOverride,
      slotStatusUpdates: changedSlotStatus.isEmpty ? null : changedSlotStatus,
      slotNoteUpdates: changedSlotNotes.isEmpty ? null : changedSlotNotes,
      slotManualOverrides: changedSlotOverrides.isEmpty ? null : changedSlotOverrides,
    );

    Navigator.pop(context);
  }

  String _formatSlotStatusShort(String status) {
    switch (status.trim().toLowerCase()) {
      case 'present':
        return 'Hadir';
      case 'sick':
        return 'Sakit';
      case 'permission':
        return 'Izin';
      case 'absent':
      case 'alpha':
        return 'Alpa';
      default:
        return 'Kosong';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cardBg = theme.cardColor;
    final scaffoldBg = theme.brightness == Brightness.dark ? theme.scaffoldBackgroundColor : const Color(0xFFF8FAFC);
    final borderColor = theme.dividerColor.withOpacity(0.08);
    final textPrimary = theme.colorScheme.onSurface;
    final textSecondary = theme.colorScheme.onSurface.withOpacity(0.5);

    final statusOptions = [
      {'label': 'Hadir', 'value': 'present', 'color': _colorPresent},
      {'label': 'Telat', 'value': 'late', 'color': _colorLate},
      {'label': 'Pulang Cepat', 'value': 'early', 'color': Colors.blue},
      {'label': 'Telat & Cepat', 'value': 'late_and_early', 'color': Colors.deepOrange},
      {'label': 'Izin', 'value': 'permission', 'color': _colorPerm},
      {'label': 'Sakit', 'value': 'sick', 'color': _colorSick},
      {'label': 'Alpa', 'value': 'absent', 'color': _colorAbsent},
    ];

    final double maxSheetHeight = MediaQuery.of(context).size.height * 0.82;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxSheetHeight),
      child: Stack(
        children: [
          Container(
            padding: EdgeInsets.fromLTRB(
              20,
              12,
              20,
              MediaQuery.of(context).viewInsets.bottom + 18,
            ),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: theme.dividerColor.withOpacity(0.22),
                      borderRadius: BorderRadius.circular(4),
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
                            widget.detail.name,
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 15,
                              color: textPrimary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            "Kelas ${widget.detail.className} • Ubah Status & Catatan",
                            style: TextStyle(fontSize: 11, color: textSecondary),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    InkWell(
                      onTap: () => Navigator.pop(context),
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
                          size: 17,
                          color: textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ValueListenableBuilder<int>(
                  valueListenable: currentTabVN,
                  builder: (_, currentTab, __) {
                    return Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: scaffoldBg,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: borderColor),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: _buildTabPill(
                              "Status Harian",
                              currentTab == 0,
                              () => currentTabVN.value = 0,
                              cardBg,
                              textPrimary,
                              textSecondary,
                            ),
                          ),
                          Expanded(
                            child: _buildTabPill(
                              "Status & Catatan Per Jam (${sortedSlots.length})",
                              currentTab == 1,
                              () => currentTabVN.value = 1,
                              cardBg,
                              textPrimary,
                              textSecondary,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
                const SizedBox(height: 18),
                Flexible(
                  child: ValueListenableBuilder<int>(
                    valueListenable: currentTabVN,
                    builder: (_, currentTab, __) {
                      return ValueListenableBuilder<int>(
                        valueListenable: formRevisionVN,
                        builder: (_, __, ___) {
                          return SingleChildScrollView(
                            physics: const BouncingScrollPhysics(),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (currentTab == 0) ...[
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    children: statusOptions.map<Widget>((item) {
                                      final isSelected = localGlobalStatus == item['value'];
                                      final activeColor = item['color'] as Color;
                                      return GestureDetector(
                                        onTap: () {
                                          localGlobalStatus = item['value'] as String;
                                          localIsGlobalOverride = true;
                                          _notifyFormChanged();
                                        },
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 8,
                                          ),
                                          decoration: BoxDecoration(
                                            color: isSelected ? activeColor.withOpacity(0.10) : scaffoldBg,
                                            borderRadius: BorderRadius.circular(9),
                                            border: Border.all(
                                              color: isSelected ? activeColor.withOpacity(0.5) : borderColor,
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Container(
                                                width: 6,
                                                height: 6,
                                                decoration: BoxDecoration(
                                                  color: activeColor,
                                                  shape: BoxShape.circle,
                                                ),
                                              ),
                                              const SizedBox(width: 6),
                                              Text(
                                                item['label'] as String,
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                                                  color: isSelected ? activeColor : textPrimary,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      );
                                    }).toList(),
                                  ),
                                  const SizedBox(height: 16),
                                  TextField(
                                    controller: globalNoteController,
                                    maxLines: 2,
                                    onChanged: (_) {
                                      if (!localIsGlobalOverride) {
                                        localIsGlobalOverride = true;
                                        _notifyFormChanged();
                                      }
                                    },
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w500,
                                    ),
                                    decoration: InputDecoration(
                                      hintText: AppHelper.translate('enter_reason_for_leave'),
                                      hintStyle: TextStyle(
                                        fontSize: 11.5,
                                        color: textSecondary.withOpacity(0.6),
                                      ),
                                      filled: true,
                                      fillColor: scaffoldBg,
                                      contentPadding: const EdgeInsets.all(12),
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(10),
                                        borderSide: BorderSide(color: borderColor),
                                      ),
                                      enabledBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(10),
                                        borderSide: BorderSide(color: borderColor),
                                      ),
                                    ),
                                  ),
                                  if (localIsGlobalOverride) ...[
                                    const SizedBox(height: 12),
                                    InkWell(
                                      onTap: _handleResetGlobal,
                                      child: Text(
                                        "Reset ke status mesin/perizinan asli",
                                        style: TextStyle(
                                          color: _colorAbsent,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ] else ...[
                                  sortedSlots.isEmpty
                                      ? Padding(
                                          padding: const EdgeInsets.symmetric(vertical: 20),
                                          child: Center(
                                            child: Text(
                                              AppHelper.translate("no_subject_slot_today"),
                                              style: TextStyle(
                                                color: textSecondary,
                                                fontSize: 12,
                                              ),
                                            ),
                                          ),
                                        )
                                      : Column(
                                          children: sortedSlots.map<Widget>((slot) {
                                            final classRecap = widget.controller.isAllClassesMode.value ? widget.controller.allClassRecapsMap[widget.detail.classroomId] : widget.controller.currentRecap.value;
                                            final meta = classRecap?.slotMetadata[slot.slotNumber.toString()] ?? widget.controller.currentRecap.value?.slotMetadata[slot.slotNumber.toString()];
                                            final subjName = meta?.subjectName ?? '-';
                                            final currentSlotStatus = slotStatusUpdates[slot.slotNumber];
                                            final isSlotOverridden = localSlotOverrides[slot.slotNumber] ?? false;
                                            final comp = widget.controller.getSlotComparator(
                                              widget.studentId,
                                              slot.slotNumber,
                                            );

                                            return Container(
                                              margin: const EdgeInsets.only(bottom: 10),
                                              padding: const EdgeInsets.all(11),
                                              decoration: BoxDecoration(
                                                color: scaffoldBg,
                                                borderRadius: BorderRadius.circular(11),
                                                border: Border.all(
                                                  color: comp?.hasAnyAnomaly == true ? _colorAbsent.withOpacity(0.45) : borderColor,
                                                ),
                                              ),
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Row(
                                                    children: [
                                                      Expanded(
                                                        child: Text(
                                                          "Jam ${slot.slotNumber} • $subjName",
                                                          style: TextStyle(
                                                            fontWeight: FontWeight.w600,
                                                            fontSize: 12,
                                                            color: textPrimary,
                                                          ),
                                                        ),
                                                      ),
                                                      if (isSlotOverridden)
                                                        InkWell(
                                                          onTap: () => _handleResetSlot(slot.slotNumber),
                                                          child: Text(
                                                            "Reset",
                                                            style: TextStyle(
                                                              color: _colorAbsent,
                                                              fontSize: 10.5,
                                                              fontWeight: FontWeight.w600,
                                                            ),
                                                          ),
                                                        ),
                                                    ],
                                                  ),
                                                  if (comp != null && (comp.teacherStatus != 'none' || comp.journalStatus != 'none')) ...[
                                                    const SizedBox(height: 5),
                                                    Wrap(
                                                      spacing: 6,
                                                      runSpacing: 4,
                                                      crossAxisAlignment: WrapCrossAlignment.center,
                                                      children: [
                                                        Text(
                                                          "Guru: ${_formatSlotStatusShort(comp.teacherStatus)}  •  Jurnal Kelas: ${_formatSlotStatusShort(comp.journalStatus)}",
                                                          style: TextStyle(
                                                            fontSize: 10,
                                                            fontWeight: FontWeight.w500,
                                                            color: textSecondary,
                                                          ),
                                                        ),
                                                        if (comp.hasAnyAnomaly)
                                                          Container(
                                                            padding: const EdgeInsets.symmetric(
                                                              horizontal: 5,
                                                              vertical: 1.5,
                                                            ),
                                                            decoration: BoxDecoration(
                                                              color: _colorAbsent.withOpacity(0.12),
                                                              borderRadius: BorderRadius.circular(4),
                                                            ),
                                                            child: Text(
                                                              "⚠️ Beda Status",
                                                              style: TextStyle(
                                                                fontSize: 9,
                                                                fontWeight: FontWeight.w600,
                                                                color: _colorAbsent,
                                                              ),
                                                            ),
                                                          ),
                                                      ],
                                                    ),
                                                  ],
                                                  const SizedBox(height: 8),
                                                  Wrap(
                                                    spacing: 6,
                                                    runSpacing: 6,
                                                    children:
                                                        [
                                                          {'label': 'Hadir', 'value': 'present', 'color': _colorPresent},
                                                          {'label': 'Izin', 'value': 'permission', 'color': _colorPerm},
                                                          {'label': 'Sakit', 'value': 'sick', 'color': _colorSick},
                                                          {'label': 'Alpa', 'value': 'absent', 'color': _colorAbsent},
                                                          {'label': 'Kosong', 'value': 'none', 'color': Colors.grey},
                                                        ].map<Widget>((item) {
                                                          final isSelected = currentSlotStatus == item['value'];
                                                          final activeColor = item['color'] as Color;
                                                          return GestureDetector(
                                                            onTap: () {
                                                              slotStatusUpdates[slot.slotNumber] = item['value'] as String;
                                                              localSlotOverrides[slot.slotNumber] = true;
                                                              _notifyFormChanged();
                                                            },
                                                            child: Container(
                                                              padding: const EdgeInsets.symmetric(
                                                                horizontal: 9,
                                                                vertical: 5,
                                                              ),
                                                              decoration: BoxDecoration(
                                                                color: isSelected ? activeColor.withOpacity(0.12) : cardBg,
                                                                borderRadius: BorderRadius.circular(7),
                                                                border: Border.all(
                                                                  color: isSelected ? activeColor.withOpacity(0.5) : borderColor,
                                                                ),
                                                              ),
                                                              child: Text(
                                                                item['label'] as String,
                                                                style: TextStyle(
                                                                  fontSize: 10.5,
                                                                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                                                                  color: isSelected ? activeColor : textSecondary,
                                                                ),
                                                              ),
                                                            ),
                                                          );
                                                        }).toList(),
                                                  ),
                                                  const SizedBox(height: 9),
                                                  SizedBox(
                                                    height: 36,
                                                    child: TextField(
                                                      controller: slotNoteControllers[slot.slotNumber],
                                                      onChanged: (_) {
                                                        if (localSlotOverrides[slot.slotNumber] != true) {
                                                          localSlotOverrides[slot.slotNumber] = true;
                                                          _notifyFormChanged();
                                                        }
                                                      },
                                                      style: TextStyle(
                                                        fontSize: 11.5,
                                                        fontWeight: FontWeight.w500,
                                                        color: textPrimary,
                                                      ),
                                                      decoration: InputDecoration(
                                                        hintText: "Catatan Jam ${slot.slotNumber} (opsional)...",
                                                        hintStyle: TextStyle(
                                                          fontSize: 11,
                                                          color: textSecondary.withOpacity(0.65),
                                                        ),
                                                        prefixIcon: Icon(
                                                          Remix.sticky_note_line,
                                                          size: 14,
                                                          color: textSecondary,
                                                        ),
                                                        filled: true,
                                                        fillColor: cardBg,
                                                        contentPadding: const EdgeInsets.symmetric(
                                                          horizontal: 10,
                                                          vertical: 0,
                                                        ),
                                                        border: OutlineInputBorder(
                                                          borderRadius: BorderRadius.circular(8),
                                                          borderSide: BorderSide(color: borderColor),
                                                        ),
                                                        enabledBorder: OutlineInputBorder(
                                                          borderRadius: BorderRadius.circular(8),
                                                          borderSide: BorderSide(color: borderColor),
                                                        ),
                                                      ),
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
                        },
                      );
                    },
                  ),
                ),
                const SizedBox(height: 14),
                ValueListenableBuilder<bool>(
                  valueListenable: isFetchingRawVN,
                  builder: (_, isFetchingRaw, __) {
                    return Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: InkWell(
                            onTap: () => Navigator.pop(context),
                            borderRadius: BorderRadius.circular(11),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 11),
                              decoration: BoxDecoration(
                                color: scaffoldBg,
                                borderRadius: BorderRadius.circular(11),
                                border: Border.all(color: borderColor),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                AppHelper.translate('cancel'),
                                style: TextStyle(
                                  color: textPrimary,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12.5,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 3,
                          child: DynamicButton(
                            onTap: isFetchingRaw ? null : _onApply,
                            backgroundColor: _primarySoft,
                            borderRadius: BorderRadius.circular(11),
                            padding: const EdgeInsets.symmetric(vertical: 11),
                            builder: (_) => Text(
                              AppHelper.translate('apply'),
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                                fontSize: 12.5,
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
          ValueListenableBuilder<bool>(
            valueListenable: isFetchingRawVN,
            builder: (_, isFetchingRaw, __) {
              if (!isFetchingRaw) return const SizedBox.shrink();
              return Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.15),
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                  ),
                  child: const Center(child: LoadingAnimationWidget()),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildTabPill(
    String label,
    bool active,
    VoidCallback onTap,
    Color cardBg,
    Color textPrimary,
    Color textSecondary,
  ) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6.5),
        decoration: BoxDecoration(
          color: active ? cardBg : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 11,
            fontWeight: active ? FontWeight.w600 : FontWeight.w500,
            color: active ? textPrimary : textSecondary,
          ),
        ),
      ),
    );
  }
}

class _StickyFilterDelegate extends SliverPersistentHeaderDelegate {
  final Widget child;
  final double height;

  _StickyFilterDelegate({required this.child, required this.height});

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Container(
      height: height,
      color: Theme.of(context).cardColor,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      alignment: Alignment.center,
      child: child,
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
