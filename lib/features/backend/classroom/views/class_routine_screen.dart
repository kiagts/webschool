import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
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

// Pastikan import model Anda sesuai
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

  // Palet dasar, nanti akan dirender dengan opacity di UI agar soft
  final List<Color> _subjectPalette = [
    const Color(0xFF3B82F6), // Soft Blue
    const Color(0xFF8B5CF6), // Soft Purple
    const Color(0xFF10B981), // Emerald
    const Color(0xFFF59E0B), // Amber
    const Color(0xFFF43F5E), // Rose
    const Color(0xFF06B6D4), // Cyan
    const Color(0xFFE56A63), // Soft Coral
    const Color(0xFF8B5CF6), // Violet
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
    if (entry.isBreak) return entry.breakConfig?.color ?? const Color(0xFFF59E0B);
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

  // Clean Futuristic Pastel Palette
  final Color _bgScaffold = const Color(0xFFF4F7FC);
  final Color _primarySoft = const Color(0xFF3B82F6);
  final Color _accentGlow = const Color(0xFF3B82F6).withOpacity(0.15);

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
                  decoration: BoxDecoration(color: theme.dividerColor.withOpacity(0.1), borderRadius: BorderRadius.circular(4)),
                ),
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: cardColor.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      entry.isBreak ? Remix.cup_line : Remix.book_open_line,
                      color: cardColor,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          entry.isBreak ? entry.breakConfig!.name : (entry.subjectName ?? "Free Slot"),
                          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18, color: theme.colorScheme.onSurface),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          entry.timeRange?.format(context) ?? "--:--",
                          style: TextStyle(color: cardColor, fontWeight: FontWeight.w600, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              if (!entry.isBreak && entry.subjectName != null) ...[
                _buildModalRowInfo(context, Remix.user_smile_line, "Teacher", entry.teacherName ?? 'Not Assigned'),
                const SizedBox(height: 16),
                _buildModalRowInfo(context, Remix.calendar_line, "Day", entry.day),
                const SizedBox(height: 32),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildModalRowInfo(BuildContext context, IconData icon, String label, String value) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(color: theme.dividerColor.withOpacity(0.05), borderRadius: BorderRadius.circular(8)),
          child: Icon(icon, size: 16, color: theme.disabledColor),
        ),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: TextStyle(fontSize: 11, color: theme.disabledColor)),
            Text(
              value,
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: theme.colorScheme.onSurface),
            ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isDesktop = ResponsiveBuilder.isDesktop(context);

    // Edge-to-edge on mobile, soft background on desktop
    final scaffoldBg = isDesktop ? (isDark ? theme.scaffoldBackgroundColor : _bgScaffold) : theme.cardColor;

    return Scaffold(
      backgroundColor: scaffoldBg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(color: isDark ? Colors.white70 : Colors.black87),
        centerTitle: true,
        leading: IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Remix.arrow_left_s_line, size: 22),
        ),
        title: Text(
          AppHelper.translate('class_routine').toUpperCase(),
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: isDark ? Colors.white60 : Colors.black54,
            letterSpacing: 1.5,
          ),
        ),
      ),
      body: Obx(() {
        if (controller.isLoading.value) {
          return const Center(child: LoadingAnimationWidget());
        }

        final days = controller.dayConfigs.where((config) => config.isActive).map((config) => config.day).toList();

        if (days.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Remix.calendar_close_line, size: 36, color: theme.disabledColor.withOpacity(0.4)),
                const SizedBox(height: 14),
                Text(
                  AppHelper.translate('no_active_days'),
                  style: TextStyle(color: theme.disabledColor, fontSize: 13, fontWeight: FontWeight.w500),
                ),
              ],
            ),
          );
        }

        return LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth < 750) {
              return _buildMobileLayout(context, days, isDark);
            } else {
              return _buildDesktopLayout(context, days, isDark);
            }
          },
        );
      }),
    );
  }

  // ==============================================================
  // MOBILE LAYOUT (Soft Stacked Layout)
  // ==============================================================
  Widget _buildMobileLayout(BuildContext context, List<String> days, bool isDark) {
    final theme = Theme.of(context);
    final today = DateFormat('EEEE', 'en_US').format(DateTime.now());
    int initialIndex = days.indexOf(today);
    if (initialIndex == -1) initialIndex = 0;

    return DefaultTabController(
      length: days.length,
      initialIndex: initialIndex,
      child: Column(
        children: [
          // 1. Sleek TabBar
          Container(
            height: 48,
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E1E1E) : const Color(0xFFF8F9FA),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: theme.dividerColor.withOpacity(0.05)),
            ),
            child: TabBar(
              isScrollable: true,
              tabAlignment: TabAlignment.center,
              dividerColor: Colors.transparent,
              indicatorSize: TabBarIndicatorSize.tab,
              indicatorPadding: const EdgeInsets.all(4),
              labelPadding: const EdgeInsets.symmetric(horizontal: 20),
              indicator: BoxDecoration(
                color: theme.cardColor,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 8, offset: const Offset(0, 2)),
                ],
              ),
              labelColor: _primarySoft,
              unselectedLabelColor: theme.disabledColor,
              labelStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12, letterSpacing: 0.5),
              unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
              tabs: days.map((day) => Tab(text: day.substring(0, 3).toUpperCase())).toList(),
            ),
          ),

          // 2. TabBarView Content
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

                return ListView.separated(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                  itemCount: entries.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    return _buildMobileFuturisticCard(context, entries[index]!);
                  },
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMobileFuturisticCard(BuildContext context, ClassRoutineEntry entry) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final timeText = entry.timeRange?.format(context) ?? "--:--";
    final isNow = _isTimeActive(timeText, entry.day);

    // 1. FREE SLOT (Clean)
    if (!entry.isBreak && entry.subjectName == null) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E1E1E) : const Color(0xFFFAFAFA),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: theme.dividerColor.withOpacity(0.05)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(color: theme.dividerColor.withOpacity(0.05), borderRadius: BorderRadius.circular(8)),
              child: Text(
                "${entry.slotNumber}",
                style: TextStyle(color: theme.disabledColor, fontWeight: FontWeight.w700, fontSize: 11),
              ),
            ),
            const SizedBox(width: 14),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  timeText,
                  style: TextStyle(color: theme.disabledColor, fontWeight: FontWeight.w600, fontSize: 12),
                ),
                Text(
                  "Free Slot",
                  style: TextStyle(color: theme.disabledColor.withOpacity(0.5), fontStyle: FontStyle.italic, fontSize: 11),
                ),
              ],
            ),
          ],
        ),
      );
    }

    // 2. BREAK SLOT (Pill Soft)
    if (entry.isBreak) {
      final breakColor = entry.breakConfig?.color ?? const Color(0xFFF59E0B);
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
        decoration: BoxDecoration(
          color: breakColor.withOpacity(0.1),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: breakColor.withOpacity(0.2)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Remix.cup_line, color: breakColor, size: 16),
            const SizedBox(width: 8),
            Text(
              entry.breakConfig!.name.toUpperCase(),
              style: TextStyle(color: breakColor, fontWeight: FontWeight.w700, fontSize: 11, letterSpacing: 0.5),
            ),
          ],
        ),
      );
    }

    // 3. ACTIVE SUBJECT CARD (Futuristic)
    final cardColor = controller.getColorForEntry(entry);

    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1E1E) : theme.cardColor,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          if (isNow) BoxShadow(color: cardColor.withOpacity(0.15), spreadRadius: 0, blurRadius: 16, offset: const Offset(0, 4)),
        ],
        border: Border.all(color: isNow ? cardColor.withOpacity(0.5) : theme.dividerColor.withOpacity(0.06), width: isNow ? 1.5 : 1),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => _showClassDetails(context, entry, cardColor),
          child: Padding(
            padding: const EdgeInsets.all(14.0),
            child: Row(
              children: [
                // Kiri: Waktu & Status
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      timeText.split(' - ').first,
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: theme.colorScheme.onSurface),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      timeText.split(' - ').last,
                      style: TextStyle(fontWeight: FontWeight.w500, fontSize: 10, color: theme.disabledColor),
                    ),
                    if (isNow) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(color: const Color(0xFFE56A63).withOpacity(0.15), borderRadius: BorderRadius.circular(6)),
                        child: const Text(
                          "NOW",
                          style: TextStyle(color: Color(0xFFE56A63), fontSize: 9, fontWeight: FontWeight.w800, letterSpacing: 0.5),
                        ),
                      ),
                    ],
                  ],
                ),

                // Pemisah vertikal
                Container(
                  height: 40,
                  width: 2,
                  margin: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(color: cardColor.withOpacity(isNow ? 0.5 : 0.2), borderRadius: BorderRadius.circular(2)),
                ),

                // Kanan: Info Subject
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(color: cardColor.withOpacity(0.1), borderRadius: BorderRadius.circular(4)),
                            child: Text(
                              "SLOT ${entry.slotNumber}",
                              style: TextStyle(fontSize: 8, color: cardColor, fontWeight: FontWeight.w800, letterSpacing: 0.5),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        entry.subjectName!,
                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: theme.colorScheme.onSurface, letterSpacing: -0.2),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(Remix.user_smile_line, color: theme.disabledColor, size: 12),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              entry.teacherName ?? "Not Assigned",
                              style: TextStyle(color: theme.disabledColor.withOpacity(0.8), fontSize: 11, fontWeight: FontWeight.w500),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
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
    );
  }

  // ==============================================================
  // DESKTOP LAYOUT (Center Aligned, Futuristic Timetable)
  // ==============================================================
  Widget _buildDesktopLayout(BuildContext context, List<String> days, bool isDark) {
    final theme = Theme.of(context);
    final today = DateFormat('EEEE', 'en_US').format(DateTime.now());

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1100), // Lebih lebar untuk menampung kolom hari
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
          child: Container(
            decoration: BoxDecoration(
              color: theme.cardColor,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                if (!isDark) BoxShadow(color: _accentGlow, blurRadius: 40, spreadRadius: -5, offset: const Offset(0, 10)),
              ],
              border: Border.all(
                color: isDark ? Colors.white.withOpacity(0.05) : Colors.white.withOpacity(0.5),
                width: 2,
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: days.map((day) {
                    bool isToday = day == today;
                    return Expanded(
                      child: Container(
                        decoration: BoxDecoration(
                          color: isToday ? _primarySoft.withOpacity(0.03) : Colors.transparent,
                          border: Border(
                            left: day != days.first ? BorderSide(color: theme.dividerColor.withOpacity(0.05), width: 1) : BorderSide.none,
                          ),
                        ),
                        child: _buildDesktopDayColumn(context, day, isToday),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),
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
        color: isToday ? _primarySoft.withOpacity(0.1) : theme.dividerColor.withOpacity(0.03),
        padding: const EdgeInsets.symmetric(vertical: 16),
        alignment: Alignment.center,
        child: Column(
          children: [
            Text(
              day.toUpperCase(),
              style: TextStyle(
                color: isToday ? _primarySoft : theme.colorScheme.onSurface.withOpacity(0.6),
                fontWeight: FontWeight.w700,
                fontSize: 11,
                letterSpacing: 1.0,
              ),
            ),
            if (isToday) ...[
              const SizedBox(height: 4),
              Container(
                width: 20,
                height: 3,
                decoration: BoxDecoration(color: _primarySoft, borderRadius: BorderRadius.circular(2)),
              ),
            ],
          ],
        ),
      ),
    );

    items.add(Divider(height: 1, color: theme.dividerColor.withOpacity(0.05)));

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
                color: isSlotActive ? cardColor.withOpacity(0.1) : Colors.transparent,
                border: Border(
                  bottom: BorderSide(color: theme.dividerColor.withOpacity(0.05), width: 1),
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
                              decoration: BoxDecoration(color: cardColor.withOpacity(0.15), borderRadius: BorderRadius.circular(4)),
                              child: Text(
                                "$slotNum",
                                style: TextStyle(fontSize: 10, color: cardColor, fontWeight: FontWeight.w800),
                              ),
                            ),
                            if (isSlotActive)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                                decoration: BoxDecoration(color: const Color(0xFFE56A63).withOpacity(0.2), borderRadius: BorderRadius.circular(4)),
                                child: const Text(
                                  "NOW",
                                  style: TextStyle(color: Color(0xFFE56A63), fontSize: 8, fontWeight: FontWeight.w800),
                                ),
                              )
                            else
                              Text(
                                cellTime?.format(context) ?? "--:--",
                                style: TextStyle(fontSize: 10, color: theme.disabledColor, fontWeight: FontWeight.w600),
                              ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                entry.subjectName!,
                                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: theme.colorScheme.onSurface, letterSpacing: -0.2),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                entry.teacherName ?? "",
                                style: TextStyle(fontSize: 10, color: theme.disabledColor, fontWeight: FontWeight.w500),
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
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: theme.dividerColor.withOpacity(0.05), width: 1)),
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
                        decoration: BoxDecoration(color: theme.dividerColor.withOpacity(0.05), borderRadius: BorderRadius.circular(4)),
                        child: Text(
                          "$slotNum",
                          style: TextStyle(fontSize: 10, color: theme.disabledColor, fontWeight: FontWeight.w800),
                        ),
                      ),
                      Text(
                        cellTime?.format(context) ?? "--:--",
                        style: TextStyle(fontSize: 10, color: theme.disabledColor.withOpacity(0.5), fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                  Expanded(
                    child: Center(
                      child: Text("-", style: TextStyle(color: theme.disabledColor.withOpacity(0.3), fontSize: 16)),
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
          final breakColor = brk.color ?? const Color(0xFFF59E0B);

          items.add(
            Container(
              height: 40, // Dibuat lebih tipis agar rapi
              decoration: BoxDecoration(
                color: breakColor.withOpacity(0.1),
                border: Border(
                  bottom: BorderSide(color: theme.dividerColor.withOpacity(0.05), width: 1),
                ),
              ),
              alignment: Alignment.center,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Remix.cup_line, color: breakColor, size: 14),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      brk.name.toUpperCase(),
                      style: TextStyle(color: breakColor, fontWeight: FontWeight.w700, fontSize: 10, letterSpacing: 0.5),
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
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Center(
              child: Icon(Remix.prohibited_line, size: 24, color: theme.dividerColor.withOpacity(0.2)),
            ),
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
