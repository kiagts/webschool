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
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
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
  bool _isStatsExpanded = true;

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;

  Color get _bgPresent => _isDark ? Colors.green.withOpacity(0.15) : const Color(0xFFE8F5E9);
  Color get _iconPresent => const Color(0xFF4CAF50);

  Color get _bgAbsent => _isDark ? Colors.red.withOpacity(0.15) : const Color(0xFFFFEBEE);
  Color get _iconAbsent => const Color(0xFFE56A63); // Soft red

  Color get _bgPerm => _isDark ? Colors.blue.withOpacity(0.15) : const Color(0xFFE3F2FD);
  Color get _iconPerm => const Color(0xFF42A5F5);

  Color get _bgSick => _isDark ? Colors.orange.withOpacity(0.15) : const Color(0xFFFFF3E0);
  Color get _iconSick => const Color(0xFFFFA726);

  Color get _iconNa => const Color(0xFFBDBDBD);
  Color get _textPrimary => Theme.of(context).colorScheme.onSurface;
  Color get _textSecondary => Theme.of(context).colorScheme.onSurface.withOpacity(0.5);
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _borderColor => Theme.of(context).dividerColor.withOpacity(0.05); // Sangat transparan

  List<BoxShadow> get _softShadow => [
    BoxShadow(
      color: Colors.black.withOpacity(_isDark ? 0.05 : 0.02),
      blurRadius: 24,
      offset: const Offset(0, 4),
    ),
  ];

  @override
  void initState() {
    super.initState();
    controller = Get.put(SubjectAttendanceAdminViewController(classroom: widget.classroom), tag: widget.classroom.id);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      setState(() {
        _isStatsExpanded = !ResponsiveBuilder.isMobile(context);
      });
    });
  }

  @override
  void dispose() {
    Get.delete<SubjectAttendanceAdminViewController>(tag: widget.classroom.id);
    super.dispose();
  }

  Future<void> _pickDateRange(BuildContext context) async {
    drp.DateRange? pickDateRange = await drp.showDateRangePickerModalDialog(
      context: context,
      footerBuilder: ({selectedDateRange}) {
        return Row(
          children: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(AppHelper.translate('close')),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(selectedDateRange),
              child: Text(AppHelper.translate('confirm')),
            ),
          ],
        );
      },
      builder: (context, onDateRangeChanged) => drp.DateRangePickerWidget(
        doubleMonth: ResponsiveBuilder.isDesktop(context),
        initialDateRange: controller.selectedDateRange.value ?? drp.DateRange(DateTime.now().subtract(const Duration(days: 30)), DateTime.now()),
        onDateRangeChanged: (drp.DateRange? newRange) {
          if (newRange != null) onDateRangeChanged(newRange);
        },
        theme: drp.CalendarTheme(
          selectedColor: Theme.of(context).primaryColor,
          inRangeColor: Theme.of(context).primaryColor.withOpacity(0.1),
          inRangeTextStyle: TextStyle(color: Theme.of(context).primaryColor),
          selectedTextStyle: const TextStyle(color: Colors.white),
          todayTextStyle: TextStyle(fontWeight: FontWeight.bold, color: Theme.of(context).primaryColor),
          disabledTextStyle: TextStyle(color: _textPrimary.withOpacity(0.3)),
          defaultTextStyle: TextStyle(color: _textPrimary),
          radius: 12,
          tileSize: 40,
        ),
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
          margin: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppHelper.translate('subject'),
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: Obx(
                  () => controller.subjects.isEmpty
                      ? Center(
                          child: Text(AppHelper.translate('data_not_found'), style: TextStyle(color: _textSecondary)),
                        )
                      : ListView.separated(
                          padding: EdgeInsets.zero,
                          physics: const BouncingScrollPhysics(),
                          itemCount: controller.subjects.length,
                          separatorBuilder: (_, __) => Divider(height: 1, color: _borderColor),
                          itemBuilder: (context, index) {
                            final subject = controller.subjects[index];
                            final isSelected = controller.selectedSubject.value?.id == subject.id;
                            return ListTile(
                              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                              tileColor: isSelected ? Theme.of(context).primaryColor.withOpacity(0.08) : Colors.transparent,
                              leading: ImageWidget(
                                borderRadius: 20,
                                width: 30,
                                height: 30,
                                imageUrl: subject.image,
                                initial: AppHelper.getInitials(subject.name),
                                bgColor: AppHelper.getBgImageColor(subject.id),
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
          color: _cardBg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 20)],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(color: _borderColor, borderRadius: BorderRadius.circular(10)),
              ),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(color: Colors.blue.withOpacity(0.1), borderRadius: BorderRadius.circular(16)),
                  child: const Icon(Remix.calendar_event_line, color: Colors.blue, size: 24),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        timestampToString(attendance.dateTime),
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 4),
                      Text(AppHelper.translate('info'), style: TextStyle(fontSize: 13, color: _textSecondary)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(16),
              width: double.infinity,
              decoration: BoxDecoration(
                color: _isDark ? Theme.of(context).scaffoldBackgroundColor : const Color(0xFFF9FAFB),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: _borderColor),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (attendance.title != null && attendance.title!.isNotEmpty) ...[
                    _buildInfoLabel(AppHelper.translate('title')),
                    const SizedBox(height: 4),
                    Text(
                      attendance.title!,
                      style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: _textPrimary),
                    ),
                    const SizedBox(height: 16),
                  ],
                  if (attendance.note != null && attendance.note!.isNotEmpty) ...[
                    _buildInfoLabel(AppHelper.translate('note')),
                    const SizedBox(height: 4),
                    Text(attendance.note!, style: TextStyle(fontSize: 13, color: _textPrimary)),
                    const SizedBox(height: 16),
                  ],
                  _buildInfoLabel(AppHelper.translate('slot')),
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
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: Colors.blueGrey.withOpacity(0.1), shape: BoxShape.circle),
                  child: const Icon(Remix.edit_2_line, color: Colors.blueGrey, size: 20),
                ),
                title: Text(
                  AppHelper.translate('edit_attendance'),
                  style: TextStyle(fontWeight: FontWeight.w600, color: _textPrimary),
                ),
                trailing: Icon(Remix.arrow_right_s_line, size: 18, color: _textSecondary),
                onTap: () {
                  Navigator.pop(context);
                  controller.getToEdit(context);
                },
              ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: Colors.red.withOpacity(0.1), shape: BoxShape.circle),
                child: const Icon(Remix.delete_bin_line, color: Colors.redAccent, size: 20),
              ),
              title: Text(
                AppHelper.translate('delete_attendance'),
                style: const TextStyle(color: Colors.redAccent, fontWeight: FontWeight.w600),
              ),
              trailing: Icon(Remix.arrow_right_s_line, size: 18, color: _textSecondary),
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
          constraints: const BoxConstraints(maxWidth: 450),
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: _cardBg,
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
              const SizedBox(height: 24),
              _detailRow(Remix.calendar_event_line, AppHelper.dateFormat(timestamp: attendance.dateTime ?? Timestamp.now(), format: 'dd MMMM yyyy')),
              const SizedBox(height: 16),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Remix.time_line, size: 18, color: _textSecondary),
                  const SizedBox(width: 12),
                  Expanded(child: _buildSlotPills(attendance)),
                ],
              ),
              const SizedBox(height: 16),
              _detailRow(Remix.message_3_line, (attendance.attendanceData?[student.id]?['note']) ?? '-'),
            ],
          ),
        );
      },
    );
  }

  Widget _buildEmptyState() {
    bool noSubjectSelected = controller.selectedSubject.value == null;

    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: noSubjectSelected ? Theme.of(context).primaryColor.withOpacity(0.08) : (_isDark ? Colors.grey[800] : const Color(0xFFF9FAFB)),
              shape: BoxShape.circle,
            ),
            child: Icon(
              noSubjectSelected ? EvaIcons.bookOutline : Remix.inbox_archive_line,
              size: 54,
              color: noSubjectSelected ? Theme.of(context).primaryColor : _textSecondary,
            ),
          ),
          const SizedBox(height: 24),
          Text(
            noSubjectSelected ? AppHelper.translate('subject') : AppHelper.translate('data_not_found'),
            style: TextStyle(color: _textPrimary, fontSize: 16, fontWeight: FontWeight.w700),
          ),
          if (noSubjectSelected) ...[
            const SizedBox(height: 8),
            Text(AppHelper.translate('select_class_filter'), style: TextStyle(color: _textSecondary, fontSize: 13)),
            const SizedBox(height: 28),
            DynamicButton(
              onTap: _openSubjectPicker,
              backgroundColor: Theme.of(context).primaryColor,
              borderRadius: BorderRadius.circular(16),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
              builder: (_) => Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Remix.search_line, size: 18, color: Colors.white),
                  const SizedBox(width: 8),
                  Text(
                    AppHelper.translate('subject'),
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStatisticsSection(BuildContext context) {
    int totalSessions = controller.listData.length;
    int totalStudents = controller.listStudent.length;
    final stats = controller.getAggregatedStats();
    int totalChecks = stats.values.fold(0, (sum, val) => sum + val);

    return LayoutBuilder(
      builder: (context, constraints) {
        bool isMobile = constraints.maxWidth < 800;

        Widget studentStat = _buildStatItem(AppHelper.translate('student_list'), totalStudents.toString(), Remix.group_line, Colors.blue);
        Widget sessionStat = _buildStatItem(AppHelper.translate('slot'), totalSessions.toString(), Remix.calendar_check_line, Colors.purple);

        Widget pieChartSection = Container(
          padding: const EdgeInsets.all(12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(
                height: 90,
                width: 90,
                child: CustomPaint(
                  painter: _SimplePieChartPainter(
                    values: [stats['present']!.toDouble(), stats['absent']!.toDouble(), stats['permission']!.toDouble(), stats['sick']!.toDouble(), stats['na']!.toDouble()],
                    colors: [_iconPresent, _iconAbsent, _iconPerm, _iconSick, _isDark ? Colors.grey.withOpacity(0.3) : _iconNa.withOpacity(0.3)],
                  ),
                ),
              ),
              const SizedBox(width: 24),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _buildLegendItem(AppHelper.translate('present'), stats['present']!, totalChecks, _iconPresent),
                  _buildLegendItem(AppHelper.translate('absent'), stats['absent']!, totalChecks, _iconAbsent),
                  _buildLegendItem(AppHelper.translate('sick'), stats['sick']!, totalChecks, _iconSick),
                  _buildLegendItem(AppHelper.translate('permission'), stats['permission']!, totalChecks, _iconPerm),
                  _buildLegendItem(AppHelper.translate('unknown'), stats['na']!, totalChecks, _isDark ? Colors.grey : _iconNa.withOpacity(0.5)),
                ],
              ),
            ],
          ),
        );

        Widget expandedContent = Padding(
          padding: const EdgeInsets.only(top: 20),
          child: isMobile
              ? Column(
                  children: [
                    Row(
                      children: [
                        Expanded(child: studentStat),
                        Container(width: 1, height: 40, color: _borderColor),
                        Expanded(child: sessionStat),
                      ],
                    ),
                    Divider(height: 30, color: _borderColor),
                    pieChartSection,
                  ],
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    Expanded(child: studentStat),
                    Container(height: 40, width: 1, color: _borderColor),
                    Expanded(child: sessionStat),
                    Container(height: 40, width: 1, color: _borderColor),
                    Expanded(flex: 2, child: pieChartSection),
                  ],
                ),
        );

        return AnimatedSize(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeInOutCubic,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 24),
            decoration: BoxDecoration(
              color: _cardBg,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: _borderColor),
              boxShadow: _softShadow,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                InkWell(
                  onTap: () => setState(() => _isStatsExpanded = !_isStatsExpanded),
                  splashColor: Colors.transparent,
                  highlightColor: Colors.transparent,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Icon(Remix.pie_chart_2_fill, size: 20, color: Theme.of(context).primaryColor),
                          const SizedBox(width: 12),
                          Text(
                            "Statistik",
                            style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: _textPrimary),
                          ),
                        ],
                      ),
                      Icon(_isStatsExpanded ? Remix.arrow_up_s_line : Remix.arrow_down_s_line, color: _textSecondary, size: 20),
                    ],
                  ),
                ),
                if (_isStatsExpanded) expandedContent,
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildStatItem(String title, String value, IconData icon, Color color) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: _textPrimary),
        ),
        const SizedBox(height: 6),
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
    );
  }

  Widget _buildLegendItem(String label, int value, int total, Color color) {
    double percentage = total > 0 ? (value / total * 100) : 0;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3.0),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          Text(
            "$label: $value (${percentage.toStringAsFixed(1)}%)",
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _textSecondary),
          ),
        ],
      ),
    );
  }

  Widget _buildProgressCell(String studentId) {
    String presentStr = controller.getTotalAttendance(status: 'present', studentId: studentId);
    int presentCount = int.tryParse(presentStr) ?? 0;
    int totalSessions = controller.listData.length;

    double value = totalSessions == 0 ? 0.0 : presentCount / totalSessions;
    int percentageInt = (value * 100).round();

    Color color;
    if (value >= 0.75)
      color = Colors.green;
    else if (value >= 0.5)
      color = Colors.orange;
    else
      color = _iconAbsent;

    return Container(
      width: 70,
      alignment: Alignment.center,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox(
            width: 38,
            height: 38,
            child: CircularProgressIndicator(
              value: value,
              strokeWidth: 4,
              backgroundColor: _isDark ? Colors.grey[800] : const Color(0xFFF0F0F0),
              color: color,
              strokeCap: StrokeCap.round,
            ),
          ),
          Text(
            "$percentageInt%",
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: _textPrimary),
          ),
        ],
      ),
    );
  }

  Widget _buildStatCell(String value, Color color) {
    return Container(
      width: 50,
      alignment: Alignment.center,
      child: Text(
        value,
        style: TextStyle(fontWeight: FontWeight.w800, color: color, fontSize: 13),
      ),
    );
  }

  Widget _detailRow(IconData icon, String text) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: _textSecondary),
        const SizedBox(width: 12),
        Expanded(
          child: Text(text, style: TextStyle(fontSize: 13, color: _textPrimary, height: 1.4)),
        ),
      ],
    );
  }

  Widget _attStatusIcon(String status) {
    IconData icon;
    Color color;
    Color bgColor;
    switch (status) {
      case 'present':
        icon = Remix.check_line;
        color = _iconPresent;
        bgColor = _bgPresent;
        break;
      case 'absent':
        icon = Remix.close_line;
        color = _iconAbsent;
        bgColor = _bgAbsent;
        break;
      case 'permission':
        icon = Remix.information_line;
        color = _iconPerm;
        bgColor = _bgPerm;
        break;
      case 'sick':
        icon = Remix.capsule_line;
        color = _iconSick;
        bgColor = _bgSick;
        break;
      default:
        icon = Remix.subtract_line;
        color = _iconNa;
        bgColor = _isDark ? Colors.grey[800]! : const Color(0xFFF5F5F5);
    }
    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(color: bgColor, borderRadius: BorderRadius.circular(10)),
      child: Icon(icon, size: 18, color: color),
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
        text = AppHelper.translate('present');
        break;
      case 'absent':
        color = _iconAbsent;
        bg = _bgAbsent;
        text = AppHelper.translate('absent');
        break;
      case 'permission':
        color = _iconPerm;
        bg = _bgPerm;
        text = AppHelper.translate('permission');
        break;
      case 'sick':
        color = _iconSick;
        bg = _bgSick;
        text = AppHelper.translate('sick');
        break;
      default:
        color = _textSecondary;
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
      style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: _textSecondary, letterSpacing: 0.5),
    );
  }

  Widget _buildSlotPills(SubjectAttendanceModel attendance) {
    String slotsString = controller.formatSlots(attendance, context);
    if (slotsString.isEmpty) return Text("-", style: TextStyle(color: _textPrimary));
    List<String> slots = slotsString.split(',').map((e) => e.trim()).toList();
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: slots.map((slot) {
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: Theme.of(context).primaryColor.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            "${AppHelper.translate('slot')} $slot",
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Theme.of(context).primaryColor),
          ),
        );
      }).toList(),
    );
  }

  void _confirmDelete(BuildContext context, String attendanceId) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: _cardBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          AppHelper.translate('delete_attendance'),
          style: TextStyle(color: _textPrimary, fontWeight: FontWeight.bold),
        ),
        content: Text(AppHelper.translate('delete_recap_desc'), style: TextStyle(color: _textSecondary)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(AppHelper.translate('cancel'))),
          DynamicButton(
            onTap: () {
              controller.deleteAttendance(context, attendanceId);
              Navigator.pop(dialogContext);
            },
            backgroundColor: Colors.redAccent,
            borderRadius: BorderRadius.circular(12),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            builder: (_) => Text(
              AppHelper.translate('delete'),
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
            ),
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

      final softBorder = excel_package.Border(borderStyle: excel_package.BorderStyle.Thin, borderColorHex: excel_package.ExcelColor.fromHexString("#D3D3D3"));
      final headerBorder = excel_package.Border(borderStyle: excel_package.BorderStyle.Thin, borderColorHex: excel_package.ExcelColor.fromHexString("#A9A9A9"));

      final metaStyle = excel_package.CellStyle(fontFamily: excel_package.getFontFamily(excel_package.FontFamily.Calibri), fontSize: 12, verticalAlign: excel_package.VerticalAlign.Center);
      final titleStyle = excel_package.CellStyle(fontFamily: excel_package.getFontFamily(excel_package.FontFamily.Calibri), fontSize: 18, bold: true, verticalAlign: excel_package.VerticalAlign.Center);
      final tableHeaderStyle = excel_package.CellStyle(
        fontFamily: excel_package.getFontFamily(excel_package.FontFamily.Calibri),
        bold: true,
        horizontalAlign: excel_package.HorizontalAlign.Center,
        verticalAlign: excel_package.VerticalAlign.Center,
        backgroundColorHex: excel_package.ExcelColor.fromHexString("#E0E0E0"),
        topBorder: headerBorder,
        bottomBorder: headerBorder,
        leftBorder: headerBorder,
        rightBorder: headerBorder,
      );
      final dataStyle = excel_package.CellStyle(horizontalAlign: excel_package.HorizontalAlign.Center, verticalAlign: excel_package.VerticalAlign.Center, topBorder: softBorder, bottomBorder: softBorder, leftBorder: softBorder, rightBorder: softBorder);

      String subjectName = controller.selectedSubject.value?.name ?? 'Unknown';
      String className = widget.classroom.name ?? '-';
      String generatedTime = DateTime.now().toString().split('.')[0];

      sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 0))
        ..value = excel_package.TextCellValue('Rekap Absensi')
        ..cellStyle = titleStyle;
      sheet.setRowHeight(0, 30.0);
      sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 1))
        ..value = excel_package.TextCellValue("${AppHelper.translate('class')}: $className")
        ..cellStyle = metaStyle;
      sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 2))
        ..value = excel_package.TextCellValue("${AppHelper.translate('subject')}: $subjectName")
        ..cellStyle = metaStyle;
      sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 3))
        ..value = excel_package.TextCellValue("Dicetak: $generatedTime")
        ..cellStyle = metaStyle;

      int headerRowIndex = 5;
      List<String> headers = ['No', AppHelper.translate('student_name').toTitleCase()];
      for (var attendance in controller.listData) {
        headers.add('${timestampToString(attendance.dateTime)}\n(${controller.formatSlots(attendance, context)})');
      }
      headers.addAll(['%', 'P', 'A', 'I', 'S']);

      sheet.setRowHeight(headerRowIndex, 35.0);
      for (var i = 0; i < headers.length; i++) {
        sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: i, rowIndex: headerRowIndex))
          ..value = excel_package.TextCellValue(headers[i])
          ..cellStyle = tableHeaderStyle;
      }

      int rowIndex = headerRowIndex + 1;
      for (int i = 0; i < controller.listStudent.length; i++) {
        UserModel student = controller.listStudent[i];
        sheet.setRowHeight(rowIndex, 25.0);

        int countP = 0, countA = 0, countPe = 0, countS = 0;
        sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: rowIndex))
          ..value = excel_package.TextCellValue((i + 1).toString())
          ..cellStyle = dataStyle;
        sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: rowIndex))
          ..value = excel_package.TextCellValue(student.name ?? '')
          ..cellStyle = dataStyle.copyWith(horizontalAlignVal: excel_package.HorizontalAlign.Left);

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
              shortStatus = 'I';
              countPe++;
              break;
            case 'sick':
              shortStatus = 'S';
              countS++;
              break;
          }
          sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: colIndex, rowIndex: rowIndex))
            ..value = excel_package.TextCellValue(shortStatus)
            ..cellStyle = dataStyle;
          colIndex++;
        }

        double percent = controller.listData.isEmpty ? 0 : (countP / controller.listData.length);
        sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: colIndex, rowIndex: rowIndex))
          ..value = excel_package.TextCellValue("${(percent * 100).round()}%")
          ..cellStyle = dataStyle;
        colIndex++;

        var totals = [countP, countA, countPe, countS];
        for (int t = 0; t < totals.length; t++) {
          sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: colIndex + t, rowIndex: rowIndex))
            ..value = excel_package.IntCellValue(totals[t])
            ..cellStyle = dataStyle;
        }
        rowIndex++;
      }

      final fileBytes = excel.save();
      if (fileBytes != null) {
        String fileName = 'Attendance_${controller.selectedSubject.value?.name ?? "Export"}_${DateTime.now().millisecondsSinceEpoch}';
        Uint8List uint8list = Uint8List.fromList(fileBytes);
        if (kIsWeb) {
          await FileSaver.instance.saveFile(name: fileName, bytes: uint8list, fileExtension: 'xlsx', mimeType: MimeType.microsoftExcel);
        } else {
          await FileSaver.instance.saveAs(name: fileName, bytes: uint8list, fileExtension: 'xlsx', mimeType: MimeType.microsoftExcel);
        }
        AppSnackbar.success(context, AppHelper.translate('save'));
      }
    } catch (e) {
      debugPrint("Export Error: $e");
      AppSnackbar.error(context, "Gagal export");
    } finally {
      setState(() => isExporting = false);
    }
  }

  String timestampToString(Timestamp? timestamp) {
    return AppHelper.dateFormat(timestamp: timestamp ?? Timestamp.now(), format: 'd MMM');
  }

  // --- MODERN DATA GRID UNTUK DESKTOP/TABLET ---
  Widget _buildModernDataGrid(BoxConstraints constraints) {
    // Kalkulasi lebar minimum yang dibutuhkan untuk menampung seluruh kolom tanpa overflow
    double minNeededWidth = 40 + 200 + (controller.listData.length * 80) + 70 + (4 * 50);
    double targetWidth = math.max(constraints.maxWidth, minNeededWidth);

    return Container(
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(24), // Sudut lebih halus
        border: Border.all(color: _borderColor),
        boxShadow: _softShadow,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          child: SizedBox(
            width: targetWidth,
            child: Column(
              children: [
                // HEADER ROW
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  decoration: BoxDecoration(
                    color: _isDark ? Colors.white.withOpacity(0.02) : const Color(0xFFF9FAFB),
                    border: Border(bottom: BorderSide(color: _borderColor)),
                  ),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 40,
                        child: Center(
                          child: Text(
                            '#',
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: _textSecondary),
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      SizedBox(
                        width: 200,
                        child: Text(
                          AppHelper.translate('student_name').toUpperCase(),
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: _textSecondary, letterSpacing: 0.5),
                        ),
                      ),

                      // Dinamis: Sesi / Tanggal
                      ...controller.listData.asMap().entries.map((entry) {
                        return SizedBox(
                          width: 80,
                          child: InkWell(
                            onTap: () => _showSessionOptions(entry.value, entry.key),
                            borderRadius: BorderRadius.circular(8),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  timestampToString(entry.value.dateTime),
                                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Theme.of(context).primaryColor),
                                ),
                              ],
                            ),
                          ),
                        );
                      }),

                      SizedBox(
                        width: 70,
                        child: Center(
                          child: Text(
                            '%',
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: _textSecondary),
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 50,
                        child: Center(child: Icon(Remix.check_line, size: 18, color: _iconPresent)),
                      ),
                      SizedBox(
                        width: 50,
                        child: Center(child: Icon(Remix.close_line, size: 18, color: _iconAbsent)),
                      ),
                      SizedBox(
                        width: 50,
                        child: Center(child: Icon(Remix.information_line, size: 18, color: _iconPerm)),
                      ),
                      SizedBox(
                        width: 50,
                        child: Center(child: Icon(Remix.capsule_line, size: 18, color: _iconSick)),
                      ),
                    ],
                  ),
                ),

                // BODY ROWS (Updated)
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: controller.listStudent.length,
                  separatorBuilder: (_, __) => Divider(height: 1, color: _borderColor),
                  itemBuilder: (context, index) {
                    final student = controller.listStudent[index];
                    return Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      color: Colors.transparent,
                      child: Row(
                        children: [
                          SizedBox(
                            width: 40,
                            child: Center(
                              child: Text(
                                '${index + 1}',
                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: _textSecondary),
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          SizedBox(
                            width: 200,
                            child: Text(
                              student.name ?? '',
                              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: _textPrimary),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),

                          // Status Sesi
                          ...controller.listData.map((attendance) {
                            return SizedBox(
                              width: 80,
                              child: Center(
                                child: InkWell(
                                  onTap: () => viewAttDetails(attendance: attendance, student: student),
                                  child: _attStatusIcon(attendance.attendanceData?[student.id]?['status'] ?? ''),
                                ),
                              ),
                            );
                          }),

                          _buildProgressCell(student.id ?? ''),
                          _buildStatCell(controller.getTotalAttendance(status: 'present', studentId: student.id ?? ''), _iconPresent),
                          _buildStatCell(controller.getTotalAttendance(status: 'absent', studentId: student.id ?? ''), _iconAbsent),
                          _buildStatCell(controller.getTotalAttendance(status: 'permission', studentId: student.id ?? ''), _iconPerm),
                          _buildStatCell(controller.getTotalAttendance(status: 'sick', studentId: student.id ?? ''), _iconSick),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // --- MODERN DAFTAR SESI UNTUK MOBILE ---
  Widget _buildMobileSessionList() {
    if (controller.listData.isEmpty) return const SizedBox.shrink();

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        children: controller.listData.asMap().entries.map((entry) {
          final index = entry.key;
          final attendance = entry.value;
          return Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => _showSessionOptions(attendance, index),
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: Theme.of(context).primaryColor.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Theme.of(context).primaryColor.withOpacity(0.2)),
                  ),
                  child: Row(
                    children: [
                      Icon(Remix.calendar_event_fill, size: 20, color: Theme.of(context).primaryColor),
                      const SizedBox(width: 8),
                      Text(
                        timestampToString(attendance.dateTime),
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Theme.of(context).primaryColor),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  // --- MODERN CARD UNTUK MOBILE ---
  Widget _buildMobileStudentList() {
    return ListView.separated(
      physics: const NeverScrollableScrollPhysics(),
      shrinkWrap: true,
      itemCount: controller.listStudent.length,
      separatorBuilder: (_, __) => const SizedBox(height: 16),
      itemBuilder: (context, index) {
        final student = controller.listStudent[index];

        return Container(
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _borderColor),
            boxShadow: _softShadow,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Identitas Siswa & Persentase Total
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 18,
                      backgroundColor: Theme.of(context).primaryColor.withOpacity(0.1),
                      child: Text(
                        '${index + 1}',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Theme.of(context).primaryColor),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        student.name ?? '',
                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: _textPrimary),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    _buildProgressCell(student.id ?? ''),
                  ],
                ),
              ),
              Divider(height: 1, color: _borderColor),

              // Timeline Absen Horizontal
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 16),
                decoration: BoxDecoration(
                  color: _isDark ? Colors.white.withOpacity(0.01) : const Color(0xFFF9FAFB),
                  borderRadius: const BorderRadius.vertical(bottom: Radius.circular(20)),
                ),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: controller.listData.map((attendance) {
                      return Padding(
                        padding: const EdgeInsets.only(right: 16),
                        child: InkWell(
                          onTap: () => viewAttDetails(attendance: attendance, student: student),
                          borderRadius: BorderRadius.circular(12),
                          child: Column(
                            children: [
                              Text(
                                timestampToString(attendance.dateTime),
                                style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: _textSecondary),
                              ),
                              const SizedBox(height: 8),
                              _attStatusIcon(attendance.attendanceData?[student.id]?['status'] ?? ''),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    bool isMobile = ResponsiveBuilder.isMobile(context);

    return Obx(
      () => Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        floatingActionButton: isMobile
            ? FloatingActionButton(
                onPressed: () {
                  if (controller.selectedSubject.value == null) {
                    AppSnackbar.error(context, AppHelper.translate('please_select_subject_first'));
                    return;
                  }
                  controller.getToAdd(context);
                },
                backgroundColor: Theme.of(context).primaryColor,
                elevation: 4,
                child: const Icon(Remix.add_line, color: Colors.white),
              )
            : null,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: Padding(
            padding: const EdgeInsets.all(8.0),
            child: CircleAvatar(
              backgroundColor: _cardBg,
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
                  tooltip: AppHelper.translate('export_excel'),
                  style: IconButton.styleFrom(backgroundColor: _cardBg),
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
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: _openSubjectPicker,
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        decoration: BoxDecoration(
                          color: _cardBg,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: _borderColor),
                          boxShadow: _softShadow,
                        ),
                        child: Row(
                          children: [
                            Icon(Remix.book_3_line, size: 18, color: Theme.of(context).primaryColor),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                controller.selectedSubject.value?.name ?? AppHelper.translate('select_subject'),
                                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: _textPrimary),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Icon(Remix.arrow_down_s_line, size: 18, color: _textSecondary),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: InkWell(
                      onTap: () => _pickDateRange(context),
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        decoration: BoxDecoration(
                          color: _cardBg,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: _borderColor),
                          boxShadow: _softShadow,
                        ),
                        child: Row(
                          children: [
                            const Icon(Remix.calendar_event_line, size: 18, color: Colors.blueGrey),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Obx(() {
                                final range = controller.selectedDateRange.value;
                                return Text(
                                  range == null ? AppHelper.translate('all_dates') : "${AppHelper.dateFormat(timestamp: Timestamp.fromDate(range.start), format: 'd MMM')} - ${AppHelper.dateFormat(timestamp: Timestamp.fromDate(range.end), format: 'd MMM')}",
                                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: _textPrimary),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                );
                              }),
                            ),
                            Icon(Remix.arrow_down_s_line, size: 18, color: _textSecondary),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (!isMobile) ...[
                    const SizedBox(width: 12),
                    DynamicButton(
                      onTap: () {
                        if (controller.selectedSubject.value == null) {
                          AppSnackbar.error(context, AppHelper.translate('please_select_subject_first'));
                          return;
                        }
                        controller.getToAdd(context);
                      },
                      padding: const EdgeInsets.all(14),
                      borderRadius: BorderRadius.circular(16),
                      backgroundColor: Theme.of(context).primaryColor,
                      builder: (isHovered) => const Center(child: Icon(Remix.add_line, color: Colors.white)),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 20),
              Expanded(
                child: controller.isLoading.value || controller.gettingStudent.value
                    ? const Center(child: LoadingAnimationWidget())
                    : controller.listData.isEmpty
                    ? _buildEmptyState()
                    : LayoutBuilder(
                        builder: (context, constraints) {
                          // BUNGKUS DENGAN SINGLECHILDSCOLLVIEW AGAR STATISTIK IKUT SCROLL (Updated)
                          return SingleChildScrollView(
                            physics: const BouncingScrollPhysics(),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _buildStatisticsSection(context),
                                const SizedBox(height: 20),

                                if (isMobile) ...[
                                  _buildMobileSessionList(), // Menambahkan card sesi mobile
                                  const SizedBox(height: 20),
                                  _buildMobileStudentList(),
                                ] else ...[
                                  _buildModernDataGrid(constraints),
                                ],

                                // Beri ruang kosong di bawah agar nyaman di-scroll
                                SizedBox(height: MediaQuery.of(context).padding.bottom + 80),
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
