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

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;

  // Futuristic Soft Pastel Palette
  final Color _bgScaffold = const Color(0xFFF4F7FC);
  final Color _primarySoft = const Color(0xFF5B8DEF);
  final Color _accentGlow = const Color(0xFF5B8DEF).withOpacity(0.15);

  Color get _colorPresent => const Color(0xFF2DD4BF); // Mint Cyan
  Color get _colorAbsent => const Color(0xFFE56A63); // Soft Coral Red
  Color get _colorPerm => const Color(0xFF818CF8); // Soft Indigo
  Color get _colorSick => const Color(0xFFFBBF24); // Warm Amber
  Color get _colorNa => _isDark ? const Color(0xFF4B5563) : const Color(0xFFD1D5DB);

  Color get _bgPresent => _isDark ? _colorPresent.withOpacity(0.1) : _colorPresent.withOpacity(0.08);
  Color get _bgAbsent => _isDark ? _colorAbsent.withOpacity(0.1) : _colorAbsent.withOpacity(0.08);
  Color get _bgPerm => _isDark ? _colorPerm.withOpacity(0.1) : _colorPerm.withOpacity(0.08);
  Color get _bgSick => _isDark ? _colorSick.withOpacity(0.1) : _colorSick.withOpacity(0.08);

  Color get _textPrimary => Theme.of(context).colorScheme.onSurface;
  Color get _textSecondary => Theme.of(context).colorScheme.onSurface.withOpacity(0.5);
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _borderColor => Theme.of(context).dividerColor.withOpacity(0.08);

  @override
  void initState() {
    super.initState();
    controller = Get.put(SubjectAttendanceAdminViewController(classroom: widget.classroom), tag: widget.classroom.id);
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
              child: Text(AppHelper.translate('close'), style: const TextStyle(fontWeight: FontWeight.w500)),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(selectedDateRange),
              child: Text(AppHelper.translate('confirm'), style: const TextStyle(fontWeight: FontWeight.w500)),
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
          selectedColor: _primarySoft,
          inRangeColor: _primarySoft.withOpacity(0.1),
          inRangeTextStyle: TextStyle(color: _primarySoft, fontWeight: FontWeight.w500),
          selectedTextStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.w500),
          todayTextStyle: TextStyle(fontWeight: FontWeight.w600, color: _primarySoft),
          disabledTextStyle: TextStyle(color: _textPrimary.withOpacity(0.3)),
          defaultTextStyle: TextStyle(color: _textPrimary, fontWeight: FontWeight.w500),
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
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) {
        return Container(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.7),
          padding: const EdgeInsets.only(top: 16, bottom: 24, left: 24, right: 24),
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 5,
                  decoration: BoxDecoration(color: _borderColor, borderRadius: BorderRadius.circular(10)),
                ),
              ),
              const SizedBox(height: 24),
              Text(
                AppHelper.translate('subject').toUpperCase(),
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: _textSecondary, letterSpacing: 1.2),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: Obx(
                  () => controller.subjects.isEmpty
                      ? Center(
                          child: Text(AppHelper.translate('data_not_found'), style: TextStyle(color: _textSecondary, fontSize: 13)),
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
                              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                              tileColor: isSelected ? _primarySoft.withOpacity(0.08) : Colors.transparent,
                              leading: ImageWidget(
                                borderRadius: 12,
                                width: 40,
                                height: 40,
                                imageUrl: subject.image,
                                initial: AppHelper.getInitials(subject.name),
                                bgColor: AppHelper.getBgImageColor(subject.id),
                                initialFontSize: 14,
                              ),
                              title: Text(
                                subject.name ?? '',
                                style: TextStyle(
                                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                                  fontSize: 14,
                                  color: isSelected ? _primarySoft : _textPrimary,
                                ),
                              ),
                              trailing: isSelected ? Icon(Remix.check_line, color: _primarySoft, size: 20) : null,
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
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border.all(color: _borderColor),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.2), blurRadius: 40)],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(color: _borderColor, borderRadius: BorderRadius.circular(4)),
              ),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: _primarySoft.withOpacity(0.1), borderRadius: BorderRadius.circular(14)),
                  child: Icon(Remix.calendar_event_line, color: _primarySoft, size: 20),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        timestampToString(attendance.dateTime),
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, letterSpacing: -0.2),
                      ),
                      const SizedBox(height: 2),
                      Text(AppHelper.translate('info'), style: TextStyle(fontSize: 12, color: _textSecondary)),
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
                color: _isDark ? Theme.of(context).scaffoldBackgroundColor : const Color(0xFFFAFAFA),
                borderRadius: BorderRadius.circular(16),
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
                      style: TextStyle(fontWeight: FontWeight.w500, fontSize: 13, color: _textPrimary),
                    ),
                    const SizedBox(height: 16),
                  ],
                  if (attendance.note != null && attendance.note!.isNotEmpty) ...[
                    _buildInfoLabel(AppHelper.translate('note')),
                    const SizedBox(height: 4),
                    Text(attendance.note!, style: TextStyle(fontSize: 12, color: _textPrimary)),
                    const SizedBox(height: 16),
                  ],
                  _buildInfoLabel(AppHelper.translate('slot')),
                  const SizedBox(height: 8),
                  _buildSlotPills(attendance),
                ],
              ),
            ),
            const SizedBox(height: 20),
            if (controller.canEditSelectedAttendance.value)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: Colors.blueGrey.withOpacity(0.1), borderRadius: BorderRadius.circular(12)),
                  child: const Icon(Remix.edit_2_line, color: Colors.blueGrey, size: 18),
                ),
                title: Text(
                  AppHelper.translate('edit_attendance'),
                  style: TextStyle(fontWeight: FontWeight.w500, fontSize: 13, color: _textPrimary),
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
                decoration: BoxDecoration(color: _colorAbsent.withOpacity(0.1), borderRadius: BorderRadius.circular(12)),
                child: Icon(Remix.delete_bin_line, color: _colorAbsent, size: 18),
              ),
              title: Text(
                AppHelper.translate('delete_attendance'),
                style: TextStyle(color: _colorAbsent, fontSize: 13, fontWeight: FontWeight.w500),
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
          constraints: const BoxConstraints(maxWidth: 400),
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _borderColor),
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
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: _textPrimary, letterSpacing: -0.2),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  _attStatusFullLabel(attendance.attendanceData?[student.id]?['status'] ?? ''),
                ],
              ),
              const SizedBox(height: 20),
              _detailRow(Remix.calendar_event_line, AppHelper.dateFormat(timestamp: attendance.dateTime ?? Timestamp.now(), format: 'dd MMM yyyy')),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Remix.time_line, size: 16, color: _textSecondary),
                  const SizedBox(width: 10),
                  Expanded(child: _buildSlotPills(attendance)),
                ],
              ),
              const SizedBox(height: 12),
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
          const SizedBox(height: 60),
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: noSubjectSelected ? _primarySoft.withOpacity(0.05) : (_isDark ? Colors.grey[900] : const Color(0xFFFAFAFA)),
              shape: BoxShape.circle,
              border: Border.all(color: _borderColor),
            ),
            child: Icon(
              noSubjectSelected ? Remix.book_3_line : Remix.inbox_archive_line,
              size: 32,
              color: noSubjectSelected ? _primarySoft : _textSecondary,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            noSubjectSelected ? AppHelper.translate('subject') : AppHelper.translate('data_not_found'),
            style: TextStyle(color: _textPrimary, fontSize: 14, fontWeight: FontWeight.w600),
          ),
          if (noSubjectSelected) ...[
            const SizedBox(height: 6),
            Text(AppHelper.translate('select_class_filter'), style: TextStyle(color: _textSecondary, fontSize: 12)),
            const SizedBox(height: 24),
            DynamicButton(
              onTap: _openSubjectPicker,
              backgroundColor: _primarySoft,
              borderRadius: BorderRadius.circular(30),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              builder: (_) => Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Remix.search_line, size: 16, color: Colors.white),
                  const SizedBox(width: 8),
                  Text(
                    AppHelper.translate('subject'),
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 12, letterSpacing: 0.5),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  // --- STATISTIK LENGKAP: PIE CHART + COMPACT CARDS ---
  Widget _buildStatisticsGrid(BuildContext context) {
    final stats = controller.getAggregatedStats();
    int totalChecks = stats.values.fold(0, (sum, val) => sum + val);

    Widget buildCompactStatCard(String title, int count, Color color, IconData icon) {
      return Container(
        height: 64,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: _cardBg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _borderColor),
          boxShadow: [
            BoxShadow(
              color: Theme.of(context).shadowColor.withOpacity(0.02),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              height: 36,
              width: 36,
              decoration: BoxDecoration(
                color: color.withOpacity(0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: color, size: 18),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 11,
                      color: _textSecondary,
                    ),
                  ),
                  Text(
                    count.toString(),
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                      color: _textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    Widget pieChartSection = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 80,
          width: 80,
          child: CustomPaint(
            painter: _SimplePieChartPainter(
              values: [stats['present']!.toDouble(), stats['absent']!.toDouble(), stats['permission']!.toDouble(), stats['sick']!.toDouble(), stats['na']!.toDouble()],
              colors: [_colorPresent, _colorAbsent, _colorPerm, _colorSick, _colorNa],
            ),
          ),
        ),
        const SizedBox(width: 20),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _buildLegendItem(AppHelper.translate('present'), stats['present']!, totalChecks, _colorPresent),
            _buildLegendItem(AppHelper.translate('absent'), stats['absent']!, totalChecks, _colorAbsent),
            _buildLegendItem(AppHelper.translate('sick'), stats['sick']!, totalChecks, _colorSick),
            _buildLegendItem(AppHelper.translate('permission'), stats['permission']!, totalChecks, _colorPerm),
          ],
        ),
      ],
    );

    bool isMobileOrTablet = !ResponsiveBuilder.isDesktop(context);

    if (isMobileOrTablet) {
      return Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(vertical: 16),
            alignment: Alignment.center,
            child: pieChartSection,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: buildCompactStatCard(AppHelper.translate('present').toTitleCase(), stats['present'] ?? 0, _colorPresent, Remix.check_line)),
              const SizedBox(width: 12),
              Expanded(child: buildCompactStatCard(AppHelper.translate('absent').toTitleCase(), stats['absent'] ?? 0, _colorAbsent, Remix.close_line)),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: buildCompactStatCard(AppHelper.translate('sick').toTitleCase(), stats['sick'] ?? 0, _colorSick, Remix.capsule_line)),
              const SizedBox(width: 12),
              Expanded(child: buildCompactStatCard(AppHelper.translate('permission').toTitleCase(), stats['permission'] ?? 0, _colorPerm, Remix.information_line)),
            ],
          ),
        ],
      );
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _isDark ? const Color(0xFF1E1E1E) : const Color(0xFFFAFAFA),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _borderColor),
      ),
      child: Row(
        children: [
          pieChartSection,
          Container(
            height: 60,
            width: 1,
            color: _borderColor,
            margin: const EdgeInsets.symmetric(horizontal: 24),
          ),
          Expanded(
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(child: buildCompactStatCard(AppHelper.translate('present').toTitleCase(), stats['present'] ?? 0, _colorPresent, Remix.check_line)),
                    const SizedBox(width: 16),
                    Expanded(child: buildCompactStatCard(AppHelper.translate('absent').toTitleCase(), stats['absent'] ?? 0, _colorAbsent, Remix.close_line)),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(child: buildCompactStatCard(AppHelper.translate('sick').toTitleCase(), stats['sick'] ?? 0, _colorSick, Remix.capsule_line)),
                    const SizedBox(width: 16),
                    Expanded(child: buildCompactStatCard(AppHelper.translate('permission').toTitleCase(), stats['permission'] ?? 0, _colorPerm, Remix.information_line)),
                  ],
                ),
              ],
            ),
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
            decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2)),
          ),
          const SizedBox(width: 10),
          Text(
            "$label: $value",
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: _textPrimary),
          ),
          Text(
            " (${percentage.toStringAsFixed(1)}%)",
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: _textSecondary),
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
      color = _colorPresent;
    else if (value >= 0.5)
      color = _colorSick;
    else
      color = _colorAbsent;

    return Container(
      width: 60,
      alignment: Alignment.center,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox(
            width: 32,
            height: 32,
            child: CircularProgressIndicator(
              value: value,
              strokeWidth: 3.5,
              backgroundColor: _isDark ? Colors.grey[800] : const Color(0xFFF0F0F0),
              color: color,
              strokeCap: StrokeCap.round,
            ),
          ),
          Text(
            "$percentageInt%",
            style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: _textPrimary),
          ),
        ],
      ),
    );
  }

  Widget _buildStatCell(String value, Color color) {
    return Container(
      width: 40,
      alignment: Alignment.center,
      child: Text(
        value,
        style: TextStyle(fontWeight: FontWeight.w600, color: color, fontSize: 12),
      ),
    );
  }

  // --- LOGIC MENGHITUNG TREND SPARKLINE ---
  List<double> _getTrendData(String studentId) {
    if (controller.listData.isEmpty) return [0.0];

    List<double> points = [];
    int totalSessions = 0;
    int presentCount = 0;

    // Iterasi dari yang TERLAMA (index paling bawah) ke yang TERBARU (index 0)
    for (int i = controller.listData.length - 1; i >= 0; i--) {
      totalSessions++;
      final status = controller.listData[i].attendanceData?[studentId]?['status'] ?? '';
      if (status == 'present') {
        presentCount++;
      }
      points.add(presentCount / totalSessions);
    }

    return points;
  }

  Widget _buildTrendSparkline(String studentId, {double width = 80, double height = 24}) {
    final points = _getTrendData(studentId);

    double lastValue = points.isNotEmpty ? points.last : 0.0;
    Color trendColor;
    if (lastValue >= 0.75)
      trendColor = _colorPresent;
    else if (lastValue >= 0.5)
      trendColor = _colorSick;
    else
      trendColor = _colorAbsent;

    return Container(
      width: width,
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: CustomPaint(
        painter: _TrendLinePainter(
          dataPoints: points,
          color: trendColor,
        ),
      ),
    );
  }

  Widget _detailRow(IconData icon, String text) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: _textSecondary),
        const SizedBox(width: 10),
        Expanded(
          child: Text(text, style: TextStyle(fontSize: 12, color: _textPrimary, height: 1.4)),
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
        color = _colorPresent;
        bgColor = _bgPresent;
        break;
      case 'absent':
        icon = Remix.close_line;
        color = _colorAbsent;
        bgColor = _bgAbsent;
        break;
      case 'permission':
        icon = Remix.information_line;
        color = _colorPerm;
        bgColor = _bgPerm;
        break;
      case 'sick':
        icon = Remix.capsule_line;
        color = _colorSick;
        bgColor = _bgSick;
        break;
      default:
        icon = Remix.subtract_line;
        color = _colorNa;
        bgColor = _isDark ? Colors.grey[800]! : const Color(0xFFF5F5F5);
    }
    return Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.3), width: 1),
      ),
      child: Icon(icon, size: 14, color: color),
    );
  }

  Widget _attStatusFullLabel(String status) {
    Color color;
    Color bg;
    String text;
    switch (status) {
      case 'present':
        color = _colorPresent;
        bg = _bgPresent;
        text = AppHelper.translate('present');
        break;
      case 'absent':
        color = _colorAbsent;
        bg = _bgAbsent;
        text = AppHelper.translate('absent');
        break;
      case 'permission':
        color = _colorPerm;
        bg = _bgPerm;
        text = AppHelper.translate('permission');
        break;
      case 'sick':
        color = _colorSick;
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
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.3), width: 1),
      ),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: color, letterSpacing: 0.5),
      ),
    );
  }

  Widget _buildInfoLabel(String text) {
    return Text(
      text.toUpperCase(),
      style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: _textSecondary, letterSpacing: 1.0),
    );
  }

  Widget _buildSlotPills(SubjectAttendanceModel attendance) {
    String slotsString = controller.formatSlots(attendance, context);
    if (slotsString.isEmpty) return Text("-", style: TextStyle(color: _textPrimary, fontSize: 12));
    List<String> slots = slotsString.split(',').map((e) => e.trim()).toList();
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: slots.map((slot) {
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(color: _primarySoft.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
          child: Text(
            "${AppHelper.translate('slot')} $slot",
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: _primarySoft),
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
          style: TextStyle(color: _textPrimary, fontWeight: FontWeight.w600, fontSize: 16),
        ),
        content: Text(AppHelper.translate('delete_recap_desc'), style: TextStyle(color: _textSecondary, fontSize: 13)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(
              AppHelper.translate('cancel'),
              style: TextStyle(fontWeight: FontWeight.w600, color: _textSecondary),
            ),
          ),
          DynamicButton(
            onTap: () {
              controller.deleteAttendance(context, attendanceId);
              Navigator.pop(dialogContext);
            },
            backgroundColor: _colorAbsent,
            borderRadius: BorderRadius.circular(10),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            builder: (_) => Text(
              AppHelper.translate('delete'),
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  void exportToExcel() async {
    // [LOGIC EXPORT SAMA SEPERTI SEBELUMNYA]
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

  Widget _buildPillFilter({required IconData icon, required String text, required VoidCallback onTap, bool isPrimary = false}) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(30),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: isPrimary ? _primarySoft.withOpacity(0.1) : (_isDark ? Colors.white.withOpacity(0.05) : Colors.black.withOpacity(0.04)),
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: isPrimary ? _primarySoft.withOpacity(0.3) : Colors.transparent, width: 1),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: isPrimary ? _primarySoft : _textPrimary),
              const SizedBox(width: 8),
              Text(
                text,
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: isPrimary ? _primarySoft : _textPrimary, letterSpacing: 0.3),
              ),
              if (!isPrimary) ...[
                const SizedBox(width: 6),
                Icon(Remix.arrow_down_s_line, size: 16, color: _textSecondary),
              ],
            ],
          ),
        ),
      ),
    );
  }

  // --- MODERN DATA GRID UNTUK DESKTOP (SUDAH DI PERBAIKI MIN_WIDTH NYA AGAR TIDAK OVERFLOW) ---
  Widget _buildModernDataGrid(BoxConstraints constraints) {
    // PERBAIKAN: Menambahkan total 532 pixel untuk semua kolom static + margin
    // # (40) + SizedBox(12) + Name(180) + %(60) + P(40) + A(40) + I(40) + S(40) + Trend(80) = 532px
    double minNeededWidth = 532 + (controller.listData.length * 70);
    double targetWidth = math.max(constraints.maxWidth, minNeededWidth);

    return Container(
      decoration: BoxDecoration(
        color: _isDark ? const Color(0xFF1E1E1E) : const Color(0xFFFAFAFA),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          child: SizedBox(
            width: targetWidth,
            child: Column(
              children: [
                // HEADER ROW
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  decoration: BoxDecoration(
                    color: _isDark ? Colors.white.withOpacity(0.02) : Colors.black.withOpacity(0.02),
                    border: Border(bottom: BorderSide(color: _borderColor)),
                  ),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 40,
                        child: Center(
                          child: Text(
                            '#',
                            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: _textSecondary),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      SizedBox(
                        width: 180,
                        child: Text(
                          AppHelper.translate('student_name').toUpperCase(),
                          style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: _textSecondary, letterSpacing: 0.8),
                        ),
                      ),

                      // --- STATS & TREND DI DEPAN ---
                      SizedBox(
                        width: 60,
                        child: Center(
                          child: Text(
                            '%',
                            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: _textSecondary),
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 40,
                        child: Center(child: Icon(Remix.check_line, size: 14, color: _colorPresent)),
                      ),
                      SizedBox(
                        width: 40,
                        child: Center(child: Icon(Remix.close_line, size: 14, color: _colorAbsent)),
                      ),
                      SizedBox(
                        width: 40,
                        child: Center(child: Icon(Remix.information_line, size: 14, color: _colorPerm)),
                      ),
                      SizedBox(
                        width: 40,
                        child: Center(child: Icon(Remix.capsule_line, size: 14, color: _colorSick)),
                      ),
                      SizedBox(
                        width: 80,
                        child: Center(
                          child: Text(
                            'TREND',
                            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: _textSecondary, letterSpacing: 0.8),
                          ),
                        ),
                      ),

                      // --- DATES DI BELAKANG (Di-mapping dengan toList untuk keamanan compiler) ---
                      ...controller.listData.asMap().entries.map<Widget>((entry) {
                        return SizedBox(
                          width: 70,
                          child: InkWell(
                            onTap: () => _showSessionOptions(entry.value, entry.key),
                            borderRadius: BorderRadius.circular(8),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  timestampToString(entry.value.dateTime),
                                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: _primarySoft),
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ],
                  ),
                ),

                // BODY ROWS
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: controller.listStudent.length,
                  separatorBuilder: (_, __) => Divider(height: 1, color: _borderColor),
                  itemBuilder: (context, index) {
                    final student = controller.listStudent[index];
                    return Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 40,
                            child: Center(
                              child: Text(
                                '${index + 1}',
                                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: _textSecondary),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          SizedBox(
                            width: 180,
                            child: Text(
                              student.name ?? '',
                              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: _textPrimary),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),

                          // --- STATS DI DEPAN ---
                          _buildProgressCell(student.id ?? ''),
                          _buildStatCell(controller.getTotalAttendance(status: 'present', studentId: student.id ?? ''), _colorPresent),
                          _buildStatCell(controller.getTotalAttendance(status: 'absent', studentId: student.id ?? ''), _colorAbsent),
                          _buildStatCell(controller.getTotalAttendance(status: 'permission', studentId: student.id ?? ''), _colorPerm),
                          _buildStatCell(controller.getTotalAttendance(status: 'sick', studentId: student.id ?? ''), _colorSick),
                          _buildTrendSparkline(student.id ?? ''),

                          // --- DATES DI BELAKANG (Menggunakan toList) ---
                          ...controller.listData.map<Widget>((attendance) {
                            return SizedBox(
                              width: 70,
                              child: Center(
                                child: InkWell(
                                  onTap: () => viewAttDetails(attendance: attendance, student: student),
                                  borderRadius: BorderRadius.circular(8),
                                  child: _attStatusIcon(attendance.attendanceData?[student.id]?['status'] ?? ''),
                                ),
                              ),
                            );
                          }).toList(),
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
            padding: const EdgeInsets.only(right: 10),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => _showSessionOptions(attendance, index),
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: _primarySoft.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: _primarySoft.withOpacity(0.2), width: 1),
                  ),
                  child: Row(
                    children: [
                      Icon(Remix.calendar_event_line, size: 14, color: _primarySoft),
                      const SizedBox(width: 8),
                      Text(
                        timestampToString(attendance.dateTime),
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: _primarySoft),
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

  // --- MODERN CARD UNTUK MOBILE & TABLET (SUDAH ADA SPARKLINE TREND) ---
  Widget _buildMobileStudentList() {
    return ListView.separated(
      physics: const NeverScrollableScrollPhysics(),
      shrinkWrap: true,
      itemCount: controller.listStudent.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final student = controller.listStudent[index];

        return Container(
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 18,
                      backgroundColor: _primarySoft.withOpacity(0.1),
                      child: Text(
                        '${index + 1}',
                        style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: _primarySoft),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            student.name ?? '',
                            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: _textPrimary),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 6),
                          // --- TREND SPARKLINE DI BAWAH NAMA (HANYA MOBILE/TABLET) ---
                          Row(
                            children: [
                              Icon(Remix.pulse_line, size: 12, color: _textSecondary),
                              const SizedBox(width: 4),
                              Text(
                                'TREND',
                                style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: _textSecondary, letterSpacing: 0.5),
                              ),
                              const SizedBox(width: 8),
                              _buildTrendSparkline(student.id ?? '', width: 50, height: 14),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    _buildProgressCell(student.id ?? ''),
                  ],
                ),
              ),
              Divider(height: 1, color: _borderColor),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 16),
                decoration: BoxDecoration(
                  color: _isDark ? Colors.white.withOpacity(0.01) : const Color(0xFFFAFAFA),
                  borderRadius: const BorderRadius.vertical(bottom: Radius.circular(16)),
                ),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: controller.listData.map((attendance) {
                      return Padding(
                        padding: const EdgeInsets.only(right: 14),
                        child: InkWell(
                          onTap: () => viewAttDetails(attendance: attendance, student: student),
                          borderRadius: BorderRadius.circular(8),
                          child: Column(
                            children: [
                              Text(
                                timestampToString(attendance.dateTime),
                                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: _textSecondary),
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

  // --- MEMISAHKAN STRUKTUR BUILDER UNTUK MOBILE/TABLET VS DESKTOP ---
  Widget _buildMobileTabletLayout(BuildContext context, {required bool isTablet}) {
    // Pada Tablet, kita berikan padding samping yang lebih luas persis desain Tablet
    final double horizontalPadding = isTablet ? 40.0 : 16.0;

    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: EdgeInsets.symmetric(horizontal: horizontalPadding, vertical: 12),
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          child: Row(
            children: [
              _buildPillFilter(
                icon: Remix.book_3_line,
                text: controller.selectedSubject.value?.name ?? AppHelper.translate('select_subject'),
                isPrimary: controller.selectedSubject.value != null,
                onTap: _openSubjectPicker,
              ),
              const SizedBox(width: 12),
              Obx(() {
                final range = controller.selectedDateRange.value;
                final dateText = range == null ? AppHelper.translate('all_dates') : "${AppHelper.dateFormat(timestamp: Timestamp.fromDate(range.start), format: 'd MMM')} - ${AppHelper.dateFormat(timestamp: Timestamp.fromDate(range.end), format: 'd MMM')}";

                return _buildPillFilter(
                  icon: Remix.calendar_event_line,
                  text: dateText,
                  isPrimary: range != null,
                  onTap: () => _pickDateRange(context),
                );
              }),
            ],
          ),
        ),
        const SizedBox(height: 24),

        if (controller.isLoading.value || controller.gettingStudent.value)
          const Padding(
            padding: EdgeInsets.only(top: 60),
            child: Center(child: LoadingAnimationWidget()),
          )
        else if (controller.listData.isEmpty)
          _buildEmptyState()
        else
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildStatisticsGrid(context),
              const SizedBox(height: 24),
              _buildMobileSessionList(),
              const SizedBox(height: 16),
              _buildMobileStudentList(),
              SizedBox(height: MediaQuery.of(context).padding.bottom + 80),
            ],
          ),
      ],
    );
  }

  Widget _buildDesktopLayout(BuildContext context, BoxConstraints constraints) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1200), // Max Width 1200 Tetap Terjaga
        child: ListView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.all(24),
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  if (!_isDark) BoxShadow(color: _accentGlow, blurRadius: 40, spreadRadius: -5, offset: const Offset(0, 10)),
                ],
                border: Border.all(color: _isDark ? Colors.white.withOpacity(0.05) : Colors.white.withOpacity(0.5), width: 2),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    child: Row(
                      children: [
                        _buildPillFilter(
                          icon: Remix.book_3_line,
                          text: controller.selectedSubject.value?.name ?? AppHelper.translate('select_subject'),
                          isPrimary: controller.selectedSubject.value != null,
                          onTap: _openSubjectPicker,
                        ),
                        const SizedBox(width: 12),
                        Obx(() {
                          final range = controller.selectedDateRange.value;
                          final dateText = range == null ? AppHelper.translate('all_dates') : "${AppHelper.dateFormat(timestamp: Timestamp.fromDate(range.start), format: 'd MMM')} - ${AppHelper.dateFormat(timestamp: Timestamp.fromDate(range.end), format: 'd MMM')}";

                          return _buildPillFilter(
                            icon: Remix.calendar_event_line,
                            text: dateText,
                            isPrimary: range != null,
                            onTap: () => _pickDateRange(context),
                          );
                        }),
                        const SizedBox(width: 12),
                        _buildPillFilter(
                          icon: Remix.add_line,
                          text: "Add Session",
                          isPrimary: true,
                          onTap: () {
                            if (controller.selectedSubject.value == null) {
                              AppSnackbar.error(context, AppHelper.translate('please_select_subject_first'));
                              return;
                            }
                            controller.getToAdd(context);
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  if (controller.isLoading.value || controller.gettingStudent.value)
                    const Padding(
                      padding: EdgeInsets.only(top: 60),
                      child: Center(child: LoadingAnimationWidget()),
                    )
                  else if (controller.listData.isEmpty)
                    _buildEmptyState()
                  else
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildStatisticsGrid(context),
                        const SizedBox(height: 24),
                        _buildModernDataGrid(constraints),
                        SizedBox(height: MediaQuery.of(context).padding.bottom + 80),
                      ],
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final scaffoldBg = isDesktop ? (_isDark ? Theme.of(context).scaffoldBackgroundColor : _bgScaffold) : Theme.of(context).cardColor;

    return Obx(
      () => Scaffold(
        backgroundColor: scaffoldBg,
        floatingActionButton: !isDesktop
            ? FloatingActionButton(
                onPressed: () {
                  if (controller.selectedSubject.value == null) {
                    AppSnackbar.error(context, AppHelper.translate('please_select_subject_first'));
                    return;
                  }
                  controller.getToAdd(context);
                },
                backgroundColor: _primarySoft,
                elevation: 4,
                child: const Icon(Remix.add_line, color: Colors.white, size: 22),
              )
            : null,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          iconTheme: IconThemeData(color: _isDark ? Colors.white70 : Colors.black87),
          centerTitle: true,
          leading: IconButton(
            onPressed: () => AppRoutes.goBack(context: context),
            icon: const Icon(Remix.arrow_left_s_line, size: 22),
          ),
          title: Text(
            AppHelper.translate('attendance_record').toUpperCase(),
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: _isDark ? Colors.white60 : Colors.black54, letterSpacing: 1.5),
          ),
          actions: [
            if (controller.listData.isNotEmpty)
              IconButton(
                onPressed: exportToExcel,
                icon: isExporting ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Remix.file_excel_2_line, size: 18),
                tooltip: AppHelper.translate('export_excel'),
                splashRadius: 20,
              ),
          ],
        ),

        // --- RESPONSIVE BUILDER TERAPLIKASIKAN ---
        body: ResponsiveBuilder(
          mobileBuilder: (context, constraints) => _buildMobileTabletLayout(context, isTablet: false),
          tabletBuilder: (context, constraints) => _buildMobileTabletLayout(context, isTablet: true),
          desktopBuilder: (context, constraints) => _buildDesktopLayout(context, constraints),
        ),
      ),
    );
  }
}

// --- PAINTER UNTUK PIE CHART ---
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
      ..strokeWidth = 12;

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

// --- PAINTER UNTUK LINEAR PROGRESS (SPARKLINE) ---
class _TrendLinePainter extends CustomPainter {
  final List<double> dataPoints;
  final Color color;

  _TrendLinePainter({required this.dataPoints, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    if (dataPoints.isEmpty) return;

    final paint = Paint()
      ..color = color
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final path = Path();

    // dx menghitung jarak horizontal per titik
    final dx = size.width / (dataPoints.length > 1 ? dataPoints.length - 1 : 1);

    for (int i = 0; i < dataPoints.length; i++) {
      final x = i * dx;
      // y dihitung terbalik (0 berada di atas, 1 berada di bawah)
      final y = size.height - (dataPoints[i] * size.height);

      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }

    // Menggambar grafik garis
    canvas.drawPath(path, paint);

    // Membuat soft gradient di bawah garis untuk efek futuristik
    final fillPath = Path.from(path)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [color.withOpacity(0.3), color.withOpacity(0.0)],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height))
      ..style = PaintingStyle.fill;

    canvas.drawPath(fillPath, fillPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
