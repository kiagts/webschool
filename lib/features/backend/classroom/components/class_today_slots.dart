import 'dart:async';

import 'package:animate_do/animate_do.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/models/attendance/subject_attendance_model.dart';
import 'package:skulhub/models/schedule/academic_schedule_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/app_service.dart';
import 'package:skulhub/utils/services/firebase_service.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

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

class ClassTodaySlots extends StatefulWidget {
  final String classroomId;
  final UserModel user;
  const ClassTodaySlots({super.key, required this.classroomId, required this.user});

  @override
  State<ClassTodaySlots> createState() => _ClassTodaySlotsState();
}

class _ClassTodaySlotsState extends State<ClassTodaySlots> {
  Timer? _timer;

  // Soft Modern Color Palette for Live Card
  final Color liveColor = const Color(0xFF3B82F6);
  final Color urgentColor = const Color(0xFFE56A63);

  ClassTodaySlotsController get controller => Get.put(
    ClassTodaySlotsController(classroomId: widget.classroomId, user: widget.user),
    tag: widget.classroomId,
  );

  @override
  void initState() {
    super.initState();
    // Update progress bar every 10 seconds
    _timer = Timer.periodic(const Duration(seconds: 10), (timer) {
      if (mounted && controller.isSelectedDateToday) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (Get.isRegistered<ClassTodaySlotsController>(tag: widget.classroomId)) {
        Get.delete<ClassTodaySlotsController>(tag: widget.classroomId);
      }
    });
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. SECTION HEADER
          _buildSectionHeader(
            title: AppHelper.translate('class_schedule').toTitleCase(),
            icon: EvaIcons.calendarOutline,
            color: liveColor,
          ),

          // 2. DATE NAVIGATOR
          _buildDateNavigator(context),

          const SizedBox(height: 16),

          // 3. CONTENT
          controller.isSlotsLoading.value
              ? _buildLoadingState(context)
              : controller.todayEntries.isEmpty
              ? _buildEmptyState(context)
              : _buildModernTimeline(context),
        ],
      ),
    );
  }

  Widget _buildSectionHeader({required String title, required IconData icon, required Color color}) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withOpacity(0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 18, color: color),
          ),
          const SizedBox(width: 12),
          Text(
            title,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: Theme.of(context).colorScheme.onSurface,
              letterSpacing: 0.2,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDateNavigator(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 4),
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 10),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: isDark ? Colors.white.withOpacity(0.08) : Colors.grey.withOpacity(0.06), width: 1.2),
        boxShadow: [
          if (!isDark) BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 10, offset: const Offset(0, 4)),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            onPressed: controller.previousDay,
            icon: Icon(EvaIcons.chevronLeft, color: Theme.of(context).disabledColor),
            splashRadius: 20,
          ),
          InkWell(
            onTap: () => _showDatePicker(context),
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Column(
                children: [
                  Text(
                    controller.isSelectedDateToday ? AppHelper.translate('today') : DateFormat('EEEE', 'en_US').format(controller.selectedDate.value), // Strict en_US for EEE
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: Theme.of(context).colorScheme.onSurface),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    DateFormat('d MMMM yyyy').format(controller.selectedDate.value),
                    style: TextStyle(fontSize: 11, color: Theme.of(context).disabledColor, fontWeight: FontWeight.w500),
                  ),
                ],
              ),
            ),
          ),
          IconButton(
            onPressed: controller.nextDay,
            icon: Icon(EvaIcons.chevronRight, color: Theme.of(context).disabledColor),
            splashRadius: 20,
          ),
        ],
      ),
    );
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

  // --- DIALOG DETAIL ABSENSI ---
  void _showStudentAttendanceDialog(BuildContext context, ScheduleSlotData slot) {
    if (widget.user.role != 'student') return;

    showDialog(
      context: context,
      builder: (context) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final hasAttendance = slot.studentStatus != null;

        Color statusColor = Colors.grey;
        String statusLabel = AppHelper.translate('no_status_yet');
        IconData statusIcon = EvaIcons.questionMarkCircle;

        if (hasAttendance) {
          switch (slot.studentStatus!.toLowerCase()) {
            case 'present':
              statusColor = const Color(0xFF10B981);
              statusLabel = AppHelper.translate('present');
              statusIcon = EvaIcons.checkmarkCircle2;
              break;
            case 'sick':
              statusColor = const Color(0xFFF59E0B);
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
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          backgroundColor: Theme.of(context).cardColor,
          insetPadding: const EdgeInsets.all(20),
          elevation: 10,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Text(
                    slot.subject,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    slot.teacher,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: Theme.of(context).disabledColor, fontWeight: FontWeight.w500),
                  ),
                  const SizedBox(height: 24),

                  if (!hasAttendance) ...[
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Theme.of(context).dividerColor.withOpacity(0.05),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(EvaIcons.calendarOutline, size: 40, color: Theme.of(context).disabledColor),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      AppHelper.translate('teacher_not_attended_yet'),
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      AppHelper.translate('please_wait_for_teacher'),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 12),
                    ),
                  ] else ...[
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                      decoration: BoxDecoration(
                        color: statusColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(30),
                        border: Border.all(color: statusColor.withOpacity(0.2)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(statusIcon, color: statusColor, size: 20),
                          const SizedBox(width: 10),
                          Text(
                            statusLabel.toUpperCase(),
                            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: statusColor, letterSpacing: 0.5),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: isDark ? Colors.grey.withOpacity(0.05) : Colors.grey.withOpacity(0.03),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.grey.withOpacity(0.1)),
                      ),
                      child: Column(
                        spacing: 12,
                        children: [
                          _buildDetailRow(context, AppHelper.translate('time_slot'), "${slot.timeRange.startTime.format(context)} - ${slot.timeRange.endTime.format(context)}"),
                          _buildDetailRow(context, AppHelper.translate('attendance_date'), slot.attendanceTime != null ? DateFormat('d MMMM yyyy, HH:mm').format(slot.attendanceTime!) : "-"),
                          _buildDetailRow(context, AppHelper.translate('note'), (slot.attendanceNote != null && slot.attendanceNote!.isNotEmpty) ? slot.attendanceNote! : AppHelper.translate('no_note'), isNote: true),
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
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        backgroundColor: liveColor.withOpacity(0.1),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      child: Text(
                        AppHelper.translate('close'),
                        style: TextStyle(fontWeight: FontWeight.bold, color: liveColor),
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

  Widget _buildDetailRow(BuildContext context, String label, String value, {bool isNote = false}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 110,
          child: Text(
            label,
            style: TextStyle(fontSize: 12, color: Theme.of(context).disabledColor, fontWeight: FontWeight.w600),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: TextStyle(fontSize: 12, fontWeight: isNote ? FontWeight.w500 : FontWeight.bold, color: isNote ? Theme.of(context).disabledColor : Theme.of(context).colorScheme.onSurface, fontStyle: isNote && value == AppHelper.translate('no_note') ? FontStyle.italic : FontStyle.normal),
            textAlign: TextAlign.right,
          ),
        ),
      ],
    );
  }

  Widget _buildModernTimeline(BuildContext context) {
    final currentTime = TimeOfDay.now();
    final nowMinutes = currentTime.hour * 60 + currentTime.minute;
    final isToday = controller.isSelectedDateToday;

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        int columns = width > 600 ? (width > 900 ? 4 : 3) : 2;
        final double spacing = 12.0;
        final double itemWidth = (width - ((columns - 1) * spacing)) / columns;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: controller.todayEntries.map((entry) {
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
                  if (totalDuration > 0) progress = (elapsed / totalDuration).clamp(0.0, 1.0);
                }
              } else {
                if (controller.selectedDate.value.isBefore(DateTime.now().subtract(const Duration(days: 1)))) {
                  isPast = true;
                }
              }
            }

            return FadeInUp(
              duration: const Duration(milliseconds: 300),
              child: SizedBox(
                width: (entry.isBreak || (isCurrent && entry.slotData != null && width < 600)) ? width : itemWidth,
                child: entry.isBreak
                    ? _buildCompactBreak(context, entry.breakConfig!, isPast)
                    : (isCurrent && entry.slotData != null)
                    ? _buildLiveClassCard(context, entry, progress)
                    : (entry.isFreePeriod ? _buildCompactEmptySlot(context, isPast) : _buildCompactClassCard(context, entry.slotData!, isPast)),
              ),
            );
          }).toList(),
        );
      },
    );
  }

  // --- CARD 1: LIVE CLASS (FUTURISTIC & ENGAGING) ---
  Widget _buildLiveClassCard(BuildContext context, TodayRoutineEntry entry, double progress) {
    final slot = entry.slotData!;
    final percentage = (progress * 100).toInt();
    final isStudent = widget.user.role == 'student';
    final theme = Theme.of(context);

    return InkWell(
      onTap: isStudent ? () => _showStudentAttendanceDialog(context, slot) : null,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: liveColor.withOpacity(0.4), width: 1.5),
          boxShadow: [
            BoxShadow(
              color: liveColor.withOpacity(0.15),
              blurRadius: 24,
              offset: const Offset(0, 8),
              spreadRadius: 2,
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
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(color: urgentColor.withOpacity(0.15), borderRadius: BorderRadius.circular(8)),
                  child: Row(
                    children: [
                      Pulse(
                        infinite: true,
                        child: Icon(EvaIcons.radioOutline, color: urgentColor, size: 14),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        AppHelper.translate('ongoing').toUpperCase(),
                        style: TextStyle(color: urgentColor, fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 0.5),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: liveColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    "${entry.timeRange!.startTime.format(context)} - ${entry.timeRange!.endTime.format(context)}",
                    style: TextStyle(fontWeight: FontWeight.w700, color: liveColor, fontSize: 11),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            Text(
              slot.subject,
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: theme.colorScheme.onSurface, letterSpacing: -0.2),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 4),
            Text(
              slot.teacher,
              style: TextStyle(color: theme.disabledColor, fontSize: 13, fontWeight: FontWeight.w500),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),

            const SizedBox(height: 20),

            // Futuristic Progress Bar
            Stack(
              children: [
                Container(
                  height: 8,
                  decoration: BoxDecoration(
                    color: theme.dividerColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                AnimatedContainer(
                  duration: const Duration(seconds: 1),
                  curve: Curves.easeOutQuint,
                  height: 8,
                  width: progress * (MediaQuery.of(context).size.width - 36), // Approximate width calculation
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [liveColor.withOpacity(0.6), liveColor],
                    ),
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: [
                      BoxShadow(color: liveColor.withOpacity(0.4), blurRadius: 6, offset: const Offset(0, 2)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  "${(progress * 100).toStringAsFixed(1)}%",
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: liveColor),
                ),
                Text(
                  AppHelper.translate('completed'),
                  style: TextStyle(fontSize: 10, color: theme.disabledColor, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // --- CARD 2: COMPACT SLOT (CLEAN & MINIMALIST) ---
  Widget _buildCompactClassCard(BuildContext context, ScheduleSlotData slot, bool isPast) {
    final isStudent = widget.user.role == 'student';
    final bool isTeacherMissed = !isStudent && isPast && (slot.status == 'N/A' || slot.status == null);
    final theme = Theme.of(context);

    return Opacity(
      opacity: isPast ? 0.5 : 1.0,
      child: InkWell(
        onTap: isStudent ? () => _showStudentAttendanceDialog(context, slot) : null,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          height: 115, // More compact
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: isTeacherMissed ? urgentColor.withOpacity(0.3) : theme.dividerColor.withOpacity(0.06), width: 1.2),
            boxShadow: [
              BoxShadow(color: theme.shadowColor.withOpacity(0.02), blurRadius: 10, offset: const Offset(0, 4)),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(EvaIcons.clockOutline, size: 12, color: isTeacherMissed ? urgentColor : theme.disabledColor),
                  const SizedBox(width: 4),
                  Text(
                    "${slot.timeRange.startTime.format(context)} - ${slot.timeRange.endTime.format(context)}",
                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: isTeacherMissed ? urgentColor : theme.disabledColor),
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
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: theme.colorScheme.onSurface, letterSpacing: -0.2),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      slot.teacher,
                      style: TextStyle(color: theme.disabledColor.withOpacity(0.6), fontSize: 11, fontWeight: FontWeight.w500),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),

              if (isStudent) _buildStudentAttendanceStatus(slot.studentStatus) else _buildTeacherAttendanceStatus(slot, isTeacherMissed),
            ],
          ),
        ),
      ),
    );
  }

  // --- HELPER: STATUS ABSENSI ---
  Widget _buildStudentAttendanceStatus(String? status) {
    if (status == null) {
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
        decoration: BoxDecoration(color: Theme.of(context).dividerColor.withOpacity(0.05), borderRadius: BorderRadius.circular(6)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(EvaIcons.moreHorizontalOutline, size: 12, color: Theme.of(context).disabledColor),
            const SizedBox(width: 4),
            Text(
              AppHelper.translate('not_attended'),
              style: TextStyle(fontSize: 9, fontWeight: FontWeight.w600, color: Theme.of(context).disabledColor),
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
        bg = const Color(0xFF10B981).withOpacity(0.12);
        text = const Color(0xFF10B981);
        label = AppHelper.translate('present');
        icon = EvaIcons.checkmarkCircle2;
        break;
      case 'sick':
        bg = const Color(0xFFF59E0B).withOpacity(0.12);
        text = const Color(0xFFD97706);
        label = AppHelper.translate('sick');
        icon = EvaIcons.thermometer;
        break;
      case 'permission':
        bg = liveColor.withOpacity(0.12);
        text = liveColor;
        label = AppHelper.translate('permission');
        icon = EvaIcons.info;
        break;
      case 'absent':
      case 'alpha':
        bg = urgentColor.withOpacity(0.12);
        text = urgentColor;
        label = AppHelper.translate('absent');
        icon = EvaIcons.closeCircle;
        break;
      case 'late':
        bg = const Color(0xFFF59E0B).withOpacity(0.12);
        text = const Color(0xFFD97706);
        label = AppHelper.translate('late');
        icon = EvaIcons.clock;
        break;
      default:
        bg = Theme.of(context).dividerColor.withOpacity(0.05);
        text = Theme.of(context).disabledColor;
        label = status;
        icon = EvaIcons.questionMarkCircle;
    }

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(6)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: text),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: text),
          ),
        ],
      ),
    );
  }

  Widget _buildTeacherAttendanceStatus(ScheduleSlotData slot, bool isMissed) {
    if (isMissed) {
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
        decoration: BoxDecoration(
          color: urgentColor.withOpacity(0.1),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(EvaIcons.alertTriangleOutline, size: 12, color: urgentColor),
            const SizedBox(width: 4),
            Text(
              AppHelper.translate('no_attendance'),
              style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: urgentColor),
            ),
          ],
        ),
      );
    }

    if (slot.status == AppHelper.translate("already_set") && slot.attendanceStats != null) {
      final stats = slot.attendanceStats!;
      return Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _buildTinyStat(EvaIcons.checkmarkCircle2, const Color(0xFF10B981), stats['present'] ?? 0),
          _buildTinyStat(EvaIcons.thermometer, const Color(0xFFF59E0B), stats['sick'] ?? 0),
          _buildTinyStat(EvaIcons.info, liveColor, stats['permission'] ?? 0),
          _buildTinyStat(EvaIcons.closeCircle, urgentColor, stats['absent'] ?? 0),
        ],
      );
    }

    return Text(
      AppHelper.translate('waiting'),
      style: TextStyle(fontSize: 10, color: Theme.of(context).disabledColor, fontStyle: FontStyle.italic, fontWeight: FontWeight.w500),
    );
  }

  Widget _buildTinyStat(IconData icon, Color color, int count) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(4)),
      child: Row(
        children: [
          Icon(icon, size: 10, color: color),
          const SizedBox(width: 2),
          Text(
            "$count",
            style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: color),
          ),
        ],
      ),
    );
  }

  Widget _buildCompactEmptySlot(BuildContext context, bool isPast) {
    return Opacity(
      opacity: 0.4,
      child: Container(
        height: 115,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.1), width: 1.2, style: BorderStyle.solid),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(EvaIcons.minusCircleOutline, size: 20, color: Theme.of(context).disabledColor),
            const SizedBox(height: 4),
            Text(
              AppHelper.translate('empty'),
              style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 10, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCompactBreak(BuildContext context, BreakConfig config, bool isPast) {
    final separatorColor = Theme.of(context).dividerColor.withOpacity(0.05);

    return Opacity(
      opacity: isPast ? 0.5 : 1.0,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Expanded(child: Divider(color: separatorColor, thickness: 1.5)),
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 12),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: config.color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                children: [
                  Icon(EvaIcons.bellOutline, size: 12, color: config.color),
                  const SizedBox(width: 6),
                  Text(
                    config.name.toUpperCase(),
                    style: TextStyle(color: config.color, fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 0.5),
                  ),
                ],
              ),
            ),
            Expanded(child: Divider(color: separatorColor, thickness: 1.5)),
          ],
        ),
      ),
    );
  }

  Widget _buildLoadingState(BuildContext context) {
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: List.generate(
        4,
        (index) => Container(
          width: 150,
          height: 115,
          decoration: BoxDecoration(color: Theme.of(context).dividerColor.withOpacity(0.05), borderRadius: BorderRadius.circular(16)),
        ),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return Center(
      child: Container(
        margin: const EdgeInsets.all(20),
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.06)),
        ),
        child: Column(
          children: [
            Icon(EvaIcons.calendarOutline, size: 36, color: Theme.of(context).disabledColor.withOpacity(0.5)),
            const SizedBox(height: 12),
            Text(
              AppHelper.translate('no_schedule'),
              style: TextStyle(color: Theme.of(context).disabledColor, fontWeight: FontWeight.w600, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// CONTROLLER (Tetap sama)
// ---------------------------------------------------------------------------
class ClassTodaySlotsController extends GetxController {
  final String classroomId;
  final UserModel user;
  ClassTodaySlotsController({required this.classroomId, required this.user});

  final dbRefs = Get.find<FirestoreReferences>();
  final institutionSettingController = Get.find<InstitutionSettingController>();

  final selectedDate = Rx<DateTime>(DateTime.now());
  final RxList<DayConfig> _dayConfigs = <DayConfig>[].obs;
  final todayEntries = RxList<TodayRoutineEntry>([]);
  final isSlotsLoading = RxBool(true);

  String get selectedDayName => DateFormat('EEEE', 'en_US').format(selectedDate.value);
  bool get isSelectedDateToday {
    final now = DateTime.now();
    return selectedDate.value.year == now.year && selectedDate.value.month == now.month && selectedDate.value.day == now.day;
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
      await _fetchData();
    } catch (e) {
      debugPrint('Error initializing: $e');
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

  Future<void> _fetchData() async {
    try {
      isSlotsLoading.value = true;
      todayEntries.clear();

      final runningYear = institutionSettingController.schoolSetting.value?.runningYear ?? '2025-2026';

      if (_dayConfigs.isEmpty) {
        DocumentSnapshot settingsDoc = await dbRefs.scheduleRef.doc(runningYear).get();
        if (settingsDoc.exists) {
          final data = settingsDoc.data() as Map<String, dynamic>?;
          if (data != null && data.containsKey('dayConfigs')) {
            _dayConfigs.value = (data['dayConfigs'] as List<dynamic>).map((json) => DayConfig.fromJson(json)).toList();
          }
        }
      }

      final dayConfig = _dayConfigs.firstWhereOrNull((c) => c.day == selectedDayName) ?? DayConfig(day: selectedDayName, isActive: false);

      if (!dayConfig.isActive || dayConfig.slots == 0) {
        isSlotsLoading.value = false;
        return;
      }

      final snapshot = await dbRefs.scheduleRef.doc(runningYear).collection('timeslot').where('day', isEqualTo: selectedDayName).where('classroomId', isEqualTo: classroomId).get();

      final Map<int, ScheduleSlot> slotDataMap = {};
      for (var doc in snapshot.docs) {
        final data = doc.data();
        int? slotNum = data['slotNumber'] is int ? data['slotNumber'] : int.tryParse(data['slotNumber'].toString());
        if (slotNum != null) slotDataMap[slotNum] = ScheduleSlot.fromJson(data);
      }

      final subjectIds = slotDataMap.values.map((s) => s.subjectId).whereType<String>().toSet().toList();
      final teacherIds = slotDataMap.values.map((s) => s.teacherId).whereType<String>().toSet().toList();

      List<SubjectModel> subjects = await FirebaseService.getItemsByListId<SubjectModel>(collectionRef: dbRefs.subjectRef, listIds: subjectIds, fromFirestore: SubjectModel.fromFirestore);
      List<UserModel> teachers = await FirebaseService.getItemsByListId<UserModel>(collectionRef: dbRefs.userRef, listIds: teacherIds, fromFirestore: UserModel.fromFirestore);

      final subjectMap = {for (var s in subjects) s.id ?? '': s};
      final teacherMap = {for (var t in teachers) t.id ?? '': t};

      List<SubjectAttendanceModel> dailyAttendance = [];
      try {
        final startOfDay = DateTime(selectedDate.value.year, selectedDate.value.month, selectedDate.value.day);
        final endOfDay = DateTime(selectedDate.value.year, selectedDate.value.month, selectedDate.value.day, 23, 59, 59);

        final attendanceSnap = await dbRefs.subjectAttendanceRef.where('classroom_id', isEqualTo: classroomId).where('date_time', isGreaterThanOrEqualTo: Timestamp.fromDate(startOfDay)).where('date_time', isLessThan: Timestamp.fromDate(endOfDay)).where('running_year', isEqualTo: runningYear).get();

        dailyAttendance = attendanceSnap.docs.map((doc) => SubjectAttendanceModel.fromFirestore(doc)).toList();
      } catch (e) {
        debugPrint("Attendance fetch error: $e");
      }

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

          final matchingAttendance = dailyAttendance.firstWhereOrNull((att) => att.subjectId == rawSlot.subjectId && (att.slotNumbers?.contains(i) ?? false));

          if (matchingAttendance != null) {
            slotStatus = AppHelper.translate("already_set");
            if (matchingAttendance.dateTime is Timestamp) {
              attendanceTime = (matchingAttendance.dateTime as Timestamp).toDate();
            }

            if (user.role == 'teacher' || user.role == 'admin') {
              int present = 0, sick = 0, perm = 0, absent = 0;
              final data = matchingAttendance.attendanceData ?? {};
              data.forEach((_, val) {
                String s = "";
                if (val is Map) {
                  s = (val['status'] ?? "").toString().toLowerCase();
                } else if (val is String) {
                  s = val.toLowerCase();
                }

                if (s == 'present')
                  present++;
                else if (s == 'sick')
                  sick++;
                else if (s == 'permission')
                  perm++;
                else if (s == 'absent' || s == 'alpha')
                  absent++;
              });
              teacherStats = {'present': present, 'sick': sick, 'permission': perm, 'absent': absent};
            }

            if (user.role == 'student' && matchingAttendance.attendanceData != null) {
              final myData = matchingAttendance.attendanceData![user.id];
              if (myData != null) {
                if (myData is Map) {
                  studentStatus = myData['status'];
                  studentNote = myData['note'] ?? myData['remarks'];
                } else if (myData is String) {
                  studentStatus = myData;
                }
              }
            }
          }

          todayEntries.add(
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
              ),
            ),
          );
        } else {
          todayEntries.add(TodayRoutineEntry(timeRange: timeRange, slotNumber: i, isFreePeriod: true));
        }

        final breakConfig = dayConfig.breaks.firstWhereOrNull((b) {
          final dbAfterSlot = int.tryParse(b.afterSlot.toString()) ?? -1;
          return dbAfterSlot == (i - 1);
        });

        if (breakConfig != null) {
          todayEntries.add(TodayRoutineEntry(breakConfig: breakConfig));
        }
      }

      todayEntries.refresh();
    } catch (e, stackTrace) {
      debugPrint('Error: $e\n$stackTrace');
    } finally {
      isSlotsLoading.value = false;
    }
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
  });
}
