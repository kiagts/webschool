import 'package:animate_do/animate_do.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/school_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/attendance/subject_attendance_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/app_service.dart';
import 'package:skulhub/utils/services/firebase_service.dart';

class ClassTodaySlots extends StatefulWidget {
  final String classroomId;
  const ClassTodaySlots({super.key, required this.classroomId});

  @override
  State<ClassTodaySlots> createState() => _ClassTodaySlotsState();
}

class _ClassTodaySlotsState extends State<ClassTodaySlots> {
  ClassTodaySlotsController get controller => Get.put(ClassTodaySlotsController(classroomId: widget.classroomId), tag: widget.classroomId);

  @override
  void dispose() {
    super.dispose();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Get.delete<ClassTodaySlotsController>(tag: widget.classroomId);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppHelper.translate('today_slots').toTitleCase(),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700, fontSize: 18),
          ),
          controller.isSlotsLoading.value
              ? Column(
                  children: [
                    for (var i = 0; i < 4; i++)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Container(
                          height: 28,
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.05),
                            borderRadius: BorderRadius.circular(5),
                          ),
                        ),
                      ),
                  ],
                )
              : controller.todaySlots.isEmpty
              ? SizedBox(
                  height: 150,
                  child: Text(
                    AppHelper.translate('no_slots_today'),
                    style: Theme.of(context).textTheme.bodySmall,
                    textAlign: TextAlign.center,
                  ),
                )
              : _buildTimetable(context),
        ],
      ),
    );
  }

  Widget _buildTimetable(BuildContext context) {
    final currentTime = TimeOfDay.fromDateTime(controller.today);
    final dayConfig = controller._dayConfigs.firstWhereOrNull((config) => config.day == controller._todayDay && config.isActive);
    final timeRanges =
        dayConfig?.timeRanges ??
        List.generate(
          10,
          (index) => TimeRange(
            startTime: TimeOfDay(hour: 7 + index ~/ 2, minute: index % 2 == 0 ? 0 : 30),
            endTime: TimeOfDay(hour: 7 + (index + 1) ~/ 2, minute: (index + 1) % 2 == 0 ? 0 : 30),
          ),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8.0),
          child: Text(
            DateFormat('EEEE, MMMM dd, yyyy').format(controller.today),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600, fontSize: 12),
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.vertical,
          child: SizedBox(
            width: double.infinity,
            child: Table(
              border: TableBorder.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1), width: 1),
              columnWidths: const {
                0: FlexColumnWidth(1.8), // Time column
                1: FlexColumnWidth(3), // Subject & Status column
              },
              defaultVerticalAlignment: TableCellVerticalAlignment.middle,
              children: [
                TableRow(
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceVariant,
                  ),
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(8.0),
                      child: Text(
                        'Time',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(8.0),
                      child: Text(
                        'Subject & Status',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
                ...timeRanges.asMap().entries.map((entry) {
                  final index = entry.key;
                  final timeRange = entry.value;
                  final slot = controller.todaySlots.firstWhereOrNull((slot) => slot.timeRange == timeRange);
                  final isPast = timeRange.startTime.hour < currentTime.hour || (timeRange.startTime.hour == currentTime.hour && timeRange.startTime.minute <= currentTime.minute);
                  final status = slot?.status ?? 'N/A';
                  Color dividerColor;
                  IconData statusIcon;
                  switch (status) {
                    case 'present':
                      dividerColor = Colors.lightBlue;
                      statusIcon = Icons.check_circle;
                      break;
                    case 'absent':
                      dividerColor = Colors.redAccent;
                      statusIcon = Icons.cancel;
                      break;
                    case 'sick':
                      dividerColor = Colors.grey;
                      statusIcon = Icons.local_hospital;
                      break;
                    case 'permission':
                      dividerColor = Colors.indigo;
                      statusIcon = Icons.note;
                      break;
                    case 'Already Set':
                      dividerColor = Colors.green;
                      statusIcon = Icons.check_circle;
                      break;
                    default:
                      dividerColor = isPast ? Colors.grey.shade400 : Colors.amber;
                      statusIcon = isPast ? Icons.check_circle_outline : Icons.lock;
                  }

                  Widget statusWidget = Row(
                    children: [
                      Icon(
                        statusIcon,
                        size: 16,
                        color: dividerColor,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        AppHelper.translate(status).toTitleCase(),
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(color: dividerColor),
                      ),
                    ],
                  );

                  if ((controller.userController.userData.value?.role == 'teacher' || controller.userController.userData.value?.role == 'admin') && status == 'Already Set') {
                    final matchingAttendance = controller.attendanceRecords.firstWhereOrNull(
                      (attendance) =>
                          attendance.slotNumbers?.contains(slot?.slotNumber) == true &&
                          attendance.subjectId == slot?.subjectId &&
                          attendance.dateTime?.toDate().year == controller.today.year &&
                          attendance.dateTime?.toDate().month == controller.today.month &&
                          attendance.dateTime?.toDate().day == controller.today.day,
                    );
                    if (matchingAttendance != null && matchingAttendance.attendanceData != null) {
                      int absentCount = 0, presentCount = 0, sickCount = 0, permissionCount = 0;
                      matchingAttendance.attendanceData!.forEach((studentId, data) {
                        final studentStatus = data['status'] as String? ?? 'N/A';
                        switch (studentStatus) {
                          case 'absent':
                            absentCount++;
                            break;
                          case 'present':
                            presentCount++;
                            break;
                          case 'sick':
                            sickCount++;
                            break;
                          case 'permission':
                            permissionCount++;
                            break;
                        }
                      });
                      statusWidget = Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(statusIcon, size: 16, color: dividerColor),
                              const SizedBox(width: 4),
                              Text(
                                AppHelper.translate(status).toTitleCase(),
                                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: dividerColor),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Present: $presentCount, Absent: $absentCount, Sick: $sickCount, Permission: $permissionCount',
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 11),
                          ),
                        ],
                      );
                    }
                  }

                  return TableRow(
                    decoration: BoxDecoration(
                      color: Theme.of(context).cardColor,
                    ),
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(8.0),
                        child: Text(
                          '${timeRange.startTime.format(context)} - ${timeRange.endTime.format(context)}',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(8.0),
                        child: FadeInUp(
                          duration: const Duration(milliseconds: 500),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                slot?.subject ?? 'No Class',
                                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 2),
                              statusWidget,
                            ],
                          ),
                        ),
                      ),
                    ],
                  );
                }).toList(),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDivider(Color color) {
    return Container(
      width: 3,
      height: 40,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(3),
        gradient: LinearGradient(
          colors: [
            color,
            color.withOpacity(0.6),
          ],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
    );
  }
}

class ClassTodaySlotsController extends GetxController {
  final String classroomId;
  ClassTodaySlotsController({required this.classroomId});

  final dbRefs = Get.find<FirestoreReferences>();
  final schoolSettingController = Get.find<SchoolSettingController>();
  final userController = Get.find<UserController>();
  final _today = Rxn<DateTime>();
  final RxList<DayConfig> _dayConfigs = <DayConfig>[].obs;
  final todaySlots = RxList<ScheduleSlotData>([]);
  final isSlotsLoading = RxBool(true);
  final RxList<SubjectAttendanceModel> attendanceRecords = RxList<SubjectAttendanceModel>([]);

  DateTime get today => _today.value ?? DateTime.now().toUtc();
  String get _todayDay => DateFormat('EEEE').format(today.toLocal()); // Match Firestore's "Monday"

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
      todaySlots.clear();
      attendanceRecords.clear();

      final runningYear = schoolSettingController.schoolSetting.value?.runningYear ?? '2025-2026';
      final userRole = userController.userData.value?.role ?? '';
      final userId = userController.userData.value?.id ?? '';

      debugPrint('Fetching slots for running_year: $runningYear, day: $_todayDay, classroomId: $classroomId');

      // Fetch day configurations
      final days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
      DocumentSnapshot settingsDoc = await dbRefs.scheduleRef.doc(runningYear).get();
      if (settingsDoc.exists) {
        final data = settingsDoc.data() as Map<String, dynamic>?;
        if (data != null && data.containsKey('dayConfigs')) {
          _dayConfigs.value = (data['dayConfigs'] as List<dynamic>).map((json) => DayConfig.fromJson(json)).toList();
          for (var config in _dayConfigs) {
            config.ensureTimeRanges();
          }
        } else {
          _dayConfigs.value = days.map((day) => DayConfig(day: day)).toList();
          for (var config in _dayConfigs) {
            config.ensureTimeRanges();
          }
        }
      } else {
        _dayConfigs.value = days.map((day) => DayConfig(day: day)).toList();
        for (var config in _dayConfigs) {
          config.ensureTimeRanges();
        }
      }

      // Fetch today's schedule slots
      final snapshot = await dbRefs.scheduleRef.doc(runningYear).collection('timeslot').where('day', isEqualTo: _todayDay).where('classroomId', isEqualTo: classroomId).get();

      debugPrint('Timeslot snapshot size: ${snapshot.docs.length}');
      if (snapshot.docs.isNotEmpty) {
        debugPrint('Sample timeslot document: ${snapshot.docs.first.data()}');
      } else {
        debugPrint('No timeslot documents found for day: $_todayDay, classroomId: $classroomId');
        final allSnapshot = await dbRefs.scheduleRef.doc(runningYear).collection('timeslot').get();
        debugPrint('All timeslot documents count: ${allSnapshot.docs.length}');
        for (var doc in allSnapshot.docs) {
          debugPrint('Timeslot document: ${doc.data()}');
        }
      }

      final slots = snapshot.docs
          .map((doc) {
            final slot = ScheduleSlot.fromJson(doc.data());
            slot.slotNumber = doc['slotNumber'] as int?;
            return slot;
          })
          .where((slot) => !slot.isEmpty)
          .toList();

      if (slots.isEmpty) {
        debugPrint('No schedule slots found for today');
        isSlotsLoading.value = false;
        return;
      }

      // Collect unique subject and teacher IDs
      final subjectIds = slots.map((slot) => slot.subjectId).where((id) => id != null && id.isNotEmpty).toSet().toList();
      final teacherIds = slots.map((slot) => slot.teacherId).where((id) => id != null && id.isNotEmpty).toSet().toList();

      // Fetch subjects and teachers in bulk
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
      final subjects = results.isNotEmpty && results[0] is List<SubjectModel> ? results[0] as List<SubjectModel> : <SubjectModel>[];
      final teachers = results.length > 1 && results[1] is List<UserModel> ? results[1] as List<UserModel> : <UserModel>[];

      final subjectMap = {for (var subject in subjects) subject.id ?? '': subject};
      final teacherMap = {for (var teacher in teachers) teacher.id ?? '': teacher};

      // Fetch student IDs for the classroom
      final studentSnapshot = await dbRefs.studentAdmissionRef.where('classroom_id', isEqualTo: classroomId).where('running_year', isEqualTo: runningYear).where('admission_status', isEqualTo: 'active').get();
      final studentIds = studentSnapshot.docs.map((doc) => StudentAdmissionModel.fromFirestore(doc).userId).where((id) => id != null).toSet().toList();

      // Fetch attendance for today
      final dayStart = DateTime.utc(today.year, today.month, today.day);
      final dayEnd = DateTime.utc(today.year, today.month, today.day, 23, 59, 59, 999);
      final attendanceQuery = await dbRefs.subjectAttendanceRef.where('classroom_id', isEqualTo: classroomId).where('date_time', isGreaterThanOrEqualTo: Timestamp.fromDate(dayStart)).where('date_time', isLessThan: Timestamp.fromDate(dayEnd)).where('running_year', isEqualTo: runningYear).get();

      attendanceRecords.value = attendanceQuery.docs.map((doc) => SubjectAttendanceModel.fromFirestore(doc)).toList();

      // Process slots
      for (var slot in slots) {
        final subjectName = subjectMap[slot.subjectId]?.name ?? 'Unknown';
        final teacherName = teacherMap[slot.teacherId]?.name ?? 'Unknown';
        final slotNum = slot.slotNumber ?? 0;
        final timeRange = _getTimeRangeForSlot(slotNum, _todayDay);

        // Determine status based on user role
        String? status;
        final matchingAttendance = attendanceRecords.firstWhereOrNull(
          (attendance) => attendance.slotNumbers?.contains(slotNum) == true && attendance.subjectId == slot.subjectId && attendance.dateTime?.toDate().year == today.year && attendance.dateTime?.toDate().month == today.month && attendance.dateTime?.toDate().day == today.day,
        );

        if (userRole == 'student') {
          status = matchingAttendance != null && matchingAttendance.attendanceData != null ? matchingAttendance.attendanceData?[userId]?['status'] ?? 'N/A' : 'N/A';
        } else {
          status = (matchingAttendance != null && matchingAttendance.attendanceData != null && matchingAttendance.attendanceData!.isNotEmpty) ? 'Already Set' : 'N/A';
        }

        todaySlots.add(
          ScheduleSlotData(
            subject: subjectName,
            teacher: teacherName,
            timeRange: timeRange,
            status: status,
            slotNumber: slotNum,
            subjectId: slot.subjectId,
          ),
        );
      }

      todaySlots.sort((a, b) => a.timeRange.startTime.hour * 60 + a.timeRange.startTime.minute - (b.timeRange.startTime.hour * 60 + b.timeRange.startTime.minute));
    } catch (e, stackTrace) {
      debugPrint('Error fetching today slots: $e');
      debugPrint('Stack trace: $stackTrace');
    } finally {
      isSlotsLoading.value = false;
    }
  }

  TimeRange _getTimeRangeForSlot(int slotNum, String day) {
    final dayConfig = _dayConfigs.firstWhereOrNull((config) => config.day == day && config.isActive);
    if (dayConfig != null) {
      dayConfig.ensureTimeRanges();
      if (slotNum > 0 && slotNum <= dayConfig.timeRanges.length) {
        return dayConfig.timeRanges[slotNum - 1];
      }
    }
    return TimeRange(
      startTime: TimeOfDay(hour: 7 + slotNum - 1, minute: 0),
      endTime: TimeOfDay(hour: 7 + slotNum, minute: 0),
    );
  }
}

class ScheduleSlot {
  String? subjectId;
  String? teacherId;
  int? slotNumber;

  ScheduleSlot({this.subjectId, this.teacherId, this.slotNumber});

  bool get isEmpty => subjectId == null || subjectId!.isEmpty;

  factory ScheduleSlot.fromJson(Map<String, dynamic> json) {
    return ScheduleSlot(
      subjectId: json['subjectId'] as String?,
      teacherId: json['teacherId'] as String?,
    );
  }
}

class DayConfig {
  final String day;
  bool isActive;
  int slots;
  List<TimeRange> timeRanges;
  List<BreakConfig> breaks;

  DayConfig({
    required this.day,
    this.isActive = true,
    this.slots = 10,
    List<TimeRange>? timeRanges,
    List<BreakConfig>? breaks,
  }) : timeRanges = timeRanges ?? [],
       breaks = breaks ?? [];

  void ensureTimeRanges() {
    if (timeRanges.isEmpty && slots > 0) {
      timeRanges = List.generate(
        slots,
        (index) => TimeRange(
          startTime: TimeOfDay(hour: 7 + index ~/ 2, minute: index % 2 == 0 ? 0 : 30),
          endTime: TimeOfDay(hour: 7 + (index + 1) ~/ 2, minute: (index + 1) % 2 == 0 ? 0 : 30),
        ),
      );
    }
  }

  Map<String, dynamic> toJson() => {
    'day': day,
    'isActive': isActive,
    'slots': slots,
    'timeRanges': timeRanges.map((range) => range.toJson()).toList(),
    'breaks': breaks.map((b) => b.toJson()).toList(),
  };

  factory DayConfig.fromJson(Map<String, dynamic> json) {
    return DayConfig(
      day: json['day'] ?? '',
      isActive: json['isActive'] ?? true,
      slots: json['slots'] ?? 10,
      timeRanges: json['timeRanges'] != null ? (json['timeRanges'] as List<dynamic>).map((e) => TimeRange.fromJson(e)).toList() : [],
      breaks: json['breaks'] != null ? (json['breaks'] as List<dynamic>).map((e) => BreakConfig.fromJson(e)).toList() : [],
    );
  }
}

class TimeRange {
  final TimeOfDay startTime;
  final TimeOfDay endTime;

  TimeRange({required this.startTime, required this.endTime});

  String format(BuildContext context) {
    return '${startTime.format(context)} - ${endTime.format(context)}';
  }

  Map<String, dynamic> toJson() => {
    'startHour': startTime.hour,
    'startMinute': startTime.minute,
    'endHour': endTime.hour,
    'endMinute': endTime.minute,
  };

  factory TimeRange.fromJson(Map<String, dynamic> json) {
    return TimeRange(
      startTime: TimeOfDay(hour: json['startHour'] ?? 7, minute: json['startMinute'] ?? 0),
      endTime: TimeOfDay(hour: json['endHour'] ?? 8, minute: json['endMinute'] ?? 0),
    );
  }
}

class BreakConfig {
  final int afterSlot;
  final String name;
  final Color color;

  BreakConfig({
    required this.afterSlot,
    required this.name,
    required this.color,
  });

  Map<String, dynamic> toJson() => {
    'afterSlot': afterSlot,
    'name': name,
    'color': color.value,
  };

  factory BreakConfig.fromJson(Map<String, dynamic> json) {
    return BreakConfig(
      afterSlot: json['afterSlot'] ?? 0,
      name: json['name'] ?? 'Break',
      color: Color(json['color'] ?? Colors.grey[400]!.value),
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

class ClassSlotData {
  final DateTime date;
  final String subject;
  final String status;

  const ClassSlotData({
    required this.date,
    required this.subject,
    required this.status,
  });
}

class ClassSlotWidget extends StatefulWidget {
  const ClassSlotWidget({
    required this.data,
    required this.onPressed,
    this.dividerColor,
    super.key,
  });

  final ClassSlotData data;
  final Function() onPressed;
  final Color? dividerColor;

  @override
  State<ClassSlotWidget> createState() => _ClassSlotWidgetState();
}

class _ClassSlotWidgetState extends State<ClassSlotWidget> {
  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: widget.onPressed,
      borderRadius: BorderRadius.circular(kBorderRadius),
      child: Padding(
        padding: const EdgeInsets.all(kSpacing / 2),
        child: Row(
          children: [
            _buildHours(),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: kSpacing),
              child: _buildDivider(),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildTitle(),
                  const SizedBox(height: 5),
                  _buildSubtitle(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHours() {
    return Text(
      DateFormat.Hm().format(widget.data.date),
      style: Theme.of(context).textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w700),
    );
  }

  Widget _buildDivider() {
    return Container(
      width: 3,
      height: 40,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(3),
        gradient: LinearGradient(
          colors: [
            widget.dividerColor ?? Colors.amber,
            widget.dividerColor?.withOpacity(.6) ?? Colors.amber.withOpacity(.6),
          ],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
    );
  }

  Widget _buildTitle() {
    return Text(
      widget.data.status,
      maxLines: 1,
      style: Theme.of(context).textTheme.bodyMedium,
      overflow: TextOverflow.ellipsis,
    );
  }

  Widget _buildSubtitle() {
    return Text(
      widget.data.subject,
      maxLines: 1,
      style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
      overflow: TextOverflow.ellipsis,
    );
  }
}
