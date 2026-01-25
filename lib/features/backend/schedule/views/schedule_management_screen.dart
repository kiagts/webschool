import 'dart:math'; // Required for min()

import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:loading_overlay/loading_overlay.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/features/backend/schedule/views/schedule_settings_screen.dart';
import 'package:skulhub/models/teracher/teaching_assignment_model.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';

import '../../../../models/schedule/teacher_schedule_model.dart';
import '../controllers/schedule_management_controller.dart';

class ScheduleManagementScreen extends StatefulWidget {
  const ScheduleManagementScreen({super.key});

  @override
  State<ScheduleManagementScreen> createState() => _ScheduleManagementScreenState();
}

class _ScheduleManagementScreenState extends State<ScheduleManagementScreen> with TickerProviderStateMixin {
  final controller = Get.put(ScheduleManagementController());

  final TransformationController _transformationController = TransformationController();

  // Design Constants
  final double _cellSize = 60.0;
  final double _timeColWidth = 70.0;

  bool _isSidebarOpen = true;

  @override
  void dispose() {
    _transformationController.dispose();
    Get.delete<ScheduleManagementController>();
    super.dispose();
  }

  void _resetZoom() {
    final animationController = AnimationController(vsync: this, duration: const Duration(milliseconds: 300));

    final animation =
        Matrix4Tween(
          begin: _transformationController.value,
          end: Matrix4.identity(),
        ).animate(
          CurvedAnimation(
            parent: animationController,
            curve: Curves.easeOut,
          ),
        );

    animation.addListener(() {
      _transformationController.value = animation.value;
    });

    animationController.forward().whenComplete(() {
      animationController.dispose();
    });
  }

  @override
  Widget build(BuildContext context) {
    return ResponsiveBuilder(
      mobileBuilder: (context, constraints) {
        // FIX 1: Give the screen a fixed height on mobile so it doesn't crash
        // inside the parent CustomScrollView (which has infinite height).
        return SizedBox(
          height: MediaQuery.of(context).size.height * 0.7,
          child: _buildScaffold(context, isMobile: true),
        );
      },
      desktopBuilder: (context, constraints) => _buildScaffold(context, isMobile: false),
    );
  }

  Widget _buildScaffold(BuildContext context, {required bool isMobile}) {
    return Obx(() {
      if (controller.isLoading.value) return LoadingAnimationWidget();

      return LoadingOverlay(
        isLoading: controller.isLoadingOperation.value,
        color: Theme.of(context).cardColor.withOpacity(0.5),
        // UPDATED: Progress Indicator to include the text status
        progressIndicator: Material(
          color: Colors.transparent,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              LoadingAnimationWidget(),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black12,
                      blurRadius: 10,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: Text(
                  controller.operationStatus.value.isNotEmpty ? controller.operationStatus.value : "Processing...",
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              ),
            ],
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // --- Main Schedule Area with InteractiveViewer ---
            Expanded(
              child: Container(
                color: Theme.of(context).scaffoldBackgroundColor,
                child: Stack(
                  children: [
                    InteractiveViewer(
                      transformationController: _transformationController,
                      constrained: false,
                      boundaryMargin: const EdgeInsets.all(0),
                      minScale: 0.1,
                      maxScale: 3.0,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildHeaderRow(controller),
                          ...List.generate(
                            controller.dayConfigs.length,
                            (dayIndex) => controller.dayConfigs[dayIndex].isActive ? _buildDayRows(controller, dayIndex, context) : const SizedBox.shrink(),
                          ),
                        ],
                      ),
                    ),

                    // Floating controls
                    Positioned(
                      bottom: 30,
                      right: 30,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          FloatingActionButton.small(
                            heroTag: "resetZoom",
                            tooltip: "Reset View",
                            backgroundColor: Theme.of(context).cardColor,
                            elevation: 4,
                            onPressed: _resetZoom,
                            child: Icon(EvaIcons.expandOutline, color: Theme.of(context).iconTheme.color),
                          ),
                          const SizedBox(height: 12),
                          if (!isMobile)
                            FloatingActionButton.small(
                              heroTag: "toggleSidebar",
                              tooltip: _isSidebarOpen ? "Hide Teachers" : "Show Teachers",
                              backgroundColor: Theme.of(context).colorScheme.primary,
                              elevation: 4,
                              onPressed: () {
                                setState(() {
                                  _isSidebarOpen = !_isSidebarOpen;
                                });
                              },
                              child: Icon(_isSidebarOpen ? EvaIcons.arrowRightOutline : EvaIcons.peopleOutline, color: Colors.white),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // --- Sidebar Teacher Pool ---
            if (!isMobile)
              AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeInOutCubic,
                width: _isSidebarOpen ? 240 : 0,
                child: _isSidebarOpen
                    ? Container(
                        decoration: BoxDecoration(
                          color: Theme.of(context).cardColor,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.08),
                              blurRadius: 10,
                              offset: const Offset(-2, 0),
                            ),
                          ],
                        ),
                        child: _buildTeacherPool(controller, context),
                      )
                    : const SizedBox.shrink(),
              ),
          ],
        ),
      );
    });
  }

  // --- Grid Components ---

  Widget _buildHeaderRow(ScheduleManagementController controller) {
    return Row(
      children: [
        SizedBox(width: _timeColWidth),
        ...controller.classes.map(
          (className) => Container(
            width: _cellSize,
            height: 40,
            alignment: Alignment.center,
            margin: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(6),
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 2, offset: const Offset(0, 1))],
            ),
            child: Text(
              className,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.bold,
                color: Theme.of(context).colorScheme.primary,
                fontSize: 10,
              ),
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDayRows(ScheduleManagementController controller, int dayIndex, BuildContext context) {
    final startRow = controller.dayConfigs.take(dayIndex).fold(0, (sum, config) => sum + (config.isActive ? config.slots : 0));
    final slotsPerDay = controller.dayConfigs[dayIndex].slots;
    final breaks = controller.dayConfigs[dayIndex].breaks;

    final totalWidth = _timeColWidth + (controller.classes.length * (_cellSize + 4));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Day Name Header
        Container(
          width: totalWidth,
          margin: const EdgeInsets.only(top: 16, bottom: 6),
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 12),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.primary,
            borderRadius: BorderRadius.circular(6),
            boxShadow: [BoxShadow(color: Theme.of(context).colorScheme.primary.withOpacity(0.3), blurRadius: 4, offset: const Offset(0, 2))],
          ),
          child: Text(
            controller.dayConfigs[dayIndex].day.toUpperCase(),
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.2,
            ),
          ),
        ),

        // Slots
        ...List.generate(slotsPerDay, (slotIndex) {
          final rowIndex = startRow + slotIndex;
          final timeRange = controller.getTimeRangeForSlot(rowIndex);

          return Column(
            children: [
              Row(
                children: [
                  // Time Column
                  Container(
                    width: _timeColWidth,
                    height: _cellSize,
                    alignment: Alignment.center,
                    margin: const EdgeInsets.only(right: 4),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.primary.withOpacity(0.1),
                            shape: BoxShape.circle,
                          ),
                          child: Text(
                            '${slotIndex + 1}',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          timeRange.format(context),
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 8),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),

                  // Grid Cells
                  ...List.generate(
                    controller.classes.length,
                    (colIndex) => _buildSlot(controller, rowIndex, colIndex, context),
                  ),
                ],
              ),

              // Breaks
              ...breaks
                  .where((b) => b.afterSlot == slotIndex)
                  .map(
                    (breakConfig) => Container(
                      width: totalWidth,
                      margin: const EdgeInsets.symmetric(vertical: 6),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: breakConfig.color.withOpacity(0.9),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Row(
                        children: [
                          const Icon(Symbols.coffee, color: Colors.white, size: 14),
                          const SizedBox(width: 8),
                          Text(
                            'BREAK: ${breakConfig.name.toUpperCase()}',
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 10, color: Colors.white, fontWeight: FontWeight.bold, letterSpacing: 1.1),
                          ),
                        ],
                      ),
                    ),
                  ),
            ],
          );
        }),
      ],
    );
  }

  Widget _buildSlot(ScheduleManagementController controller, int rowIndex, int colIndex, BuildContext context) {
    final index = rowIndex * controller.classes.length + colIndex;
    final slot = controller.schedule[rowIndex][colIndex];

    return Obx(() {
      final isEmpty = slot.value.isEmpty;
      final teacherName = isEmpty ? '' : controller.teachers[slot.value.teacherId]?.teacherCode ?? 'TC';
      final subjectName = isEmpty ? '' : controller.subjects[slot.value.subjectId]?.code ?? 'SC';

      final color = isEmpty ? Theme.of(context).cardColor : controller.teacherSubjectColors['${slot.value.teacherId}:${slot.value.subjectId}'] ?? Colors.teal[100]!;

      Widget content = Container(
        width: _cellSize,
        height: _cellSize,
        margin: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(8),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(isEmpty ? 0.02 : 0.08),
              blurRadius: isEmpty ? 1 : 4,
              offset: Offset(0, isEmpty ? 0.5 : 2),
            ),
          ],
          border: isEmpty ? Border.all(color: Theme.of(context).dividerColor.withOpacity(0.3)) : null,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onLongPress: () => controller.deleteSlot(rowIndex, colIndex),
              child: Center(
                child: isEmpty
                    ? Text(
                        'Empty',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          fontSize: 8,
                          color: Theme.of(context).disabledColor.withOpacity(0.4),
                        ),
                      )
                    : Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            teacherName,
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: Colors.black87,
                            ),
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 1),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 0.5),
                            decoration: BoxDecoration(color: Colors.white.withOpacity(0.4), borderRadius: BorderRadius.circular(3)),
                            child: Text(
                              subjectName,
                              style: const TextStyle(
                                fontSize: 8,
                                fontWeight: FontWeight.w600,
                                color: Colors.black87,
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
          ),
        ),
      );

      return Draggable<int>(
        data: index,
        feedback: Transform.scale(
          scale: 1.1,
          child: Material(
            elevation: 8.0,
            borderRadius: BorderRadius.circular(8),
            color: Colors.transparent,
            child: SizedBox(width: _cellSize, height: _cellSize, child: content),
          ),
        ),
        childWhenDragging: Opacity(opacity: 0.3, child: content),
        child: DragTarget<int>(
          onWillAccept: (data) => data != null && data != index,
          onAccept: (data) => controller.handleReorder(context, data, index),
          builder: (context, candidateData, rejectedData) {
            return DragTarget<ScheduleSlot>(
              onWillAccept: (data) => data != null,
              onAccept: (data) => _handleDrop(controller, data, rowIndex, colIndex),
              builder: (context, candidateData, rejectedData) {
                if (candidateData.isNotEmpty) {
                  return Container(
                    width: _cellSize,
                    height: _cellSize,
                    margin: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      border: Border.all(color: Theme.of(context).primaryColor, width: 2),
                      borderRadius: BorderRadius.circular(8),
                      color: Theme.of(context).primaryColor.withOpacity(0.1),
                    ),
                    child: const Center(child: Icon(EvaIcons.downloadOutline, size: 20)),
                  );
                }
                return content;
              },
            );
          },
        ),
      );
    });
  }

  void _handleDrop(ScheduleManagementController controller, ScheduleSlot data, int rowIndex, int colIndex) {
    // 1. Resolve Target Classroom
    String targetClassroomId = controller.classrooms.entries.firstWhere((entry) => entry.value.name == controller.classes[colIndex]).key;

    // 2. Find Assignment Data
    TeachingAssignmentModel? assignment = controller.availableAssignments.firstWhereOrNull(
      (a) => a.teacherId == data.teacherId && a.classroomId == data.classroomId,
    );

    if (assignment == null) return;

    // 3. Check for Classroom Mismatch
    if (assignment.classroomId != targetClassroomId) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Classroom Mismatch'), backgroundColor: Colors.red));
      return;
    }

    // --- FIX START: CHECK FOR TEACHER CONFLICT ---
    if (controller.hasTeacherConflict(data.teacherId!, rowIndex, colIndex)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Conflict: ${controller.teachers[data.teacherId]?.name ?? "Teacher"} is already teaching in this time slot!',
          ),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 2),
        ),
      );
      return; // Stop the drop
    }
    // --- FIX END ---

    // 4. CHECK LIMITS
    String key = '${assignment.teacherId}:${assignment.classroomId}';
    int currentCount = controller.teacherAssignmentCounts[key] ?? 0;
    int maxMeetings = assignment.weeklyMeetings ?? 0;

    if (currentCount >= maxMeetings) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${controller.teachers[assignment.teacherId]?.name ?? "Teacher"} has reached the limit ($maxMeetings hrs)'),
          backgroundColor: Colors.orange,
          duration: const Duration(seconds: 2),
        ),
      );
      return; // Stop the drop
    }

    // 5. Update the Schedule Slot
    controller.schedule[rowIndex][colIndex].value = ScheduleSlot(
      teacherId: data.teacherId,
      subjectId: data.subjectId,
      classroomId: targetClassroomId,
    );

    // 6. RECALCULATE COUNTS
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
            String k = '${slot.teacherId}:${slot.classroomId}';
            controller.teacherAssignmentCounts[k] = (controller.teacherAssignmentCounts[k] ?? 0) + 1;
          }
        }
      }
      currentRow += slotsPerDay;
    }

    controller.refreshTeacherPool();
  }

  // --- Teacher Pool Sidebar ---

  Widget _buildTeacherPool(ScheduleManagementController controller, BuildContext context) {
    return Column(
      children: [
        // Sidebar Header
        Container(
          padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            border: Border(bottom: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.5))),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primary.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(EvaIcons.peopleOutline, size: 20, color: Theme.of(context).colorScheme.primary),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "Teachers",
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  Text(
                    "Drag to assign",
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).disabledColor),
                  ),
                ],
              ),
              const Spacer(),
              IconButton(
                icon: const Icon(EvaIcons.close),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                iconSize: 20,
                onPressed: () => setState(() => _isSidebarOpen = false),
              ),
            ],
          ),
        ),

        // List Content
        Expanded(
          child: Obx(
            () {
              final Map<String, List<TeachingAssignmentModel>> groupedAssignments = {};
              for (var assignment in controller.availableAssignments) {
                if (assignment.teacherId != null) {
                  groupedAssignments.putIfAbsent(assignment.teacherId!, () => []).add(assignment);
                }
              }

              final sortedTeacherIds = groupedAssignments.keys.toList();

              // -------------------------------------------------------
              // SORTING LOGIC: Order by Teacher Code (Ascending)
              // -------------------------------------------------------
              sortedTeacherIds.sort((a, b) {
                final teacherA = controller.teachers[a];
                final teacherB = controller.teachers[b];

                final codeA = teacherA?.teacherCode ?? '';
                final codeB = teacherB?.teacherCode ?? '';

                // 1. Try to convert both to integers for comparison
                final int? numA = int.tryParse(codeA);
                final int? numB = int.tryParse(codeB);

                if (numA != null && numB != null) {
                  // If both are numbers, compare numerically (2 comes before 11)
                  return numA.compareTo(numB);
                } else {
                  // 2. If one or both are not numbers (e.g., "T1"), fall back to String sort
                  int res = codeA.toLowerCase().compareTo(codeB.toLowerCase());

                  if (res == 0) {
                    return (teacherA?.name ?? '').toLowerCase().compareTo((teacherB?.name ?? '').toLowerCase());
                  }
                  return res;
                }
              });
              // -------------------------------------------------------

              return ListView.builder(
                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                itemCount: sortedTeacherIds.length,
                itemBuilder: (context, index) {
                  final teacherId = sortedTeacherIds[index];
                  final assignments = groupedAssignments[teacherId]!;

                  // Optional: Sort assignments within the teacher card by Classroom Name
                  assignments.sort((a, b) {
                    final classA = controller.classrooms[a.classroomId]?.name ?? '';
                    final classB = controller.classrooms[b.classroomId]?.name ?? '';
                    return classA.compareTo(classB);
                  });

                  final teacher = controller.teachers[teacherId];
                  final teacherName = teacher?.name ?? 'Unknown';
                  final teacherCode = teacher?.teacherCode ?? 'N/A';

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8.0),
                    child: Card(
                      elevation: 0,
                      color: Theme.of(context).cardColor,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.3)),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Theme(
                        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                        child: ExpansionTile(
                          initiallyExpanded: false,
                          backgroundColor: Theme.of(context).cardColor,
                          collapsedBackgroundColor: Theme.of(context).cardColor,
                          tilePadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                          leading: CircleAvatar(
                            radius: 14,
                            backgroundColor: Theme.of(context).colorScheme.primary.withOpacity(0.1),
                            child: Text(
                              teacherCode.isNotEmpty ? teacherCode.substring(0, min(2, teacherCode.length)) : 'T',
                              style: TextStyle(fontSize: 10, color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.bold),
                            ),
                          ),
                          title: Text(
                            '$teacherName',
                            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: Theme.of(context).colorScheme.onSurface,
                            ),
                          ),
                          children: assignments.map((assignment) {
                            return _buildSingleAssignmentTile(controller, context, assignment);
                          }).toList(),
                        ),
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),

        // Action Buttons
        Container(
          padding: const EdgeInsets.all(16.0),
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.5))),
            color: Theme.of(context).scaffoldBackgroundColor,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _buildActionButton(context, EvaIcons.saveOutline, () async => await controller.saveAllSlotsToFirestore(context), "Save"),
              _buildActionButton(context, EvaIcons.refreshOutline, () => controller.resetSchedule(context), "Reset"),
              _buildActionButton(context, EvaIcons.flashOutline, () => controller.autoOrderSchedule(context), "Auto"),
              _buildActionButton(context, EvaIcons.settingsOutline, () => AppRoutes.pushGlobalScreen(child: ScheduleSettingsScreen(controller: controller)), "Settings"),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildActionButton(BuildContext context, IconData icon, VoidCallback onTap, String tooltip) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 4, offset: const Offset(0, 2))],
            border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.5)),
          ),
          child: Icon(icon, size: 20, color: Theme.of(context).colorScheme.onSurface),
        ),
      ),
    );
  }

  Widget _buildSingleAssignmentTile(
    ScheduleManagementController controller,
    BuildContext context,
    TeachingAssignmentModel assignment,
  ) {
    final teacherName = '${controller.teachers[assignment.teacherId!]?.name}';
    final subjectName = '${controller.subjects[assignment.subjectId!]?.name} (${controller.subjects[assignment.subjectId!]?.code})';
    final classroomName = controller.classrooms[assignment.classroomId!]?.name ?? 'Unknown';
    final weeklyMeetings = assignment.weeklyMeetings ?? 0;
    final remainingHours = controller.getRemainingHours(assignment.teacherId!, assignment.classroomId!);
    final isExhausted = remainingHours <= 0;

    // Use pastel colors from controller logic
    final baseColor = controller.teacherSubjectColors['${assignment.teacherId}:${assignment.subjectId}']!;
    final tileColor = isExhausted ? Theme.of(context).disabledColor.withOpacity(0.05) : baseColor;

    final textColor = isExhausted ? Theme.of(context).disabledColor : Colors.black87;

    final slot = ScheduleSlot(
      teacherId: assignment.teacherId,
      subjectId: assignment.subjectId,
      classroomId: assignment.classroomId,
    );

    Widget tileContent = Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
      decoration: BoxDecoration(
        color: tileColor,
        borderRadius: BorderRadius.circular(8),
        border: isExhausted ? Border.all(color: Theme.of(context).dividerColor) : null,
        boxShadow: isExhausted
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 2,
                  offset: const Offset(0, 1),
                ),
              ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  subjectName,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: textColor,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Icon(EvaIcons.homeOutline, size: 12, color: textColor.withOpacity(0.6)),
                    const SizedBox(width: 4),
                    Text(
                      '$classroomName',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontSize: 11,
                        color: textColor.withOpacity(0.8),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(EvaIcons.clockOutline, size: 12, color: textColor.withOpacity(0.6)),
                    const SizedBox(width: 4),
                    Text(
                      '$remainingHours left',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: textColor.withOpacity(0.8),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (!isExhausted) Icon(EvaIcons.gridOutline, color: textColor.withOpacity(0.3), size: 16),
        ],
      ),
    );

    if (isExhausted) return tileContent;

    return Draggable<ScheduleSlot>(
      data: slot,
      feedback: Material(
        elevation: 8.0,
        borderRadius: BorderRadius.circular(12),
        color: Colors.transparent,
        child: Container(
          width: 200,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: tileColor,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 10, offset: const Offset(0, 4))],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                teacherName,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.black87),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 4),
              Text(
                subjectName,
                style: const TextStyle(fontSize: 11, color: Colors.black87),
                textAlign: TextAlign.center,
              ),
              Text(
                classroomName,
                style: const TextStyle(fontSize: 11, color: Colors.black87),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
      childWhenDragging: Opacity(opacity: 0.5, child: tileContent),
      child: tileContent,
      onDragCompleted: () => controller.refreshTeacherPool(),
    );
  }
}
