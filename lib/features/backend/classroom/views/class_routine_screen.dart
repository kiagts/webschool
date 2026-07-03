import 'dart:math';
import 'dart:ui';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/config/themes/app_theme.dart';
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

// Ensure this points to your actual AppTheme file
import '../../../../models/schedule/academic_schedule_model.dart';

// --- MODELS ---

class ClassRoutineEntry {
  final String day;
  final int? slotNumber;
  final TimeRange? timeRange;
  final String? subjectName;
  final String? teacherName;
  final BreakConfig? breakConfig;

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

// --- CONTROLLER ---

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

  // Solid palette - will be made soft/transparent in the UI
  final List<Color> _subjectPalette = [
    const Color(0xFF4A90E2), // Blue
    const Color(0xFF9013FE), // Purple
    const Color(0xFF50E3C2), // Teal
    const Color(0xFFF5A623), // Orange
    const Color(0xFFE91E63), // Pink
    const Color(0xFF7ED321), // Green
    const Color(0xFF00BCD4), // Cyan
    const Color(0xFFFF5722), // Deep Orange
    const Color(0xFF673AB7), // Deep Purple
    const Color(0xFF8BC34A), // Light Green
  ];

  @override
  void onReady() {
    super.onReady();
    runningYear = institutionSettingController.schoolSetting.value?.runningYear ?? 'default';
    fetchClassRoutine();
  }

  Color _generateColor(String subjectId) {
    if (subjectColors.containsKey(subjectId)) return subjectColors[subjectId]!;
    final hash = subjectId.hashCode;
    final index = hash.abs() % _subjectPalette.length;
    final color = _subjectPalette[index];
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

      DocumentSnapshot settingsDoc = await firestoreRefs.scheduleRef.doc(runningYear).get();
      if (settingsDoc.exists) {
        final data = settingsDoc.data() as Map<String, dynamic>?;
        if (data != null && data.containsKey('dayConfigs')) {
          List<dynamic> configs = data['dayConfigs'];
          final fetchedConfigs = configs.map((json) => DayConfig.fromJson(json)).toList();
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
          dayConfigs.value = days.map((day) => DayConfig(day: day, isActive: false, slots: 0)).toList();
        }
      } else {
        dayConfigs.value = days.map((day) => DayConfig(day: day, isActive: false, slots: 0)).toList();
      }

      QuerySnapshot subjectSnapshot = await firestoreRefs.subjectRef.where('running_year', isEqualTo: runningYear).get();
      subjects.value = {for (var doc in subjectSnapshot.docs) doc.id: SubjectModel.fromFirestore(doc)};
      for (var subject in subjects.values) {
        _generateColor(subject.id!);
      }

      QuerySnapshot teacherSnapshot = await firestoreRefs.userRef.where('schoolId', isEqualTo: firestoreRefs.schoolId.value).where('role', isEqualTo: 'teacher').get();
      teachers.value = {for (var doc in teacherSnapshot.docs) doc.id: UserModel.fromFirestore(doc)};

      QuerySnapshot scheduleSnapshot = await firestoreRefs.scheduleRef.doc(runningYear).collection('timeslot').where('classroomId', isEqualTo: classroomId).get();

      for (var dayConfig in dayConfigs) {
        if (!dayConfig.isActive) continue;
        final day = dayConfig.day;
        final slotsPerDay = dayConfig.slots;
        final List<ScheduleSlot?> slots = List.filled(slotsPerDay, null);

        final List<ClassRoutineEntry> dayEntries = [];

        for (var doc in scheduleSnapshot.docs) {
          final data = doc.data() as Map<String, dynamic>;
          final slotDay = data['day'] as String;
          final slotNum = data['slotNumber'] as int;
          if (slotDay == day && slotNum >= 1 && slotNum <= slotsPerDay) {
            slots[slotNum - 1] = ScheduleSlot.fromJson(data);
          }
        }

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
            ),
          );

          final breakConfig = dayConfig.breaks.firstWhereOrNull((b) => b.afterSlot == slotNum - 1);
          if (breakConfig != null) {
            dayEntries.add(ClassRoutineEntry(day: day, breakConfig: breakConfig));
          }
        }

        routine.addAll(dayEntries);
      }
    } catch (e) {
      debugPrint('Error fetching routine: $e');
    } finally {
      isLoading.value = false;
    }
  }

  Color getColorForEntry(ClassRoutineEntry entry) {
    if (entry.isBreak) return entry.breakConfig?.color ?? const Color(0xFFF5F5F5);
    if (entry.subjectName == null) return Colors.transparent;

    MapEntry<String, SubjectModel>? subjectEntry;
    try {
      subjectEntry = subjects.entries.firstWhere((s) => s.value.name == entry.subjectName);
    } catch (e) {
      subjectEntry = null;
    }

    final subjectId = subjectEntry?.key;
    return subjectId != null ? _generateColor(subjectId) : _subjectPalette.first;
  }
}

// --- SCREEN ---

class ClassRoutineScreen extends StatefulWidget {
  final String classroomId;
  const ClassRoutineScreen({super.key, required this.classroomId});

  @override
  State<ClassRoutineScreen> createState() => _ClassRoutineScreenState();
}

class _ClassRoutineScreenState extends State<ClassRoutineScreen> {
  late ClassRoutineController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.put(ClassRoutineController(classroomId: widget.classroomId), tag: widget.classroomId);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        Get.delete<ClassRoutineController>(tag: widget.classroomId);
      }
    });
    super.dispose();
  }

  bool _isTimeActive(String timeText, String entryDay) {
    try {
      final now = DateTime.now();
      final today = DateFormat('EEEE', 'en_US').format(now);
      if (today != entryDay) return false;

      final parts = timeText.split(' - ');
      if (parts.length != 2) return false;

      DateTime parseTime(String t) {
        t = t.trim();
        final isAMPM = t.toLowerCase().contains('am') || t.toLowerCase().contains('pm');
        final format = isAMPM ? DateFormat('h:mm a') : DateFormat('H:mm');
        final parsed = format.parse(t);
        return DateTime(now.year, now.month, now.day, parsed.hour, parsed.minute);
      }

      final start = parseTime(parts[0]);
      final end = parseTime(parts[1]);
      return now.isAfter(start) && now.isBefore(end);
    } catch (e) {
      return false;
    }
  }

  void _showClassDetails(BuildContext context, ClassRoutineEntry entry, Color cardColor) {
    final theme = Theme.of(context);
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: theme.scaffoldBackgroundColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(color: theme.dividerColor, borderRadius: BorderRadius.circular(4)),
                ),
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: cardColor.withOpacity(0.2),
                      shape: BoxShape.circle,
                      border: Border.all(color: cardColor, width: 2),
                    ),
                    child: Icon(
                      entry.isBreak ? Icons.coffee_rounded : Icons.menu_book_rounded,
                      color: cardColor,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          entry.isBreak ? entry.breakConfig!.name : (entry.subjectName ?? "Free Slot"),
                          style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          entry.timeRange?.format(context) ?? "--:--",
                          style: theme.textTheme.bodySmall?.copyWith(color: theme.primaryColor, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              if (!entry.isBreak && entry.subjectName != null) ...[
                Row(
                  children: [
                    const Icon(Icons.person_outline_rounded, size: 20, color: Colors.grey),
                    const SizedBox(width: 12),
                    Text("Teacher: ${entry.teacherName ?? 'Not Assigned'}", style: theme.textTheme.titleMedium),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    const Icon(Icons.calendar_today_rounded, size: 20, color: Colors.grey),
                    const SizedBox(width: 12),
                    Text("Day: ${entry.day}", style: theme.textTheme.titleMedium),
                  ],
                ),
                const SizedBox(height: 32),
              ],
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        elevation: 0,
        centerTitle: true,
        surfaceTintColor: Colors.transparent,
        title: Text(
          AppHelper.translate('class_routine').toTitleCase(),
          style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
        ),
      ),
      body: Obx(() {
        if (controller.isLoading.value) {
          return const Center(child: LoadingAnimationWidget());
        }

        final days = controller.dayConfigs.where((config) => config.isActive).map((config) => config.day).toList();

        if (days.isEmpty) {
          return Center(
            child: Text(AppHelper.translate('no_active_days'), style: theme.textTheme.titleMedium?.copyWith(color: theme.disabledColor)),
          );
        }

        return LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth < 750) {
              return _buildMobileLayout(context, days);
            } else {
              return _buildDesktopLayout(context, days);
            }
          },
        );
      }),
    );
  }

  // ==============================================================
  // MOBILE LAYOUT (Swipeable TabBar with Arrows & TabBarView)
  // ==============================================================
  Widget _buildMobileLayout(BuildContext context, List<String> days) {
    final theme = Theme.of(context);

    // Automatically select 'today' if it exists in active days, else default to first day
    final today = DateFormat('EEEE', 'en_US').format(DateTime.now());
    int initialIndex = days.indexOf(today);
    if (initialIndex == -1) initialIndex = 0;

    return DefaultTabController(
      length: days.length,
      initialIndex: initialIndex,
      child: Column(
        children: [
          // 1. Horizontal Scrollable TabBar with Arrows
          Container(
            height: 46, // Compact height
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(24),
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 6, offset: const Offset(0, 2))],
            ),
            child: Builder(
              // Needed to access the DefaultTabController
              builder: (BuildContext context) {
                final tabController = DefaultTabController.of(context);

                return Row(
                  children: [
                    // LEFT ARROW BUTTON
                    AnimatedBuilder(
                      animation: tabController,
                      builder: (context, child) {
                        final isFirst = tabController.index == 0;
                        return InkWell(
                          borderRadius: const BorderRadius.horizontal(left: Radius.circular(24)),
                          onTap: isFirst
                              ? null
                              : () {
                                  tabController.animateTo(tabController.index - 1);
                                },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            child: Icon(Icons.chevron_left_rounded, color: isFirst ? theme.disabledColor.withOpacity(0.3) : theme.primaryColor, size: 24),
                          ),
                        );
                      },
                    ),

                    // TAB BAR
                    Expanded(
                      child: TabBar(
                        isScrollable: true,
                        tabAlignment: TabAlignment.center, // Keeps items centered cleanly
                        dividerColor: Colors.transparent, // Hides native bottom underline
                        indicatorSize: TabBarIndicatorSize.tab,
                        indicatorPadding: const EdgeInsets.all(4),
                        labelPadding: const EdgeInsets.symmetric(horizontal: 16),
                        indicator: BoxDecoration(
                          color: theme.primaryColor,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        labelColor: Colors.white,
                        unselectedLabelColor: theme.disabledColor,
                        labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                        unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                        splashBorderRadius: BorderRadius.circular(20),
                        tabs: days
                            .map(
                              (day) => Tab(
                                child: Text(day.substring(0, 3)), // Mon, Tue, Wed
                              ),
                            )
                            .toList(),
                      ),
                    ),

                    // RIGHT ARROW BUTTON
                    AnimatedBuilder(
                      animation: tabController,
                      builder: (context, child) {
                        final isLast = tabController.index == days.length - 1;
                        return InkWell(
                          borderRadius: const BorderRadius.horizontal(right: Radius.circular(24)),
                          onTap: isLast
                              ? null
                              : () {
                                  tabController.animateTo(tabController.index + 1);
                                },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            child: Icon(Icons.chevron_right_rounded, color: isLast ? theme.disabledColor.withOpacity(0.3) : theme.primaryColor, size: 24),
                          ),
                        );
                      },
                    ),
                  ],
                );
              },
            ),
          ),

          // 2. Swipeable TabBarView Content
          Expanded(
            child: TabBarView(
              physics: const BouncingScrollPhysics(),
              children: days.map((activeDay) {
                final dayConfig = controller.dayConfigs.firstWhere((c) => c.day == activeDay);

                List<ClassRoutineEntry?> entries = [];
                for (int i = 0; i < dayConfig.slots; i++) {
                  final slotNum = i + 1;
                  final entry = controller.routine.firstWhereOrNull((e) => e.day == activeDay && e.slotNumber == slotNum && !e.isBreak);
                  final time = dayConfig.timeRanges.length >= slotNum ? dayConfig.timeRanges[slotNum - 1] : null;

                  if (entry != null) {
                    entries.add(ClassRoutineEntry(day: activeDay, slotNumber: slotNum, timeRange: time, subjectName: entry.subjectName, teacherName: entry.teacherName));
                  } else {
                    entries.add(ClassRoutineEntry(day: activeDay, slotNumber: slotNum, timeRange: time));
                  }

                  final brk = dayConfig.breaks.firstWhereOrNull((b) => b.afterSlot == i);
                  if (brk != null) entries.add(ClassRoutineEntry(day: activeDay, breakConfig: brk));
                }

                if (entries.isEmpty) {
                  return Center(
                    child: Text("No classes", style: TextStyle(color: theme.disabledColor)),
                  );
                }

                return ListView.builder(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  itemCount: entries.length,
                  itemBuilder: (context, index) {
                    return _buildMobileCard(context, entries[index]!);
                  },
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMobileCard(BuildContext context, ClassRoutineEntry entry) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final timeText = entry.timeRange?.format(context) ?? "--:--";
    final isNow = _isTimeActive(timeText, entry.day);

    // 1. FREE SLOT (Compact)
    if (!entry.isBreak && entry.subjectName == null) {
      return Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF2A2D3E) : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: theme.disabledColor.withOpacity(0.15)),
        ),
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(color: theme.primaryColor, borderRadius: BorderRadius.circular(6)),
              child: Text(
                "${entry.slotNumber}",
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
              ),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  timeText,
                  style: TextStyle(color: theme.disabledColor, fontWeight: FontWeight.w600, fontSize: 13),
                ),
                Text(
                  "Free Slot",
                  style: TextStyle(color: theme.disabledColor.withOpacity(0.6), fontStyle: FontStyle.italic, fontSize: 13),
                ),
              ],
            ),
          ],
        ),
      );
    }

    // 2. BREAK SLOT (Compact)
    if (entry.isBreak) {
      final breakColor = entry.breakConfig?.color ?? Colors.orange;
      return Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: breakColor,
          borderRadius: BorderRadius.circular(12),
        ),
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.local_cafe_rounded, color: Colors.white, size: 18),
            const SizedBox(width: 8),
            Text(
              entry.breakConfig!.name,
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
            ),
          ],
        ),
      );
    }

    // 3. ACTIVE SUBJECT CARD (Compact)
    final cardColor = controller.getColorForEntry(entry);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF2A2D3E) : Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(color: cardColor.withOpacity(0.06), spreadRadius: 0, blurRadius: 8, offset: const Offset(0, 3)),
        ],
        border: isNow ? Border.all(color: cardColor, width: 2) : Border.all(color: Colors.transparent),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Material(
          color: cardColor.withOpacity(0.06), // Soft background
          child: InkWell(
            onTap: () => _showClassDetails(context, entry, cardColor),
            child: Padding(
              padding: const EdgeInsets.all(12.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: theme.primaryColor,
                          borderRadius: BorderRadius.circular(6),
                          boxShadow: [BoxShadow(color: theme.primaryColor.withOpacity(0.2), blurRadius: 4, offset: const Offset(0, 2))],
                        ),
                        child: Text(
                          "${entry.slotNumber}",
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(timeText, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                      const Spacer(),
                      if (isNow) _buildLiveBadge(),
                    ],
                  ),

                  const SizedBox(height: 12),

                  Padding(
                    padding: const EdgeInsets.only(left: 42.0), // Indent aligned to slot badge width
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          entry.subjectName!,
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15, // Compact subject text
                            color: isDark ? Colors.white : const Color(0xFF2D3142),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                entry.teacherName ?? "Not Assigned",
                                style: TextStyle(color: theme.disabledColor, fontSize: 13),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Icon(Icons.people_alt_outlined, color: theme.disabledColor, size: 16),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLiveBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(color: Colors.redAccent, borderRadius: BorderRadius.circular(4)),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.fiber_manual_record, color: Colors.white, size: 6),
          SizedBox(width: 4),
          Text(
            "NOW",
            style: TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  // ==============================================================
  // DESKTOP LAYOUT (Independent Column Grid)
  // ==============================================================
  Widget _buildDesktopLayout(BuildContext context, List<String> days) {
    final theme = Theme.of(context);
    final today = DateFormat('EEEE', 'en_US').format(DateTime.now());

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24.0),
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFFF4F8FB),
          border: Border.all(color: const Color(0xFFD0D9E2), width: 1.5),
        ),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: days.map((day) {
              bool isToday = day == today;
              return Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    color: isToday ? Colors.white : Colors.transparent, // Highlight today background slightly
                    border: Border(
                      left: day != days.first ? const BorderSide(color: Colors.white, width: 2) : BorderSide.none,
                      // We use a transparent 3px border for non-active days to guarantee perfect height alignment
                      top: BorderSide(color: isToday ? theme.primaryColor : Colors.transparent, width: 3),
                    ),
                  ),
                  child: _buildDesktopDayColumn(context, day, isToday),
                ),
              );
            }).toList(),
          ),
        ),
      ),
    );
  }

  Widget _buildDesktopDayColumn(BuildContext context, String day, bool isToday) {
    final theme = Theme.of(context);
    var dayConfig = controller.dayConfigs.firstWhereOrNull((c) => c.day == day);
    bool isActive = dayConfig != null && dayConfig.isActive;

    List<Widget> items = [];

    // --- Column Header ---
    items.add(
      Container(
        color: isToday ? theme.primaryColor : Colors.grey.shade200, // Muted grey for non-active days
        padding: const EdgeInsets.symmetric(vertical: 16),
        alignment: Alignment.center,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              day,
              style: TextStyle(
                color: isToday ? Colors.white : Colors.black87, // High contrast
                fontWeight: FontWeight.bold,
                fontSize: 13,
              ),
            ),
            if (isToday) ...[
              const SizedBox(width: 6),
              const Icon(Icons.star, color: Colors.yellow, size: 14),
            ],
          ],
        ),
      ),
    );

    if (isActive) {
      for (int i = 0; i < dayConfig.slots; i++) {
        int slotNum = i + 1;

        var entry = controller.routine.firstWhereOrNull((e) => e.day == day && e.slotNumber == slotNum && !e.isBreak);
        TimeRange? cellTime = dayConfig.timeRanges.length >= slotNum ? dayConfig.timeRanges[slotNum - 1] : null;

        bool isSlotActive = isToday && _isTimeActive(cellTime?.format(context) ?? "", day);

        // --- 1. SLOT CARD ---
        if (entry != null && entry.subjectName != null) {
          final cardColor = controller.getColorForEntry(entry);
          items.add(
            Container(
              height: 110,
              decoration: BoxDecoration(
                color: cardColor.withOpacity(0.06), // Very soft and clean opacity
                border: Border(
                  bottom: const BorderSide(color: Colors.white, width: 2),
                  top: isSlotActive ? BorderSide(color: cardColor, width: 1.5) : BorderSide.none,
                  right: isSlotActive ? BorderSide(color: cardColor, width: 1.5) : BorderSide.none,
                  left: isSlotActive ? BorderSide(color: cardColor, width: 1.5) : BorderSide.none,
                ),
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () => _showClassDetails(context, entry, cardColor),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(color: theme.primaryColor, borderRadius: BorderRadius.circular(4)),
                              child: Text(
                                "$slotNum",
                                style: const TextStyle(fontSize: 11, color: Colors.white, fontWeight: FontWeight.bold),
                              ),
                            ),
                            if (isSlotActive)
                              _buildLiveBadge()
                            else
                              Text(
                                cellTime?.format(context) ?? "--:--",
                                style: const TextStyle(fontSize: 11, color: Colors.black54, fontWeight: FontWeight.w600),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                entry.subjectName!,
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF2D3142)),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                entry.teacherName ?? "",
                                style: const TextStyle(fontSize: 11, color: Color(0xFF4F5B66)),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        } else {
          // Empty Free Slot
          items.add(
            Container(
              height: 110,
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: Colors.white, width: 2)),
              ),
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(color: theme.primaryColor, borderRadius: BorderRadius.circular(4)),
                        child: Text(
                          "$slotNum",
                          style: const TextStyle(fontSize: 11, color: Colors.white, fontWeight: FontWeight.bold),
                        ),
                      ),
                      Text(
                        cellTime?.format(context) ?? "--:--",
                        style: const TextStyle(fontSize: 11, color: Colors.black54, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                  const Expanded(
                    child: Center(
                      child: Text("-", style: TextStyle(color: Colors.black26, fontSize: 16)),
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        // --- 2. BREAK CARD ---
        var brk = dayConfig.breaks.firstWhereOrNull((b) => b.afterSlot == i);
        if (brk != null) {
          final breakColor = brk.color ?? Colors.orangeAccent;

          items.add(
            Container(
              height: 50,
              decoration: BoxDecoration(
                color: breakColor, // Restored raw break color with no opacity drop
                border: const Border(
                  bottom: BorderSide(color: Colors.white, width: 2),
                ),
              ),
              alignment: Alignment.center,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.coffee_rounded, color: Colors.white, size: 16),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      brk.name,
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          );
        }
      }
    } else {
      items.add(
        const Padding(
          padding: EdgeInsets.all(24.0),
          child: Center(
            child: Text("No Classes", style: TextStyle(color: Colors.black26)),
          ),
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.max,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: items,
    );
  }
}
