import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:flutter_date_range_picker/flutter_date_range_picker.dart' as drp;
import 'package:skulhub/constans/app_constants.dart';

// Import Project
import 'package:skulhub/shared_components/backend/desktop_appbar.dart';
import 'package:skulhub/shared_components/backend/mobile_appbar.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import '../controllers/subject_attendance_student_report_controller.dart';

class SubjectAttendanceStudentReportScreen extends StatefulWidget {
  const SubjectAttendanceStudentReportScreen({super.key});

  @override
  State<SubjectAttendanceStudentReportScreen> createState() => _SubjectAttendanceStudentReportScreenState();
}

class _SubjectAttendanceStudentReportScreenState extends State<SubjectAttendanceStudentReportScreen> {
  late final SubjectAttendanceStudentReportController controller;

  // --- Layout Constants ---
  final double widthName = 220;
  final double widthStat = 50;
  final double widthPercent = 60;
  final double colDateWidth = 100;

  // Dynamic row height minimum
  final double minRowHeight = 50.0;

  // --- Sync Scroll Controllers ---
  final ScrollController _headerScrollCtrl = ScrollController();
  final ScrollController _bodyScrollCtrl = ScrollController();

  @override
  void initState() {
    super.initState();
    controller = Get.put(SubjectAttendanceStudentReportController());

    // Sync scrolling
    _headerScrollCtrl.addListener(() {
      if (_headerScrollCtrl.hasClients && _bodyScrollCtrl.hasClients) {
        if (_headerScrollCtrl.offset != _bodyScrollCtrl.offset) {
          _bodyScrollCtrl.jumpTo(_headerScrollCtrl.offset);
        }
      }
    });
    _bodyScrollCtrl.addListener(() {
      if (_headerScrollCtrl.hasClients && _bodyScrollCtrl.hasClients) {
        if (_bodyScrollCtrl.offset != _headerScrollCtrl.offset) {
          _headerScrollCtrl.jumpTo(_bodyScrollCtrl.offset);
        }
      }
    });
  }

  @override
  void dispose() {
    _headerScrollCtrl.dispose();
    _bodyScrollCtrl.dispose();
    Get.delete<SubjectAttendanceStudentReportController>();
    super.dispose();
  }

  // ===========================================================================
  // INFO DIALOG: REQUIRE CLASSROOM BEFORE SUBJECT
  // ===========================================================================
  void _showSelectClassFirstInfo() {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        insetPadding: const EdgeInsets.all(20),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        backgroundColor: Colors.white,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: const BoxDecoration(
                  color: Color(0xFFEFF6FF),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Remix.information_line, color: Color(0xFF2563EB)),
              ),
              const SizedBox(height: 14),
              Text(
                AppHelper.translate('select_a_classroom_first').toSentenceCase(),
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF111827),
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              Text(
                AppHelper.translate('subject_list_depends_on_selected_classroom').toSentenceCase(),
                style: const TextStyle(
                  fontSize: 12.5,
                  color: Color(0xFF6B7280),
                  height: 1.35,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        backgroundColor: const Color(0xFFF3F4F6),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Text(
                        AppHelper.translate('close').toSentenceCase(),
                        style: const TextStyle(
                          color: Color(0xFF374151),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextButton(
                      onPressed: () {
                        Navigator.pop(ctx);
                        _openClassroomSelection();
                      },
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        backgroundColor: const Color(0xFF2563EB),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Text(
                        AppHelper.translate('select_class').toSentenceCase(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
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

  // --- Actions ---
  Future<void> _pickDateRange() async {
    final initial =
        controller.selectedDateRange.value ??
        drp.DateRange(
          DateTime.now().subtract(const Duration(days: 7)),
          DateTime.now(),
        );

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

    if (picked != null) controller.setDateRange(picked);
  }

  void _showDetailDialog(AttendanceInfo info, String studentName) {
    final colors = _getSoftColors(info.status);
    final themeColor = colors['text']!;
    final themeBg = colors['bg']!;

    showDialog(
      context: context,
      builder: (context) => Dialog(
        insetPadding: const EdgeInsets.all(20),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        backgroundColor: Colors.white,
        child: Container(
          width: 400,
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header Icon
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: themeBg,
                  shape: BoxShape.circle,
                ),
                child: Icon(Remix.calendar_check_fill, color: themeColor, size: 28),
              ),
              const SizedBox(height: 16),

              // Title
              Text(
                AppHelper.translate('attendance_details').toSentenceCase(),
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF1F2937),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                DateFormat('EEEE, dd MMMM yyyy').format(info.dateTime ?? DateTime.now()),
                style: const TextStyle(fontSize: 13, color: Color(0xFF6B7280)),
              ),
              const SizedBox(height: 24),

              // Info Card
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFF9FAFB),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.grey.withOpacity(0.1)),
                ),
                child: Column(
                  children: [
                    _buildModalRow(Remix.user_smile_line, AppHelper.translate('student').toSentenceCase(), studentName),
                    const SizedBox(height: 12),
                    _buildModalRow(
                      Remix.book_open_line,
                      AppHelper.translate('subject').toSentenceCase(),
                      "${info.subjectName} (${info.subjectCode})",
                    ),
                    const SizedBox(height: 12),
                    _buildModalRow(Remix.time_line, AppHelper.translate('session_slot').toSentenceCase(), info.slot),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        const Icon(Remix.flag_line, size: 16, color: Color(0xFF9CA3AF)),
                        const SizedBox(width: 12),
                        Text(
                          AppHelper.translate('status').toSentenceCase(),
                          style: const TextStyle(fontSize: 13, color: Color(0xFF6B7280)),
                        ),
                        const Spacer(),
                        _StatusChip(status: info.status, rawStatus: info.rawStatus),
                      ],
                    ),
                  ],
                ),
              ),

              if (info.note != null && info.note!.isNotEmpty) ...[
                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFFBEB),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFFCD34D).withOpacity(0.3)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Remix.sticky_note_line, size: 14, color: Color(0xFFB45309)),
                          const SizedBox(width: 6),
                          Text(
                            AppHelper.translate('note').toSentenceCase(),
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                              color: Color(0xFFB45309),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        info.note!,
                        style: const TextStyle(fontSize: 13, color: Color(0xFF4B5563)),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: TextButton(
                  onPressed: () => Navigator.pop(context),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    backgroundColor: const Color(0xFFF3F4F6),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: Text(
                    AppHelper.translate('close').toSentenceCase(),
                    style: const TextStyle(
                      color: Color(0xFF374151),
                      fontWeight: FontWeight.w600,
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

  Widget _buildModalRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 16, color: const Color(0xFF9CA3AF)),
        const SizedBox(width: 12),
        Text(label, style: const TextStyle(fontSize: 13, color: Color(0xFF6B7280))),
        const SizedBox(width: 20),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 13,
              color: Color(0xFF1F2937),
            ),
          ),
        ),
      ],
    );
  }

  // --- Helper: Dynamic Row Height Calculation ---
  double _calculateRowHeight(String studentId) {
    int maxItems = 0;
    final studentData = controller.studentAttendanceMap[studentId];

    if (studentData != null) {
      for (var records in studentData.values) {
        if (records.length > maxItems) {
          maxItems = records.length;
        }
      }
    }
    if (maxItems <= 1) return minRowHeight;
    final calculated = (maxItems * 32.0);
    return calculated < minRowHeight ? minRowHeight : calculated;
  }

  // ===========================================================================
  // MOBILE STUDENT DETAIL (SHOW ALL DATES, EVEN EMPTY)
  // ===========================================================================
  void _openStudentAttendanceDetailSheet(dynamic student) {
    final studentId = student.id ?? '';
    final studentName = student.name ?? AppHelper.translate('student').toSentenceCase();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      useRootNavigator: true,
      builder: (context) {
        return DraggableScrollableSheet(
          initialChildSize: 0.78,
          minChildSize: 0.45,
          maxChildSize: 0.95,
          builder: (context, scrollCtrl) {
            return Container(
              decoration: const BoxDecoration(
                color: Color(0xFFF9FAFB),
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: Column(
                children: [
                  const SizedBox(height: 10),
                  Container(
                    width: 52,
                    height: 5,
                    decoration: BoxDecoration(
                      color: Colors.grey.withOpacity(0.35),
                      borderRadius: BorderRadius.circular(2.5),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Header
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 18,
                          backgroundColor: _generateAvatarColor(studentName).withOpacity(0.12),
                          child: Text(
                            studentName.substring(0, 1).toUpperCase(),
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: _generateAvatarColor(studentName),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                studentName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 16,
                                  color: Color(0xFF111827),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                AppHelper.translate('tap_a_slot_to_see_details').toSentenceCase(),
                                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                              ),
                            ],
                          ),
                        ),
                        Obx(() {
                          final s = controller.getStudentStats(studentId);
                          return _PercentageBadge(percent: s.percent, isLarge: true);
                        }),
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  Expanded(
                    child: Obx(() {
                      if (controller.selectedClassroom.value == null) {
                        return Center(child: Text(AppHelper.translate('select_a_class_first').toSentenceCase()));
                      }

                      // ✅ SHOW ALL DATES (even empty)
                      final dateGroups = controller.dateHeaders.map((d) {
                        final key = controller.getDateKey(d);
                        final items = controller.studentAttendanceMap[studentId]?[key] ?? <AttendanceInfo>[];
                        return MapEntry(d, items);
                      }).toList();

                      if (dateGroups.isEmpty) {
                        return Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(
                              AppHelper.translate('no_dates_in_selected_range').toSentenceCase(),
                              style: TextStyle(color: Colors.grey.shade600),
                            ),
                          ),
                        );
                      }

                      return ListView.separated(
                        controller: scrollCtrl,
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                        itemCount: dateGroups.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (_, idx) {
                          final date = dateGroups[idx].key;
                          final items = dateGroups[idx].value;

                          return Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: Colors.grey.withOpacity(0.12)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    const Icon(Remix.calendar_event_line, size: 16, color: Color(0xFF6B7280)),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        DateFormat('EEEE, dd MMM yyyy').format(date),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 13,
                                          color: Color(0xFF111827),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),

                                // ✅ Empty state per date
                                if (items.isEmpty)
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.symmetric(vertical: 14),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFF9FAFB),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(color: Colors.grey.withOpacity(0.12)),
                                    ),
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(Remix.inbox_2_line, size: 16, color: Colors.grey.shade500),
                                        const SizedBox(width: 8),
                                        Text(
                                          AppHelper.translate('no_record').toSentenceCase(),
                                          style: TextStyle(
                                            color: Colors.grey.shade600,
                                            fontWeight: FontWeight.w600,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ],
                                    ),
                                  )
                                else
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: items.map((info) {
                                      final colors = _getSoftColors(info.status);
                                      return InkWell(
                                        borderRadius: BorderRadius.circular(10),
                                        onTap: () {
                                          _showDetailDialog(info, studentName);
                                        },
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                          decoration: BoxDecoration(
                                            color: colors['bg'],
                                            borderRadius: BorderRadius.circular(10),
                                            border: Border.all(color: colors['text']!.withOpacity(0.25)),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text(
                                                info.status,
                                                style: TextStyle(
                                                  fontWeight: FontWeight.w900,
                                                  color: colors['text'],
                                                  fontSize: 12,
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Text(
                                                info.subjectCode,
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w800,
                                                  color: Color(0xFF374151),
                                                  fontSize: 11,
                                                ),
                                              ),
                                              const SizedBox(width: 6),
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                decoration: BoxDecoration(
                                                  color: Colors.white.withOpacity(0.7),
                                                  borderRadius: BorderRadius.circular(6),
                                                ),
                                                child: Text(
                                                  info.slot,
                                                  style: const TextStyle(
                                                    fontSize: 10,
                                                    color: Color(0xFF6B7280),
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      );
                                    }).toList(),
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

  // ===========================================================================
  // MAIN BUILD METHOD
  // ===========================================================================
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ResponsiveBuilder.isDesktop(context) ? Theme.of(context).scaffoldBackgroundColor : Theme.of(context).cardColor,
      body: ResponsiveBuilder(
        mobileBuilder: (context, constraints) => _buildMobileLayout(),
        desktopBuilder: (context, constraints) => _buildDesktopLayout(),
      ),
    );
  }

  // ===========================================================================
  // DESKTOP LAYOUT
  // ===========================================================================
  Widget _buildDesktopLayout() {
    return Column(
      children: [
        const DesktopAppBar(),
        SizedBox(height: kSpacing),
        Expanded(
          child: Container(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.vertical(top: Radius.circular(kBorderRadius)),
              color: Theme.of(context).cardColor,
              border: Border.all(
                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildDesktopHeaderAndFilters(),
                const SizedBox(height: 20),
                _buildStatisticsStrip(isMobile: false),
                const SizedBox(height: 10),
                _buildLegendStrip(),
                const SizedBox(height: 16),
                Expanded(child: _buildSyncedTable()),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDesktopHeaderAndFilters() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppHelper.translate('attendance_report').toSentenceCase(),
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
                color: const Color(0xFF1F2937),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              AppHelper.translate('detailed_student_monitoring_across_subjects').toSentenceCase(),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: const Color(0xFF6B7280),
              ),
            ),
          ],
        ),
        Row(
          children: [
            Obx(
              () => _SoftDropdownButton(
                label: controller.selectedClassroom.value?.name ?? AppHelper.translate('select_class').toSentenceCase(),
                icon: Remix.building_fill,
                color: Theme.of(context).primaryColor,
                isActive: controller.selectedClassroom.value != null,
                onTap: () => _openClassroomSelection(),
              ),
            ),
            const SizedBox(width: 12),
            Obx(
              () => _SoftDropdownButton(
                label: controller.selectedSubject.value?.name ?? AppHelper.translate('all_subjects').toSentenceCase(),
                icon: Remix.book_3_fill,
                color: Theme.of(context).primaryColor,
                isActive: controller.selectedSubject.value != null,
                onTap: () => _openSubjectSelection(), // guarded inside
              ),
            ),
            const SizedBox(width: 12),
            Obx(
              () => _SoftDropdownButton(
                label: _getDateRangeText(),
                icon: Remix.calendar_event_fill,
                color: Theme.of(context).primaryColor,
                isActive: true,
                onTap: _pickDateRange,
              ),
            ),
            const SizedBox(width: 12),
            // ✅ EXPORT EXCEL BUTTON (DESKTOP)
            Obx(() {
              // Hide button completely if there is no data or data is loading
              if (controller.selectedClassroom.value == null || controller.isLoading.value || controller.isFetchingData.value || controller.students.isEmpty) {
                return const SizedBox.shrink();
              }

              return IconButton(
                onPressed: () => controller.exportToExcel(context),
                icon: controller.isExporting.value
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.green),
                      )
                    : const Icon(Remix.file_excel_2_fill, color: Colors.green),
                style: IconButton.styleFrom(
                  backgroundColor: Colors.green.withOpacity(0.1),
                  padding: const EdgeInsets.all(12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                tooltip: AppHelper.translate('export_excel').toSentenceCase(),
              );
            }),
          ],
        ),
      ],
    );
  }

  Widget _buildSyncedTable() {
    return Obx(() {
      if (controller.isLoading.value) return const Center(child: LoadingAnimationWidget());
      if (controller.selectedClassroom.value == null) {
        return _buildEmptyState(AppHelper.translate('please_select_a_class_first').toSentenceCase(), Remix.building_2_line);
      }

      return Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.02),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
          border: Border.all(color: Colors.grey.withOpacity(0.1)),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Column(
            children: [
              // HEADER
              SizedBox(
                height: 50,
                child: Row(
                  children: [
                    _buildFixedHeaderRow(),
                    Expanded(
                      child: SingleChildScrollView(
                        controller: _headerScrollCtrl,
                        scrollDirection: Axis.horizontal,
                        physics: const ClampingScrollPhysics(),
                        child: Row(
                          children: [
                            ..._buildStatsHeaderCells(),
                            ...controller.dateHeaders.map((d) => _buildDateHeaderCell(d)).toList(),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, thickness: 1, color: Color(0xFFF3F4F6)),
              // BODY
              Expanded(
                child: controller.students.isEmpty
                    ? _buildEmptyState(AppHelper.translate('no_students_found').toSentenceCase(), Remix.user_unfollow_line)
                    : controller.isFetchingData.value
                    ? const Center(child: LoadingAnimationWidget())
                    : SingleChildScrollView(
                        scrollDirection: Axis.vertical,
                        physics: const BouncingScrollPhysics(),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              decoration: BoxDecoration(
                                color: Colors.white,
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.03),
                                    offset: const Offset(2, 0),
                                    blurRadius: 5,
                                  ),
                                ],
                              ),
                              child: Column(
                                children: List.generate(controller.students.length, (index) {
                                  final h = _calculateRowHeight(controller.students[index].id ?? '');
                                  return _buildFixedStudentRow(controller.students[index], index, h);
                                }),
                              ),
                            ),
                            Expanded(
                              child: SingleChildScrollView(
                                controller: _bodyScrollCtrl,
                                scrollDirection: Axis.horizontal,
                                physics: const ClampingScrollPhysics(),
                                child: Column(
                                  children: List.generate(controller.students.length, (index) {
                                    final h = _calculateRowHeight(controller.students[index].id ?? '');
                                    return _buildAttendanceDateRow(controller.students[index], index, h);
                                  }),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
              ),
            ],
          ),
        ),
      );
    });
  }

  // --- Fixed Left Section (Name ONLY) ---
  Widget _buildFixedHeaderRow() {
    return Container(
      width: widthName,
      height: 50,
      decoration: BoxDecoration(
        color: const Color(0xFFF9FAFB),
        border: Border(right: BorderSide(color: Colors.grey.withOpacity(0.1))),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            offset: const Offset(2, 0),
            blurRadius: 5,
          ),
        ],
      ),
      child: _headerTextCell(AppHelper.translate('student_name').toUpperCase(), widthName, alignLeft: true),
    );
  }

  Widget _buildFixedStudentRow(user, int index, double height) {
    final bgColor = index % 2 == 0 ? Colors.white : const Color(0xFFF9FAFB);
    return Container(
      width: widthName,
      height: height,
      decoration: BoxDecoration(
        color: bgColor,
        border: Border(
          bottom: BorderSide(color: Colors.grey.withOpacity(0.05)),
          right: BorderSide(color: Colors.grey.withOpacity(0.1)),
        ),
      ),
      child: Container(
        width: widthName,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            ImageWidget(
              imageUrl: user.image,
              initialFontSize: 11,
              bgColor: AppHelper.getBgImageColor(user.id),
              initial: AppHelper.getInitials(user.name),
              height: 30,
              width: 30,
              borderRadius: 30,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                user.name ?? '-',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF1F2937)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --- Helpers for Cells ---
  Widget _headerTextCell(String text, double w, {bool alignLeft = false, Color? color}) {
    return Container(
      width: w,
      alignment: alignLeft ? Alignment.centerLeft : Alignment.center,
      padding: alignLeft ? const EdgeInsets.only(left: 16) : EdgeInsets.zero,
      child: Text(
        text,
        style: TextStyle(
          fontWeight: FontWeight.bold,
          fontSize: 11,
          color: color ?? const Color(0xFF9CA3AF),
        ),
      ),
    );
  }

  Widget _statCell(String text, double w, Color textColor) {
    return Container(
      width: w,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        border: Border(left: BorderSide(color: Colors.grey.withOpacity(0.05))),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: text == '0' ? Colors.grey.shade300 : textColor,
        ),
      ),
    );
  }

  List<Widget> _buildStatsHeaderCells() {
    return [
      _headerTextCell("P", widthStat, color: Colors.green),
      _headerTextCell("A", widthStat, color: Colors.red),
      _headerTextCell("S", widthStat, color: Colors.orange),
      _headerTextCell("Pe", widthStat, color: Colors.blue),
      _headerTextCell("%", widthPercent),
    ];
  }

  Widget _buildDateHeaderCell(DateTime date) {
    final isToday = DateFormat('yyyyMMdd').format(date) == DateFormat('yyyyMMdd').format(DateTime.now());
    return Container(
      width: colDateWidth,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: isToday ? const Color(0xFFEFF6FF) : const Color(0xFFF9FAFB),
        border: Border(left: BorderSide(color: Colors.grey.withOpacity(0.05))),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            DateFormat('dd').format(date),
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 13,
              color: isToday ? const Color(0xFF2563EB) : const Color(0xFF374151),
            ),
          ),
          Text(
            DateFormat('MMM').format(date),
            style: TextStyle(
              fontSize: 10,
              color: isToday ? const Color(0xFF60A5FA) : const Color(0xFF9CA3AF),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAttendanceDateRow(user, int index, double height) {
    final stats = controller.getStudentStats(user.id ?? '');
    return Container(
      height: height,
      color: index % 2 == 0 ? Colors.white : const Color(0xFFF9FAFB),
      child: Row(
        children: [
          _statCell(stats.present.toString(), widthStat, Colors.green.shade700),
          _statCell(stats.absent.toString(), widthStat, Colors.red.shade700),
          _statCell(stats.sick.toString(), widthStat, Colors.orange.shade800),
          _statCell(stats.permission.toString(), widthStat, Colors.blue.shade700),
          SizedBox(
            width: widthPercent,
            child: Center(child: _PercentageBadge(percent: stats.percent, isCompact: true)),
          ),
          ...controller.dateHeaders.map((date) {
            final dateKey = controller.getDateKey(date);
            final items = controller.studentAttendanceMap[user.id]?[dateKey];

            return Container(
              width: colDateWidth,
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              decoration: BoxDecoration(
                border: Border(left: BorderSide(color: Colors.grey.withOpacity(0.05))),
              ),
              child: items == null || items.isEmpty
                  ? Container(
                      width: 4,
                      height: 4,
                      decoration: const BoxDecoration(color: Color(0xFFE5E7EB), shape: BoxShape.circle),
                    )
                  : Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: items
                          .map(
                            (i) => InkWell(
                              hoverColor: Colors.transparent,
                              splashColor: Colors.transparent,
                              onTap: () => _showDetailDialog(i, user.name ?? AppHelper.translate('student').toSentenceCase()),
                              child: _AttendanceTextRow(info: i),
                            ),
                          )
                          .toList(),
                    ),
            );
          }).toList(),
        ],
      ),
    );
  }

  // ===========================================================================
  // MOBILE LAYOUT
  // ===========================================================================
  Widget _buildMobileLayout() {
    return Column(
      children: [
        const MobileAppbar(),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          color: Colors.white,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: EdgeInsets.zero,
                physics: const BouncingScrollPhysics(),
                child: Row(
                  children: [
                    Obx(
                      () => _SoftDropdownButton(
                        label: controller.selectedClassroom.value?.name ?? AppHelper.translate('class').toSentenceCase(),
                        icon: Remix.building_line,
                        color: const Color(0xFF6366F1),
                        onTap: () => _openClassroomSelection(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Obx(
                      () => _SoftDropdownButton(
                        label: controller.selectedSubject.value?.name ?? AppHelper.translate('subject').toSentenceCase(),
                        icon: Remix.book_3_line,
                        color: const Color(0xFFF59E0B),
                        isActive: controller.selectedSubject.value != null,
                        onTap: () => _openSubjectSelection(), // guarded inside
                      ),
                    ),
                    const SizedBox(width: 8),
                    Obx(
                      () => _SoftDropdownButton(
                        label: _getDateRangeText(short: true),
                        icon: Remix.calendar_line,
                        color: const Color(0xFF14B8A6),
                        isActive: true,
                        onTap: _pickDateRange,
                      ),
                    ),
                    const SizedBox(width: 8),
                    // ✅ EXPORT EXCEL BUTTON (MOBILE)
                    Obx(() {
                      // Hide button completely if there is no data or data is loading
                      if (controller.selectedClassroom.value == null || controller.isLoading.value || controller.isFetchingData.value || controller.students.isEmpty) {
                        return const SizedBox.shrink();
                      }

                      return IconButton(
                        onPressed: () => controller.exportToExcel(context),
                        icon: controller.isExporting.value
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.green),
                              )
                            : const Icon(Remix.file_excel_2_fill, color: Colors.green, size: 20),
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.green.withOpacity(0.1),
                          padding: const EdgeInsets.all(10),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        tooltip: AppHelper.translate('export_excel').toSentenceCase(),
                      );
                    }),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              _buildStatisticsStrip(isMobile: true),
              const SizedBox(height: 12),
              _buildLegendStrip(),
            ],
          ),
        ),
        Expanded(
          child: Obx(() {
            if (controller.isLoading.value) return const Center(child: LoadingAnimationWidget());
            if (controller.students.isEmpty) return _buildEmptyState(AppHelper.translate('no_data').toSentenceCase(), Remix.inbox_line);

            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
              itemCount: controller.students.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final student = controller.students[index];
                final stats = controller.getStudentStats(student.id ?? '');

                // ✅ Tap student card -> bottomsheet with all dates
                return InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => _openStudentAttendanceDetailSheet(student),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey.withOpacity(0.1)),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.01),
                          blurRadius: 4,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        ImageWidget(
                          imageUrl: student.image,
                          bgColor: AppHelper.getBgImageColor(student.id),
                          initial: AppHelper.getInitials(student.name),
                          height: 40,
                          width: 40,
                          borderRadius: 30,
                        ),

                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                student.name ?? '-',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                  color: Color(0xFF1F2937),
                                ),
                              ),
                              const SizedBox(height: 8),
                              _buildStatDots(stats.present, stats.absent, stats.sick, stats.permission),
                            ],
                          ),
                        ),
                        _PercentageBadge(percent: stats.percent, isLarge: true),
                      ],
                    ),
                  ),
                );
              },
            );
          }),
        ),
      ],
    );
  }

  Widget _buildStatisticsStrip({required bool isMobile}) {
    return Obx(() {
      if (controller.subjectGlobalStats.isEmpty) return const SizedBox.shrink();

      // ✅ Stable ordering (sorted by subject name)
      final statsList = controller.subjectGlobalStats.values.toList()..sort((a, b) => a.subjectCode.compareTo(b.subjectCode));

      return SizedBox(
        height: 82,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          itemCount: statsList.length,
          separatorBuilder: (_, __) => const SizedBox(width: 12),
          itemBuilder: (ctx, idx) {
            final stats = statsList[idx];

            return Container(
              width: 210,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.withOpacity(0.15)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              stats.subjectName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                                color: Color(0xFF374151),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              "${stats.subjectCode} • ${stats.totalSessions} ${AppHelper.translate('sessions').toSentenceCase()}",
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 10,
                                color: Color(0xFF9CA3AF),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      _PercentageBadge(
                        percent: stats.presencePercentage * 100,
                        isCompact: true,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _buildStatDots(stats.present, stats.absent, stats.sick, stats.permission),
                ],
              ),
            );
          },
        ),
      );
    });
  }

  Widget _buildLegendStrip() {
    return Obx(() {
      if (controller.subjectGlobalStats.isEmpty) return const SizedBox.shrink();
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        child: Row(
          children: [
            _legendItem(AppHelper.translate('present').toSentenceCase(), Colors.green),
            _legendDivider(),
            _legendItem(AppHelper.translate('absent').toSentenceCase(), Colors.red),
            _legendDivider(),
            _legendItem(AppHelper.translate('sick').toSentenceCase(), Colors.orange),
            _legendDivider(),
            _legendItem(AppHelper.translate('permission').toSentenceCase(), Colors.blue),
          ],
        ),
      );
    });
  }

  Widget _legendItem(String label, Color color) {
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        const Text(
          "",
          style: TextStyle(fontSize: 12),
        ),
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: Color(0xFF4B5563),
          ),
        ),
      ],
    );
  }

  Widget _legendDivider() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12),
      width: 1,
      height: 12,
      color: Colors.grey.withOpacity(0.3),
    );
  }

  Widget _buildStatDots(int p, int a, int s, int pe) {
    return Row(
      children: [
        _dotStat("P", p, Colors.green),
        const SizedBox(width: 8),
        _dotStat("A", a, Colors.red),
        const SizedBox(width: 8),
        _dotStat("S", s, Colors.orange),
        const SizedBox(width: 8),
        _dotStat("Pe", pe, Colors.blue),
      ],
    );
  }

  Widget _dotStat(String lbl, int count, Color color) {
    return Row(
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          "$lbl:$count",
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: Colors.grey.shade600,
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyState(String msg, IconData icon) => Center(
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, size: 40, color: Colors.grey.withOpacity(0.3)),
        const SizedBox(height: 12),
        Text(msg, style: TextStyle(color: Colors.grey.withOpacity(0.5))),
      ],
    ),
  );

  // --- Classroom Selection ---
  void _openClassroomSelection() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      useRootNavigator: true,
      builder: (context) => Container(
        height: MediaQuery.of(context).size.height * 0.75,
        decoration: const BoxDecoration(
          color: Color(0xFFF9FAFB),
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 12),
            Container(
              width: 50,
              height: 5,
              decoration: BoxDecoration(color: Colors.grey.withOpacity(0.3), borderRadius: BorderRadius.circular(2.5)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(color: Colors.blue.withOpacity(0.1), shape: BoxShape.circle),
                    child: Icon(Remix.building_fill, color: Theme.of(context).primaryColor, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    AppHelper.translate('select_classroom').toSentenceCase(),
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: Color(0xFF1F2937)),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                itemCount: controller.classrooms.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (ctx, idx) {
                  final classroom = controller.classrooms[idx];
                  final isSelected = controller.selectedClassroom.value?.id == classroom.id;
                  return _buildSelectionItem(
                    title: classroom.name ?? AppHelper.translate('unknown').toSentenceCase(),
                    imageUrl: classroom.image,
                    icon: Remix.community_line,
                    isSelected: isSelected,
                    onTap: () {
                      controller.onClassroomChanged(classroom);
                      Navigator.pop(ctx);
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --- Subject Selection ---
  void _openSubjectSelection() {
    // ✅ Guard: show info if classroom not selected
    if (controller.selectedClassroom.value == null) {
      _showSelectClassFirstInfo();
      return;
    }

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      useRootNavigator: true,
      builder: (context) => Container(
        height: MediaQuery.of(context).size.height * 0.75,
        decoration: const BoxDecoration(
          color: Color(0xFFF9FAFB),
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 12),
            Container(
              width: 50,
              height: 5,
              decoration: BoxDecoration(color: Colors.grey.withOpacity(0.3), borderRadius: BorderRadius.circular(2.5)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(color: Colors.orange.withOpacity(0.1), shape: BoxShape.circle),
                    child: const Icon(Remix.book_3_fill, color: Colors.orange, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    AppHelper.translate('filter_subject').toSentenceCase(),
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: Color(0xFF1F2937)),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
              child: InkWell(
                onTap: () {
                  controller.onSubjectChanged(null);
                  Navigator.pop(context);
                },
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.grey.withOpacity(0.2)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Remix.close_circle_line, color: Colors.red, size: 18),
                      const SizedBox(width: 8),
                      Text(
                        AppHelper.translate('clear_filter').toSentenceCase(),
                        style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                itemCount: controller.subjects.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (ctx, idx) {
                  final subject = controller.subjects[idx];
                  final isSelected = controller.selectedSubject.value?.id == subject.id;
                  return _buildSelectionItem(
                    title: subject.name ?? AppHelper.translate('unknown').toSentenceCase(),
                    subtitle: subject.code != null ? "${AppHelper.translate('code').toSentenceCase()}: ${subject.code}" : null,
                    imageUrl: subject.image,
                    icon: Remix.book_mark_line,
                    isSelected: isSelected,
                    onTap: () {
                      controller.onSubjectChanged(subject);
                      Navigator.pop(ctx);
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSelectionItem({
    required String title,
    String? subtitle,
    String? imageUrl,
    required IconData icon,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      hoverColor: Colors.transparent,
      splashColor: Colors.transparent,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? Theme.of(context).primaryColor : Colors.grey.withOpacity(0.1),
            width: isSelected ? 2 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.03),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                color: Colors.grey.shade100,
                image: imageUrl != null && imageUrl.isNotEmpty
                    ? DecorationImage(
                        image: NetworkImage(imageUrl),
                        fit: BoxFit.cover,
                      )
                    : null,
              ),
              child: imageUrl == null || imageUrl.isEmpty ? Icon(icon, color: Colors.grey.shade400) : null,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                      color: isSelected ? Theme.of(context).primaryColor : const Color(0xFF374151),
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: const TextStyle(fontSize: 12, color: Color(0xFF9CA3AF)),
                    ),
                  ],
                ],
              ),
            ),
            if (isSelected)
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Theme.of(context).primaryColor,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Remix.check_line, size: 16, color: Colors.white),
              ),
          ],
        ),
      ),
    );
  }

  String _getDateRangeText({bool short = false}) {
    final range = controller.selectedDateRange.value;
    if (range == null) return AppHelper.translate('date_range').toSentenceCase();
    final fmt = short ? DateFormat('d MMM') : DateFormat('MMM dd');
    return "${fmt.format(range.start)} - ${fmt.format(range.end)}";
  }

  Color _generateAvatarColor(String name) {
    final colors = [
      const Color(0xFF6366F1),
      const Color(0xFFEC4899),
      const Color(0xFFF59E0B),
      const Color(0xFF14B8A6),
      const Color(0xFF8B5CF6),
    ];
    return colors[name.length % colors.length];
  }
}

// -----------------------------------------------------------------------------
// MICRO WIDGETS
// -----------------------------------------------------------------------------

class _SoftDropdownButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  final bool isActive;

  const _SoftDropdownButton({
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
    this.isActive = false,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isActive ? color.withOpacity(0.1) : Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isActive ? color.withOpacity(0.3) : Colors.grey.withOpacity(0.2),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: isActive ? color : Colors.grey),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: isActive ? color : const Color(0xFF374151),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AttendanceTextRow extends StatelessWidget {
  final AttendanceInfo info;
  const _AttendanceTextRow({required this.info});

  @override
  Widget build(BuildContext context) {
    final colors = _getSoftColors(info.status);
    final bgColor = colors['bg']!;
    final textColor = colors['text']!;

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 2.0),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: Colors.grey.withOpacity(0.2)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 2,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: IntrinsicHeight(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: 24,
              decoration: BoxDecoration(
                color: bgColor,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(5),
                  bottomLeft: Radius.circular(5),
                ),
              ),
              alignment: Alignment.center,
              child: Text(
                info.status,
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  color: textColor,
                  fontSize: 10,
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Row(
                    children: [
                      Text(
                        info.subjectCode,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF374151),
                          fontSize: 10,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF3F4F6),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          info.slot,
                          style: const TextStyle(
                            color: Color(0xFF6B7280),
                            fontSize: 9,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  final String status;
  final String rawStatus;
  const _StatusChip({required this.status, required this.rawStatus});

  @override
  Widget build(BuildContext context) {
    final colors = _getSoftColors(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: colors['bg'], borderRadius: BorderRadius.circular(8)),
      child: Text(
        rawStatus.toSentenceCase(),
        style: TextStyle(color: colors['text'], fontWeight: FontWeight.bold, fontSize: 12),
      ),
    );
  }
}

class _PercentageBadge extends StatelessWidget {
  final double percent;
  final bool isLarge;
  final bool isCompact;
  const _PercentageBadge({required this.percent, this.isLarge = false, this.isCompact = false});

  @override
  Widget build(BuildContext context) {
    Color c = percent >= 80 ? const Color(0xFF059669) : (percent >= 50 ? const Color(0xFFD97706) : const Color(0xFFDC2626));
    Color bg = percent >= 80 ? const Color(0xFFD1FAE5) : (percent >= 50 ? const Color(0xFFFEF3C7) : const Color(0xFFFEE2E2));

    if (isCompact) {
      return Text(
        "${percent.toStringAsFixed(0)}%",
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: c),
      );
    }

    return Container(
      padding: EdgeInsets.symmetric(horizontal: isLarge ? 8 : 4, vertical: isLarge ? 4 : 1),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        "${percent.toStringAsFixed(0)}%",
        style: TextStyle(fontSize: isLarge ? 12 : 9, fontWeight: FontWeight.bold, color: c),
      ),
    );
  }
}

Map<String, Color> _getSoftColors(String status) {
  switch (status) {
    case 'P':
      return {'bg': const Color(0xFFF0FDF4), 'text': const Color(0xFF16A34A)};
    case 'A':
      return {'bg': const Color(0xFFFEF2F2), 'text': const Color(0xFFDC2626)};
    case 'S':
      return {'bg': const Color(0xFFFFFBEB), 'text': const Color(0xFFD97706)};
    case 'Pe':
      return {'bg': const Color(0xFFEFF6FF), 'text': const Color(0xFF2563EB)};
    default:
      return {'bg': const Color(0xFFF9FAFB), 'text': const Color(0xFF6B7280)};
  }
}
