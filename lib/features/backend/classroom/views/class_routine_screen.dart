import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import '../../../../models/schedule/teacher_schedule_model.dart';

class ClassRoutineEntry {
  final String day;
  final int? slotNumber; // Null for breaks
  final TimeRange? timeRange; // Null for breaks
  final String? subjectName; // Null for breaks
  final String? teacherName; // Null for breaks
  final BreakConfig? breakConfig; // Non-null for breaks

  ClassRoutineEntry({
    required this.day,
    this.slotNumber,
    this.timeRange,
    this.subjectName,
    this.teacherName,
    this.breakConfig,
  });

  bool get isBreak => breakConfig != null;
}

// ClassRoutineController
class ClassRoutineController extends GetxController {
  final String? classroomId;

  ClassRoutineController({this.classroomId});

  final UserController userController = Get.find<UserController>();
  final InstitutionSettingController institutionSettingController = Get.find<InstitutionSettingController>();
  final FirestoreReferences firestoreRefs = Get.find<FirestoreReferences>();
  final RxList<ClassRoutineEntry> routine = <ClassRoutineEntry>[].obs;
  final RxBool isLoading = true.obs;
  final RxList<DayConfig> dayConfigs = <DayConfig>[].obs;
  final RxMap<String, SubjectModel> subjects = <String, SubjectModel>{}.obs;
  final RxMap<String, UserModel> teachers = <String, UserModel>{}.obs;
  final RxMap<String, Color> subjectColors = <String, Color>{}.obs;
  String? runningYear;
  final List<String> days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];

  @override
  void onReady() {
    super.onReady();
    runningYear = institutionSettingController.schoolSetting.value?.runningYear ?? 'default';
    fetchClassRoutine();
  }

  Color _generateColor(String subjectId) {
    if (subjectColors.containsKey(subjectId)) return subjectColors[subjectId]!;

    final hash = subjectId.hashCode;
    int r = (hash & 0xFF0000) >> 16;
    int g = (hash & 0x00FF00) >> 8;
    int b = hash & 0x0000FF;

    const double darkenFactor = 0.9;
    r = (r * darkenFactor).clamp(0, 255).toInt();
    g = (g * darkenFactor).clamp(0, 255).toInt();
    b = (b * darkenFactor).clamp(0, 255).toInt();

    final color = Color.fromRGBO(r, g, b, 1.0);
    subjectColors[subjectId] = color;
    return color;
  }

  Future<void> fetchClassRoutine() async {
    try {
      isLoading.value = true;
      routine.clear();
      dayConfigs.clear();
      subjects.clear();
      teachers.clear();
      subjectColors.clear();

      // Fetch day configurations
      DocumentSnapshot settingsDoc = await firestoreRefs.scheduleRef.doc(runningYear).get();
      if (settingsDoc.exists) {
        final data = settingsDoc.data() as Map<String, dynamic>?;
        if (data != null && data.containsKey('dayConfigs')) {
          List<dynamic> configs = data['dayConfigs'];
          final fetchedConfigs = configs.map((json) => DayConfig.fromJson(json)).toList();
          // Ensure all days are included
          dayConfigs.value = days.map((day) {
            final config = fetchedConfigs.firstWhereOrNull((c) => c.day == day);
            if (config != null) {
              config.isActive = config.isActive && config.slots > 0;
              config.ensureTimeRanges();
              return config;
            }
            return DayConfig(day: day, isActive: false, slots: 0);
          }).toList();
        } else {
          debugPrint('No dayConfigs found in Firestore, using defaults');
          dayConfigs.value = days.map((day) => DayConfig(day: day, isActive: false, slots: 0)).toList();
        }
      } else {
        debugPrint('Schedule settings document does not exist, using defaults');
        dayConfigs.value = days.map((day) => DayConfig(day: day, isActive: false, slots: 0)).toList();
      }

      // Fetch subjects
      QuerySnapshot subjectSnapshot = await firestoreRefs.subjectRef.where('running_year', isEqualTo: runningYear).get();
      subjects.value = {for (var doc in subjectSnapshot.docs) doc.id: SubjectModel.fromFirestore(doc)};
      for (var subject in subjects.values) {
        _generateColor(subject.id!);
      }

      // Fetch teachers
      QuerySnapshot teacherSnapshot = await firestoreRefs.userRef.where('schoolId', isEqualTo: firestoreRefs.schoolId.value).where('role', isEqualTo: 'teacher').get();
      teachers.value = {for (var doc in teacherSnapshot.docs) doc.id: UserModel.fromFirestore(doc)};

      // Fetch timeslots for the specific classroom
      QuerySnapshot scheduleSnapshot = await firestoreRefs.scheduleRef.doc(runningYear).collection('timeslot').where('classroomId', isEqualTo: classroomId).get();

      // Build routine for each active day
      for (var dayConfig in dayConfigs) {
        if (!dayConfig.isActive) continue;
        final day = dayConfig.day;
        final slotsPerDay = dayConfig.slots;

        // List to hold slots and breaks for this day
        final List<ClassRoutineEntry> dayEntries = [];

        // Initialize slots (default to empty)
        final List<ScheduleSlot?> slots = List.filled(slotsPerDay, null);

        // Populate slots from Firestore data
        for (var doc in scheduleSnapshot.docs) {
          final data = doc.data() as Map<String, dynamic>;
          final slotDay = data['day'] as String;
          final slotNum = data['slotNumber'] as int;
          if (slotDay == day && slotNum >= 1 && slotNum <= slotsPerDay) {
            slots[slotNum - 1] = ScheduleSlot.fromJson(data);
          }
        }

        // Add slots to routine
        for (int slotNum = 1; slotNum <= slotsPerDay; slotNum++) {
          final slot = slots[slotNum - 1];
          final timeRange = dayConfig.timeRanges[slotNum - 1];

          String? subjectName;
          String? teacherName;

          if (slot != null && slot.teacherId != null && slot.subjectId != null) {
            subjectName = subjects[slot.subjectId]?.name ?? 'Unknown';
            teacherName = teachers[slot.teacherId]?.name ?? 'Unknown';
          }

          dayEntries.add(
            ClassRoutineEntry(
              day: day,
              slotNumber: slotNum,
              timeRange: timeRange,
              subjectName: subjectName,
              teacherName: teacherName,
              breakConfig: null,
            ),
          );

          // Add break if it exists after this slot
          final breakConfig = dayConfig.breaks.firstWhereOrNull((b) => b.afterSlot == slotNum - 1);
          if (breakConfig != null) {
            dayEntries.add(
              ClassRoutineEntry(
                day: day,
                slotNumber: null,
                timeRange: null,
                subjectName: null,
                teacherName: null,
                breakConfig: breakConfig,
              ),
            );
          }
        }

        // Add any remaining breaks at the end of the day
        final remainingBreaks = dayConfig.breaks.where((b) => b.afterSlot == slotsPerDay).toList();
        for (var breakConfig in remainingBreaks) {
          dayEntries.add(
            ClassRoutineEntry(
              day: day,
              slotNumber: null,
              timeRange: null,
              subjectName: null,
              teacherName: null,
              breakConfig: breakConfig,
            ),
          );
        }

        routine.addAll(dayEntries);
      }
    } catch (e) {
      debugPrint('Error fetching class routine: $e');
    } finally {
      isLoading.value = false;
    }
  }

  Color getColorForEntry(ClassRoutineEntry entry) {
    if (entry.isBreak) {
      return entry.breakConfig!.color;
    }
    if (entry.subjectName == null || entry.teacherName == null) {
      return Colors.grey[200]!; // Empty slot color
    }
    MapEntry<String, SubjectModel>? subjectEntry;
    try {
      subjectEntry = subjects.entries.firstWhere(
        (s) => s.value.name == entry.subjectName,
      );
    } catch (e) {
      subjectEntry = null; // No matching subject found
    }
    final subjectId = subjectEntry?.key;
    return subjectId != null ? _generateColor(subjectId) : Colors.blue[100]!; // Fallback color
  }
}

// ClassRoutineScreen Widget
class ClassRoutineScreen extends StatefulWidget {
  final String classroomId;

  const ClassRoutineScreen({super.key, required this.classroomId});

  @override
  State<ClassRoutineScreen> createState() => _ClassRoutineScreenState();
}

class _ClassRoutineScreenState extends State<ClassRoutineScreen> {
  late ClassRoutineController controller;
  final ScrollController headerHorizontalController = ScrollController();
  final ScrollController contentHorizontalController = ScrollController();

  @override
  void initState() {
    super.initState();
    controller = Get.put(ClassRoutineController(classroomId: widget.classroomId), tag: widget.classroomId);
    headerHorizontalController.addListener(() {
      if (headerHorizontalController.hasClients && contentHorizontalController.hasClients) {
        if (contentHorizontalController.offset != headerHorizontalController.offset) {
          contentHorizontalController.jumpTo(headerHorizontalController.offset);
        }
      }
    });

    contentHorizontalController.addListener(() {
      if (contentHorizontalController.hasClients && headerHorizontalController.hasClients) {
        if (headerHorizontalController.offset != contentHorizontalController.offset) {
          headerHorizontalController.jumpTo(contentHorizontalController.offset);
        }
      }
    });
  }

  @override
  void dispose() {
    super.dispose();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      headerHorizontalController.dispose();
      contentHorizontalController.dispose();
      Get.delete<ClassRoutineController>(tag: widget.classroomId);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).cardColor,
      appBar: AppBar(
        title: Text(
          AppHelper.translate('class_routine').toTitleCase(),
          style: Theme.of(context).textTheme.titleLarge?.copyWith(fontSize: 15, fontWeight: FontWeight.w700),
        ),
      ),
      body: Obx(
        () {
          if (controller.isLoading.value) {
            return const Center(child: LoadingAnimationWidget());
          }

          final days = controller.dayConfigs.where((config) => config.isActive).map((config) => config.day).toList();
          if (days.isEmpty) {
            return Center(child: Text(AppHelper.translate('no_active_days')));
          }

          if (controller.routine.isEmpty) {
            return Center(child: Text(AppHelper.translate('no_routine_available')));
          }

          return SingleChildScrollView(
            padding: EdgeInsets.symmetric(horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing, vertical: kSpacing),

            child: LayoutBuilder(
              builder: (context, constraints) {
                final defaultColumnWidth = constraints.maxWidth < 600 ? 120.0 : 200.0;
                final columnWidth = _calculateColumnWidth(context, days, defaultColumnWidth, constraints.maxWidth);
                final adjustedTotalWidth = days.length * (columnWidth + 4);

                return ScrollConfiguration(
                  behavior: ScrollConfiguration.of(context).copyWith(
                    scrollbars: true,
                    dragDevices: {PointerDeviceKind.touch, PointerDeviceKind.mouse},
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SingleChildScrollView(
                        controller: headerHorizontalController,
                        scrollDirection: Axis.horizontal,
                        child: _buildHeader(days, columnWidth, adjustedTotalWidth),
                      ),
                      SingleChildScrollView(
                        controller: contentHorizontalController,
                        scrollDirection: Axis.horizontal,
                        child: SingleChildScrollView(
                          scrollDirection: Axis.vertical,
                          child: _buildRoutineTable(context, days, columnWidth, adjustedTotalWidth),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }

  Widget _buildHeader(List<String> days, double columnWidth, double totalWidth) {
    final today = DateFormat('EEEE').format(DateTime.now()); // Highlights Friday, September 12, 2025
    return Container(
      width: totalWidth,
      height: 40,
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        border: Border(bottom: BorderSide(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1))),
      ),
      child: Row(
        children: days
            .map(
              (day) => Container(
                width: columnWidth,
                height: 40,
                margin: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  color: day == today ? Theme.of(context).colorScheme.primary.withOpacity(0.1) : Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Center(
                  child: Text(
                    day,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: day == today ? FontWeight.bold : FontWeight.normal, color: day == today ? Theme.of(context).colorScheme.primary : null),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            )
            .toList(),
      ),
    );
  }

  Widget _buildRoutineTable(BuildContext context, List<String> days, double columnWidth, double totalWidth) {
    final maxRows = days.isNotEmpty
        ? controller.dayConfigs.where((config) => config.isActive).fold<int>(0, (max, config) {
            final breaks = config.breaks.length;
            return (config.slots + breaks) > max ? (config.slots + breaks) : max;
          })
        : 0;

    final dayContents = <String, List<ClassRoutineEntry?>>{};
    for (var day in days) {
      final dayConfig = controller.dayConfigs.firstWhere(
        (config) => config.day == day,
        orElse: () => DayConfig(day: day, isActive: false, slots: 0),
      );
      final content = <ClassRoutineEntry?>[];

      for (int slotIndex = 0; slotIndex < dayConfig.slots; slotIndex++) {
        final slotNumber = slotIndex + 1;
        ClassRoutineEntry? entry;
        try {
          entry = controller.routine.firstWhere(
            (e) => e.day == day && e.slotNumber == slotNumber && !e.isBreak,
          );
        } catch (e) {
          entry = null;
        }
        final dayTimeRange = _getTimeRangeForSlot(slotNumber, day);
        if (entry != null && dayTimeRange != null) {
          content.add(
            ClassRoutineEntry(
              day: entry.day,
              slotNumber: entry.slotNumber,
              timeRange: dayTimeRange,
              subjectName: entry.subjectName,
              teacherName: entry.teacherName,
              breakConfig: entry.breakConfig,
            ),
          );
        } else {
          content.add(null);
        }

        final breakConfig = dayConfig.breaks.firstWhereOrNull((b) => b.afterSlot == slotIndex);
        if (breakConfig != null) {
          content.add(
            ClassRoutineEntry(
              day: day,
              slotNumber: null,
              timeRange: null,
              subjectName: null,
              teacherName: null,
              breakConfig: breakConfig,
            ),
          );
        }
      }

      final breakConfig = dayConfig.breaks.firstWhereOrNull((b) => b.afterSlot == dayConfig.slots);
      if (breakConfig != null) {
        content.add(
          ClassRoutineEntry(
            day: day,
            slotNumber: null,
            timeRange: null,
            subjectName: null,
            teacherName: null,
            breakConfig: breakConfig,
          ),
        );
      }

      dayContents[day] = content;
    }

    return SizedBox(
      width: totalWidth,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: List.generate(maxRows, (rowIndex) {
          return Row(
            children: days.map((day) {
              final dayConfig = controller.dayConfigs.firstWhere(
                (config) => config.day == day,
                orElse: () => DayConfig(day: day, isActive: false, slots: 0),
              );
              final content = dayContents[day]!;

              if (rowIndex >= content.length) {
                return Container(
                  width: columnWidth,
                  height: 60,
                  margin: const EdgeInsets.all(2),
                  color: Theme.of(context).cardColor,
                );
              }

              final entry = content[rowIndex];

              if (entry == null || (!entry.isBreak && entry.subjectName == null)) {
                int slotCount = 0;
                for (int i = 0; i <= rowIndex && i < content.length; i++) {
                  final e = content[i];
                  if (e != null && !e.isBreak) {
                    slotCount++;
                  }
                }

                if (slotCount > dayConfig.slots || slotCount == 0) {
                  return Container(
                    width: columnWidth,
                    height: 60,
                    margin: const EdgeInsets.all(2),
                    color: Theme.of(context).colorScheme.onSurface.withOpacity(0.3),
                  );
                }

                return Container(
                  width: columnWidth,
                  height: 60,
                  margin: const EdgeInsets.all(2),
                  padding: const EdgeInsets.all(4),
                  color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppHelper.translate('unassigned'),
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(),
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        AppHelper.translate('na'),
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 10),
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        _getTimeRangeForSlot(slotCount, day)?.format(context) ?? AppHelper.translate('na'),
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 10),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                );
              }

              if (entry.isBreak) {
                return Container(
                  width: columnWidth,
                  height: 60,
                  margin: const EdgeInsets.all(2),
                  padding: const EdgeInsets.all(4),
                  color: entry.breakConfig!.color,
                  child: Center(
                    child: Text(
                      entry.breakConfig!.name,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.white, fontStyle: FontStyle.italic),
                      textAlign: TextAlign.center,
                    ),
                  ),
                );
              }

              final color = controller.getColorForEntry(entry);
              return Container(
                width: columnWidth,
                height: 60,
                margin: const EdgeInsets.all(2),
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: color,
                  border: Border.all(color: color),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.subjectName ?? AppHelper.translate('unassigned'),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.white),
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      entry.teacherName ?? AppHelper.translate('na'),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 10, color: Colors.white),
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      entry.timeRange?.format(context) ?? AppHelper.translate('na'),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 10, color: Colors.white),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              );
            }).toList(),
          );
        }),
      ),
    );
  }

  double _calculateColumnWidth(BuildContext context, List<String> days, double defaultColumnWidth, double constraintsMaxWidth) {
    if (days.isEmpty) return defaultColumnWidth;

    final totalMargin = days.length * 4;
    final availableWidth = constraintsMaxWidth - totalMargin;

    if (constraintsMaxWidth < 600) {
      return defaultColumnWidth;
    }

    final calculatedColumnWidth = availableWidth / days.length;
    return calculatedColumnWidth.clamp(120.0, defaultColumnWidth);
  }

  TimeRange? _getTimeRangeForSlot(int slotNumber, String day) {
    final dayConfig = controller.dayConfigs.firstWhere(
      (config) => config.day == day,
      orElse: () => DayConfig(day: day, isActive: false, slots: 0),
    );
    if (!dayConfig.isActive || slotNumber > dayConfig.timeRanges.length) {
      return null;
    }
    return dayConfig.timeRanges[slotNumber - 1];
  }
}
