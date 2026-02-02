import 'dart:math';
import 'dart:ui'; // Required for ImageFilter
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
import '../../../../models/schedule/teacher_schedule_model.dart';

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
  final RxMap<String, LinearGradient> subjectGradients = <String, LinearGradient>{}.obs;

  String? runningYear;
  final List<String> days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];

  // --- EXTENDED GRADIENT PALETTE ---
  final List<LinearGradient> _gradientPalette = [
    const LinearGradient(colors: [Color(0xFF6A82FB), Color(0xFFFC5C7D)]), // Primary
    const LinearGradient(colors: [Color(0xFF11998e), Color(0xFF38ef7d)]), // Green
    const LinearGradient(colors: [Color(0xFF00B4DB), Color(0xFF0083B0)]), // Blue
    const LinearGradient(colors: [Color(0xFF8E2DE2), Color(0xFF4A00E0)]), // Purple
    const LinearGradient(colors: [Color(0xFFFF9966), Color(0xFFFF5E62)]), // Orange-Red
    const LinearGradient(colors: [Color(0xFF56CCF2), Color(0xFF2F80ED)]), // Sky Blue
    const LinearGradient(colors: [Color(0xFFF2994A), Color(0xFFF2C94C)]), // Yellow-Orange
    const LinearGradient(colors: [Color(0xFFEB3349), Color(0xFFF45C43)]), // Red
    const LinearGradient(colors: [Color(0xFF4CB8C4), Color(0xFF3CD3AD)]), // Teal
    const LinearGradient(colors: [Color(0xFFDD5E89), Color(0xFFF7BB97)]), // Pink-Skin
    const LinearGradient(colors: [Color(0xFF1D976C), Color(0xFF93F9B9)]), // Greenish
    const LinearGradient(colors: [Color(0xFF2bc0e4), Color(0xFFeaecc6)]), // Light Cyan
    const LinearGradient(colors: [Color(0xFF403B4A), Color(0xFFE7E9BB)]), // Dark-Gold
    const LinearGradient(colors: [Color(0xFFDA22FF), Color(0xFF9733EE)]), // Violet
    const LinearGradient(colors: [Color(0xFFFF8008), Color(0xFFFFC837)]), // Sun
    const LinearGradient(colors: [Color(0xFFcc2b5e), Color(0xFF753a88)]), // Purple-Pink
    const LinearGradient(colors: [Color(0xFF42275a), Color(0xFF734b6d)]), // Dark Purple
    const LinearGradient(colors: [Color(0xFF20002c), Color(0xFFcbb4d4)]), // Dark-Light
    const LinearGradient(colors: [Color(0xFF3494E6), Color(0xFFEC6EAD)]), // Blue-Pink
    const LinearGradient(colors: [Color(0xFFec008c), Color(0xFFfc6767)]), // Strong Pink
    const LinearGradient(colors: [Color(0xFF141E30), Color(0xFF243B55)]), // Night
  ];

  @override
  void onReady() {
    super.onReady();
    runningYear = institutionSettingController.schoolSetting.value?.runningYear ?? 'default';
    fetchClassRoutine();
  }

  LinearGradient _generateGradient(String subjectId) {
    if (subjectGradients.containsKey(subjectId)) return subjectGradients[subjectId]!;

    final hash = subjectId.hashCode;
    final index = hash.abs() % _gradientPalette.length;
    final gradient = _gradientPalette[index];

    subjectGradients[subjectId] = gradient;
    return gradient;
  }

  Future<void> fetchClassRoutine() async {
    try {
      isLoading.value = true;
      routine.clear();
      dayConfigs.clear();
      subjects.clear();
      teachers.clear();
      subjectGradients.clear();

      // 1. Fetch Day Configs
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

      // 2. Fetch Subjects
      QuerySnapshot subjectSnapshot = await firestoreRefs.subjectRef.where('running_year', isEqualTo: runningYear).get();
      subjects.value = {for (var doc in subjectSnapshot.docs) doc.id: SubjectModel.fromFirestore(doc)};
      // Pre-assign gradients
      for (var subject in subjects.values) {
        _generateGradient(subject.id!);
      }

      // 3. Fetch Teachers
      QuerySnapshot teacherSnapshot = await firestoreRefs.userRef.where('schoolId', isEqualTo: firestoreRefs.schoolId.value).where('role', isEqualTo: 'teacher').get();
      teachers.value = {for (var doc in teacherSnapshot.docs) doc.id: UserModel.fromFirestore(doc)};

      // 4. Fetch Schedule
      QuerySnapshot scheduleSnapshot = await firestoreRefs.scheduleRef.doc(runningYear).collection('timeslot').where('classroomId', isEqualTo: classroomId).get();

      // 5. Build Routine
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

          // Check for break
          // Note: using slotNum - 1 to match 0-based config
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

  LinearGradient getGradientForEntry(ClassRoutineEntry entry) {
    if (entry.isBreak) return const LinearGradient(colors: [Colors.grey, Colors.grey]);
    if (entry.subjectName == null) return const LinearGradient(colors: [Colors.grey, Colors.grey]);

    MapEntry<String, SubjectModel>? subjectEntry;
    try {
      subjectEntry = subjects.entries.firstWhere((s) => s.value.name == entry.subjectName);
    } catch (e) {
      subjectEntry = null;
    }

    final subjectId = subjectEntry?.key;
    return subjectId != null ? _generateGradient(subjectId) : AppTheme.primaryGradient;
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
  final ScrollController headerHorizontalController = ScrollController();
  final ScrollController contentHorizontalController = ScrollController();

  // Layout Constants
  final double _rowHeight = 110.0;
  // REMOVED _breakHeight: Breaks now use _rowHeight to match grid

  @override
  void initState() {
    super.initState();
    controller = Get.put(ClassRoutineController(classroomId: widget.classroomId), tag: widget.classroomId);

    // Scroll Synchronization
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
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        headerHorizontalController.dispose();
        contentHorizontalController.dispose();
        Get.delete<ClassRoutineController>(tag: widget.classroomId);
      }
    });
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        flexibleSpace: ClipRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
            child: Container(
              color: theme.colorScheme.surface.withOpacity(0.4),
            ),
          ),
        ),
        title: Text(
          AppHelper.translate('class_routine').toTitleCase(),
          style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold, fontSize: 18),
        ),
      ),
      body: Stack(
        children: [
          // 1. BACKGROUND GRADIENT
          Container(
            decoration: BoxDecoration(
              gradient: isDark ? const LinearGradient(colors: [Color(0xFF1A1C28), Color(0xFF2D3047)], begin: Alignment.topCenter, end: Alignment.bottomCenter) : const LinearGradient(colors: [Color(0xFFF5F7FA), Color(0xFFDEE4EA)], begin: Alignment.topCenter, end: Alignment.bottomCenter),
            ),
          ),

          // 2. DECORATIVE BLOBS
          Positioned(
            top: -100,
            right: -100,
            child: Container(
              width: 300,
              height: 300,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: theme.primaryColor.withOpacity(0.1),
                boxShadow: [
                  BoxShadow(
                    color: theme.primaryColor.withOpacity(0.2),
                    blurRadius: 100,
                    spreadRadius: 20,
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            bottom: -50,
            left: -50,
            child: Container(
              width: 200,
              height: 200,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: theme.colorScheme.secondary.withOpacity(0.1),
                boxShadow: [
                  BoxShadow(
                    color: theme.colorScheme.secondary.withOpacity(0.15),
                    blurRadius: 80,
                    spreadRadius: 10,
                  ),
                ],
              ),
            ),
          ),

          // 3. MAIN CONTENT
          Obx(() {
            if (controller.isLoading.value) {
              return const Center(child: LoadingAnimationWidget());
            }

            final days = controller.dayConfigs.where((config) => config.isActive).map((config) => config.day).toList();

            if (days.isEmpty) {
              return Center(child: Text(AppHelper.translate('no_active_days')));
            }

            final topPadding = MediaQuery.of(context).padding.top + kToolbarHeight + 16;

            return Padding(
              padding: EdgeInsets.only(top: topPadding),
              child: SingleChildScrollView(
                padding: EdgeInsets.symmetric(horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing, vertical: 0),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final defaultColumnWidth = constraints.maxWidth < 600 ? 150.0 : 220.0;
                    final columnWidth = _calculateColumnWidth(context, days, defaultColumnWidth, constraints.maxWidth);
                    final adjustedTotalWidth = days.length * (columnWidth + 12);

                    return ScrollConfiguration(
                      behavior: ScrollConfiguration.of(context).copyWith(
                        scrollbars: false,
                        dragDevices: {PointerDeviceKind.touch, PointerDeviceKind.mouse},
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Header (Days)
                          SingleChildScrollView(
                            controller: headerHorizontalController,
                            scrollDirection: Axis.horizontal,
                            padding: const EdgeInsets.only(bottom: 12),
                            physics: const ClampingScrollPhysics(),
                            child: _buildHeader(days, columnWidth, adjustedTotalWidth),
                          ),
                          // Body (Slots)
                          SingleChildScrollView(
                            controller: contentHorizontalController,
                            scrollDirection: Axis.horizontal,
                            physics: const ClampingScrollPhysics(),
                            child: SingleChildScrollView(
                              scrollDirection: Axis.vertical,
                              padding: const EdgeInsets.only(bottom: 50),
                              child: _buildRoutineTable(context, days, columnWidth, adjustedTotalWidth),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildHeader(List<String> days, double columnWidth, double totalWidth) {
    final today = DateFormat('EEEE', 'en_US').format(DateTime.now());
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return SizedBox(
      width: totalWidth,
      height: 55,
      child: Row(
        children: days.map((day) {
          final isToday = day == today;
          return Container(
            width: columnWidth,
            margin: const EdgeInsets.only(right: 12),
            child: GlassContainer(
              opacity: isToday ? 0.2 : 0.05,
              blur: 8,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isToday ? theme.primaryColor.withOpacity(0.5) : (isDark ? Colors.white.withOpacity(0.1) : Colors.black.withOpacity(0.05)),
              ),
              child: Center(
                child: Text(
                  day,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: isToday ? FontWeight.bold : FontWeight.w500,
                    color: isToday ? theme.primaryColor : theme.textTheme.bodyLarge?.color,
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildRoutineTable(BuildContext context, List<String> days, double columnWidth, double totalWidth) {
    final theme = Theme.of(context);

    // Calculate Max Rows
    final maxRows = days.isNotEmpty
        ? controller.dayConfigs.where((config) => config.isActive).fold<int>(0, (max, config) {
            final breaks = config.breaks.length;
            return (config.slots + breaks) > max ? (config.slots + breaks) : max;
          })
        : 0;

    // Prepare Data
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
          entry = controller.routine.firstWhere((e) => e.day == day && e.slotNumber == slotNumber && !e.isBreak);
        } catch (_) {}

        final dayTimeRange = _getTimeRangeForSlot(slotNumber, day);

        if (entry != null && dayTimeRange != null) {
          content.add(
            ClassRoutineEntry(
              day: entry.day,
              slotNumber: entry.slotNumber,
              timeRange: dayTimeRange,
              subjectName: entry.subjectName,
              teacherName: entry.teacherName,
              breakConfig: null,
            ),
          );
        } else {
          // Empty/Ghost Slot
          content.add(
            ClassRoutineEntry(
              day: day,
              slotNumber: slotNumber,
              timeRange: dayTimeRange,
              subjectName: null,
              teacherName: null,
              breakConfig: null,
            ),
          );
        }

        // Check for break
        final breakConfig = dayConfig.breaks.firstWhereOrNull((b) => b.afterSlot == slotNumber - 1);
        if (breakConfig != null) content.add(ClassRoutineEntry(day: day, breakConfig: breakConfig));
      }
      dayContents[day] = content;
    }

    return SizedBox(
      width: totalWidth,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: List.generate(maxRows, (rowIndex) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: days.map((day) {
                final content = dayContents[day]!;

                if (rowIndex >= content.length) {
                  return SizedBox(width: columnWidth, height: _rowHeight);
                }

                final entry = content[rowIndex];

                // --- 1. UNASSIGNED (GHOST CARD) ---
                if (entry == null || (!entry.isBreak && entry.subjectName == null)) {
                  final timeText = entry?.timeRange?.format(context) ?? "--:--";
                  return Container(
                    width: columnWidth,
                    height: _rowHeight,
                    margin: const EdgeInsets.only(right: 12),
                    child: DashedGlassCard(
                      color: theme.disabledColor,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            "Free",
                            style: theme.textTheme.bodyMedium?.copyWith(color: theme.disabledColor, fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            timeText,
                            style: theme.textTheme.labelSmall?.copyWith(color: theme.disabledColor.withOpacity(0.5)),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                // --- 2. BREAK (DASHED BORDER + FULL SIZE) ---
                if (entry.isBreak) {
                  final breakColor = entry.breakConfig?.color ?? Colors.orange;
                  return Container(
                    width: columnWidth,
                    height: _rowHeight, // Full Height
                    margin: const EdgeInsets.only(right: 12),
                    child: DashedGlassCard(
                      color: breakColor,
                      strokeWidth: 1.5,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: breakColor.withOpacity(0.1),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(Icons.coffee, size: 20, color: breakColor),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            entry.breakConfig!.name,
                            style: theme.textTheme.titleSmall?.copyWith(color: breakColor, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                // --- 3. ACTIVE CLASS (GRADIENT CARD) ---
                final gradient = controller.getGradientForEntry(entry);
                return Container(
                  width: columnWidth,
                  height: _rowHeight,
                  margin: const EdgeInsets.only(right: 12),
                  decoration: BoxDecoration(
                    gradient: gradient,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: gradient.colors.last.withOpacity(0.3),
                        blurRadius: 12,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Stack(
                    children: [
                      // Texture overlay
                      GlassContainer(
                        opacity: 0,
                        blur: 0,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Colors.white.withOpacity(0.2)),
                        child: Container(),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  entry.subjectName!,
                                  style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 4),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                  decoration: BoxDecoration(color: Colors.black.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
                                  child: Text(
                                    entry.timeRange?.format(context) ?? "N/A",
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(color: Colors.white, fontSize: 11),
                                  ),
                                ),
                              ],
                            ),
                            Row(
                              children: [
                                const Icon(Icons.person_outline, color: Colors.white70, size: 14),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    entry.teacherName ?? "Unknown",
                                    style: const TextStyle(color: Colors.white70, fontSize: 12),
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
                );
              }).toList(),
            ),
          );
        }),
      ),
    );
  }

  double _calculateColumnWidth(BuildContext context, List<String> days, double defaultColumnWidth, double constraintsMaxWidth) {
    if (days.isEmpty) return defaultColumnWidth;
    final totalMargin = days.length * 12;
    final availableWidth = constraintsMaxWidth - totalMargin;
    if (constraintsMaxWidth < 600) return defaultColumnWidth;
    final calculatedColumnWidth = availableWidth / days.length;
    return calculatedColumnWidth.clamp(140.0, defaultColumnWidth);
  }

  TimeRange? _getTimeRangeForSlot(int slotNumber, String day) {
    final dayConfig = controller.dayConfigs.firstWhere(
      (config) => config.day == day,
      orElse: () => DayConfig(day: day, isActive: false, slots: 0),
    );
    if (!dayConfig.isActive || slotNumber > dayConfig.timeRanges.length) return null;
    return dayConfig.timeRanges[slotNumber - 1];
  }
}

// --- HELPER WIDGETS ---

class GlassContainer extends StatelessWidget {
  final Widget child;
  final double opacity;
  final double blur;
  final BorderRadius? borderRadius;
  final BoxBorder? border;
  final Color? color;

  const GlassContainer({
    super.key,
    required this.child,
    this.opacity = 0.1,
    this.blur = 10,
    this.borderRadius,
    this.border,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: borderRadius ?? BorderRadius.zero,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: Container(
          decoration: BoxDecoration(
            color: color ?? Theme.of(context).colorScheme.surface.withOpacity(opacity),
            borderRadius: borderRadius,
            border: border ?? Border.all(color: Colors.white.withOpacity(0.2)),
          ),
          child: child,
        ),
      ),
    );
  }
}

class DashedGlassCard extends StatelessWidget {
  final Widget child;
  final Color? color;
  final double strokeWidth;

  const DashedGlassCard({
    super.key,
    required this.child,
    this.color,
    this.strokeWidth = 1.0,
  });

  @override
  Widget build(BuildContext context) {
    final paintColor = color ?? Theme.of(context).disabledColor;

    return CustomPaint(
      painter: DashedBorderPainter(
        color: paintColor.withOpacity(0.3),
        strokeWidth: strokeWidth,
      ),
      child: Container(
        decoration: BoxDecoration(
          color: paintColor.withOpacity(0.05),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Center(child: child),
      ),
    );
  }
}

class DashedBorderPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;

  DashedBorderPainter({
    required this.color,
    this.strokeWidth = 1.0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke;

    const dashWidth = 5.0;
    const dashSpace = 4.0;
    final rrect = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(16));
    final path = Path()..addRRect(rrect);

    Path dashedPath = Path();
    for (PathMetric pathMetric in path.computeMetrics()) {
      double distance = 0.0;
      while (distance < pathMetric.length) {
        dashedPath.addPath(
          pathMetric.extractPath(distance, distance + dashWidth),
          Offset.zero,
        );
        distance += dashWidth + dashSpace;
      }
    }
    canvas.drawPath(dashedPath, paint);
  }

  @override
  bool shouldRepaint(covariant DashedBorderPainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.strokeWidth != strokeWidth;
  }
}
