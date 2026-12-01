import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/themes/app_theme.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/features/backend/subject_attendance/views/subject_attendance_detail_screen.dart';
import 'package:skulhub/models/attendance/subject_attendance_model.dart';
import 'package:skulhub/models/classroom/classroom_journal_model.dart';
import 'package:skulhub/models/schedule/academic_schedule_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/app_service.dart';
import 'package:skulhub/utils/services/firebase_service.dart';
import 'package:skulhub/utils/services/user_service.dart';

// --- MODEL HELPER ---
class TodayRoutineEntry {
  final TimeRange? timeRange;
  final ScheduleSlotData? slotData;
  final BreakConfig? breakConfig;
  final bool isFreePeriod;
  final int? slotNumber;

  TodayRoutineEntry({
    this.timeRange,
    this.slotData,
    this.breakConfig,
    this.isFreePeriod = false,
    this.slotNumber,
  });

  bool get isBreak => breakConfig != null;
  bool get isClass => slotData != null && !isFreePeriod;
}

class StudentSlotAbsenceItem {
  final UserModel student;
  final String status; // 'absent', 'sick', 'permission', 'present', 'unknown'
  final String note;
  final List<int> affectedSlots;
  final String sourceLabel;

  StudentSlotAbsenceItem({
    required this.student,
    required this.status,
    required this.note,
    this.affectedSlots = const [],
    this.sourceLabel = '',
  });
}

class ClassTodaySlots extends StatefulWidget {
  final String classroomId;
  final UserModel user;
  const ClassTodaySlots({
    super.key,
    required this.classroomId,
    required this.user,
  });

  @override
  State<ClassTodaySlots> createState() => _ClassTodaySlotsState();
}

class _ClassTodaySlotsState extends State<ClassTodaySlots> {
  Timer? _timer;
  late String _tag;
  late ClassTodaySlotsController controller;

  final Color liveColor = const Color(0xFF3B82F6);
  final Color urgentColor = const Color(0xFFE56A63);
  final Color emeraldColor = const Color(0xFF10B981);
  final Color amberColor = const Color(0xFFF59E0B);
  final Color indigoColor = const Color(0xFF6366F1);

  String _buildTag(String classroomId, String? userId) => '${classroomId}_${userId ?? "anon"}';

  @override
  void initState() {
    super.initState();
    _tag = _buildTag(widget.classroomId, widget.user.id);
    controller = Get.put(
      ClassTodaySlotsController(
        classroomId: widget.classroomId,
        user: widget.user,
      ),
      tag: _tag,
    );
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted && controller.isSelectedDateToday) {
        controller.refreshNowMinutes();
      }
    });
  }

  @override
  void didUpdateWidget(covariant ClassTodaySlots oldWidget) {
    super.didUpdateWidget(oldWidget);
    final newTag = _buildTag(widget.classroomId, widget.user.id);
    if (newTag != _tag) {
      final oldTag = _tag;
      _tag = newTag;
      controller = Get.put(
        ClassTodaySlotsController(
          classroomId: widget.classroomId,
          user: widget.user,
        ),
        tag: _tag,
      );
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (Get.isRegistered<ClassTodaySlotsController>(tag: oldTag)) {
          Get.delete<ClassTodaySlotsController>(tag: oldTag);
        }
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    final tagToDelete = _tag;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (Get.isRegistered<ClassTodaySlotsController>(tag: tagToDelete)) {
        Get.delete<ClassTodaySlotsController>(tag: tagToDelete);
      }
    });
    super.dispose();
  }

  bool get _isStudentOrParentView => widget.user.role == 'student' || widget.user.role == 'parent';

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final bool isLoading = controller.isSlotsLoading.value;
      final List<TodayRoutineEntry> entries = controller.todayEntries.toList();
      final DateTime selDate = controller.selectedDate.value;
      final int nowMins = controller.nowMinutes.value;
      final bool isToday = controller.isSelectedDateToday;
      final List<StudentSlotAbsenceItem> nonPresentList = controller.dailyNonPresentStudents.toList();
      final int totalStudentsCount = controller.classStudents.length;

      final bool isDark = AppTheme.isDark(context);
      final Color cardBg = AppTheme.cardBg(context);
      final Color borderColor = AppTheme.borderColor(context);

      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: borderColor,
            width: 0.9,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(isDark ? 0.14 : 0.03),
              blurRadius: 12,
              spreadRadius: -4,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. SECTION HEADER + SUMMARY PILLS
            _buildSectionHeader(context, entries, isToday),
            const SizedBox(height: 12),

            // 2. COMPACT DATE NAVIGATOR WITH "HARI INI" JUMP
            _buildDateNavigator(context, selDate, isToday),
            const SizedBox(height: 12),

            // 3. DAILY ABSENCE & PERMISSION MONITOR BANNER (For Teachers / Admin / Principal)
            if (!_isStudentOrParentView && !isLoading)
              _buildDailyAbsenceMonitorBanner(
                context,
                nonPresentList,
                totalStudentsCount,
              ),

            // 4. CONTENT TIMELINE
            if (isLoading)
              _buildLoadingState(context)
            else if (entries.isEmpty)
              _buildEmptyState(context)
            else
              _buildModernTimeline(
                context,
                entries: entries,
                selectedDate: selDate,
                isToday: isToday,
                nowMinutes: nowMins,
              ),
          ],
        ),
      );
    });
  }

  Widget _buildSectionHeader(
    BuildContext context,
    List<TodayRoutineEntry> entries,
    bool isToday,
  ) {
    final theme = Theme.of(context);
    final classEntries = entries.where((e) => e.isClass).toList();
    final attendedCount = classEntries.where((e) {
      if (_isStudentOrParentView) {
        return e.slotData?.studentStatus != null;
      }
      return e.slotData?.status == AppHelper.translate("already_set");
    }).length;

    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(
            color: liveColor.withOpacity(0.1),
            borderRadius: BorderRadius.circular(9),
          ),
          child: Icon(Remix.calendar_todo_line, size: 15, color: liveColor),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppHelper.translate('class_schedule').toTitleCase(),
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: theme.colorScheme.onSurface,
                ),
              ),
              Text(
                classEntries.isEmpty ? 'Jadwal pelajaran harian kelas' : '${classEntries.length} sesi pelajaran • $attendedCount sesi tercatat absensi (Ketuk slot untuk detail)',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w400,
                  color: theme.hintColor,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        if (!isToday)
          InkWell(
            onTap: () => controller.changeDate(DateTime.now()),
            borderRadius: BorderRadius.circular(8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              decoration: BoxDecoration(
                color: liveColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Remix.calendar_check_line, size: 12, color: liveColor),
                  const SizedBox(width: 4),
                  Text(
                    AppHelper.translate('today'),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: liveColor,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildDateNavigator(
    BuildContext context,
    DateTime selectedDate,
    bool isToday,
  ) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: liveColor.withOpacity(theme.brightness == Brightness.dark ? 0.25 : 0.16), width: 0.8),
        gradient: LinearGradient(
          colors: [liveColor.withOpacity(theme.brightness == Brightness.dark ? 0.09 : 0.04), Colors.transparent],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            onPressed: controller.previousDay,
            icon: Icon(EvaIcons.chevronLeft, color: theme.hintColor, size: 20),
            splashRadius: 18,
            visualDensity: VisualDensity.compact,
          ),
          Expanded(
            child: InkWell(
              onTap: () => _showDatePicker(context),
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (isToday) ...[
                          Container(
                            width: 6,
                            height: 6,
                            margin: const EdgeInsets.only(right: 6),
                            decoration: BoxDecoration(
                              color: liveColor,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ],
                        Flexible(
                          child: Text(
                            isToday ? AppHelper.translate('today') : DateFormat('EEEE', 'en_US').format(selectedDate),
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 12.5,
                              color: theme.colorScheme.onSurface,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 1),
                    Text(
                      DateFormat('d MMMM yyyy').format(selectedDate),
                      style: TextStyle(
                        fontSize: 11,
                        color: theme.hintColor,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          IconButton(
            onPressed: controller.nextDay,
            icon: Icon(EvaIcons.chevronRight, color: theme.hintColor, size: 20),
            splashRadius: 18,
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // DAILY ABSENCE & PERMISSION BANNER FOR TEACHERS / ADMIN / PRINCIPAL
  // ===========================================================================
  Widget _buildDailyAbsenceMonitorBanner(
    BuildContext context,
    List<StudentSlotAbsenceItem> nonPresentList,
    int totalStudentsCount,
  ) {
    final theme = Theme.of(context);

    final int sickCount = nonPresentList.where((e) => e.status == 'sick').length;
    final int permCount = nonPresentList.where((e) => e.status == 'permission').length;
    final int absentCount = nonPresentList.where((e) => e.status == 'absent').length;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _showDailyAbsenceSummarySheet(context),
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: BoxDecoration(
              color: nonPresentList.isNotEmpty ? amberColor.withOpacity(0.06) : emeraldColor.withOpacity(0.06),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: nonPresentList.isNotEmpty ? amberColor.withOpacity(0.25) : emeraldColor.withOpacity(0.22),
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: nonPresentList.isNotEmpty ? amberColor.withOpacity(0.14) : emeraldColor.withOpacity(0.14),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Icon(
                    nonPresentList.isNotEmpty ? Remix.user_search_line : Remix.shield_check_line,
                    size: 16,
                    color: nonPresentList.isNotEmpty ? const Color(0xFFD97706) : emeraldColor,
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        nonPresentList.isNotEmpty ? '${nonPresentList.length} Siswa Tidak Hadir / Izin pada Tanggal Ini' : 'Semua Siswa Hadir / Belum Ada Catatan Absen Tanggal Ini',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: theme.colorScheme.onSurface,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        nonPresentList.isNotEmpty
                            ? nonPresentList.take(3).map((e) => '${e.student.name ?? "Siswa"} (${_statusShortLabel(e.status)})').join(', ') + (nonPresentList.length > 3 ? ' +${nonPresentList.length - 3} lainnya' : '')
                            : 'Ketuk untuk memeriksa daftar kehadiran seluruh siswa kelas ($totalStudentsCount siswa)',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w400,
                          color: theme.hintColor,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (nonPresentList.isNotEmpty) ...[
                  if (absentCount > 0) _buildMiniCountBadge('A: $absentCount', urgentColor),
                  if (sickCount > 0) ...[
                    const SizedBox(width: 4),
                    _buildMiniCountBadge('S: $sickCount', amberColor),
                  ],
                  if (permCount > 0) ...[
                    const SizedBox(width: 4),
                    _buildMiniCountBadge('I: $permCount', liveColor),
                  ],
                  const SizedBox(width: 6),
                ],
                Icon(Remix.arrow_right_s_line, size: 16, color: theme.hintColor),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMiniCountBadge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 9.5,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }

  String _statusShortLabel(String status) {
    switch (status.toLowerCase()) {
      case 'present':
        return 'Hadir';
      case 'sick':
        return 'Sakit';
      case 'permission':
        return 'Izin';
      case 'absent':
      case 'alpha':
        return 'Alpha';
      default:
        return 'Belum Dicek';
    }
  }

  Color _statusColor(String status) {
    switch (status.toLowerCase()) {
      case 'present':
        return emeraldColor;
      case 'sick':
        return amberColor;
      case 'permission':
        return liveColor;
      case 'absent':
      case 'alpha':
        return urgentColor;
      default:
        return Colors.grey;
    }
  }

  Future<void> _showDatePicker(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: controller.selectedDate.value,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: Theme.of(context).colorScheme.copyWith(
              primary: liveColor,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null && picked != controller.selectedDate.value) {
      controller.changeDate(picked);
    }
  }

  // ===========================================================================
  // SLOT TAP HANDLER (Supports Both Student/Parent AND Teacher/Admin/Principal)
  // ===========================================================================
  void _handleSlotCardTap(BuildContext context, ScheduleSlotData slot) {
    if (_isStudentOrParentView) {
      _showStudentAttendanceDialog(context, slot);
    } else {
      _showTeacherSlotAttendanceSheet(context, slot);
    }
  }

  // --- SHEET 1: TEACHER / ADMIN / PRINCIPAL SLOT ATTENDANCE INSPECTOR ---
  void _showTeacherSlotAttendanceSheet(
    BuildContext context,
    ScheduleSlotData slot,
  ) {
    final theme = Theme.of(context);
    final RxString filterStatus = 'attention'.obs; // 'attention' | 'all' | 'present'
    final RxString searchQuery = ''.obs;

    final bool hasSlotAttendance = slot.attendanceModel != null;
    final bool hasJournalAttendance = slot.journalModel != null;
    final List<StudentSlotAbsenceItem> slotStudents = controller.getStudentsForSlot(slot);
    final int nonPresentCount = slotStudents.where((s) => s.status == 'absent' || s.status == 'sick' || s.status == 'permission').length;

    if (nonPresentCount == 0) {
      filterStatus.value = 'all';
    }

    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return DraggableScrollableSheet(
          initialChildSize: 0.75,
          minChildSize: 0.45,
          maxChildSize: 0.92,
          expand: false,
          builder: (_, scrollController) {
            return Container(
              decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                border: Border.all(color: AppTheme.borderColor(context), width: 0.8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 10),
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: theme.dividerColor.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  // Header
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: liveColor.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            Remix.calendar_check_line,
                            color: liveColor,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: liveColor.withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      'Slot #${slot.slotNumber} • ${slot.timeRange.startTime.format(context)} - ${slot.timeRange.endTime.format(context)}',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w600,
                                        color: liveColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                slot.subject,
                                style: TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w600,
                                  color: theme.colorScheme.onSurface,
                                ),
                              ),
                              Text(
                                'Pengajar: ${slot.teacher} • ${DateFormat('d MMM yyyy').format(controller.selectedDate.value)}',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: theme.hintColor,
                                  fontWeight: FontWeight.w400,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (hasSlotAttendance)
                          InkWell(
                            onTap: () {
                              Navigator.pop(sheetCtx);
                              AppRoutes.pushGlobalScreen(
                                child: SubjectAttendanceDetailScreen(
                                  attendanceRecord: slot.attendanceModel!,
                                ),
                              );
                            },
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: liveColor.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Remix.external_link_line,
                                    size: 13,
                                    color: liveColor,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    'Layar Penuh',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: liveColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),

                  // Status Banner if not yet attended by subject teacher
                  if (!hasSlotAttendance)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: (hasJournalAttendance ? liveColor : amberColor).withOpacity(0.08),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: (hasJournalAttendance ? liveColor : amberColor).withOpacity(0.25),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Remix.information_line,
                              size: 15,
                              color: hasJournalAttendance ? liveColor : amberColor,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                hasJournalAttendance
                                    ? 'Guru mapel belum menginput absensi. Menampilkan data dari Jurnal Kelas (${slot.journalModel!.lastEditedByName.isNotEmpty ? slot.journalModel!.lastEditedByName : slot.journalModel!.createdByName}).'
                                    : 'Guru mapel belum menginput absensi pada slot ini. Menampilkan status kehadiran harian / izin siswa.',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: theme.colorScheme.onSurface.withOpacity(0.85),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                  // Filter Pills & Search
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Obx(() {
                      final int pCount = slotStudents.where((e) => e.status == 'present').length;
                      return SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _buildSheetFilterChip(
                              theme,
                              label: 'Alpha / Izin / Sakit ($nonPresentCount)',
                              isSelected: filterStatus.value == 'attention',
                              activeColor: urgentColor,
                              onTap: () => filterStatus.value = 'attention',
                            ),
                            const SizedBox(width: 8),
                            _buildSheetFilterChip(
                              theme,
                              label: 'Semua Siswa (${slotStudents.length})',
                              isSelected: filterStatus.value == 'all',
                              activeColor: liveColor,
                              onTap: () => filterStatus.value = 'all',
                            ),
                            const SizedBox(width: 8),
                            _buildSheetFilterChip(
                              theme,
                              label: 'Hadir ($pCount)',
                              isSelected: filterStatus.value == 'present',
                              activeColor: emeraldColor,
                              onTap: () => filterStatus.value = 'present',
                            ),
                          ],
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 10),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: SizedBox(
                      height: 38,
                      child: TextField(
                        onChanged: (v) => searchQuery.value = v,
                        style: TextStyle(
                          fontSize: 12,
                          color: theme.colorScheme.onSurface,
                        ),
                        decoration: InputDecoration(
                          hintText: 'Cari nama siswa...',
                          hintStyle: TextStyle(
                            fontSize: 12,
                            color: theme.hintColor,
                          ),
                          prefixIcon: Icon(
                            Remix.search_line,
                            size: 15,
                            color: theme.hintColor,
                          ),
                          filled: true,
                          fillColor: theme.scaffoldBackgroundColor,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide(
                              color: theme.dividerColor.withOpacity(0.08),
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide(
                              color: theme.dividerColor.withOpacity(0.08),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Divider(height: 1, color: theme.dividerColor.withOpacity(0.07)),

                  // Student List
                  Expanded(
                    child: Obx(() {
                      final q = searchQuery.value.trim().toLowerCase();
                      final f = filterStatus.value;

                      final filtered = slotStudents.where((item) {
                        if (q.isNotEmpty && !(item.student.name ?? '').toLowerCase().contains(q)) {
                          return false;
                        }
                        if (f == 'attention') {
                          return item.status == 'absent' || item.status == 'sick' || item.status == 'permission';
                        }
                        if (f == 'present') {
                          return item.status == 'present';
                        }
                        return true;
                      }).toList();

                      if (filtered.isEmpty) {
                        return Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24.0),
                            child: Text(
                              f == 'attention' ? 'Tidak ada siswa yang Alpha, Sakit, atau Izin pada sesi ini.' : 'Data siswa tidak ditemukan.',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: theme.hintColor,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        );
                      }

                      return ListView.separated(
                        controller: scrollController,
                        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                        itemCount: filtered.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (_, idx) {
                          final item = filtered[idx];
                          final sColor = _statusColor(item.status);
                          return Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: theme.scaffoldBackgroundColor.withOpacity(0.45),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: theme.dividerColor.withOpacity(0.07),
                              ),
                            ),
                            child: Row(
                              children: [
                                ImageWidget(
                                  width: 34,
                                  height: 34,
                                  borderRadius: 17,
                                  imageUrl: item.student.image,
                                  initial: AppHelper.getInitials(
                                    item.student.name,
                                  ),
                                  bgColor: AppHelper.getBgImageColor(
                                    item.student.id,
                                  ),
                                  initialFontSize: 11,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        item.student.name ?? 'Siswa',
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600,
                                          color: theme.colorScheme.onSurface,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      if (item.note.isNotEmpty || item.sourceLabel.isNotEmpty) ...[
                                        const SizedBox(height: 2),
                                        Text(
                                          item.note.isNotEmpty ? '${item.sourceLabel.isNotEmpty ? "${item.sourceLabel}: " : ""}${item.note}' : item.sourceLabel,
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: theme.hintColor,
                                          ),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: sColor.withOpacity(0.12),
                                    borderRadius: BorderRadius.circular(7),
                                  ),
                                  child: Text(
                                    _statusShortLabel(item.status).toUpperCase(),
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                      color: sColor,
                                    ),
                                  ),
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
            );
          },
        );
      },
    );
  }

  // --- SHEET 2: DAILY ABSENCE & PERMISSION SUMMARY ACROSS ALL SLOTS ---
  void _showDailyAbsenceSummarySheet(BuildContext context) {
    final theme = Theme.of(context);
    final RxString filterStatus = 'attention'.obs;
    final allDailyStudents = controller.dailyAllStudentsSummary;
    final nonPresentCount = controller.dailyNonPresentStudents.length;

    if (nonPresentCount == 0) {
      filterStatus.value = 'all';
    }

    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return DraggableScrollableSheet(
          initialChildSize: 0.72,
          minChildSize: 0.45,
          maxChildSize: 0.92,
          expand: false,
          builder: (_, scrollController) {
            return Container(
              decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                border: Border.all(color: AppTheme.borderColor(context), width: 0.8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 10),
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: theme.dividerColor.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: amberColor.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            Remix.user_search_line,
                            color: amberColor,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Rekap Kehadiran & Izin Harian Kelas',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: theme.colorScheme.onSurface,
                                ),
                              ),
                              Text(
                                DateFormat('EEEE, d MMMM yyyy').format(controller.selectedDate.value),
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: theme.hintColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Obx(() {
                      return Row(
                        children: [
                          _buildSheetFilterChip(
                            theme,
                            label: 'Tidak Hadir / Izin ($nonPresentCount)',
                            isSelected: filterStatus.value == 'attention',
                            activeColor: urgentColor,
                            onTap: () => filterStatus.value = 'attention',
                          ),
                          const SizedBox(width: 8),
                          _buildSheetFilterChip(
                            theme,
                            label: 'Semua Siswa (${allDailyStudents.length})',
                            isSelected: filterStatus.value == 'all',
                            activeColor: liveColor,
                            onTap: () => filterStatus.value = 'all',
                          ),
                        ],
                      );
                    }),
                  ),
                  const SizedBox(height: 10),
                  Divider(height: 1, color: theme.dividerColor.withOpacity(0.07)),
                  Expanded(
                    child: Obx(() {
                      final items = filterStatus.value == 'attention' ? controller.dailyNonPresentStudents : allDailyStudents;

                      if (items.isEmpty) {
                        return Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24.0),
                            child: Text(
                              'Tidak ada siswa yang tercatat Alpha, Sakit, atau Izin pada tanggal ini.',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: theme.hintColor,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        );
                      }

                      return ListView.separated(
                        controller: scrollController,
                        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                        itemCount: items.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (_, idx) {
                          final item = items[idx];
                          final sColor = _statusColor(item.status);
                          return Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: theme.scaffoldBackgroundColor.withOpacity(0.45),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: theme.dividerColor.withOpacity(0.07),
                              ),
                            ),
                            child: Row(
                              children: [
                                ImageWidget(
                                  width: 34,
                                  height: 34,
                                  borderRadius: 17,
                                  imageUrl: item.student.image,
                                  initial: AppHelper.getInitials(
                                    item.student.name,
                                  ),
                                  bgColor: AppHelper.getBgImageColor(
                                    item.student.id,
                                  ),
                                  initialFontSize: 11,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        item.student.name ?? 'Siswa',
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600,
                                          color: theme.colorScheme.onSurface,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 4,
                                        children: [
                                          if (item.affectedSlots.isNotEmpty)
                                            Text(
                                              'Slot: ${item.affectedSlots.map((s) => "#$s").join(", ")}',
                                              style: TextStyle(
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w500,
                                                color: liveColor,
                                              ),
                                            ),
                                          if (item.sourceLabel.isNotEmpty)
                                            Text(
                                              '• ${item.sourceLabel}',
                                              style: TextStyle(
                                                fontSize: 10.5,
                                                color: theme.hintColor,
                                              ),
                                            ),
                                        ],
                                      ),
                                      if (item.note.isNotEmpty) ...[
                                        const SizedBox(height: 2),
                                        Text(
                                          'Catatan: ${item.note}',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontStyle: FontStyle.italic,
                                            color: theme.hintColor,
                                          ),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: sColor.withOpacity(0.12),
                                    borderRadius: BorderRadius.circular(7),
                                  ),
                                  child: Text(
                                    _statusShortLabel(item.status).toUpperCase(),
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                      color: sColor,
                                    ),
                                  ),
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
            );
          },
        );
      },
    );
  }

  Widget _buildSheetFilterChip(
    ThemeData theme, {
    required String label,
    required bool isSelected,
    required Color activeColor,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(9),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? activeColor.withOpacity(0.12) : theme.scaffoldBackgroundColor,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color: isSelected ? activeColor.withOpacity(0.35) : theme.dividerColor.withOpacity(0.08),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
            color: isSelected ? activeColor : theme.hintColor,
          ),
        ),
      ),
    );
  }

  // --- DIALOG DETAIL ABSENSI (STUDENT / PARENT VIEW) ---
  void _showStudentAttendanceDialog(
    BuildContext context,
    ScheduleSlotData slot,
  ) {
    if (!_isStudentOrParentView) return;

    showDialog(
      context: context,
      useRootNavigator: true,
      builder: (context) {
        final theme = Theme.of(context);
        final hasAttendance = slot.studentStatus != null;

        Color statusColor = Colors.grey;
        String statusLabel = AppHelper.translate('no_status_yet');
        IconData statusIcon = EvaIcons.questionMarkCircle;

        if (hasAttendance) {
          switch (slot.studentStatus!.toLowerCase()) {
            case 'present':
              statusColor = emeraldColor;
              statusLabel = AppHelper.translate('present');
              statusIcon = EvaIcons.checkmarkCircle2;
              break;
            case 'sick':
              statusColor = amberColor;
              statusLabel = AppHelper.translate('sick');
              statusIcon = EvaIcons.thermometer;
              break;
            case 'permission':
              statusColor = liveColor;
              statusLabel = AppHelper.translate('permission');
              statusIcon = EvaIcons.info;
              break;
            case 'absent':
            case 'alpha':
              statusColor = urgentColor;
              statusLabel = AppHelper.translate('absent');
              statusIcon = EvaIcons.closeCircle;
              break;
            case 'late':
              statusColor = const Color(0xFFD97706);
              statusLabel = AppHelper.translate('late');
              statusIcon = EvaIcons.clock;
              break;
          }
        }

        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          backgroundColor: theme.cardColor,
          insetPadding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Text(
                    slot.subject,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    slot.teacher,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: theme.hintColor,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                  const SizedBox(height: 20),
                  if (!hasAttendance) ...[
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: theme.dividerColor.withOpacity(0.05),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        EvaIcons.calendarOutline,
                        size: 34,
                        color: theme.hintColor,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      AppHelper.translate('teacher_not_attended_yet'),
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                        color: theme.colorScheme.onSurface,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      AppHelper.translate('please_wait_for_teacher'),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: theme.hintColor, fontSize: 12),
                    ),
                  ] else ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: statusColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: statusColor.withOpacity(0.22),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(statusIcon, color: statusColor, size: 18),
                          const SizedBox(width: 8),
                          Text(
                            statusLabel.toUpperCase(),
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: statusColor,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: theme.scaffoldBackgroundColor.withOpacity(0.5),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: theme.dividerColor.withOpacity(0.08),
                        ),
                      ),
                      child: Column(
                        children: [
                          _buildDetailRow(
                            context,
                            AppHelper.translate('time_slot'),
                            "${slot.timeRange.startTime.format(context)} - ${slot.timeRange.endTime.format(context)}",
                          ),
                          const SizedBox(height: 10),
                          _buildDetailRow(
                            context,
                            AppHelper.translate('attendance_date'),
                            slot.attendanceTime != null ? DateFormat('d MMM yyyy, HH:mm').format(slot.attendanceTime!) : "-",
                          ),
                          const SizedBox(height: 10),
                          _buildDetailRow(
                            context,
                            AppHelper.translate('note'),
                            (slot.attendanceNote != null && slot.attendanceNote!.isNotEmpty) ? slot.attendanceNote! : AppHelper.translate('no_note'),
                            isNote: true,
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: TextButton(
                      onPressed: () => Navigator.pop(context),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        backgroundColor: liveColor.withOpacity(0.1),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Text(
                        AppHelper.translate('close'),
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: liveColor,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildDetailRow(
    BuildContext context,
    String label,
    String value, {
    bool isNote = false,
  }) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 105,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              color: theme.hintColor,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: isNote ? FontWeight.w400 : FontWeight.w600,
              color: isNote ? theme.hintColor : theme.colorScheme.onSurface,
              fontStyle: isNote && value == AppHelper.translate('no_note') ? FontStyle.italic : FontStyle.normal,
            ),
            textAlign: TextAlign.right,
          ),
        ),
      ],
    );
  }

  // ===========================================================================
  // TIMELINE GRID (100% BEBAS RE-LAYOUT ASSERTION & TANPA FADEINUP FLICKER)
  // ===========================================================================
  Widget _buildModernTimeline(
    BuildContext context, {
    required List<TodayRoutineEntry> entries,
    required DateTime selectedDate,
    required bool isToday,
    required int nowMinutes,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double width = constraints.hasBoundedWidth && constraints.maxWidth > 0 ? constraints.maxWidth : MediaQuery.sizeOf(context).width - 32;
        final int columns = width > 640 ? (width > 920 ? 4 : 3) : 2;
        const double spacing = 10.0;
        final double itemWidth = ((width - ((columns - 1) * spacing)) / columns).clamp(120.0, width);

        final bool isBeforeToday = selectedDate.isBefore(
          DateTime.now().subtract(const Duration(days: 1)),
        );

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: List.generate(entries.length, (idx) {
            final entry = entries[idx];
            final timeRange = entry.timeRange;
            bool isCurrent = false;
            bool isPast = false;
            double progress = 0.0;

            if (timeRange != null) {
              final startMinutes = timeRange.startTime.hour * 60 + timeRange.startTime.minute;
              final endMinutes = timeRange.endTime.hour * 60 + timeRange.endTime.minute;

              if (isToday) {
                isCurrent = nowMinutes >= startMinutes && nowMinutes < endMinutes;
                isPast = nowMinutes >= endMinutes;
                if (isCurrent) {
                  final totalDuration = endMinutes - startMinutes;
                  final elapsed = nowMinutes - startMinutes;
                  if (totalDuration > 0) {
                    progress = (elapsed / totalDuration).clamp(0.0, 1.0);
                  }
                }
              } else if (isBeforeToday) {
                isPast = true;
              }
            }

            final bool spanFullWidth = entry.isBreak || (isCurrent && entry.slotData != null && width < 600);

            return SizedBox(
              key: ValueKey(
                'slot_item_${entry.slotNumber ?? "brk"}_$idx',
              ),
              width: spanFullWidth ? width : itemWidth,
              child: entry.isBreak
                  ? _buildCompactBreak(context, entry.breakConfig!, isPast)
                  : (isCurrent && entry.slotData != null)
                  ? _buildLiveClassCard(context, entry, progress)
                  : (entry.isFreePeriod
                        ? _buildCompactEmptySlot(
                            context,
                            entry.slotNumber,
                            isPast,
                          )
                        : _buildCompactClassCard(
                            context,
                            entry.slotData!,
                            isPast,
                          )),
            );
          }),
        );
      },
    );
  }

  // --- CARD 1: LIVE CLASS (TANPA NESTED LAYOUTBUILDER / ANIMATE_DO) ---
  Widget _buildLiveClassCard(
    BuildContext context,
    TodayRoutineEntry entry,
    double progress,
  ) {
    final slot = entry.slotData!;
    final theme = Theme.of(context);
    final clampedProgress = progress.clamp(0.0, 1.0);

    return InkWell(
      onTap: () => _handleSlotCardTap(context, slot),
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: liveColor.withOpacity(0.35), width: 0.9),
          gradient: LinearGradient(
            colors: [
              liveColor.withOpacity(theme.brightness == Brightness.dark ? 0.16 : 0.07),
              const Color(0xFF38BDF8).withOpacity(theme.brightness == Brightness.dark ? 0.06 : 0.025),
              Colors.transparent,
            ],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
          boxShadow: [
            BoxShadow(
              color: liveColor.withOpacity(theme.brightness == Brightness.dark ? 0.10 : 0.06),
              blurRadius: 14,
              spreadRadius: -4,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: urgentColor.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        EvaIcons.radioOutline,
                        color: urgentColor,
                        size: 12,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        AppHelper.translate('ongoing').toUpperCase(),
                        style: TextStyle(
                          color: urgentColor,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ],
                  ),
                ),
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: liveColor.withOpacity(0.09),
                      borderRadius: BorderRadius.circular(7),
                    ),
                    child: Text(
                      "${entry.timeRange!.startTime.format(context)} - ${entry.timeRange!.endTime.format(context)}",
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: liveColor,
                        fontSize: 10.5,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              slot.subject,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: theme.colorScheme.onSurface,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 2),
            Text(
              slot.teacher,
              style: TextStyle(
                color: theme.hintColor,
                fontSize: 12,
                fontWeight: FontWeight.w400,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: clampedProgress,
                minHeight: 6,
                backgroundColor: theme.dividerColor.withOpacity(0.1),
                valueColor: AlwaysStoppedAnimation<Color>(liveColor),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  "${(clampedProgress * 100).toStringAsFixed(0)}% ${AppHelper.translate('completed')}",
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: theme.colorScheme.onSurface.withOpacity(0.75),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: _isStudentOrParentView ? _buildStudentAttendanceStatus(slot.studentStatus) : _buildTeacherAttendanceStatus(slot, false),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // --- CARD 2: COMPACT SLOT ---
  Widget _buildCompactClassCard(
    BuildContext context,
    ScheduleSlotData slot,
    bool isPast,
  ) {
    final bool isTeacherMissed = !_isStudentOrParentView && isPast && (slot.status == 'N/A' || slot.status == null);
    final theme = Theme.of(context);

    return Opacity(
      opacity: isPast ? 0.82 : 1.0,
      child: InkWell(
        onTap: () => _handleSlotCardTap(context, slot),
        borderRadius: BorderRadius.circular(14),
        child: Container(
          height: 118,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isTeacherMissed ? urgentColor.withOpacity(0.40) : AppTheme.borderColor(context),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1.5,
                    ),
                    decoration: BoxDecoration(
                      color: theme.primaryColor.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Text(
                      '#${slot.slotNumber}',
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w600,
                        color: theme.primaryColor,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      "${slot.timeRange.startTime.format(context)} - ${slot.timeRange.endTime.format(context)}",
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w500,
                        color: isTeacherMissed ? urgentColor : theme.hintColor,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Icon(
                    Remix.eye_line,
                    size: 12,
                    color: theme.hintColor.withOpacity(0.5),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      slot.subject,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 12.5,
                        color: theme.colorScheme.onSurface,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      slot.teacher,
                      style: TextStyle(
                        color: theme.hintColor,
                        fontSize: 11,
                        fontWeight: FontWeight.w400,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              if (_isStudentOrParentView) _buildStudentAttendanceStatus(slot.studentStatus) else _buildTeacherAttendanceStatus(slot, isTeacherMissed),
            ],
          ),
        ),
      ),
    );
  }

  // --- HELPER: STATUS ABSENSI ---
  Widget _buildStudentAttendanceStatus(String? status) {
    final theme = Theme.of(context);
    if (status == null) {
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 3.5, horizontal: 7),
        decoration: BoxDecoration(
          color: theme.dividerColor.withOpacity(0.05),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              EvaIcons.moreHorizontalOutline,
              size: 11,
              color: theme.hintColor,
            ),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                AppHelper.translate('not_attended'),
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w500,
                  color: theme.hintColor,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      );
    }

    Color bg;
    Color text;
    String label;
    IconData icon;

    switch (status.toLowerCase()) {
      case 'present':
        bg = emeraldColor.withOpacity(0.1);
        text = emeraldColor;
        label = AppHelper.translate('present');
        icon = EvaIcons.checkmarkCircle2;
        break;
      case 'sick':
        bg = amberColor.withOpacity(0.1);
        text = const Color(0xFFD97706);
        label = AppHelper.translate('sick');
        icon = EvaIcons.thermometer;
        break;
      case 'permission':
        bg = liveColor.withOpacity(0.1);
        text = liveColor;
        label = AppHelper.translate('permission');
        icon = EvaIcons.info;
        break;
      case 'absent':
      case 'alpha':
        bg = urgentColor.withOpacity(0.1);
        text = urgentColor;
        label = AppHelper.translate('absent');
        icon = EvaIcons.closeCircle;
        break;
      case 'late':
        bg = amberColor.withOpacity(0.1);
        text = const Color(0xFFD97706);
        label = AppHelper.translate('late');
        icon = EvaIcons.clock;
        break;
      default:
        bg = theme.dividerColor.withOpacity(0.05);
        text = theme.hintColor;
        label = status;
        icon = EvaIcons.questionMarkCircle;
    }

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 3.5, horizontal: 7),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: text),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w600,
                color: text,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTeacherAttendanceStatus(ScheduleSlotData slot, bool isMissed) {
    if (slot.status == AppHelper.translate("already_set") && slot.attendanceStats != null) {
      final stats = slot.attendanceStats!;
      return Wrap(
        spacing: 4,
        runSpacing: 4,
        children: [
          _buildTinyStat(
            EvaIcons.checkmarkCircle2,
            emeraldColor,
            stats['present'] ?? 0,
          ),
          _buildTinyStat(EvaIcons.thermometer, amberColor, stats['sick'] ?? 0),
          _buildTinyStat(EvaIcons.info, liveColor, stats['permission'] ?? 0),
          _buildTinyStat(EvaIcons.closeCircle, urgentColor, stats['absent'] ?? 0),
        ],
      );
    }

    if (isMissed) {
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 3.5, horizontal: 7),
        decoration: BoxDecoration(
          color: urgentColor.withOpacity(0.08),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(EvaIcons.alertTriangleOutline, size: 11, color: urgentColor),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                '${AppHelper.translate('no_attendance')} • Cek Izin',
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w600,
                  color: urgentColor,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Remix.information_line,
          size: 11,
          color: Theme.of(context).hintColor,
        ),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            '${AppHelper.translate('waiting')} • Ketuk untuk cek izin',
            style: TextStyle(
              fontSize: 9.5,
              color: Theme.of(context).hintColor,
              fontWeight: FontWeight.w400,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  Widget _buildTinyStat(IconData icon, Color color, int count) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 10, color: color),
          const SizedBox(width: 2.5),
          Text(
            "$count",
            style: TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompactEmptySlot(
    BuildContext context,
    int? slotNumber,
    bool isPast,
  ) {
    final theme = Theme.of(context);
    return Opacity(
      opacity: isPast ? 0.38 : 0.65,
      child: Container(
        height: 118,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: theme.cardColor.withOpacity(0.5),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppTheme.borderColor(context), width: 0.8),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(EvaIcons.minusCircleOutline, size: 18, color: theme.hintColor),
            const SizedBox(height: 4),
            Text(
              slotNumber != null ? 'Jam #$slotNumber • ${AppHelper.translate('empty')}' : AppHelper.translate('empty'),
              style: TextStyle(
                color: theme.hintColor,
                fontSize: 10.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCompactBreak(
    BuildContext context,
    BreakConfig config,
    bool isPast,
  ) {
    final separatorColor = AppTheme.borderColor(context);

    return Opacity(
      opacity: isPast ? 0.55 : 1.0,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          children: [
            Expanded(child: Divider(color: separatorColor, thickness: 1)),
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 10),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(
                color: config.color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(EvaIcons.bellOutline, size: 11, color: config.color),
                  const SizedBox(width: 5),
                  Text(
                    config.name.toUpperCase(),
                    style: TextStyle(
                      color: config.color,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.4,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(child: Divider(color: separatorColor, thickness: 1)),
          ],
        ),
      ),
    );
  }

  Widget _buildLoadingState(BuildContext context) {
    final theme = Theme.of(context);
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: List.generate(
        4,
        (index) => Container(
          width: 155,
          height: 118,
          decoration: BoxDecoration(
            color: theme.dividerColor.withOpacity(0.05),
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 18),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.borderColor(context), width: 0.8),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: theme.dividerColor.withOpacity(0.06),
              shape: BoxShape.circle,
            ),
            child: Icon(
              EvaIcons.calendarOutline,
              size: 20,
              color: theme.hintColor,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              AppHelper.translate('no_schedule'),
              style: TextStyle(
                color: theme.hintColor,
                fontWeight: FontWeight.w500,
                fontSize: 12.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// CONTROLLER (Optimized with Parallel Queries, Class Journal Fallback & Zero setState)
// ---------------------------------------------------------------------------
class ClassTodaySlotsController extends GetxController {
  final String classroomId;
  final UserModel user;
  ClassTodaySlotsController({
    required this.classroomId,
    required this.user,
  });

  final dbRefs = Get.find<FirestoreReferences>();
  final institutionSettingController = Get.find<InstitutionSettingController>();

  final selectedDate = Rx<DateTime>(DateTime.now());
  final nowMinutes = RxInt(TimeOfDay.now().hour * 60 + TimeOfDay.now().minute);
  final RxList<DayConfig> _dayConfigs = <DayConfig>[].obs;
  final todayEntries = RxList<TodayRoutineEntry>([]);
  final isSlotsLoading = RxBool(true);

  // Cached class students & daily attendance records for cross-teacher inspection
  final RxList<UserModel> classStudents = <UserModel>[].obs;
  final RxList<StudentSlotAbsenceItem> dailyNonPresentStudents = <StudentSlotAbsenceItem>[].obs;
  final RxList<StudentSlotAbsenceItem> dailyAllStudentsSummary = <StudentSlotAbsenceItem>[].obs;
  Map<String, dynamic> _dailyRecapMap = {};

  String get selectedDayName => DateFormat('EEEE', 'en_US').format(selectedDate.value);
  bool get isSelectedDateToday {
    final now = DateTime.now();
    return selectedDate.value.year == now.year && selectedDate.value.month == now.month && selectedDate.value.day == now.day;
  }

  void refreshNowMinutes() {
    final current = TimeOfDay.now();
    final mins = current.hour * 60 + current.minute;
    if (nowMinutes.value != mins) {
      nowMinutes.value = mins;
    }
  }

  @override
  void onInit() {
    super.onInit();
    _initialize();
  }

  Future<void> _initialize() async {
    try {
      final internetTime = await AppService.getInternetTime();
      selectedDate.value = internetTime ?? DateTime.now();
      refreshNowMinutes();
      await _fetchData();
    } catch (e) {
      debugPrint('Error initializing ClassTodaySlotsController: $e');
    }
  }

  void nextDay() {
    selectedDate.value = selectedDate.value.add(const Duration(days: 1));
    _fetchData();
  }

  void previousDay() {
    selectedDate.value = selectedDate.value.subtract(const Duration(days: 1));
    _fetchData();
  }

  void changeDate(DateTime date) {
    selectedDate.value = date;
    _fetchData();
  }

  List<StudentSlotAbsenceItem> getStudentsForSlot(ScheduleSlotData slot) {
    final attData = slot.attendanceModel?.attendanceData ?? {};
    final journalData = slot.journalModel?.attendanceData ?? {};
    final List<StudentSlotAbsenceItem> result = [];

    for (final student in classStudents) {
      final uid = student.id ?? '';
      String status = 'unknown';
      String note = '';
      String source = '';

      if (attData.containsKey(uid)) {
        final raw = attData[uid];
        if (raw is Map) {
          status = (raw['status'] ?? 'unknown').toString().toLowerCase();
          note = (raw['note'] ?? raw['remarks'] ?? '').toString();
        } else if (raw is String) {
          status = raw.toLowerCase();
        }
        source = 'Absensi Guru Mapel';
      } else if (journalData.containsKey(uid)) {
        final jRaw = journalData[uid];
        if (jRaw != null) {
          status = (jRaw['status'] ?? 'unknown').toString().toLowerCase();
          note = (jRaw['note'] ?? '').toString();
          source = 'Jurnal Kelas';
        }
      } else if (_dailyRecapMap.containsKey(uid)) {
        final recapRaw = _dailyRecapMap[uid];
        if (recapRaw is Map) {
          status = (recapRaw['final_status'] ?? recapRaw['status'] ?? 'unknown').toString().toLowerCase();
          note = (recapRaw['notes'] ?? recapRaw['note'] ?? '').toString();
          source = 'Rekap Harian Sekolah';
        }
      }

      result.add(
        StudentSlotAbsenceItem(
          student: student,
          status: status,
          note: note,
          affectedSlots: [slot.slotNumber],
          sourceLabel: source,
        ),
      );
    }

    int priority(String s) {
      if (s == 'absent' || s == 'alpha') return 0;
      if (s == 'sick') return 1;
      if (s == 'permission') return 2;
      if (s == 'present') return 3;
      return 4;
    }

    result.sort((a, b) {
      final pCmp = priority(a.status).compareTo(priority(b.status));
      if (pCmp != 0) return pCmp;
      return (a.student.name ?? '').toLowerCase().compareTo((b.student.name ?? '').toLowerCase());
    });

    return result;
  }

  static bool _missingJournalCompositeIndex = false;

  Future<QuerySnapshot> _queryClassJournalsForDate(String dateStr) async {
    if (!_missingJournalCompositeIndex) {
      try {
        return await dbRefs.classroomJournalRef.where('classroom_id', isEqualTo: classroomId).where('date_str', isEqualTo: dateStr).get();
      } catch (_) {
        _missingJournalCompositeIndex = true;
      }
    }
    return await dbRefs.classroomJournalRef.where('date_str', isEqualTo: dateStr).get();
  }

  Future<void> _fetchData() async {
    try {
      isSlotsLoading.value = true;
      todayEntries.clear();
      dailyNonPresentStudents.clear();
      dailyAllStudentsSummary.clear();
      _dailyRecapMap = {};

      final runningYear = institutionSettingController.schoolSetting.value?.runningYear ?? '2025-2026';

      if (_dayConfigs.isEmpty) {
        final DocumentSnapshot settingsDoc = await dbRefs.scheduleRef.doc(runningYear).get();
        if (settingsDoc.exists) {
          final data = settingsDoc.data() as Map<String, dynamic>?;
          if (data != null && data.containsKey('dayConfigs')) {
            _dayConfigs.value = (data['dayConfigs'] as List<dynamic>).map((json) => DayConfig.fromJson(json)).toList();
          }
        }
      }

      final dayConfig =
          _dayConfigs.firstWhereOrNull(
            (c) => c.day == selectedDayName,
          ) ??
          DayConfig(day: selectedDayName, isActive: false);

      final startOfDay = DateTime(
        selectedDate.value.year,
        selectedDate.value.month,
        selectedDate.value.day,
      );
      final endOfDay = DateTime(
        selectedDate.value.year,
        selectedDate.value.month,
        selectedDate.value.day,
        23,
        59,
        59,
      );
      final dateStr = DateFormat('dd-MM-yyyy').format(selectedDate.value);
      final recapDocId = '${dateStr}_$classroomId';

      final initialResults = await Future.wait([
        dbRefs.scheduleRef.doc(runningYear).collection('timeslot').where('day', isEqualTo: selectedDayName).where('classroomId', isEqualTo: classroomId).get(),
        dbRefs.subjectAttendanceRef.where('classroom_id', isEqualTo: classroomId).where('date_time', isGreaterThanOrEqualTo: Timestamp.fromDate(startOfDay)).where('date_time', isLessThan: Timestamp.fromDate(endOfDay)).where('running_year', isEqualTo: runningYear).get(),
        dbRefs.institutionAttendanceRecapRef.doc(recapDocId).get(),
        _queryClassJournalsForDate(dateStr),
        if (classStudents.isEmpty) UserService.getStudentByClass(classroomId),
      ]);

      final snapshot = initialResults[0] as QuerySnapshot;
      final attendanceSnap = initialResults[1] as QuerySnapshot;
      final recapDoc = initialResults[2] as DocumentSnapshot;
      final journalSnap = initialResults[3] as QuerySnapshot;
      if (initialResults.length > 4) {
        final fetchedStudents = initialResults[4] as List<UserModel>;
        fetchedStudents.sort((a, b) => (a.name ?? '').toLowerCase().compareTo((b.name ?? '').toLowerCase()));
        classStudents.assignAll(fetchedStudents);
      }

      if (recapDoc.exists) {
        final rData = recapDoc.data() as Map<String, dynamic>?;
        if (rData != null && rData['attendance_data'] is Map) {
          _dailyRecapMap = Map<String, dynamic>.from(rData['attendance_data'] as Map);
        }
      }

      final List<SubjectAttendanceModel> dailyAttendance = attendanceSnap.docs.map((doc) => SubjectAttendanceModel.fromFirestore(doc)).toList();

      final List<ClassroomJournalModel> dailyJournals = journalSnap.docs.map((doc) => ClassroomJournalModel.fromFirestore(doc)).where((j) => !j.isDeleted && (j.classroomId.isEmpty || j.classroomId == classroomId)).toList();

      _buildDailyStudentAbsenceSummary(dailyAttendance, dailyJournals);

      if (!dayConfig.isActive || dayConfig.slots == 0) {
        isSlotsLoading.value = false;
        return;
      }

      final Map<int, ScheduleSlot> slotDataMap = {};
      for (var doc in snapshot.docs) {
        final data = doc.data() as Map<String, dynamic>;
        final int? slotNum = data['slotNumber'] is int ? data['slotNumber'] as int : int.tryParse(data['slotNumber']?.toString() ?? '');
        if (slotNum != null) {
          slotDataMap[slotNum] = ScheduleSlot.fromJson(data);
        }
      }

      final subjectIds = slotDataMap.values.map((s) => s.subjectId).whereType<String>().toSet().toList();
      final teacherIds = slotDataMap.values.map((s) => s.teacherId).whereType<String>().toSet().toList();

      final metaResults = await Future.wait([
        FirebaseService.getItemsByListId<SubjectModel>(
          collectionRef: dbRefs.subjectRef,
          listIds: subjectIds,
          fromFirestore: SubjectModel.fromFirestore,
        ),
        FirebaseService.getItemsByListId<UserModel>(
          collectionRef: dbRefs.userRef,
          listIds: teacherIds,
          fromFirestore: UserModel.fromFirestore,
        ),
      ]);

      final subjects = metaResults[0] as List<SubjectModel>;
      final teachers = metaResults[1] as List<UserModel>;

      final subjectMap = {for (var s in subjects) s.id ?? '': s};
      final teacherMap = {for (var t in teachers) t.id ?? '': t};

      final bool isStudentOrParent = user.role == 'student' || user.role == 'parent';

      final List<TodayRoutineEntry> builtEntries = [];

      for (int i = 1; i <= dayConfig.slots; i++) {
        final timeRange = _getTimeRangeForSlot(i, dayConfig);
        final rawSlot = slotDataMap[i];

        if (rawSlot != null && !rawSlot.isEmpty && rawSlot.subjectId != null) {
          final subjectName = subjectMap[rawSlot.subjectId]?.name ?? 'Unknown';
          final teacherName = teacherMap[rawSlot.teacherId]?.name ?? 'Unknown';

          String? studentStatus;
          String? studentNote;
          DateTime? attendanceTime;
          Map<String, int>? teacherStats;
          String slotStatus = 'N/A';

          final matchingAttendance = dailyAttendance.firstWhereOrNull(
            (att) => att.subjectId == rawSlot.subjectId && (att.slotNumbers?.contains(i) ?? false),
          );

          final matchingJournal = dailyJournals.firstWhereOrNull(
            (j) => (j.subjectId.isEmpty || j.subjectId == rawSlot.subjectId) && j.slotNumbers.contains(i),
          );

          if (matchingAttendance != null) {
            slotStatus = AppHelper.translate("already_set");
            if (matchingAttendance.dateTime is Timestamp) {
              attendanceTime = (matchingAttendance.dateTime as Timestamp).toDate();
            }

            if (!isStudentOrParent) {
              int present = 0, sick = 0, perm = 0, absent = 0;
              final data = matchingAttendance.attendanceData ?? {};
              data.forEach((_, val) {
                String s = "";
                if (val is Map) {
                  s = (val['status'] ?? "").toString().toLowerCase();
                } else if (val is String) {
                  s = val.toLowerCase();
                }

                if (s == 'present') {
                  present++;
                } else if (s == 'sick') {
                  sick++;
                } else if (s == 'permission') {
                  perm++;
                } else if (s == 'absent' || s == 'alpha') {
                  absent++;
                }
              });
              teacherStats = {
                'present': present,
                'sick': sick,
                'permission': perm,
                'absent': absent,
              };
            }

            if (isStudentOrParent && matchingAttendance.attendanceData != null) {
              final myData = matchingAttendance.attendanceData![user.id];
              if (myData != null) {
                if (myData is Map) {
                  studentStatus = myData['status']?.toString();
                  studentNote = (myData['note'] ?? myData['remarks'])?.toString();
                } else if (myData is String) {
                  studentStatus = myData;
                }
              }
            }
          } else if (matchingJournal != null) {
            // Fallback ke Jurnal Kelas jika Guru belum menginput SubjectAttendance
            slotStatus = AppHelper.translate("already_set");
            attendanceTime = matchingJournal.dateTime.toDate();

            if (!isStudentOrParent) {
              teacherStats = {
                'present': matchingJournal.presentCount,
                'sick': matchingJournal.sickCount,
                'permission': matchingJournal.permissionCount,
                'absent': matchingJournal.absentCount,
              };
            } else {
              final myJData = matchingJournal.attendanceData[user.id];
              if (myJData != null) {
                studentStatus = myJData['status'];
                studentNote = myJData['note'];
              }
            }
          }

          builtEntries.add(
            TodayRoutineEntry(
              timeRange: timeRange,
              slotNumber: i,
              slotData: ScheduleSlotData(
                subject: subjectName,
                teacher: teacherName,
                timeRange: timeRange,
                slotNumber: i,
                subjectId: rawSlot.subjectId,
                status: slotStatus,
                studentStatus: studentStatus,
                attendanceStats: teacherStats,
                attendanceNote: studentNote,
                attendanceTime: attendanceTime,
                attendanceModel: matchingAttendance,
                journalModel: matchingJournal,
              ),
            ),
          );
        } else {
          builtEntries.add(
            TodayRoutineEntry(
              timeRange: timeRange,
              slotNumber: i,
              isFreePeriod: true,
            ),
          );
        }

        final breakConfig = dayConfig.breaks.firstWhereOrNull((b) {
          final dbAfterSlot = int.tryParse(b.afterSlot.toString()) ?? -1;
          return dbAfterSlot == (i - 1);
        });

        if (breakConfig != null) {
          builtEntries.add(TodayRoutineEntry(breakConfig: breakConfig));
        }
      }

      todayEntries.assignAll(builtEntries);
    } catch (e, stackTrace) {
      debugPrint('Error in ClassTodaySlotsController._fetchData: $e\n$stackTrace');
    } finally {
      isSlotsLoading.value = false;
    }
  }

  void _buildDailyStudentAbsenceSummary(
    List<SubjectAttendanceModel> dailyAttendance,
    List<ClassroomJournalModel> dailyJournals,
  ) {
    final List<StudentSlotAbsenceItem> allSummary = [];
    final List<StudentSlotAbsenceItem> nonPresent = [];

    for (final student in classStudents) {
      final uid = student.id ?? '';
      if (uid.isEmpty) continue;

      String worstStatus = 'unknown';
      String combinedNote = '';
      String sourceLabel = '';
      final Set<int> missedSlots = {};

      // 1. Check Institution Daily Recap first
      if (_dailyRecapMap.containsKey(uid)) {
        final r = _dailyRecapMap[uid];
        if (r is Map) {
          final st = (r['final_status'] ?? r['status'] ?? '').toString().toLowerCase();
          if (st.isNotEmpty) {
            worstStatus = st == 'alpha' ? 'absent' : st;
            combinedNote = (r['notes'] ?? r['note'] ?? '').toString();
            sourceLabel = 'Absensi Harian';
          }
        }
      }

      // 2. Check all Subject Attendance records on this date (Teacher Priority)
      final Set<int> teacherCoveredSlots = {};
      for (final att in dailyAttendance) {
        if (att.slotNumbers != null) {
          teacherCoveredSlots.addAll(att.slotNumbers!);
        }
        final sData = att.attendanceData?[uid];
        if (sData != null) {
          String st = '';
          String nt = '';
          if (sData is Map) {
            st = (sData['status'] ?? '').toString().toLowerCase();
            nt = (sData['note'] ?? sData['remarks'] ?? '').toString();
          } else if (sData is String) {
            st = sData.toLowerCase();
          }
          if (st == 'alpha') st = 'absent';

          if (st == 'absent' || st == 'sick' || st == 'permission') {
            if (att.slotNumbers != null) {
              missedSlots.addAll(att.slotNumbers!);
            }
            if (worstStatus == 'unknown' || worstStatus == 'present' || st == 'absent') {
              worstStatus = st;
            }
            if (nt.isNotEmpty && combinedNote.isEmpty) {
              combinedNote = nt;
            }
            if (sourceLabel.isEmpty) {
              sourceLabel = 'Absensi Mapel';
            }
          } else if (st == 'present' && worstStatus == 'unknown') {
            worstStatus = 'present';
            if (sourceLabel.isEmpty) sourceLabel = 'Absensi Mapel';
          }
        }
      }

      // 3. Check Class Journals for slots not yet covered by Teacher Attendance
      for (final j in dailyJournals) {
        final jData = j.attendanceData[uid];
        if (jData != null) {
          String st = (jData['status'] ?? '').trim().toLowerCase();
          final String nt = (jData['note'] ?? '').trim();
          if (st == 'alpha') st = 'absent';

          final uncoveredSlots = j.slotNumbers.where((sn) => !teacherCoveredSlots.contains(sn)).toList();
          if (uncoveredSlots.isEmpty) continue;

          if (st == 'absent' || st == 'sick' || st == 'permission') {
            missedSlots.addAll(uncoveredSlots);
            if (worstStatus == 'unknown' || worstStatus == 'present' || st == 'absent') {
              worstStatus = st;
            }
            if (nt.isNotEmpty && combinedNote.isEmpty) {
              combinedNote = nt;
            }
            if (sourceLabel.isEmpty) {
              sourceLabel = 'Jurnal Kelas';
            }
          } else if (st == 'present' && worstStatus == 'unknown') {
            worstStatus = 'present';
            if (sourceLabel.isEmpty) sourceLabel = 'Jurnal Kelas';
          }
        }
      }

      final sortedSlots = missedSlots.toList()..sort();
      final item = StudentSlotAbsenceItem(
        student: student,
        status: worstStatus,
        note: combinedNote,
        affectedSlots: sortedSlots,
        sourceLabel: sourceLabel,
      );

      allSummary.add(item);
      if (worstStatus == 'absent' || worstStatus == 'sick' || worstStatus == 'permission') {
        nonPresent.add(item);
      }
    }

    int priority(String s) {
      if (s == 'absent') return 0;
      if (s == 'sick') return 1;
      if (s == 'permission') return 2;
      if (s == 'present') return 3;
      return 4;
    }

    nonPresent.sort((a, b) => priority(a.status).compareTo(priority(b.status)));
    allSummary.sort((a, b) => priority(a.status).compareTo(priority(b.status)));

    dailyNonPresentStudents.assignAll(nonPresent);
    dailyAllStudentsSummary.assignAll(allSummary);
  }

  TimeRange _getTimeRangeForSlot(int slotNum, DayConfig dayConfig) {
    if (slotNum > 0 && slotNum <= dayConfig.timeRanges.length) {
      return dayConfig.timeRanges[slotNum - 1];
    }
    return TimeRange(
      startTime: TimeOfDay(hour: 7 + slotNum - 1, minute: 0),
      endTime: TimeOfDay(hour: 7 + slotNum, minute: 0),
    );
  }
}

class ScheduleSlotData {
  final String subject;
  final String teacher;
  final TimeRange timeRange;
  final String? status;
  final int slotNumber;
  final String? subjectId;
  final String? studentStatus;
  final Map<String, int>? attendanceStats;
  final String? attendanceNote;
  final DateTime? attendanceTime;
  final SubjectAttendanceModel? attendanceModel;
  final ClassroomJournalModel? journalModel;

  ScheduleSlotData({
    required this.subject,
    required this.teacher,
    required this.timeRange,
    this.status,
    required this.slotNumber,
    this.subjectId,
    this.studentStatus,
    this.attendanceStats,
    this.attendanceNote,
    this.attendanceTime,
    this.attendanceModel,
    this.journalModel,
  });
}
