// teacher_schedule_screen.dart
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../../../../models/schedule/academic_schedule_model.dart';
import '../controllers/teacher_schedule_controller.dart';

class InternalBreak {
  final TimeOfDay startTime;
  final TimeOfDay endTime;
  final String name;
  final Color color;

  InternalBreak(this.startTime, this.endTime, this.name, this.color);

  int get durationInMinutes {
    return (endTime.hour * 60 + endTime.minute) - (startTime.hour * 60 + startTime.minute);
  }
}

class MergedScheduleEvent {
  final TimeOfDay startTime;
  TimeOfDay endTime;
  final String? subjectId;
  final String? classroomId;
  final bool isEmpty;
  int lastSlotIndex; // Update: Menggunakan 0-based index agar cocok dengan database
  List<InternalBreak> internalBreaks = [];

  MergedScheduleEvent({
    required this.startTime,
    required this.endTime,
    this.subjectId,
    this.classroomId,
    this.isEmpty = false,
    required this.lastSlotIndex, // Ganti nama argumen
  });

  int get totalDurationInMinutes {
    return (endTime.hour * 60 + endTime.minute) - (startTime.hour * 60 + startTime.minute);
  }

  int get teachingDurationInMinutes {
    int breakDuration = internalBreaks.fold(0, (sum, brk) => sum + brk.durationInMinutes);
    return totalDurationInMinutes - breakDuration;
  }
}

// Delegate untuk Sticky TabBar / Header
class _SliverAppBarDelegate extends SliverPersistentHeaderDelegate {
  _SliverAppBarDelegate(this._tabBar);

  final Widget _tabBar;

  @override
  double get minExtent => 60.0;
  @override
  double get maxExtent => 60.0;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return Container(
      color: Theme.of(context).cardColor,
      alignment: Alignment.centerLeft,
      child: _tabBar,
    );
  }

  @override
  bool shouldRebuild(_SliverAppBarDelegate oldDelegate) {
    return false;
  }
}

class TeacherScheduleScreen extends StatefulWidget {
  const TeacherScheduleScreen({super.key});

  @override
  State<TeacherScheduleScreen> createState() => _TeacherScheduleScreenState();
}

class _TeacherScheduleScreenState extends State<TeacherScheduleScreen> {
  final controller = Get.put(TeacherScheduleController());

  static const Color _primarySoft = Color(0xFF5B8DEF);
  static const double _pixelsPerMinute = 2.0;
  static const double _timeColumnWidth = 80.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bool isMobile = !ResponsiveBuilder.isDesktop(context);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Container(
        decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor,
          borderRadius: isMobile ? BorderRadius.zero : const BorderRadius.vertical(top: Radius.circular(24)),
          border: isMobile ? null : Border.all(color: theme.dividerColor.withOpacity(0.06)),
          boxShadow: isMobile ? [] : [BoxShadow(color: theme.shadowColor.withOpacity(0.02), blurRadius: 15, offset: const Offset(0, -2))],
        ),
        child: ClipRRect(
          borderRadius: isMobile ? BorderRadius.zero : const BorderRadius.vertical(top: Radius.circular(24)),
          child: Container(
            color: theme.cardColor,
            child: RefreshIndicator(
              onRefresh: () async {},
              color: _primarySoft,
              backgroundColor: theme.cardColor,
              child: Obx(() {
                if (controller.isLoading.value) {
                  return ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: const [
                      SizedBox(height: 100),
                      Center(child: LoadingAnimationWidget()),
                    ],
                  );
                }

                final activeDays = controller.dayConfigs.where((d) => d.isActive).toList();

                if (activeDays.isEmpty) {
                  return ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      const SizedBox(height: 100),
                      Center(
                        child: Text(
                          AppHelper.translate("no_active_days_configured"),
                          style: TextStyle(color: theme.disabledColor),
                        ),
                      ),
                    ],
                  );
                }

                int minHour = 24;
                int maxHour = 0;
                for (var day in activeDays) {
                  for (var range in day.timeRanges) {
                    if (range.startTime.hour < minHour) minHour = range.startTime.hour;
                    if (range.endTime.hour > maxHour) maxHour = range.endTime.hour;
                  }
                }
                if (minHour == 24) minHour = 7;
                if (maxHour == 0) maxHour = 15;
                maxHour += 1;

                return LayoutBuilder(
                  builder: (context, constraints) {
                    if (isMobile) {
                      return _buildMobileLayout(activeDays, minHour, maxHour);
                    } else {
                      return _buildDesktopLayout(activeDays, constraints, minHour, maxHour);
                    }
                  },
                );
              }),
            ),
          ),
        ),
      ),
    );
  }

  // ==========================================
  // DESKTOP LAYOUT
  // ==========================================
  Widget _buildDesktopLayout(List<DayConfig> activeDays, BoxConstraints constraints, int minHour, int maxHour) {
    final double availableWidth = constraints.maxWidth - _timeColumnWidth;
    const double minDayWidth = 140.0;
    final bool isScrollable = (activeDays.length * minDayWidth) > availableWidth;
    final double dayWidth = isScrollable ? minDayWidth : availableWidth / activeDays.length;
    final double totalGridWidth = dayWidth * activeDays.length;
    final theme = Theme.of(context);

    return NestedScrollView(
      headerSliverBuilder: (context, innerBoxIsScrolled) => [
        SliverToBoxAdapter(child: _buildHeader(context)),
        SliverToBoxAdapter(child: _buildStatisticsPanel(context)),
        const SliverToBoxAdapter(child: SizedBox(height: 16)),
      ],
      body: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: isScrollable ? const BouncingScrollPhysics() : const NeverScrollableScrollPhysics(),
        child: SizedBox(
          width: _timeColumnWidth + totalGridWidth,
          child: Column(
            children: [
              Row(
                children: [
                  const SizedBox(width: _timeColumnWidth),
                  ...activeDays.map(
                    (day) => Container(
                      width: dayWidth,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      decoration: BoxDecoration(
                        border: Border(left: BorderSide(color: theme.dividerColor.withOpacity(0.06))),
                      ),
                      child: Center(
                        child: Text(
                          day.day.toUpperCase(),
                          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: theme.disabledColor),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              Expanded(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  child: _buildDesktopGrid(activeDays, dayWidth, totalGridWidth, minHour, maxHour),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDesktopGrid(List<DayConfig> activeDays, double dayWidth, double totalGridWidth, int minHour, int maxHour) {
    final int totalHours = (maxHour - minHour) + 1;
    final double totalHeight = totalHours * 60 * _pixelsPerMinute;

    return SizedBox(
      height: totalHeight,
      width: _timeColumnWidth + totalGridWidth,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: _timeColumnWidth,
            right: 0,
            top: 0,
            bottom: 0,
            child: _buildGridBackground(minHour, maxHour),
          ),
          Row(
            children: [
              SizedBox(
                width: _timeColumnWidth,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: _buildTimeIndicators(minHour, maxHour),
                ),
              ),
              ...activeDays.map(
                (day) => Container(
                  width: dayWidth,
                  decoration: BoxDecoration(
                    border: Border(left: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.06))),
                  ),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: _buildEventsForDay(day, minHour),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ==========================================
  // MOBILE LAYOUT
  // ==========================================
  Widget _buildMobileLayout(List<DayConfig> activeDays, int minHour, int maxHour) {
    final theme = Theme.of(context);

    return DefaultTabController(
      length: activeDays.length,
      child: NestedScrollView(
        headerSliverBuilder: (context, innerBoxIsScrolled) => [
          SliverToBoxAdapter(child: _buildHeader(context)),
          SliverToBoxAdapter(child: _buildStatisticsPanel(context)),
          const SliverToBoxAdapter(child: SizedBox(height: 12)),
          SliverPersistentHeader(
            pinned: true,
            delegate: _SliverAppBarDelegate(
              TabBar(
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                dividerColor: Colors.transparent,
                indicatorSize: TabBarIndicatorSize.tab,
                indicatorPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                indicator: BoxDecoration(
                  color: _primarySoft,
                  borderRadius: BorderRadius.circular(24),
                  //boxShadow: [BoxShadow(color: _primarySoft.withOpacity(0.25), blurRadius: 8, offset: const Offset(0, 4))],
                ),
                labelColor: Colors.white,
                unselectedLabelColor: theme.disabledColor,
                labelStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13),
                tabs: activeDays
                    .map(
                      (d) => Tab(
                        height: 40,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Text(d.day.toUpperCase()),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
          ),
        ],
        body: TabBarView(
          children: activeDays.map((day) => _buildMobileDayPixelGrid(day, minHour, maxHour)).toList(),
        ),
      ),
    );
  }

  Widget _buildMobileDayPixelGrid(DayConfig dayConfig, int minHour, int maxHour) {
    final totalHours = (maxHour - minHour) + 1;
    final totalHeight = totalHours * 60 * _pixelsPerMinute;

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.only(bottom: 32, top: 16),
      child: SizedBox(
        height: totalHeight,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: _timeColumnWidth,
              child: Stack(
                clipBehavior: Clip.none,
                children: _buildTimeIndicators(minHour, maxHour),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(right: 16.0), // Margin agar tidak menempel layar
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    _buildGridBackground(minHour, maxHour),
                    ..._buildEventsForDay(dayConfig, minHour),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // === HEADER ===
  Widget _buildHeader(BuildContext context) {
    final theme = Theme.of(context);
    final bool isMobile = !ResponsiveBuilder.isDesktop(context);
    final double hPadding = isMobile ? 16.0 : 24.0; // Responsive padding

    return Padding(
      padding: EdgeInsets.fromLTRB(hPadding, 24, hPadding, 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: _primarySoft,
              shape: BoxShape.circle,
              boxShadow: [BoxShadow(color: _primarySoft.withOpacity(0.4), blurRadius: 6, spreadRadius: 1)],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            AppHelper.translate("weekly_schedule"),
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.5,
              color: theme.colorScheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }

  // === PANEL STATISTIK ===
  Widget _buildStatisticsPanel(BuildContext context) {
    int totalClasses = 0;
    int totalSubjects = 0;
    int totalSessions = 0;

    final Set<String> uniqueClasses = {};
    final Set<String> uniqueSubjects = {};

    controller.mySlots.forEach((key, slotData) {
      if (slotData.subjectId != null && slotData.subjectId!.isNotEmpty) {
        uniqueSubjects.add(slotData.subjectId!);
        if (slotData.classroomId != null) {
          uniqueClasses.add(slotData.classroomId!);
        }
        totalSessions++;
      }
    });

    totalClasses = uniqueClasses.where((e) => e.isNotEmpty).length;
    totalSubjects = uniqueSubjects.where((e) => e.isNotEmpty).length;

    final bool isMobile = !ResponsiveBuilder.isDesktop(context);
    final double hPadding = isMobile ? 16.0 : 24.0; // Responsive padding

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: hPadding),
      child: Row(
        children: [
          _buildStatCard(context, EvaIcons.homeOutline, "$totalClasses", "Kelas", const Color(0xFF23C16B)),
          const SizedBox(width: 12),
          _buildStatCard(context, EvaIcons.bookOutline, "$totalSubjects", "Mapel", const Color(0xFF8B5CF6)),
          const SizedBox(width: 12),
          _buildStatCard(context, EvaIcons.clockOutline, "$totalSessions", "Total JP", _primarySoft),
        ],
      ),
    );
  }

  Widget _buildStatCard(BuildContext context, IconData icon, String value, String label, Color accentColor) {
    final theme = Theme.of(context);
    final bool isMobile = !ResponsiveBuilder.isDesktop(context);

    return Expanded(
      child: Container(
        padding: EdgeInsets.symmetric(vertical: isMobile ? 12 : 14, horizontal: 8),
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: theme.dividerColor.withOpacity(0.06)),
          boxShadow: [
            BoxShadow(
              color: theme.shadowColor.withOpacity(0.02),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(color: accentColor.withOpacity(0.12), borderRadius: BorderRadius.circular(8)),
              child: Icon(icon, size: 14, color: accentColor),
            ),
            const SizedBox(height: 8),
            Text(
              value,
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: accentColor),
            ),
            Text(
              label,
              style: TextStyle(fontSize: 10, color: theme.disabledColor, fontWeight: FontWeight.w500),
            ),
          ],
        ),
      ),
    );
  }

  // === GRID ELEMENTS ===
  Widget _buildGridBackground(int minHour, int maxHour) {
    final theme = Theme.of(context);
    List<Widget> lines = [];

    for (int hour = minHour; hour <= maxHour; hour++) {
      double topPosition = (hour - minHour) * 60 * _pixelsPerMinute;
      lines.add(
        Positioned(
          top: topPosition,
          left: 0,
          right: 0,
          child: Divider(
            color: theme.dividerColor.withOpacity(0.06),
            height: 1,
            thickness: 1,
          ),
        ),
      );
    }
    return Stack(clipBehavior: Clip.none, children: lines);
  }

  List<Widget> _buildTimeIndicators(int minHour, int maxHour) {
    List<Widget> indicators = [];
    for (int hour = minHour; hour <= maxHour; hour++) {
      double topPosition = (hour - minHour) * 60 * _pixelsPerMinute;
      final timeText = TimeOfDay(hour: hour >= 24 ? hour - 24 : hour, minute: 0).format(context);

      indicators.add(
        Positioned(
          top: topPosition - 7,
          left: 0,
          right: 12,
          child: Text(
            timeText,
            style: TextStyle(fontSize: 11, color: Theme.of(context).disabledColor, fontWeight: FontWeight.w600),
            textAlign: TextAlign.right,
          ),
        ),
      );
    }
    return indicators;
  }

  List<Widget> _buildEventsForDay(DayConfig dayConfig, int minHour) {
    final theme = Theme.of(context);
    final mergedEvents = _generateMergedEvents(dayConfig);
    List<Widget> eventWidgets = [];

    for (var event in mergedEvents) {
      if (event.isEmpty) continue;

      final startMinutesFromMinHour = (event.startTime.hour * 60 + event.startTime.minute) - (minHour * 60);
      final topPosition = startMinutesFromMinHour * _pixelsPerMinute;
      final height = event.totalDurationInMinutes * _pixelsPerMinute;

      // Update: Menggunakan primaryColor sesuai permintaan Anda
      final baseColor = theme.primaryColor;
      final cardBgColor = baseColor.withOpacity(0.12);
      final borderColor = baseColor.withOpacity(0.3);

      final subject = controller.subjects[event.subjectId];
      final classroom = controller.classrooms[event.classroomId];

      final String subjectTitle = subject?.name ?? (event.subjectId?.isNotEmpty == true ? event.subjectId! : 'Mata Pelajaran');
      final String subjectCode = subject?.code?.isNotEmpty == true ? subject!.code! : (event.subjectId ?? '-');
      final String classTitle = classroom?.name ?? (event.classroomId?.isNotEmpty == true ? event.classroomId! : 'Kelas');
      final String timeRangeText = "${event.startTime.format(context)} - ${event.endTime.format(context)}";

      List<Widget> breakOverlays = event.internalBreaks.map((brk) {
        final breakStartMin = (brk.startTime.hour * 60 + brk.startTime.minute) - (event.startTime.hour * 60 + event.startTime.minute);
        final brkHeight = brk.durationInMinutes * _pixelsPerMinute;
        return Positioned(
          top: breakStartMin * _pixelsPerMinute,
          left: 4,
          right: 0,
          height: brkHeight,
          child: Container(
            // PERBAIKAN: Warna diterapkan ke background dengan opacity rendah
            color: brk.color.withOpacity(0.15),
            child: Center(
              child: Text(
                brk.name.toUpperCase(),
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  // Warna teks dibuat lebih pekat agar tetap kontras dan terbaca di atas background
                  color: brk.color.withOpacity(0.9),
                  letterSpacing: 2,
                ),
              ),
            ),
          ),
        );
      }).toList();

      eventWidgets.add(
        Positioned(
          top: topPosition,
          left: 2,
          right: 2,
          height: height - 2,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => _showDetailBottomSheet(context, event, dayConfig.day),
              borderRadius: BorderRadius.circular(8),
              child: Container(
                decoration: BoxDecoration(
                  color: cardBgColor,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: borderColor, width: 1),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(7),
                  child: Stack(
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Container(width: 4, color: baseColor),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.start,
                                children: [
                                  Text(
                                    subjectCode.toUpperCase(),
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 24,
                                      color: theme.colorScheme.onSurface,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    subjectTitle,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 11,
                                      color: theme.colorScheme.onSurface.withOpacity(0.7),
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      Icon(EvaIcons.clockOutline, size: 12, color: baseColor),
                                      const SizedBox(width: 4),
                                      Expanded(
                                        child: Text(
                                          timeRangeText,
                                          style: TextStyle(
                                            fontSize: 10,
                                            color: baseColor,
                                            fontWeight: FontWeight.w700,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (height >= 85) ...[
                                    const Spacer(),
                                    Row(
                                      children: [
                                        Icon(
                                          EvaIcons.homeOutline,
                                          size: 12,
                                          color: theme.colorScheme.onSurface.withOpacity(0.6),
                                        ),
                                        const SizedBox(width: 4),
                                        Expanded(
                                          child: Text(
                                            classTitle,
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: theme.colorScheme.onSurface.withOpacity(0.6),
                                              fontWeight: FontWeight.w600,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      ...breakOverlays,
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }
    return eventWidgets;
  }

  // === ALGORITMA MERGING DENGAN LOOK-AHEAD & BREAKCONFIG ===
  List<MergedScheduleEvent> _generateMergedEvents(DayConfig dayConfig) {
    List<MergedScheduleEvent> mergedEvents = [];
    MergedScheduleEvent? currentEvent;

    for (int i = 0; i < dayConfig.slots; i++) {
      if (i >= dayConfig.timeRanges.length) break;

      final slotNum = i + 1; // Hanya untuk akses string key Firestore
      final slotKey = '${dayConfig.day}_$slotNum';
      final slotData = controller.mySlots[slotKey];
      final timeRange = dayConfig.timeRanges[i];

      bool isSlotEmpty = slotData == null || slotData.isEmpty;

      if (currentEvent == null) {
        currentEvent = MergedScheduleEvent(
          startTime: timeRange.startTime,
          endTime: timeRange.endTime,
          subjectId: slotData?.subjectId,
          classroomId: slotData?.classroomId,
          isEmpty: isSlotEmpty,
          lastSlotIndex: i, // Simpan index 0-based
        );
      } else {
        bool isSameSubject = currentEvent.subjectId == slotData?.subjectId;
        bool isSameClass = currentEvent.classroomId == slotData?.classroomId;
        bool isBothEmpty = currentEvent.isEmpty && isSlotEmpty;

        // 1. EXPLICIT GAP (Istirahat kasat mata / slot kosong)
        if (!currentEvent.isEmpty && isSlotEmpty) {
          bool isBreakForCurrent = false;
          for (int j = i + 1; j < dayConfig.slots; j++) {
            if (j >= dayConfig.timeRanges.length) break;
            final nextSlotKey = '${dayConfig.day}_${j + 1}';
            final nextSlotData = controller.mySlots[nextSlotKey];
            bool nextIsEmpty = nextSlotData == null || nextSlotData.isEmpty;

            if (!nextIsEmpty) {
              if (nextSlotData.subjectId == currentEvent.subjectId && nextSlotData.classroomId == currentEvent.classroomId) {
                isBreakForCurrent = true;
              }
              break;
            }
          }

          if (isBreakForCurrent) {
            // Pencarian config dijamin cocok karena menggunakan index 0-based yang sama
            final matchedBreaks = dayConfig.breaks.where((b) => b.afterSlot == currentEvent!.lastSlotIndex).toList();
            final breakCfg = matchedBreaks.isNotEmpty ? matchedBreaks.first : null;

            currentEvent.internalBreaks.add(
              InternalBreak(
                currentEvent.endTime,
                timeRange.endTime,
                breakCfg?.name ?? 'ISTIRAHAT',
                breakCfg?.color ?? Theme.of(context).disabledColor,
              ),
            );
            currentEvent.endTime = timeRange.endTime;
            currentEvent.lastSlotIndex = i; // Update ke index kosong ini agar berantai
            continue;
          }
        }

        // 2. MERGING KELAS & IMPLICIT GAP (Loncat waktu tanpa slot kosong)
        if ((isSameSubject && isSameClass && !isBothEmpty) || isBothEmpty) {
          bool isContinuous = currentEvent.endTime.hour == timeRange.startTime.hour && currentEvent.endTime.minute == timeRange.startTime.minute;

          if (!isContinuous && !isBothEmpty) {
            // Pencarian config untuk implicit gap
            final matchedBreaks = dayConfig.breaks.where((b) => b.afterSlot == currentEvent!.lastSlotIndex).toList();
            final breakCfg = matchedBreaks.isNotEmpty ? matchedBreaks.first : null;

            currentEvent.internalBreaks.add(
              InternalBreak(
                currentEvent.endTime,
                timeRange.startTime,
                breakCfg?.name ?? 'ISTIRAHAT',
                breakCfg?.color ?? Theme.of(context).disabledColor,
              ),
            );
          }

          currentEvent.endTime = timeRange.endTime;
          currentEvent.lastSlotIndex = i; // Update index ke slot terbaru
        } else {
          // Berbeda mapel/kelas, putus rantai dan render card yang baru
          mergedEvents.add(currentEvent);
          currentEvent = MergedScheduleEvent(
            startTime: timeRange.startTime,
            endTime: timeRange.endTime,
            subjectId: slotData?.subjectId,
            classroomId: slotData?.classroomId,
            isEmpty: isSlotEmpty,
            lastSlotIndex: i, // Mulai hitungan index baru
          );
        }
      }
    }

    if (currentEvent != null) {
      mergedEvents.add(currentEvent);
    }

    return mergedEvents;
  }

  // === MODAL BOTTOM SHEET DETAIL ===
  void _showDetailBottomSheet(BuildContext context, MergedScheduleEvent event, String dayName) {
    final theme = Theme.of(context);
    final subject = controller.subjects[event.subjectId];
    final classroom = controller.classrooms[event.classroomId];

    final String subjectTitle = subject?.name ?? (event.subjectId?.isNotEmpty == true ? event.subjectId! : 'Mata Pelajaran');
    final String subjectCode = subject?.code?.isNotEmpty == true ? subject!.code! : (event.subjectId ?? '-');
    final String classTitle = classroom?.name ?? (event.classroomId?.isNotEmpty == true ? event.classroomId! : 'Kelas');

    final Color accentColor = theme.primaryColor; // Update ke theme.primaryColor

    showModalBottomSheet(
      context: context,
      backgroundColor: theme.cardColor,
      useRootNavigator: true,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: theme.dividerColor.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: accentColor.withOpacity(0.12),
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      subjectCode.toUpperCase(),
                      style: TextStyle(color: accentColor, fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          subjectTitle,
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: theme.colorScheme.onSurface),
                        ),
                        Text(
                          dayName.toUpperCase(),
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: theme.disabledColor),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Divider(color: theme.dividerColor.withOpacity(0.1)),
              const SizedBox(height: 16),
              _buildDetailRow(
                context,
                icon: EvaIcons.homeOutline,
                label: "Ruang Kelas",
                value: classTitle,
              ),
              const SizedBox(height: 12),
              _buildDetailRow(
                context,
                icon: EvaIcons.clockOutline,
                label: "Waktu Pembelajaran",
                value: "${event.startTime.format(context)} - ${event.endTime.format(context)}",
              ),
              const SizedBox(height: 12),
              _buildDetailRow(
                context,
                icon: EvaIcons.fileTextOutline,
                label: "Total Durasi Waktu",
                value: event.internalBreaks.isEmpty ? "${event.totalDurationInMinutes} Menit" : "${event.totalDurationInMinutes} Menit\n(${event.teachingDurationInMinutes} mnt mengajar, ${event.totalDurationInMinutes - event.teachingDurationInMinutes} mnt istirahat)",
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _primarySoft,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: () => Navigator.pop(context),
                  child: Text(
                    AppHelper.translate("close"),
                    style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildDetailRow(BuildContext context, {required IconData icon, required String label, required String value}) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: theme.disabledColor),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: TextStyle(fontSize: 10, color: theme.disabledColor)),
            const SizedBox(height: 2),
            Text(
              value,
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: theme.colorScheme.onSurface, height: 1.3),
            ),
          ],
        ),
      ],
    );
  }
}
