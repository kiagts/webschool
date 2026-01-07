import 'package:animate_do/animate_do.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/models/attendance/subject_attendance_model.dart';
import 'package:skulhub/models/schedule/teacher_schedule_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/app_service.dart';
import 'package:skulhub/utils/services/firebase_service.dart';

// --- MODEL FOR LIST ENTRIES ---
class TodayRoutineEntry {
  final TimeRange? timeRange;
  final ScheduleSlotData? slotData; // Null if break or free (if free, we might create a dummy slotData)
  final BreakConfig? breakConfig; // Null if class or free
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
  ClassTodaySlotsController get controller => Get.put(
    ClassTodaySlotsController(classroomId: widget.classroomId, user: widget.user),
    tag: widget.classroomId,
  );

  @override
  void dispose() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Get.delete<ClassTodaySlotsController>(tag: widget.classroomId);
    });
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeader(context),
          controller.isSlotsLoading.value
              ? _buildLoadingState(context)
              : controller.todayEntries.isEmpty
              ? _buildEmptyState(context)
              : _buildModernTimeline(context),
        ],
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppHelper.translate('today_schedule').toTitleCase(),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold, fontSize: 18),
              ),
              const SizedBox(height: 4),
              Text(
                DateFormat('EEEE, MMM dd').format(controller.today),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.grey),
              ),
            ],
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Theme.of(context).primaryColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              '${controller.todayEntries.where((e) => e.isClass).length} Slots',
              style: TextStyle(
                color: Theme.of(context).primaryColor,
                fontWeight: FontWeight.w600,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingState(BuildContext context) {
    return Column(
      children: List.generate(
        3,
        (index) => Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Row(
            children: [
              Container(
                width: 60,
                height: 80,
                decoration: BoxDecoration(
                  color: Colors.grey.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Container(
                  height: 80,
                  decoration: BoxDecoration(
                    color: Colors.grey.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.grey.withOpacity(0.1)),
      ),
      child: Column(
        children: [
          Icon(Icons.event_busy_rounded, size: 48, color: Colors.grey.shade300),
          const SizedBox(height: 16),
          Text(
            AppHelper.translate('no_classes_today'),
            style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          Text(
            "Enjoy your free day!",
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }

  Widget _buildModernTimeline(BuildContext context) {
    final currentTime = TimeOfDay.fromDateTime(controller.today);
    final nowMinutes = currentTime.hour * 60 + currentTime.minute;

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: controller.todayEntries.length,
      padding: EdgeInsets.zero,
      itemBuilder: (context, index) {
        final entry = controller.todayEntries[index];
        final timeRange = entry.timeRange;

        // Default calculations
        bool isCurrent = false;
        bool isPast = false;
        String startTimeStr = "--:--";
        String endTimeStr = "";

        if (timeRange != null) {
          final startMinutes = timeRange.startTime.hour * 60 + timeRange.startTime.minute;
          final endMinutes = timeRange.endTime.hour * 60 + timeRange.endTime.minute;

          isCurrent = nowMinutes >= startMinutes && nowMinutes < endMinutes;
          isPast = nowMinutes >= endMinutes;

          startTimeStr = timeRange.startTime.format(context);
          endTimeStr = timeRange.endTime.format(context);
        } else if (entry.isBreak) {
          // Heuristic for break time display: usually between previous slot end and next slot start
          // For simplicity, we can leave it empty or show a label
          startTimeStr = "Break";
        }

        return FadeInUp(
          duration: Duration(milliseconds: 300 + (index * 50)),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1. Time Column
                SizedBox(
                  width: 80,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        startTimeStr,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: isCurrent
                              ? Theme.of(context).primaryColor
                              : isPast
                              ? Colors.grey
                              : Theme.of(context).textTheme.bodyMedium?.color,
                          fontStyle: entry.isBreak ? FontStyle.italic : FontStyle.normal,
                        ),
                      ),
                      if (endTimeStr.isNotEmpty)
                        Text(
                          endTimeStr,
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Colors.grey,
                            fontSize: 10,
                          ),
                        ),
                    ],
                  ),
                ),

                // 2. Timeline Line
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12.0),
                  child: Column(
                    children: [
                      _buildTimelineIndicator(context, isCurrent, isPast, entry),
                      Expanded(
                        child: Container(
                          width: 2,
                          color: index == controller.todayEntries.length - 1 ? Colors.transparent : Colors.grey.withOpacity(0.2),
                        ),
                      ),
                    ],
                  ),
                ),

                // 3. Content Card
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 30.0),
                    child: _buildEntryCard(context, entry, isCurrent, isPast),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildTimelineIndicator(BuildContext context, bool isCurrent, bool isPast, TodayRoutineEntry entry) {
    Color color;
    if (isCurrent) {
      color = Theme.of(context).primaryColor;
    } else if (isPast) {
      color = Colors.grey.shade400;
    } else if (entry.isBreak) {
      color = entry.breakConfig?.color ?? Colors.orangeAccent;
    } else if (entry.isFreePeriod) {
      color = Colors.grey.shade300;
    } else {
      color = Theme.of(context).colorScheme.secondary;
    }

    // Different shape for breaks?
    if (entry.isBreak) {
      return Container(
        width: 14,
        height: 14,
        decoration: BoxDecoration(
          color: isCurrent ? color.withOpacity(0.2) : Colors.transparent,
          shape: BoxShape.rectangle,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: color, width: 2),
        ),
        child: Center(child: Icon(Icons.coffee, size: 8, color: color)),
      );
    }

    return Container(
      width: 14,
      height: 14,
      decoration: BoxDecoration(
        color: isCurrent ? color.withOpacity(0.2) : Colors.transparent,
        shape: BoxShape.circle,
        border: Border.all(color: color, width: 2),
      ),
      child: Center(
        child: Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(
            color: isCurrent ? color : Colors.transparent,
            shape: BoxShape.circle,
          ),
        ),
      ),
    );
  }

  Widget _buildEntryCard(BuildContext context, TodayRoutineEntry entry, bool isCurrent, bool isPast) {
    if (entry.isBreak) {
      return _buildBreakCard(context, entry.breakConfig!);
    }
    if (entry.isFreePeriod) {
      return _buildEmptySlotCard(context, isCurrent, isPast);
    }
    if (entry.slotData != null) {
      return _buildClassCard(context, entry.slotData!, isCurrent, isPast);
    }
    return const SizedBox.shrink();
  }

  Widget _buildBreakCard(BuildContext context, BreakConfig breakConfig) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: breakConfig.color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: breakConfig.color.withOpacity(0.3)),
      ),
      child: Row(
        children: [
          Icon(Icons.coffee_rounded, size: 18, color: breakConfig.color),
          const SizedBox(width: 12),
          Text(
            breakConfig.name,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: breakConfig.color,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildClassCard(BuildContext context, ScheduleSlotData slot, bool isCurrent, bool isPast) {
    final statusColor = _getStatusColor(slot.status ?? 'N/A', isPast);

    return Container(
      decoration: BoxDecoration(
        color: isCurrent ? Theme.of(context).primaryColor.withOpacity(0.04) : Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isCurrent ? Theme.of(context).primaryColor.withOpacity(0.3) : Colors.grey.withOpacity(0.1),
        ),
        boxShadow: [
          if (!isPast && !isCurrent)
            BoxShadow(
              color: Colors.grey.withOpacity(0.05),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
        ],
      ),
      padding: EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  slot.subject,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: isPast ? Colors.grey : null,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              _buildStatusChip(context, slot.status ?? 'N/A', statusColor, isPast),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Icon(Icons.person_outline_rounded, size: 14, color: Colors.grey),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  slot.teacher,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Colors.grey.shade600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          if ((widget.user.role == 'teacher' || widget.user.role == 'admin') && slot.status == 'Already Set') _buildTeacherStats(context, slot),
        ],
      ),
    );
  }

  Widget _buildEmptySlotCard(BuildContext context, bool isCurrent, bool isPast) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.grey.withOpacity(0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.transparent, style: BorderStyle.none),
      ),
      child: Row(
        children: [
          Icon(Icons.hourglass_empty_rounded, size: 16, color: Colors.grey.shade400),
          const SizedBox(width: 8),
          Text(
            AppHelper.translate('free_period'),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Colors.grey.shade500,
              fontStyle: FontStyle.italic,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusChip(BuildContext context, String status, Color color, bool isPast) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            AppHelper.translate(status).toTitleCase(),
            style: TextStyle(
              color: color,
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTeacherStats(BuildContext context, ScheduleSlotData slot) {
    final matchingAttendance = controller.attendanceRecords.firstWhereOrNull(
      (attendance) =>
          attendance.slotNumbers?.contains(slot.slotNumber) == true && attendance.subjectId == slot.subjectId && attendance.dateTime?.toDate().year == controller.today.year && attendance.dateTime?.toDate().month == controller.today.month && attendance.dateTime?.toDate().day == controller.today.day,
    );

    if (matchingAttendance == null || matchingAttendance.attendanceData == null) {
      return const SizedBox.shrink();
    }

    int absent = 0, present = 0, sick = 0, permission = 0;
    matchingAttendance.attendanceData!.forEach((_, data) {
      final s = data['status'] as String? ?? 'N/A';
      if (s == 'absent') absent++;
      if (s == 'present') present++;
      if (s == 'sick') sick++;
      if (s == 'permission') permission++;
    });

    return Padding(
      padding: const EdgeInsets.only(top: 12.0),
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.grey.withOpacity(0.1)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _statItem(context, Icons.check_circle, Colors.green, present),
            _statItem(context, Icons.cancel, Colors.redAccent, absent),
            _statItem(context, Icons.local_hospital, Colors.orange, sick),
            _statItem(context, Icons.note, Colors.indigo, permission),
          ],
        ),
      ),
    );
  }

  Widget _statItem(BuildContext context, IconData icon, Color color, int count) {
    return Row(
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 4),
        Text(
          count.toString(),
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
      ],
    );
  }

  Color _getStatusColor(String status, bool isPast) {
    switch (status) {
      case 'present':
        return Colors.green;
      case 'absent':
        return Colors.redAccent;
      case 'sick':
        return Colors.orange;
      case 'permission':
        return Colors.indigo;
      case 'Already Set':
        return Colors.green;
      default:
        return isPast ? Colors.grey : Colors.amber;
    }
  }
}

class ClassTodaySlotsController extends GetxController {
  final String classroomId;
  final UserModel user;
  ClassTodaySlotsController({required this.classroomId, required this.user});

  final dbRefs = Get.find<FirestoreReferences>();
  final institutionSettingController = Get.find<InstitutionSettingController>();
  final _today = Rxn<DateTime>();
  final RxList<DayConfig> _dayConfigs = <DayConfig>[].obs;

  // Changed from pure SlotData to Generic Entry to support Breaks and Free periods
  final todayEntries = RxList<TodayRoutineEntry>([]);

  final isSlotsLoading = RxBool(true);
  final RxList<SubjectAttendanceModel> attendanceRecords = RxList<SubjectAttendanceModel>([]);

  DateTime get today => _today.value ?? DateTime.now().toUtc();
  String get _todayDay => DateFormat('EEEE').format(today.toLocal());

  @override
  void onInit() {
    super.onInit();
    _initializeToday();
  }

  Future<void> _initializeToday() async {
    try {
      final internetTime = await AppService.getInternetTime();
      _today.value = internetTime ?? DateTime.now();

      await _fetchData();
    } catch (e) {
      debugPrint('Error initializing today: $e');
      isSlotsLoading.value = false;
    }
  }

  Future<void> _fetchData() async {
    try {
      isSlotsLoading.value = true;
      todayEntries.clear();
      attendanceRecords.clear();

      final runningYear = institutionSettingController.schoolSetting.value?.runningYear ?? '2025-2026';
      final userRole = user.role ?? '';
      final userId = user.id ?? '';

      // 1. Fetch Day Configs
      final days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
      DocumentSnapshot settingsDoc = await dbRefs.scheduleRef.doc(runningYear).get();
      if (settingsDoc.exists) {
        final data = settingsDoc.data() as Map<String, dynamic>?;
        if (data != null && data.containsKey('dayConfigs')) {
          _dayConfigs.value = (data['dayConfigs'] as List<dynamic>).map((json) => DayConfig.fromJson(json)).toList();
        } else {
          _dayConfigs.value = days.map((day) => DayConfig(day: day)).toList();
        }
      } else {
        _dayConfigs.value = days.map((day) => DayConfig(day: day)).toList();
      }

      // Ensure time ranges
      for (var config in _dayConfigs) {
        config.ensureTimeRanges();
      }

      // 2. Identify Today's Config
      final dayConfig = _dayConfigs.firstWhereOrNull((c) => c.day == _todayDay) ?? DayConfig(day: _todayDay, isActive: false);

      if (!dayConfig.isActive || dayConfig.slots == 0) {
        isSlotsLoading.value = false;
        return; // No schedule today
      }

      // 3. Fetch Timeslot Data from Firestore for Today
      final snapshot = await dbRefs.scheduleRef.doc(runningYear).collection('timeslot').where('day', isEqualTo: _todayDay).where('classroomId', isEqualTo: classroomId).get();

      // Map Firestore Data by Slot Number for easy lookup
      final Map<int, ScheduleSlot> slotDataMap = {};
      for (var doc in snapshot.docs) {
        final data = doc.data();
        final slotNum = data['slotNumber'] as int?;
        if (slotNum != null) {
          slotDataMap[slotNum] = ScheduleSlot.fromJson(data);
        }
      }

      // 4. Pre-fetch Subjects and Teachers
      final subjectIds = slotDataMap.values.map((s) => s.subjectId).where((id) => id != null && id.isNotEmpty).toSet().toList();
      final teacherIds = slotDataMap.values.map((s) => s.teacherId).where((id) => id != null && id.isNotEmpty).toSet().toList();

      List<SubjectModel> subjects = [];
      List<UserModel> teachers = [];

      final fetchFutures = [
        if (subjectIds.isNotEmpty)
          FirebaseService.getItemsByListId<SubjectModel>(
            collectionRef: dbRefs.subjectRef,
            listIds: subjectIds,
            fromFirestore: SubjectModel.fromFirestore,
          ),
        if (teacherIds.isNotEmpty)
          FirebaseService.getItemsByListId<UserModel>(
            collectionRef: dbRefs.userRef,
            listIds: teacherIds,
            fromFirestore: UserModel.fromFirestore,
          ),
      ];

      final results = await Future.wait(fetchFutures);
      if (subjectIds.isNotEmpty && results.isNotEmpty) subjects = results[0] as List<SubjectModel>;
      if (teacherIds.isNotEmpty && results.length > (subjectIds.isEmpty ? 0 : 1)) teachers = results.last as List<UserModel>;

      final subjectMap = {for (var s in subjects) s.id ?? '': s};
      final teacherMap = {for (var t in teachers) t.id ?? '': t};

      // 5. Fetch Attendance
      final dayStart = DateTime.utc(today.year, today.month, today.day);
      final dayEnd = DateTime.utc(today.year, today.month, today.day, 23, 59, 59, 999);
      final attendanceQuery = await dbRefs.subjectAttendanceRef.where('classroom_id', isEqualTo: classroomId).where('date_time', isGreaterThanOrEqualTo: Timestamp.fromDate(dayStart)).where('date_time', isLessThan: Timestamp.fromDate(dayEnd)).where('running_year', isEqualTo: runningYear).get();

      attendanceRecords.value = attendanceQuery.docs.map((doc) => SubjectAttendanceModel.fromFirestore(doc)).toList();

      // 6. BUILD THE LIST (Interleaving Slots and Breaks)
      for (int i = 1; i <= dayConfig.slots; i++) {
        final timeRange = _getTimeRangeForSlot(i, dayConfig);
        final rawSlot = slotDataMap[i];

        // --- ADD SLOT ENTRY ---
        if (rawSlot != null && !rawSlot.isEmpty && rawSlot.subjectId != null) {
          // It is a valid Class
          final subjectName = subjectMap[rawSlot.subjectId]?.name ?? 'Unknown';
          final teacherName = teacherMap[rawSlot.teacherId]?.name ?? 'Unknown';

          // Determine status
          String? status;
          final matchingAttendance = attendanceRecords.firstWhereOrNull(
            (attendance) => attendance.slotNumbers?.contains(i) == true && attendance.subjectId == rawSlot.subjectId,
          );

          if (userRole == 'student') {
            status = matchingAttendance?.attendanceData?[userId]?['status'] ?? 'N/A';
          } else {
            status = (matchingAttendance?.attendanceData?.isNotEmpty ?? false) ? 'Already Set' : 'N/A';
          }

          todayEntries.add(
            TodayRoutineEntry(
              timeRange: timeRange,
              slotNumber: i,
              slotData: ScheduleSlotData(
                subject: subjectName,
                teacher: teacherName,
                timeRange: timeRange,
                status: status,
                slotNumber: i,
                subjectId: rawSlot.subjectId,
              ),
            ),
          );
        } else {
          // It is a Free Period (Configured in dayConfig, but no data in Firestore)
          todayEntries.add(
            TodayRoutineEntry(
              timeRange: timeRange,
              slotNumber: i,
              isFreePeriod: true,
              slotData: null,
            ),
          );
        }

        // --- CHECK FOR BREAK AFTER THIS SLOT ---
        // FIX: The index `i` is 1-based (1, 2, 3...), but `afterSlot` is likely 0-based.
        // If a break is scheduled "After Slot 4", `afterSlot` is likely 3 (index).
        // If we want it after slot 4 (i=4), we should check against `i - 1`.
        final breakConfig = dayConfig.breaks.firstWhereOrNull((b) => b.afterSlot == i - 1);
        if (breakConfig != null) {
          todayEntries.add(
            TodayRoutineEntry(
              breakConfig: breakConfig,
              timeRange: null, // UI handles break time manually or ignores it
            ),
          );
        }
      }
    } catch (e, stackTrace) {
      debugPrint('Error fetching today slots: $e');
      debugPrint('Stack trace: $stackTrace');
    } finally {
      isSlotsLoading.value = false;
    }
  }

  TimeRange _getTimeRangeForSlot(int slotNum, DayConfig dayConfig) {
    if (slotNum > 0 && slotNum <= dayConfig.timeRanges.length) {
      return dayConfig.timeRanges[slotNum - 1];
    }
    // Fallback if config mismatches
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

  ScheduleSlotData({
    required this.subject,
    required this.teacher,
    required this.timeRange,
    this.status,
    required this.slotNumber,
    this.subjectId,
  });
}
