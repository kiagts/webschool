import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:excel/excel.dart' as excel_package;
import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/attendance/subject_attendance_model.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/ui/app_modal.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import 'package:flutter_date_range_picker/flutter_date_range_picker.dart' as drp;

import '../controllers/subject_attendance_admin_view_controller.dart';

class SubjectAttendanceAdminViewScreen extends StatefulWidget {
  final ClassroomModel classroom;
  const SubjectAttendanceAdminViewScreen({super.key, required this.classroom});

  @override
  State<SubjectAttendanceAdminViewScreen> createState() => _SubjectAttendanceAdminViewScreenState();
}

class _SubjectAttendanceAdminViewScreenState extends State<SubjectAttendanceAdminViewScreen> with TickerProviderStateMixin {
  late SubjectAttendanceAdminViewController controller;
  Rxn<UserModel> get user => Get.find<UserController>().userData;

  bool isExporting = false;
  final ScrollController _contentScrollController = ScrollController();

  // --- Dynamic Color Getters ---
  bool get _isDark => Theme.of(context).brightness == Brightness.dark;

  Color get _bgPresent => _isDark ? Colors.green.withOpacity(0.15) : const Color(0xFFE8F5E9);
  Color get _iconPresent => const Color(0xFF66BB6A);

  Color get _bgAbsent => _isDark ? Colors.red.withOpacity(0.15) : const Color(0xFFFFEBEE);
  Color get _iconAbsent => const Color(0xFFEF5350);

  Color get _bgPerm => _isDark ? Colors.blue.withOpacity(0.15) : const Color(0xFFE3F2FD);
  Color get _iconPerm => const Color(0xFF42A5F5);

  Color get _bgSick => _isDark ? Colors.orange.withOpacity(0.15) : const Color(0xFFFFF3E0);
  Color get _iconSick => const Color(0xFFFFA726);

  Color get _iconNa => const Color(0xFFBDBDBD);
  Color get _textPrimary => Theme.of(context).colorScheme.onSurface;
  Color get _textSecondary => Theme.of(context).colorScheme.onSurface.withOpacity(0.6);

  @override
  void initState() {
    super.initState();
    controller = Get.put(SubjectAttendanceAdminViewController(classroom: widget.classroom), tag: widget.classroom.id);
  }

  @override
  void dispose() {
    _contentScrollController.dispose();
    Get.delete<SubjectAttendanceAdminViewController>(tag: widget.classroom.id);
    super.dispose();
  }

  // --- Logic Functions ---

  Future<void> _pickDateRange(BuildContext context) async {
    drp.DateRange? pickDateRange = await drp.showDateRangePickerModalDialog(
      context: context,
      footerBuilder: ({selectedDateRange}) {
        return Row(
          children: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(AppHelper.translate('close').toTitleCase()),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(selectedDateRange),
              child: Text(AppHelper.translate('confirm').toTitleCase()),
            ),
          ],
        );
      },
      builder: (context, onDateRangeChanged) => drp.DateRangePickerWidget(
        doubleMonth: ResponsiveBuilder.isDesktop(context),
        initialDateRange: controller.selectedDateRange.value ?? drp.DateRange(DateTime.now().subtract(const Duration(days: 30)), DateTime.now()),
        onDateRangeChanged: (drp.DateRange? newRange) {
          if (newRange != null) {
            onDateRangeChanged(newRange);
          }
        },
        theme: drp.CalendarTheme(
          selectedColor: Theme.of(context).primaryColor,
          inRangeColor: Theme.of(context).primaryColor.withOpacity(0.2),
          inRangeTextStyle: TextStyle(color: Theme.of(context).primaryColor),
          selectedTextStyle: const TextStyle(color: Colors.white),
          todayTextStyle: TextStyle(fontWeight: FontWeight.bold, color: Theme.of(context).primaryColor),
          disabledTextStyle: TextStyle(color: _textPrimary),
          defaultTextStyle: TextStyle(color: _textPrimary),
          radius: 8,
          tileSize: 40,
        ),
        quickDateRanges: ResponsiveBuilder.isMobile(context)
            ? []
            : [
                drp.QuickDateRange(dateRange: null, label: "All Time"),
                drp.QuickDateRange(
                  label: 'Last 7 days',
                  dateRange: drp.DateRange(DateTime.now().subtract(const Duration(days: 7)), DateTime.now()),
                ),
                drp.QuickDateRange(
                  label: 'Last 30 days',
                  dateRange: drp.DateRange(DateTime.now().subtract(const Duration(days: 30)), DateTime.now()),
                ),
              ],
        maximumDateRangeLength: 365,
        minimumDateRangeLength: 1,
      ),
    );

    if (pickDateRange != null || controller.selectedDateRange.value != null) {
      controller.selectedDateRange.value = pickDateRange;
      controller.getAttendance();
    }
  }

  void _openSubjectPicker() {
    AppModal.show(
      context: context,
      builder: (context) {
        return Container(
          constraints: const BoxConstraints(maxHeight: 500, maxWidth: 500),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppHelper.translate('select_subject').toTitleCase(),
                style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: Obx(
                  () => controller.subjects.isEmpty
                      ? Center(child: Text(AppHelper.translate('no_data')))
                      : ListView.separated(
                          padding: EdgeInsets.zero,
                          itemCount: controller.subjects.length,
                          separatorBuilder: (_, __) => Divider(height: 1, color: Theme.of(context).dividerColor),
                          itemBuilder: (context, index) {
                            final subject = controller.subjects[index];
                            final isSelected = controller.selectedSubject.value?.id == subject.id;
                            return ListTile(
                              contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              tileColor: isSelected ? Theme.of(context).primaryColor.withOpacity(0.1) : null,
                              leading: Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: isSelected ? Theme.of(context).primaryColor : (_isDark ? Colors.grey[800] : Colors.grey[100]),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  Remix.book_3_line,
                                  size: 18,
                                  color: isSelected ? Colors.white : Colors.grey[600],
                                ),
                              ),
                              title: Text(
                                subject.name ?? '',
                                style: TextStyle(
                                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                                  color: isSelected ? Theme.of(context).primaryColor : _textPrimary,
                                ),
                              ),
                              onTap: () {
                                controller.selectedSubject.value = subject;
                                controller.getAttendance();
                                Navigator.pop(context);
                              },
                            );
                          },
                        ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showSessionOptions(SubjectAttendanceModel attendance, int index) {
    controller.index.value = index;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.2), blurRadius: 20)],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: Colors.blue.withOpacity(0.1), borderRadius: BorderRadius.circular(14)),
                  child: const Icon(Remix.calendar_event_line, color: Colors.blue, size: 24),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        timestampToString(attendance.dateTime),
                        style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontSize: 18, fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Session Detail',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(color: _textSecondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: _isDark ? Theme.of(context).scaffoldBackgroundColor : Colors.grey[50],
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Theme.of(context).dividerColor),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (attendance.title != null && attendance.title!.isNotEmpty) ...[
                    _buildInfoLabel(AppHelper.translate('title')),
                    const SizedBox(height: 4),
                    Text(
                      attendance.title!,
                      style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15, color: _textPrimary),
                    ),
                    const SizedBox(height: 16),
                  ],
                  if (attendance.note != null && attendance.note!.isNotEmpty) ...[
                    _buildInfoLabel(AppHelper.translate('note')),
                    const SizedBox(height: 4),
                    Text(attendance.note!, style: TextStyle(fontSize: 14, color: _textPrimary)),
                    const SizedBox(height: 16),
                  ],
                  _buildInfoLabel(AppHelper.translate('slots')),
                  const SizedBox(height: 8),
                  _buildSlotPills(attendance),
                ],
              ),
            ),
            const SizedBox(height: 24),
            if (controller.canEditSelectedAttendance.value)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(color: _isDark ? Colors.grey[800] : Colors.grey[100], shape: BoxShape.circle),
                  child: const Icon(EvaIcons.edit2Outline, color: Colors.blueGrey, size: 20),
                ),
                title: Text(
                  AppHelper.translate('edit').toTitleCase(),
                  style: TextStyle(fontWeight: FontWeight.w600, color: _textPrimary),
                ),
                trailing: const Icon(EvaIcons.arrowIosForwardOutline, size: 16, color: Colors.grey),
                onTap: () {
                  Navigator.pop(context);
                  controller.getToEdit(context);
                },
              ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: Colors.red.withOpacity(0.1), shape: BoxShape.circle),
                child: const Icon(EvaIcons.trash2Outline, color: Colors.redAccent, size: 20),
              ),
              title: Text(
                AppHelper.translate('delete').toTitleCase(),
                style: const TextStyle(color: Colors.redAccent, fontWeight: FontWeight.w600),
              ),
              trailing: const Icon(EvaIcons.arrowIosForwardOutline, size: 16, color: Colors.grey),
              onTap: () {
                Navigator.pop(context);
                _confirmDelete(context, attendance.id!);
              },
            ),
            SizedBox(height: MediaQuery.of(context).padding.bottom + 10),
          ],
        ),
      ),
    );
  }

  void viewAttDetails({required SubjectAttendanceModel attendance, required UserModel student}) {
    AppModal.show(
      context: context,
      barrierDismissible: true,
      builder: (p0) {
        return Container(
          margin: EdgeInsets.all(kSpacing),
          constraints: const BoxConstraints(maxWidth: 500),
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      student.name!,
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: _textPrimary),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  _attStatusFullLabel(attendance.attendanceData?[student.id]?['status'] ?? ''),
                ],
              ),
              const SizedBox(height: 20),
              _detailRow(Remix.calendar_line, AppHelper.dateFormat(timestamp: attendance.dateTime ?? Timestamp.now(), format: 'dd MMMM yyyy')),
              const SizedBox(height: 12),
              Row(
                children: [
                  Icon(Remix.time_line, size: 18, color: Colors.grey[400]),
                  const SizedBox(width: 12),
                  Expanded(child: _buildSlotPills(attendance)),
                ],
              ),
              const SizedBox(height: 12),
              _detailRow(Remix.file_text_line, (attendance.attendanceData?[student.id]?['note']) ?? '-'),
            ],
          ),
        );
      },
    );
  }

  // --- Widget Builders ---

  Widget _buildEmptyState() {
    bool noSubjectSelected = controller.selectedSubject.value == null;

    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: noSubjectSelected ? Theme.of(context).primaryColor.withOpacity(0.1) : (_isDark ? Colors.grey[800] : Colors.grey[100]),
              shape: BoxShape.circle,
            ),
            child: Icon(
              noSubjectSelected ? Remix.book_3_line : Remix.calendar_event_line,
              size: 48,
              color: noSubjectSelected ? Theme.of(context).primaryColor : Colors.grey[400],
            ),
          ),
          const SizedBox(height: 20),
          Text(
            noSubjectSelected ? AppHelper.translate('please_select_subject') : AppHelper.translate('no_attendance_record'),
            style: TextStyle(color: _textPrimary, fontSize: 16, fontWeight: FontWeight.w600),
          ),
          if (noSubjectSelected) ...[
            const SizedBox(height: 8),
            Text(
              "Select a subject to view attendance records",
              style: TextStyle(color: _textSecondary, fontSize: 13),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: _openSubjectPicker,
              style: ElevatedButton.styleFrom(
                backgroundColor: Theme.of(context).primaryColor,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              icon: const Icon(Icons.search, size: 18),
              label: Text(AppHelper.translate('select_subject').toTitleCase()),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStatisticsSection(BuildContext context) {
    int totalSessions = controller.listData.length;
    int totalStudents = controller.listStudent.length;

    // Get aggregated stats
    final stats = controller.getAggregatedStats();
    int totalChecks = stats.values.fold(0, (sum, val) => sum + val);

    return LayoutBuilder(
      builder: (context, constraints) {
        bool isMobile = constraints.maxWidth < 800;

        Widget studentStat = _buildStatItem('Students', totalStudents.toString(), Remix.group_line, Colors.blue);
        Widget sessionStat = _buildStatItem('Sessions', totalSessions.toString(), Remix.calendar_check_line, Colors.purple);

        // --- Pie Chart Implementation ---
        Widget pieChartSection = Container(
          padding: const EdgeInsets.all(12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Chart
              SizedBox(
                height: 100,
                width: 100,
                child: CustomPaint(
                  painter: _SimplePieChartPainter(
                    values: [
                      stats['present']!.toDouble(),
                      stats['absent']!.toDouble(),
                      stats['permission']!.toDouble(),
                      stats['sick']!.toDouble(),
                      stats['na']!.toDouble(),
                    ],
                    colors: [
                      _iconPresent,
                      _iconAbsent,
                      _iconPerm,
                      _iconSick,
                      _isDark ? Colors.grey.withOpacity(0.3) : _iconNa.withOpacity(0.5),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 24),
              // Legend
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _buildLegendItem('Present', stats['present']!, totalChecks, _iconPresent),
                  _buildLegendItem('Absent', stats['absent']!, totalChecks, _iconAbsent),
                  _buildLegendItem('Sick', stats['sick']!, totalChecks, _iconSick),
                  _buildLegendItem('Permission', stats['permission']!, totalChecks, _iconPerm),
                  _buildLegendItem('N/A', stats['na']!, totalChecks, _isDark ? Colors.grey : _iconNa.withOpacity(0.5)),
                ],
              ),
            ],
          ),
        );

        return Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 20),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(_isDark ? 0.3 : 0.02),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: isMobile
              ? Column(
                  children: [
                    Row(
                      children: [
                        Expanded(child: studentStat),
                        Container(width: 1, height: 40, color: Theme.of(context).dividerColor),
                        Expanded(child: sessionStat),
                      ],
                    ),
                    Divider(height: 30, color: Theme.of(context).dividerColor),
                    pieChartSection,
                  ],
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    Expanded(child: studentStat),
                    Container(height: 40, width: 1, color: Theme.of(context).dividerColor),
                    Expanded(child: sessionStat),
                    Container(height: 40, width: 1, color: Theme.of(context).dividerColor),
                    Expanded(flex: 2, child: pieChartSection),
                  ],
                ),
        );
      },
    );
  }

  Widget _buildStatItem(String title, String value, IconData icon, Color color, {bool isFullWidth = false}) {
    return Container(
      width: isFullWidth ? double.infinity : null,
      alignment: Alignment.center,
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: _textPrimary),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 14, color: color),
              const SizedBox(width: 6),
              Text(
                title.toUpperCase(),
                style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: _textSecondary, letterSpacing: 0.5),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLegendItem(String label, int value, int total, Color color) {
    double percentage = total > 0 ? (value / total * 100) : 0;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.0),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            "$label: $value (${percentage.toStringAsFixed(1)}%)",
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: _textSecondary),
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderCell(String text, {Color? color, bool alignLeft = false}) {
    return Container(
      height: 60,
      alignment: alignLeft ? Alignment.centerLeft : Alignment.center,
      padding: alignLeft ? const EdgeInsets.only(left: 12) : null,
      child: Text(
        text,
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: color ?? _textPrimary, letterSpacing: 0.5),
      ),
    );
  }

  Widget _buildHeaderCellIcon(IconData icon, Color color) {
    return Container(
      height: 60,
      alignment: Alignment.center,
      child: Icon(icon, size: 20, color: color),
    );
  }

  Widget _buildCell(String text, {bool alignCenter = false, bool isBold = false, bool isMuted = false}) {
    return Container(
      height: 60,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      alignment: alignCenter ? Alignment.center : Alignment.centerLeft,
      child: Text(
        text,
        style: TextStyle(
          fontSize: 13,
          fontWeight: isBold ? FontWeight.w600 : FontWeight.w400,
          color: isMuted ? _textSecondary : _textPrimary,
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }

  Widget _buildStatCell(String value, Color color) {
    return Container(
      height: 60,
      alignment: Alignment.center,
      child: Text(
        value,
        style: TextStyle(fontWeight: FontWeight.bold, color: color, fontSize: 13),
      ),
    );
  }

  Widget _detailRow(IconData icon, String text) {
    return Row(
      children: [
        Icon(icon, size: 18, color: Colors.grey[400]),
        const SizedBox(width: 12),
        Expanded(
          child: Text(text, style: TextStyle(fontSize: 14, color: _textPrimary)),
        ),
      ],
    );
  }

  Widget _attStatusIcon(String status) {
    IconData icon;
    Color color;
    Color bgColor;
    String tooltip;
    switch (status) {
      case 'present':
        icon = Icons.check_circle;
        color = _iconPresent;
        bgColor = _bgPresent;
        tooltip = 'Present';
        break;
      case 'absent':
        icon = Icons.cancel;
        color = _iconAbsent;
        bgColor = _bgAbsent;
        tooltip = 'Absent';
        break;
      case 'permission':
        icon = Icons.info;
        color = _iconPerm;
        bgColor = _bgPerm;
        tooltip = 'Permission';
        break;
      case 'sick':
        icon = Icons.medication;
        color = _iconSick;
        bgColor = _bgSick;
        tooltip = 'Sick';
        break;
      default:
        icon = Icons.remove_circle_outline;
        color = _iconNa;
        bgColor = _isDark ? Colors.grey[800]! : Colors.grey.shade50;
        tooltip = 'N/A';
    }
    return Tooltip(
      message: tooltip,
      child: Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(color: bgColor.withOpacity(0.8), shape: BoxShape.circle),
        child: Icon(icon, size: 16, color: color),
      ),
    );
  }

  Widget _attStatusFullLabel(String status) {
    Color color;
    Color bg;
    String text;
    switch (status) {
      case 'present':
        color = _iconPresent;
        bg = _bgPresent;
        text = 'Present';
        break;
      case 'absent':
        color = _iconAbsent;
        bg = _bgAbsent;
        text = 'Absent';
        break;
      case 'permission':
        color = _iconPerm;
        bg = _bgPerm;
        text = 'Permission';
        break;
      case 'sick':
        color = _iconSick;
        bg = _bgSick;
        text = 'Sick';
        break;
      default:
        color = Colors.grey;
        bg = _isDark ? Colors.grey[800]! : Colors.grey.shade100;
        text = '-';
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8)),
      child: Text(
        text,
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: color),
      ),
    );
  }

  Widget _buildInfoLabel(String text) {
    return Text(
      text.toUpperCase(),
      style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: _textSecondary, letterSpacing: 0.5),
    );
  }

  Widget _buildSlotPills(SubjectAttendanceModel attendance) {
    String slotsString = controller.formatSlots(attendance, context);
    if (slotsString.isEmpty) return Text("-", style: TextStyle(color: _textPrimary));
    List<String> slots = slotsString.split(',').map((e) => e.trim()).toList();
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: slots.map((slot) {
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: Theme.of(context).primaryColor.withOpacity(0.15),
            borderRadius: BorderRadius.circular(50),
            border: Border.all(color: Theme.of(context).primaryColor.withOpacity(0.3)),
          ),
          child: Text(
            slot,
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Theme.of(context).primaryColor),
          ),
        );
      }).toList(),
    );
  }

  void _confirmDelete(BuildContext context, String attendanceId) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Theme.of(context).cardColor,
        title: Text(AppHelper.translate('delete_confirmation'), style: TextStyle(color: _textPrimary)),
        content: Text(AppHelper.translate('delete_item_confirmation'), style: TextStyle(color: _textSecondary)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(AppHelper.translate('cancel'))),
          TextButton(
            onPressed: () {
              controller.deleteAttendance(context, attendanceId);
              Navigator.pop(dialogContext);
            },
            child: Text(AppHelper.translate('delete'), style: const TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  void exportToExcel() async {
    if (isExporting) return;
    setState(() => isExporting = true);

    try {
      final excel = excel_package.Excel.createExcel();
      final String defaultSheet = excel.getDefaultSheet()!;
      excel.rename(defaultSheet, 'Attendance');
      final excel_package.Sheet sheet = excel['Attendance'];

      // --- 1. Define Styles ---

      // Define the border object once to reuse it (Soft Gray #D3D3D3)
      final softBorder = excel_package.Border(
        borderStyle: excel_package.BorderStyle.Thin,
        borderColorHex: excel_package.ExcelColor.fromHexString("#D3D3D3"),
      );

      // Darker border for the header (#A9A9A9)
      final headerBorder = excel_package.Border(
        borderStyle: excel_package.BorderStyle.Thin,
        borderColorHex: excel_package.ExcelColor.fromHexString("#A9A9A9"),
      );

      // Style for Metadata (Class, Subject, Time)
      final metaStyle = excel_package.CellStyle(
        fontFamily: excel_package.getFontFamily(excel_package.FontFamily.Calibri),
        fontSize: 12,
        verticalAlign: excel_package.VerticalAlign.Center,
      );

      // Style for Main Title
      final titleStyle = excel_package.CellStyle(
        fontFamily: excel_package.getFontFamily(excel_package.FontFamily.Calibri),
        fontSize: 18,
        bold: true,
        verticalAlign: excel_package.VerticalAlign.Center,
      );

      // Style for Table Headers (Gray Bg + Darker Borders)
      final tableHeaderStyle = excel_package.CellStyle(
        fontFamily: excel_package.getFontFamily(excel_package.FontFamily.Calibri),
        bold: true,
        horizontalAlign: excel_package.HorizontalAlign.Center,
        verticalAlign: excel_package.VerticalAlign.Center,
        backgroundColorHex: excel_package.ExcelColor.fromHexString("#E0E0E0"), // Light Gray Background
        topBorder: headerBorder,
        bottomBorder: headerBorder,
        leftBorder: headerBorder,
        rightBorder: headerBorder,
      );

      // Style for Data Cells (Soft Borders)
      final dataStyle = excel_package.CellStyle(
        horizontalAlign: excel_package.HorizontalAlign.Center,
        verticalAlign: excel_package.VerticalAlign.Center,
        topBorder: softBorder,
        bottomBorder: softBorder,
        leftBorder: softBorder,
        rightBorder: softBorder,
      );

      // --- 2. Add Top Metadata Information ---

      String subjectName = controller.selectedSubject.value?.name ?? 'Unknown Subject';
      String className = widget.classroom.name ?? '-';
      String generatedTime = DateTime.now().toString().split('.')[0];

      // Row 0: Title
      var titleCell = sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 0));
      titleCell.value = excel_package.TextCellValue("Attendance Record");
      titleCell.cellStyle = titleStyle;
      sheet.setRowHeight(0, 30.0);

      // Row 1: Class
      var classCell = sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 1));
      classCell.value = excel_package.TextCellValue("Class: $className");
      classCell.cellStyle = metaStyle;

      // Row 2: Subject
      var subjectCell = sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 2));
      subjectCell.value = excel_package.TextCellValue("Subject: $subjectName");
      subjectCell.cellStyle = metaStyle;

      // Row 3: Generated At
      var timeCell = sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 3));
      timeCell.value = excel_package.TextCellValue("Generated at: $generatedTime");
      timeCell.cellStyle = metaStyle;

      // --- 3. Build Table Headers (Row 5) ---
      int headerRowIndex = 5;

      List<String> headers = [AppHelper.translate('no').toTitleCase(), AppHelper.translate('name').toTitleCase()];

      for (var attendance in controller.listData) {
        headers.add('${timestampToString(attendance.dateTime)}\n(${controller.formatSlots(attendance, context)})');
      }

      headers.addAll(['Total P', 'Total A', 'Total Pe', 'Total S']);

      sheet.setRowHeight(headerRowIndex, 35.0);
      for (var i = 0; i < headers.length; i++) {
        var cell = sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: i, rowIndex: headerRowIndex));
        cell.value = excel_package.TextCellValue(headers[i]);
        cell.cellStyle = tableHeaderStyle;
      }

      // --- 4. Process Student Data (Row 6+) ---
      int rowIndex = headerRowIndex + 1;

      for (int i = 0; i < controller.listStudent.length; i++) {
        UserModel student = controller.listStudent[i];

        sheet.setRowHeight(rowIndex, 25.0); // Set Row Height

        int countP = 0, countA = 0, countPe = 0, countS = 0;

        // Column 0: No
        var cellNo = sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: rowIndex));
        cellNo.value = excel_package.TextCellValue((i + 1).toString());
        cellNo.cellStyle = dataStyle;

        // Column 1: Name
        var cellName = sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: rowIndex));
        cellName.value = excel_package.TextCellValue(student.name ?? '');
        cellName.cellStyle = dataStyle.copyWith(horizontalAlignVal: excel_package.HorizontalAlign.Left);

        // Columns 2...N: Session Statuses
        int colIndex = 2;
        for (var att in controller.listData) {
          String rawStatus = att.attendanceData?[student.id]?['status'] ?? '';
          String shortStatus = '-';

          switch (rawStatus) {
            case 'present':
              shortStatus = 'P';
              countP++;
              break;
            case 'absent':
              shortStatus = 'A';
              countA++;
              break;
            case 'permission':
              shortStatus = 'Pe';
              countPe++;
              break;
            case 'sick':
              shortStatus = 'S';
              countS++;
              break;
            default:
              shortStatus = '-';
          }

          var cellStatus = sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: colIndex, rowIndex: rowIndex));
          cellStatus.value = excel_package.TextCellValue(shortStatus);
          cellStatus.cellStyle = dataStyle;
          colIndex++;
        }

        // Columns N+1...: Totals
        var totals = [countP, countA, countPe, countS];
        for (int t = 0; t < totals.length; t++) {
          var cellTot = sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: colIndex + t, rowIndex: rowIndex));
          cellTot.value = excel_package.IntCellValue(totals[t]);
          cellTot.cellStyle = dataStyle;
        }

        rowIndex++;
      }

      // --- 5. Save File ---
      final fileBytes = excel.save();
      if (fileBytes != null) {
        String fileName = 'Attendance_${controller.selectedSubject.value?.name ?? "Export"}_${DateTime.now().millisecondsSinceEpoch}';
        Uint8List uint8list = Uint8List.fromList(fileBytes);

        if (kIsWeb) {
          await FileSaver.instance.saveFile(name: fileName, bytes: uint8list, fileExtension: 'xlsx', mimeType: MimeType.microsoftExcel);
        } else {
          await FileSaver.instance.saveAs(name: fileName, bytes: uint8list, fileExtension: 'xlsx', mimeType: MimeType.microsoftExcel);
        }
        AppSnackbar.success(context, AppHelper.translate('file_exported_successfully'));
      }
    } catch (e) {
      debugPrint("Export Error: $e");
      AppSnackbar.error(context, AppHelper.translate('failed_to_export_excel'));
    } finally {
      setState(() => isExporting = false);
    }
  }

  String timestampToString(Timestamp? timestamp) {
    return AppHelper.dateFormat(timestamp: timestamp ?? Timestamp.now(), format: 'd MMM');
  }

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: Padding(
            padding: const EdgeInsets.all(8.0),
            child: CircleAvatar(
              backgroundColor: Theme.of(context).cardColor,
              child: IconButton(
                icon: Icon(EvaIcons.arrowBackOutline, color: _textPrimary, size: 20),
                onPressed: () => AppRoutes.goBack(context: context),
              ),
            ),
          ),
          centerTitle: true,
          title: Text(
            AppHelper.translate('attendance_record').toTitleCase(),
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: _textPrimary),
          ),
          actions: [
            if (controller.listData.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(right: 16),
                child: IconButton(
                  onPressed: exportToExcel,
                  icon: isExporting ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Remix.file_excel_2_line, color: Colors.green),
                  tooltip: AppHelper.translate('export_to_excel'),
                  style: IconButton.styleFrom(backgroundColor: Theme.of(context).cardColor),
                ),
              ),
          ],
        ),
        body: Container(
          height: double.infinity,
          margin: EdgeInsets.symmetric(
            horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 10),

              // 1. Top Bar
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: _openSubjectPicker,
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        decoration: BoxDecoration(
                          color: Theme.of(context).cardColor,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Theme.of(context).dividerColor),
                          boxShadow: [BoxShadow(color: Colors.black.withOpacity(_isDark ? 0.3 : 0.02), blurRadius: 10, offset: const Offset(0, 2))],
                        ),
                        child: Row(
                          children: [
                            Icon(Remix.book_3_line, size: 18, color: Theme.of(context).primaryColor),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                controller.selectedSubject.value?.name ?? AppHelper.translate('select_subject'),
                                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: _textPrimary),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Icon(EvaIcons.chevronDown, size: 18, color: Colors.grey[400]),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: InkWell(
                      onTap: () => _pickDateRange(context),
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        decoration: BoxDecoration(
                          color: Theme.of(context).cardColor,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Theme.of(context).dividerColor),
                          boxShadow: [BoxShadow(color: Colors.black.withOpacity(_isDark ? 0.3 : 0.02), blurRadius: 10, offset: const Offset(0, 2))],
                        ),
                        child: Row(
                          children: [
                            const Icon(EvaIcons.calendarOutline, size: 18, color: Colors.blueGrey),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Obx(() {
                                final range = controller.selectedDateRange.value;
                                return Text(
                                  range == null ? "All Time" : "${AppHelper.dateFormat(timestamp: Timestamp.fromDate(range.start), format: 'd MMM')} - ${AppHelper.dateFormat(timestamp: Timestamp.fromDate(range.end), format: 'd MMM')}",
                                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: _textPrimary),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                );
                              }),
                            ),
                            Icon(EvaIcons.chevronDown, size: 18, color: Colors.grey[400]),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  DynamicButton(
                    onTap: () {
                      if (controller.selectedSubject.value == null) {
                        AppSnackbar.error(context, AppHelper.translate('please_select_subject_first'));
                        return;
                      }
                      controller.getToAdd(context);
                    },
                    builder: (isHovered) => const Center(child: Icon(EvaIcons.plus, color: Colors.white)),
                  ),
                ],
              ),

              const SizedBox(height: 20),

              // 2. Main Content
              Expanded(
                child: controller.isLoading.value || controller.gettingStudent.value
                    ? Center(child: LoadingAnimationWidget())
                    : controller.listData.isEmpty
                    ? _buildEmptyState()
                    : Column(
                        children: [
                          _buildStatisticsSection(context),
                          const SizedBox(height: 20),

                          // 3. Resizable Table Container
                          Expanded(
                            child: LayoutBuilder(
                              builder: (context, constraints) {
                                const double widthNo = 60;
                                const double widthSession = 80;
                                const double widthStat = 60;

                                double totalOtherColumnsWidth = widthNo + (controller.listData.length * widthSession) + (4 * widthStat);

                                double nameColumnWidth = math.max(220.0, constraints.maxWidth - totalOtherColumnsWidth);

                                return Container(
                                  width: double.infinity,
                                  decoration: BoxDecoration(
                                    color: Theme.of(context).cardColor,
                                    borderRadius: BorderRadius.circular(16),
                                    boxShadow: [BoxShadow(color: Colors.black.withOpacity(_isDark ? 0.3 : 0.04), blurRadius: 15, offset: const Offset(0, 5))],
                                  ),
                                  clipBehavior: Clip.antiAlias,
                                  child: SingleChildScrollView(
                                    scrollDirection: Axis.horizontal,
                                    controller: _contentScrollController,
                                    child: SingleChildScrollView(
                                      scrollDirection: Axis.vertical,
                                      child: Table(
                                        defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                                        border: TableBorder(
                                          verticalInside: BorderSide(color: Theme.of(context).dividerColor, width: 1),
                                        ),
                                        columnWidths: {
                                          0: const FixedColumnWidth(widthNo), // No
                                          1: FixedColumnWidth(nameColumnWidth), // Student Name (Dynamic)
                                          for (int i = 0; i < controller.listData.length; i++) i + 2: const FixedColumnWidth(widthSession),
                                          controller.listData.length + 2: const FixedColumnWidth(widthStat),
                                          controller.listData.length + 3: const FixedColumnWidth(widthStat),
                                          controller.listData.length + 4: const FixedColumnWidth(widthStat),
                                          controller.listData.length + 5: const FixedColumnWidth(widthStat),
                                        },
                                        children: [
                                          // === Timeline Header ===
                                          TableRow(
                                            decoration: BoxDecoration(
                                              color: _isDark ? Theme.of(context).scaffoldBackgroundColor : Colors.grey[50],
                                              border: Border(bottom: BorderSide(color: Theme.of(context).dividerColor)),
                                            ),
                                            children: [
                                              _buildHeaderCell('#'),
                                              _buildHeaderCell(AppHelper.translate('student').toUpperCase(), alignLeft: true),
                                              ...controller.listData.asMap().entries.map((entry) {
                                                return InkWell(
                                                  onTap: () => _showSessionOptions(entry.value, entry.key),
                                                  child: Container(
                                                    height: 60,
                                                    alignment: Alignment.center,
                                                    child: Text(
                                                      timestampToString(entry.value.dateTime),
                                                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: _textPrimary),
                                                      textAlign: TextAlign.center,
                                                    ),
                                                  ),
                                                );
                                              }),
                                              _buildHeaderCellIcon(Icons.check_circle_outline, _iconPresent),
                                              _buildHeaderCellIcon(Icons.cancel_outlined, _iconAbsent),
                                              _buildHeaderCellIcon(Icons.info_outline, _iconPerm),
                                              _buildHeaderCellIcon(Icons.medication_outlined, _iconSick),
                                            ],
                                          ),

                                          // === Student Rows ===
                                          ...controller.listStudent.asMap().entries.map((entry) {
                                            final index = entry.key;
                                            final student = entry.value;
                                            final rowColor = index % 2 == 0 ? Theme.of(context).cardColor : (_isDark ? Theme.of(context).scaffoldBackgroundColor.withOpacity(0.5) : const Color(0xFFFAFAFA));

                                            return TableRow(
                                              decoration: BoxDecoration(
                                                color: rowColor,
                                                border: Border(bottom: BorderSide(color: Theme.of(context).dividerColor)),
                                              ),
                                              children: [
                                                _buildCell('${index + 1}', alignCenter: true, isMuted: true),
                                                _buildCell(student.name ?? '', isBold: true),
                                                ...controller.listData.map((attendance) {
                                                  return InkWell(
                                                    onTap: () => viewAttDetails(attendance: attendance, student: student),
                                                    child: Container(
                                                      height: 60,
                                                      alignment: Alignment.center,
                                                      child: _attStatusIcon(attendance.attendanceData?[student.id]?['status'] ?? ''),
                                                    ),
                                                  );
                                                }),
                                                _buildStatCell(controller.getTotalAttendance(status: 'present', studentId: student.id ?? ''), _iconPresent),
                                                _buildStatCell(controller.getTotalAttendance(status: 'absent', studentId: student.id ?? ''), _iconAbsent),
                                                _buildStatCell(controller.getTotalAttendance(status: 'permission', studentId: student.id ?? ''), _iconPerm),
                                                _buildStatCell(controller.getTotalAttendance(status: 'sick', studentId: student.id ?? ''), _iconSick),
                                              ],
                                            );
                                          }),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              },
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
  }
}

class _SimplePieChartPainter extends CustomPainter {
  final List<double> values;
  final List<Color> colors;

  _SimplePieChartPainter({required this.values, required this.colors});

  @override
  void paint(Canvas canvas, Size size) {
    double total = values.fold(0, (sum, item) => sum + item);
    if (total == 0) return;

    double startAngle = -math.pi / 2;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width / 2, size.height / 2);

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 14;

    for (int i = 0; i < values.length; i++) {
      final sweepAngle = (values[i] / total) * 2 * math.pi;
      paint.color = colors[i];
      paint.strokeCap = StrokeCap.round;

      if (values[i] > 0) {
        canvas.drawArc(
          Rect.fromCircle(center: center, radius: radius - paint.strokeWidth / 2),
          startAngle,
          sweepAngle,
          false,
          paint,
        );
      }
      startAngle += sweepAngle;
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
