import 'dart:math';

import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:loading_overlay/loading_overlay.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/features/backend/schedule/views/schedule_settings_screen.dart';
import 'package:skulhub/models/teracher/teaching_assignment_model.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../../../../models/schedule/academic_schedule_model.dart';
import '../controllers/schedule_management_controller.dart';

class ScheduleManagementScreen extends StatefulWidget {
  const ScheduleManagementScreen({super.key});

  @override
  State<ScheduleManagementScreen> createState() => _ScheduleManagementScreenState();
}

class _ScheduleManagementScreenState extends State<ScheduleManagementScreen> with TickerProviderStateMixin {
  final controller = Get.put(ScheduleManagementController());

  // Design Constants — futuristic palette
  static const Color _accentCyan = Color(0xFF00D4FF);

  // Cell sizing — calculated dynamically via LayoutBuilder
  final double _timeColWidth = 68.0;
  final double _cellMargin = 2.0;
  final double _minCellSize = 52.0;
  final double _maxCellSize = 80.0;

  // Floating Panel State
  final ValueNotifier<bool> _isSidebarOpen = ValueNotifier<bool>(true);
  final ValueNotifier<bool> _isPanelMinimized = ValueNotifier<bool>(false);
  // Default: null = belum diinisialisasi, akan di-set di build pertama via LayoutBuilder
  final ValueNotifier<Offset?> _panelPosition = ValueNotifier<Offset?>(null);
  // Resizable panel height (user can drag the bottom handle)
  final ValueNotifier<double> _panelHeight = ValueNotifier<double>(420);

  // Scroll controllers for locked header + time column
  final ScrollController _verticalScrollController = ScrollController();
  final ScrollController _horizontalScrollController = ScrollController();
  final ScrollController _headerHorizontalScrollController = ScrollController();
  final ScrollController _timeVerticalScrollController = ScrollController();

  double _cellSize = 60.0;

  @override
  void initState() {
    super.initState();
    // Sync horizontal scroll between header and body
    _horizontalScrollController.addListener(() {
      if (_headerHorizontalScrollController.hasClients) {
        _headerHorizontalScrollController.jumpTo(_horizontalScrollController.offset);
      }
    });
    _verticalScrollController.addListener(() {
      if (_timeVerticalScrollController.hasClients) {
        _timeVerticalScrollController.jumpTo(_verticalScrollController.offset);
      }
    });
  }

  @override
  void dispose() {
    _verticalScrollController.dispose();
    _horizontalScrollController.dispose();
    _headerHorizontalScrollController.dispose();
    _timeVerticalScrollController.dispose();
    _isSidebarOpen.dispose();
    _isPanelMinimized.dispose();
    _panelPosition.dispose();
    _panelHeight.dispose();
    Get.delete<ScheduleManagementController>();
    super.dispose();
  }

  // Clamp panel so it never goes off screen
  void _updatePanelPosition(Offset delta, Size screenSize) {
    const double panelWidth = 300;
    final double panelHeight = _isPanelMinimized.value ? 50 : _panelHeight.value;
    // Jika belum pernah di-drag, gunakan posisi default pojok kanan atas
    final Offset current = _panelPosition.value ?? Offset(screenSize.width - 316, 16);
    final double newDx = (current.dx + delta.dx).clamp(0.0, screenSize.width - panelWidth);
    final double safeArea = kToolbarHeight + MediaQuery.of(context).padding.top;
    final double newDy = (current.dy + delta.dy).clamp(0.0, screenSize.height - panelHeight - safeArea);
    _panelPosition.value = Offset(newDx, newDy);
  }

  // Resize panel height by dragging the bottom handle
  void _updatePanelHeight(double dy, double maxHeight) {
    final double newHeight = (_panelHeight.value + dy).clamp(160.0, maxHeight);
    _panelHeight.value = newHeight;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: _buildAppBar(context),
      body: ResponsiveBuilder(
        mobileBuilder: (context, constraints) => _buildBody(context, isMobile: true),
        desktopBuilder: (context, constraints) => _buildBody(context, isMobile: false),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar(BuildContext context) {
    return AppBar(
      title: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: _accentCyan,
              shape: BoxShape.circle,
              boxShadow: [BoxShadow(color: _accentCyan.withOpacity(0.6), blurRadius: 8, spreadRadius: 1)],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            AppHelper.translate("timetable_caps"),
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              letterSpacing: 2.0,
            ),
          ),
        ],
      ),
      elevation: 0,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      foregroundColor: Theme.of(context).colorScheme.onSurface,
      centerTitle: true,
      actions: [
        Obx(
          () => IconButton(
            tooltip: controller.isConflictCheckEnabled.value ? 'Security ON: Cegah guru bentrok' : 'Security OFF: Guru bisa mengajar kelas gabungan',
            icon: Icon(
              controller.isConflictCheckEnabled.value ? EvaIcons.shieldOutline : EvaIcons.shieldOffOutline,
              size: 20,
              color: controller.isConflictCheckEnabled.value ? _accentCyan : Colors.redAccent,
            ),
            onPressed: controller.toggleConflictCheck,
          ),
        ),
        // Toggle teacher pool button
        ValueListenableBuilder<bool>(
          valueListenable: _isSidebarOpen,
          builder: (_, isOpen, __) => IconButton(
            tooltip: isOpen ? 'Hide Teacher Pool' : 'Show Teacher Pool',
            icon: Icon(
              isOpen ? EvaIcons.peopleOutline : EvaIcons.people,
              size: 20,
              color: isOpen ? _accentCyan : Theme.of(context).hintColor,
            ),
            onPressed: () => _isSidebarOpen.value = !_isSidebarOpen.value,
          ),
        ),
        const SizedBox(width: 4),
      ],
    );
  }

  Widget _buildBody(BuildContext context, {required bool isMobile}) {
    return Obx(() {
      if (controller.isLoading.value) return const LoadingAnimationWidget();

      return LoadingOverlay(
        isLoading: controller.isLoadingOperation.value,
        color: Theme.of(context).scaffoldBackgroundColor.withOpacity(0.7),
        progressIndicator: _buildLoadingOverlay(context),
        child: Stack(
          children: [
            // ── Main grid fills all available space ──
            LayoutBuilder(
              builder: (context, constraints) {
                // Calculate cell size so all columns fit within screen width
                if (controller.classes.isNotEmpty) {
                  final double available = constraints.maxWidth - _timeColWidth - (_cellMargin * 2 * controller.classes.length);
                  final double computed = available / controller.classes.length;
                  _cellSize = computed.clamp(_minCellSize, _maxCellSize);
                }
                return _buildSyncedGrid(context, constraints);
              },
            ),

            // ── Floating Teacher Pool ──
            ValueListenableBuilder<bool>(
              valueListenable: _isSidebarOpen,
              builder: (context, isOpen, _) {
                if (!isOpen) return const SizedBox.shrink();
                return ValueListenableBuilder<Offset?>(
                  valueListenable: _panelPosition,
                  builder: (context, position, _) {
                    // Gunakan right/top ketika belum di-drag (position == null),
                    // sehingga panel langsung muncul di pojok kanan atas tanpa lompatan.
                    return Positioned(
                      left: position?.dx,
                      right: position == null ? 16 : null,
                      top: position?.dy ?? 16,
                      child: RepaintBoundary(
                        child: ValueListenableBuilder<bool>(
                          valueListenable: _isPanelMinimized,
                          builder: (context, isMinimized, _) {
                            return ValueListenableBuilder<double>(
                              valueListenable: _panelHeight,
                              builder: (context, panelH, _) {
                                return _buildFloatingTeacherPool(context, isMinimized, panelH);
                              },
                            );
                          },
                        ),
                      ),
                    );
                  },
                );
              },
            ),

            // ── FAB: fit to screen (re-center) ──
            Positioned(
              bottom: 24,
              right: 24,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildFab(
                    context,
                    icon: EvaIcons.collapseOutline,
                    tooltip: AppHelper.translate("fit_to_screen"),
                    onTap: () {
                      _horizontalScrollController.animateTo(0, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
                      _verticalScrollController.animateTo(0, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    });
  }

  /// Synced scrollable grid: frozen header row + frozen time column
  Widget _buildSyncedGrid(BuildContext context, BoxConstraints constraints) {
    return Column(
      children: [
        // ── Frozen header row ──
        _buildFrozenHeader(context),

        // ── Scrollable body ──
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Frozen time column (scrolls vertically with body)
              _buildFrozenTimeColumn(context),

              // Main scrollable grid body
              Expanded(
                child: SingleChildScrollView(
                  controller: _horizontalScrollController,
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  child: SingleChildScrollView(
                    controller: _verticalScrollController,
                    scrollDirection: Axis.vertical,
                    physics: const BouncingScrollPhysics(),
                    child: Obx(() => _buildGridBody(context)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFrozenHeader(BuildContext context) {
    return Container(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: Row(
        children: [
          // Corner spacer
          SizedBox(width: _timeColWidth),
          // Class name headers — horizontally synced
          Expanded(
            child: SingleChildScrollView(
              controller: _headerHorizontalScrollController,
              scrollDirection: Axis.horizontal,
              physics: const NeverScrollableScrollPhysics(),
              child: Obx(
                () => Row(
                  children: controller.classes.map((className) {
                    return _buildHeaderCell(context, className);
                  }).toList(),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderCell(BuildContext context, String className) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: _cellSize,
      height: 36,
      alignment: Alignment.center,
      margin: EdgeInsets.symmetric(horizontal: _cellMargin, vertical: 3),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withOpacity(0.04) : Colors.black.withOpacity(0.03),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: _accentCyan.withOpacity(0.12),
          width: 0.5,
        ),
      ),
      child: Text(
        className,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          fontWeight: FontWeight.w600,
          color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
          fontSize: 9,
          letterSpacing: 0.5,
        ),
        textAlign: TextAlign.center,
        overflow: TextOverflow.ellipsis,
        maxLines: 2,
      ),
    );
  }

  Widget _buildFrozenTimeColumn(BuildContext context) {
    return SizedBox(
      width: _timeColWidth,
      child: SingleChildScrollView(
        controller: _timeVerticalScrollController,
        scrollDirection: Axis.vertical,
        physics: const NeverScrollableScrollPhysics(),
        child: Obx(() => _buildTimeColumnBody(context)),
      ),
    );
  }

  Widget _buildTimeColumnBody(BuildContext context) {
    final List<Widget> rows = [];
    int currentRow = 0;

    for (int dayIndex = 0; dayIndex < controller.dayConfigs.length; dayIndex++) {
      final dayConfig = controller.dayConfigs[dayIndex];
      if (!dayConfig.isActive) continue;

      // Day label
      rows.add(_buildDayLabelCell(context, dayConfig.day));

      for (int slotIndex = 0; slotIndex < dayConfig.slots; slotIndex++) {
        final rowIndex = currentRow + slotIndex;
        final timeRange = controller.getTimeRangeForSlot(rowIndex);

        rows.add(
          SizedBox(
            width: _timeColWidth,
            height: _cellSize + (_cellMargin * 2),
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    '${slotIndex + 1}',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: _accentCyan.withOpacity(0.8),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    timeRange.format(context),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontSize: 7.5,
                      color: Theme.of(context).disabledColor,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        );

        // Break rows in time column
        for (final b in dayConfig.breaks.where((b) => b.afterSlot == slotIndex)) {
          rows.add(
            SizedBox(
              width: _timeColWidth,
              height: 28,
              child: Center(
                child: Icon(Symbols.coffee, size: 11, color: b.color.withOpacity(0.7)),
              ),
            ),
          );
        }
      }
      currentRow += dayConfig.slots;
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: rows);
  }

  Widget _buildDayLabelCell(BuildContext context, String dayName) {
    return Container(
      width: _timeColWidth,
      margin: const EdgeInsets.only(top: 14, bottom: 5),
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
      decoration: BoxDecoration(
        color: _accentCyan.withOpacity(0.05),
        border: Border(left: BorderSide(color: _accentCyan, width: 2)),
      ),
      child: Text(
        dayName.substring(0, min(3, dayName.length)).toUpperCase(),
        style: TextStyle(
          color: _accentCyan.withOpacity(0.9),
          fontWeight: FontWeight.w700,
          fontSize: 9,
          letterSpacing: 1.2,
        ),
      ),
    );
  }

  Widget _buildGridBody(BuildContext context) {
    final List<Widget> rows = [];
    int currentRow = 0;

    for (int dayIndex = 0; dayIndex < controller.dayConfigs.length; dayIndex++) {
      final dayConfig = controller.dayConfigs[dayIndex];
      if (!dayConfig.isActive) continue;

      // Day spacer row (matches time column label)
      rows.add(SizedBox(height: 14 + 5 + 17)); // margin-top + margin-bottom + approx cell height

      for (int slotIndex = 0; slotIndex < dayConfig.slots; slotIndex++) {
        final rowIndex = currentRow + slotIndex;

        rows.add(
          Row(
            mainAxisSize: MainAxisSize.min,
            children: List.generate(
              controller.classes.length,
              (colIndex) => _buildSlot(controller, rowIndex, colIndex, context, dayConfig.day, slotIndex + 1),
            ),
          ),
        );

        // Break rows
        for (final b in dayConfig.breaks.where((b) => b.afterSlot == slotIndex)) {
          rows.add(_buildBreakRow(context, b));
        }
      }
      currentRow += dayConfig.slots;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: rows,
    );
  }

  Widget _buildBreakRow(BuildContext context, dynamic breakConfig) {
    final double totalWidth = controller.classes.length * (_cellSize + _cellMargin * 2);
    return Container(
      width: totalWidth,
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: breakConfig.color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: breakConfig.color.withOpacity(0.15), width: 0.5),
      ),
      child: Row(
        children: [
          Icon(Symbols.coffee, color: breakConfig.color, size: 11),
          const SizedBox(width: 8),
          Text(
            'BREAK: ${breakConfig.name.toUpperCase()}',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              fontSize: 8,
              color: breakConfig.color,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.8,
            ),
          ),
        ],
      ),
    );
  }

  // ── Floating Teacher Pool Panel ──────────────────────────────────────────────

  Widget _buildFloatingTeacherPool(BuildContext context, bool isMinimized, double panelH) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final Size screen = MediaQuery.of(context).size;
    final double maxPanelHeight = screen.height - kToolbarHeight - MediaQuery.of(context).padding.top - 60;

    // When minimized: only header (50px). When expanded: use user-controlled height.
    final double targetHeight = isMinimized ? 52 : panelH.clamp(160.0, maxPanelHeight);

    final BoxDecoration panelDecoration = BoxDecoration(
      color: isDark ? Colors.grey.shade900.withOpacity(0.95) : Colors.white.withOpacity(0.97),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(
        color: _accentCyan.withOpacity(isDark ? 0.18 : 0.10),
        width: 0.8,
      ),
      boxShadow: [
        BoxShadow(
          color: _accentCyan.withOpacity(0.07),
          blurRadius: 24,
          offset: const Offset(0, 8),
        ),
        BoxShadow(
          color: Colors.black.withOpacity(isDark ? 0.35 : 0.08),
          blurRadius: 16,
          offset: const Offset(0, 4),
        ),
      ],
    );

    return Material(
      color: Colors.transparent,
      elevation: isMinimized ? 4 : 20,
      shadowColor: _accentCyan.withOpacity(0.15),
      borderRadius: BorderRadius.circular(14),
      child: SizedBox(
        width: 300,
        height: targetHeight,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeInOutCubic,
          width: 300,
          height: targetHeight,
          decoration: panelDecoration,
          // ClipRect prevents children overflowing during animation
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // ── Drag handle / header ──
                GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onPanUpdate: (details) => _updatePanelPosition(details.delta, screen),
                  child: _buildPanelHeader(context, isDark, isMinimized),
                ),

                // ── Body — only rendered when not minimized ──
                if (!isMinimized) ...[
                  Flexible(
                    child: Column(
                      mainAxisSize: MainAxisSize.max,
                      children: [
                        _buildPanelStats(context, isDark),
                        Divider(height: 1, color: _accentCyan.withOpacity(0.08)),
                        Expanded(child: _buildPanelList(context, isDark)),
                        _buildPanelActions(context, isDark),
                      ],
                    ),
                  ),

                  // ── Bottom resize handle ──
                  GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onPanUpdate: (details) => _updatePanelHeight(details.delta.dy, maxPanelHeight),
                    child: Container(
                      width: double.infinity,
                      height: 16,
                      decoration: BoxDecoration(
                        color: isDark ? Colors.white.withOpacity(0.02) : Colors.black.withOpacity(0.01),
                        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(14)),
                      ),
                      child: Center(
                        child: Container(
                          width: 32,
                          height: 3,
                          decoration: BoxDecoration(
                            color: Theme.of(context).hintColor.withOpacity(0.25),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPanelHeader(BuildContext context, bool isDark, bool isMinimized) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 0),
      height: 50,
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withOpacity(0.03) : _accentCyan.withOpacity(0.02),
        border: isMinimized ? null : Border(bottom: BorderSide(color: _accentCyan.withOpacity(0.08))),
      ),
      child: Row(
        children: [
          // Drag handle indicator
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(
              3,
              (_) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 1.5),
                child: Container(width: 14, height: 1.5, color: Theme.of(context).hintColor.withOpacity(0.4)),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: _accentCyan,
              shape: BoxShape.circle,
              boxShadow: [BoxShadow(color: _accentCyan.withOpacity(0.5), blurRadius: 6)],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            AppHelper.translate("teacher_pool"),
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.5,
              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8),
            ),
          ),
          const Spacer(),
          // Minimize/Expand
          _buildHeaderIconBtn(
            context,
            icon: isMinimized ? EvaIcons.expandOutline : EvaIcons.minus,
            onTap: () => _isPanelMinimized.value = !_isPanelMinimized.value,
          ),
          const SizedBox(width: 4),
          // Close
          _buildHeaderIconBtn(
            context,
            icon: EvaIcons.close,
            onTap: () => _isSidebarOpen.value = false,
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderIconBtn(BuildContext context, {required IconData icon, required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          color: Theme.of(context).hintColor.withOpacity(0.06),
          borderRadius: BorderRadius.circular(7),
        ),
        child: Icon(icon, size: 16, color: Theme.of(context).hintColor),
      ),
    );
  }

  Widget _buildPanelStats(BuildContext context, bool isDark) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Obx(() {
        int total = controller.getTotalRows() * controller.classes.length;
        int occupied = controller.occupiedSlotsCount;
        int remaining = total - occupied;
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _buildStatItem(context, "Total", "$total", _accentCyan),
            _buildStatItem(context, "Filled", "$occupied", Colors.orange.shade400),
            _buildStatItem(context, "Empty", "$remaining", const Color(0xFF34D399)),
          ],
        );
      }),
    );
  }

  Widget _buildPanelList(BuildContext context, bool isDark) {
    return Obx(() {
      final Map<String, List<TeachingAssignmentModel>> groupedAssignments = {};
      for (var assignment in controller.availableAssignments) {
        if (assignment.teacherId != null) {
          groupedAssignments.putIfAbsent(assignment.teacherId!, () => []).add(assignment);
        }
      }

      final sortedTeacherIds = groupedAssignments.keys.toList();
      sortedTeacherIds.sort((a, b) {
        final teacherA = controller.teachers[a];
        final teacherB = controller.teachers[b];
        final codeA = teacherA?.teacherCode ?? '';
        final codeB = teacherB?.teacherCode ?? '';
        final int? numA = int.tryParse(codeA);
        final int? numB = int.tryParse(codeB);
        if (numA != null && numB != null) return numA.compareTo(numB);
        int res = codeA.toLowerCase().compareTo(codeB.toLowerCase());
        if (res == 0) return (teacherA?.name ?? '').toLowerCase().compareTo((teacherB?.name ?? '').toLowerCase());
        return res;
      });

      return ListView.builder(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
        itemCount: sortedTeacherIds.length,
        itemBuilder: (context, index) {
          final teacherId = sortedTeacherIds[index];
          final assignments = groupedAssignments[teacherId]!;

          assignments.sort((a, b) {
            final subCodeA = controller.subjects[a.subjectId!]?.code ?? '';
            final subCodeB = controller.subjects[b.subjectId!]?.code ?? '';
            int comp = subCodeA.compareTo(subCodeB);
            if (comp == 0) {
              final classCodeA = controller.classrooms[a.classroomId!]?.code ?? '';
              final classCodeB = controller.classrooms[b.classroomId!]?.code ?? '';
              return classCodeA.compareTo(classCodeB);
            }
            return comp;
          });

          final teacher = controller.teachers[teacherId];
          final teacherName = teacher?.name ?? 'Unknown';
          final teacherCode = teacher?.teacherCode ?? 'N/A';

          int teacherTotal = 0;
          int teacherRemaining = 0;
          for (var a in assignments) {
            teacherTotal += a.weeklyMeetings ?? 0;
            teacherRemaining += controller.getRemainingHours(teacherId, a.subjectId!, a.classroomId!);
          }
          final bool isFullyAssigned = teacherRemaining <= 0;

          return Container(
            margin: const EdgeInsets.only(bottom: 3.0),
            decoration: BoxDecoration(
              color: isFullyAssigned ? Colors.transparent : (isDark ? Colors.white.withOpacity(0.03) : Colors.grey.shade50),
              borderRadius: BorderRadius.circular(9),
              border: Border.all(
                color: isFullyAssigned ? Colors.transparent : _accentCyan.withOpacity(0.08),
                width: 0.5,
              ),
            ),
            child: Theme(
              data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                initiallyExpanded: false,
                visualDensity: VisualDensity.compact,
                tilePadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
                childrenPadding: const EdgeInsets.only(bottom: 6, left: 10, right: 10),
                leading: Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: isFullyAssigned ? Theme.of(context).dividerColor.withOpacity(0.08) : _accentCyan.withOpacity(0.10),
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: Center(
                    child: Text(
                      teacherCode.isNotEmpty ? teacherCode.substring(0, min(2, teacherCode.length)) : 'T',
                      style: TextStyle(
                        fontSize: 9,
                        color: isFullyAssigned ? Colors.grey : _accentCyan,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                title: Text(
                  teacherName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    fontSize: 11,
                    color: isFullyAssigned ? Theme.of(context).disabledColor : Theme.of(context).colorScheme.onSurface,
                    decoration: isFullyAssigned ? TextDecoration.lineThrough : null,
                  ),
                ),
                subtitle: Text(
                  '${teacherTotal - teacherRemaining} / $teacherTotal hrs',
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w500,
                    color: isFullyAssigned ? Theme.of(context).disabledColor : const Color(0xFF34D399),
                  ),
                ),
                children: assignments.map((assignment) {
                  return _buildSingleAssignmentTile(controller, context, assignment, isDark);
                }).toList(),
              ),
            ),
          );
        },
      );
    });
  }

  Widget _buildPanelActions(BuildContext context, bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: _accentCyan.withOpacity(0.08))),
        color: isDark ? Colors.black.withOpacity(0.1) : Colors.grey.shade50.withOpacity(0.8),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _buildActionButton(context, EvaIcons.saveOutline, () => controller.saveAllSlotsToFirestore(context), "Save", isPrimary: true),
          _buildActionButton(context, EvaIcons.refreshOutline, () => controller.resetSchedule(context), "Reset"),
          _buildActionButton(context, EvaIcons.flashOutline, () => controller.autoOrderSchedule(context), "Auto"),
          _buildActionButton(context, EvaIcons.settingsOutline, () => AppRoutes.pushGlobalScreen(child: ScheduleSettingsScreen(controller: controller)), "Settings"),
        ],
      ),
    );
  }

  // ── Slot Widget ──────────────────────────────────────────────────────────────

  Widget _buildSlot(ScheduleManagementController controller, int rowIndex, int colIndex, BuildContext context, String dayFull, int slotNum) {
    final index = rowIndex * controller.classes.length + colIndex;
    // Grab the single Rx<ScheduleSlot> reference once — stable across rebuilds
    final slot = controller.schedule[rowIndex][colIndex];
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final shortDay = dayFull.length >= 3 ? dayFull.substring(0, 3).toUpperCase() : dayFull.toUpperCase();
    final className = controller.classes[colIndex];

    // RepaintBoundary isolates repaints to this slot only, so neighbouring
    // slots don't repaint when this one's Rx value changes.
    return RepaintBoundary(
      child: Obx(() {
        final slotVal = slot.value;
        final isEmpty = slotVal.isEmpty;

        // Read maps once per build (tracked by Obx, but only changes at load time)
        final teacherCode = isEmpty ? '' : (controller.teachers[slotVal.teacherId]?.teacherCode ?? 'TC');
        final subjectCode = isEmpty ? '' : (controller.subjects[slotVal.subjectId]?.code ?? 'SC');
        final baseColor = isEmpty ? Theme.of(context).cardColor : (controller.teacherSubjectColors['${slotVal.teacherId}:${slotVal.subjectId}'] ?? Colors.teal[100]!);
        final color = isEmpty ? baseColor : (isDark ? baseColor.withOpacity(0.25) : baseColor.withOpacity(0.65));

        // ── Fix 3: GestureDetector replaces ClipRRect + Material + InkWell ──
        // Removes 3 extra widget layers per slot from the hit-test tree.
        final Widget content = GestureDetector(
          onLongPress: () => controller.deleteSlot(rowIndex, colIndex),
          child: Container(
            width: _cellSize,
            height: _cellSize,
            margin: EdgeInsets.all(_cellMargin),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(8),
              border: isEmpty ? Border.all(color: Theme.of(context).dividerColor.withOpacity(0.08)) : Border.all(color: baseColor.withOpacity(isDark ? 0.4 : 0.3), width: 0.5),
            ),
            child: Center(
              child: isEmpty
                  ? Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          '$shortDay-$slotNum',
                          style: TextStyle(
                            fontSize: 7.5,
                            fontWeight: FontWeight.w500,
                            color: Theme.of(context).disabledColor.withOpacity(0.25),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          className,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 6.5,
                            color: Theme.of(context).disabledColor.withOpacity(0.20),
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    )
                  : Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          teacherCode,
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                            color: isDark ? Colors.white.withOpacity(0.85) : Colors.black.withOpacity(0.8),
                          ),
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 3),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                          decoration: BoxDecoration(
                            color: isDark ? Colors.black.withOpacity(0.25) : Colors.white.withOpacity(0.45),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            subjectCode,
                            style: TextStyle(
                              fontSize: 7,
                              fontWeight: FontWeight.w600,
                              color: isDark ? Colors.white.withOpacity(0.65) : Colors.black.withOpacity(0.7),
                            ),
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        );

        // ── Fix 4: Lightweight feedback — plain Container, no content reuse ──
        // The content widget is NOT reused here; a minimal widget is built
        // from pre-computed scalars. This avoids re-running the full slot
        // widget build on every frame while the drag is in flight.
        final Widget dragFeedback = Material(
          color: Colors.transparent,
          elevation: 8,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            width: _cellSize,
            height: _cellSize,
            decoration: BoxDecoration(
              color: isEmpty ? Theme.of(context).cardColor : (isDark ? baseColor.withOpacity(0.35) : baseColor.withOpacity(0.75)),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: _accentCyan.withOpacity(0.4), width: 1.5),
              boxShadow: [BoxShadow(color: _accentCyan.withOpacity(0.18), blurRadius: 12)],
            ),
            child: isEmpty
                ? null
                : Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          teacherCode,
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                            color: isDark ? Colors.white.withOpacity(0.9) : Colors.black.withOpacity(0.85),
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          subjectCode,
                          style: TextStyle(
                            fontSize: 7,
                            fontWeight: FontWeight.w600,
                            color: isDark ? Colors.white.withOpacity(0.7) : Colors.black.withOpacity(0.7),
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
        );

        // Shared drop-highlight widget
        final Widget dropHighlight = Container(
          width: _cellSize,
          height: _cellSize,
          margin: EdgeInsets.all(_cellMargin),
          decoration: BoxDecoration(
            border: Border.all(color: _accentCyan, width: 1.5),
            borderRadius: BorderRadius.circular(8),
            color: _accentCyan.withOpacity(0.06),
            boxShadow: [BoxShadow(color: _accentCyan.withOpacity(0.2), blurRadius: 8)],
          ),
          child: Center(child: Icon(EvaIcons.downloadOutline, size: 16, color: _accentCyan)),
        );

        // ── Fix 2: Single DragTarget<Object> accepts both int and ScheduleSlot ──
        // Eliminates the nested DragTarget pair, halving hit-test calls and
        // builder invocations per slot during every pointer event.
        return Draggable<int>(
          data: index,
          feedback: dragFeedback,
          childWhenDragging: Opacity(opacity: 0.25, child: content),
          child: DragTarget<Object>(
            onWillAccept: (data) {
              if (data is int) return data != index;
              return data is ScheduleSlot;
            },
            onAccept: (data) {
              if (data is int) {
                controller.handleReorder(context, data, index);
              } else if (data is ScheduleSlot) {
                _handleDrop(controller, data, rowIndex, colIndex);
              }
            },
            builder: (context, candidateData, _) {
              return candidateData.isNotEmpty ? dropHighlight : content;
            },
          ),
        );
      }),
    );
  }

  // ── Drop Handler ─────────────────────────────────────────────────────────────

  void _handleDrop(ScheduleManagementController controller, ScheduleSlot data, int rowIndex, int colIndex) {
    String targetClassroomId = controller.classrooms.entries.firstWhere((entry) => entry.value.name == controller.classes[colIndex]).key;

    TeachingAssignmentModel? assignment = controller.availableAssignments.firstWhereOrNull(
      (a) => a.teacherId == data.teacherId && a.subjectId == data.subjectId && a.classroomId == data.classroomId,
    );

    if (assignment == null) return;

    if (assignment.classroomId != targetClassroomId) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppHelper.translate("classroom_mismatch")), backgroundColor: Colors.red),
      );
      return;
    }

    if (controller.hasTeacherConflict(data.teacherId!, rowIndex, colIndex)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Conflict: ${controller.teachers[data.teacherId]?.name ?? "Teacher"} is already teaching in this slot!'),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 2),
        ),
      );
      return;
    }

    String key = '${assignment.teacherId}:${assignment.subjectId}:${assignment.classroomId}';
    int currentCount = controller.teacherAssignmentCounts[key] ?? 0;
    int maxMeetings = assignment.weeklyMeetings ?? 0;

    if (currentCount >= maxMeetings) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${controller.teachers[assignment.teacherId]?.name ?? "Teacher"} has reached limit ($maxMeetings hrs)'),
          backgroundColor: Colors.orange,
          duration: const Duration(seconds: 2),
        ),
      );
      return;
    }

    controller.schedule[rowIndex][colIndex].value = ScheduleSlot(
      teacherId: data.teacherId,
      subjectId: data.subjectId,
      classroomId: targetClassroomId,
    );

    controller.teacherAssignmentCounts.clear();
    int currentRow = 0;
    for (int dayIndex = 0; dayIndex < controller.dayConfigs.length; dayIndex++) {
      if (!controller.dayConfigs[dayIndex].isActive) continue;
      final slotsPerDay = controller.dayConfigs[dayIndex].slots;
      for (int slotNum = 1; slotNum <= slotsPerDay; slotNum++) {
        final r = currentRow + slotNum - 1;
        for (int c = 0; c < controller.classes.length; c++) {
          final slot = controller.schedule[r][c].value;
          if (!slot.isEmpty) {
            String k = '${slot.teacherId}:${slot.subjectId}:${slot.classroomId}';
            controller.teacherAssignmentCounts[k] = (controller.teacherAssignmentCounts[k] ?? 0) + 1;
          }
        }
      }
      currentRow += slotsPerDay;
    }
    controller.refreshTeacherPool();
  }

  // ── Assignment Tile ──────────────────────────────────────────────────────────

  Widget _buildSingleAssignmentTile(ScheduleManagementController controller, BuildContext context, TeachingAssignmentModel assignment, bool isDark) {
    final teacherCode = controller.teachers[assignment.teacherId!]?.teacherCode ?? 'TC';
    final subjectCode = controller.subjects[assignment.subjectId!]?.code ?? 'SC';
    final subjectName = '${controller.subjects[assignment.subjectId!]?.name} ($subjectCode)';
    final classroomName = controller.classrooms[assignment.classroomId!]?.name ?? 'Unknown';

    final remainingHours = controller.getRemainingHours(assignment.teacherId!, assignment.subjectId!, assignment.classroomId!);
    final totalHours = assignment.weeklyMeetings ?? 0;
    final isExhausted = remainingHours <= 0;

    final baseColor = controller.teacherSubjectColors['${assignment.teacherId}:${assignment.subjectId}']!;
    final tileColor = isExhausted ? (isDark ? Colors.white.withOpacity(0.02) : Theme.of(context).disabledColor.withOpacity(0.04)) : (isDark ? baseColor.withOpacity(0.18) : baseColor.withOpacity(0.55));

    final textColor = isExhausted ? Theme.of(context).disabledColor : (isDark ? Colors.white70 : Colors.black87);

    final slot = ScheduleSlot(
      teacherId: assignment.teacherId,
      subjectId: assignment.subjectId,
      classroomId: assignment.classroomId,
    );

    Widget tileContent = Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 3),
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
      decoration: BoxDecoration(
        color: tileColor,
        borderRadius: BorderRadius.circular(7),
        border: isExhausted ? null : Border.all(color: baseColor.withOpacity(0.2), width: 0.5),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  subjectName,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: textColor,
                    decoration: isExhausted ? TextDecoration.lineThrough : null,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Icon(EvaIcons.homeOutline, size: 10, color: textColor.withOpacity(0.5)),
                    const SizedBox(width: 4),
                    Text(
                      classroomName,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontSize: 9,
                        color: textColor.withOpacity(0.7),
                      ),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                      decoration: BoxDecoration(
                        color: isExhausted ? Colors.transparent : (isDark ? Colors.black26 : Colors.white.withOpacity(0.5)),
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Text(
                        '${totalHours - remainingHours}/$totalHours',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          fontSize: 8,
                          fontWeight: FontWeight.w600,
                          color: isExhausted ? textColor : _accentCyan,
                        ),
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

    if (isExhausted) return Opacity(opacity: 0.5, child: tileContent);

    return Draggable<ScheduleSlot>(
      data: slot,
      feedback: Material(
        elevation: 8.0,
        borderRadius: BorderRadius.circular(8),
        color: Colors.transparent,
        child: Container(
          width: 80,
          height: 60,
          decoration: BoxDecoration(
            color: tileColor,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: _accentCyan.withOpacity(0.3)),
            boxShadow: [BoxShadow(color: _accentCyan.withOpacity(0.15), blurRadius: 12)],
          ),
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  teacherCode,
                  style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: isDark ? Colors.white70 : Colors.black87),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                  decoration: BoxDecoration(
                    color: isDark ? Colors.black.withOpacity(0.25) : Colors.white.withOpacity(0.45),
                    borderRadius: BorderRadius.circular(3),
                  ),
                  child: Text(
                    subjectCode,
                    style: TextStyle(fontSize: 7, fontWeight: FontWeight.w600, color: isDark ? Colors.white60 : Colors.black87),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      childWhenDragging: Opacity(opacity: 0.35, child: tileContent),
      child: tileContent,
      onDragCompleted: () => controller.refreshTeacherPool(),
    );
  }

  // ── Shared small widgets ─────────────────────────────────────────────────────

  Widget _buildStatItem(BuildContext context, String label, String value, Color color) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: color),
        ),
        const SizedBox(height: 2),
        Text(
          label.toUpperCase(),
          style: TextStyle(fontSize: 8, color: Theme.of(context).hintColor, fontWeight: FontWeight.w600, letterSpacing: 0.8),
        ),
      ],
    );
  }

  Widget _buildActionButton(BuildContext context, IconData icon, VoidCallback onTap, String tooltip, {bool isPrimary = false}) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(
            color: isPrimary ? _accentCyan.withOpacity(0.10) : Theme.of(context).scaffoldBackgroundColor.withOpacity(0.5),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isPrimary ? _accentCyan.withOpacity(0.30) : Theme.of(context).dividerColor.withOpacity(0.12),
            ),
          ),
          child: Icon(icon, size: 18, color: isPrimary ? _accentCyan : Theme.of(context).iconTheme.color?.withOpacity(0.65)),
        ),
      ),
    );
  }

  Widget _buildFab(BuildContext context, {required IconData icon, required String tooltip, required VoidCallback onTap}) {
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _accentCyan.withOpacity(0.15)),
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.08), blurRadius: 12, offset: const Offset(0, 4))],
          ),
          child: Icon(icon, size: 18, color: Theme.of(context).iconTheme.color?.withOpacity(0.7)),
        ),
      ),
    );
  }

  Widget _buildLoadingOverlay(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const LoadingAnimationWidget(),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _accentCyan.withOpacity(0.15)),
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 20, offset: const Offset(0, 6))],
            ),
            child: Obx(
              () => Text(
                controller.operationStatus.value.isNotEmpty ? controller.operationStatus.value : "Processing...",
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: _accentCyan,
                  letterSpacing: 0.5,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
