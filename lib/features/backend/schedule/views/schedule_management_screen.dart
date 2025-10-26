import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_sticky_header/flutter_sticky_header.dart';
import 'package:get/get.dart';
import 'package:loading_overlay/loading_overlay.dart';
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

class _ScheduleManagementScreenState extends State<ScheduleManagementScreen> {
  final controller = Get.put(ScheduleManagementController());
  final ScrollController headerHorizontalController = ScrollController();
  final ScrollController contentHorizontalController = ScrollController();

  @override
  void initState() {
    super.initState();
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
    headerHorizontalController.dispose();
    contentHorizontalController.dispose();
    Get.delete<ScheduleManagementController>();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ResponsiveBuilder(
      mobileBuilder: (context, constraints) => mobileBuilder(context),
      desktopBuilder: (context, constraints) => desktopBuilder(context),
    );
  }

  Widget mobileBuilder(BuildContext context) {
    return Obx(() {
      return controller.isLoading.value
          ? LoadingAnimationWidget()
          : LoadingOverlay(
              isLoading: controller.isLoadingOperation.value,
              color: Theme.of(context).cardColor.withOpacity(0.5),
              progressIndicator: LoadingAnimationWidget(),
              child: ScrollConfiguration(
                behavior: ScrollConfiguration.of(context).copyWith(
                  scrollbars: true,
                  dragDevices: {PointerDeviceKind.touch, PointerDeviceKind.mouse},
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SingleChildScrollView(
                            controller: headerHorizontalController,
                            scrollDirection: Axis.horizontal,
                            child: _buildHeader(controller),
                          ),
                          SingleChildScrollView(
                            controller: contentHorizontalController,
                            scrollDirection: Axis.horizontal,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: List.generate(
                                controller.dayConfigs.length,
                                (dayIndex) => controller.dayConfigs[dayIndex].isActive ? _buildDayRows(controller, dayIndex, context) : const SizedBox.shrink(),
                              ),
                            ),
                          ),
                          SafeArea(
                            top: false,
                            child: SizedBox.shrink(),
                          ),
                        ],
                      ),
                    ),
                    //_buildTeacherPool(controller, context),
                  ],
                ),
              ),
            );
    });
  }

  Widget desktopBuilder(BuildContext context) {
    return Obx(() {
      return controller.isLoading.value
          ? LoadingAnimationWidget()
          : LoadingOverlay(
              isLoading: controller.isLoadingOperation.value,
              color: Colors.white.withOpacity(0.5),
              progressIndicator: LoadingAnimationWidget(),
              child: ScrollConfiguration(
                behavior: ScrollConfiguration.of(context).copyWith(
                  scrollbars: true,
                  dragDevices: {
                    PointerDeviceKind.touch,
                    PointerDeviceKind.mouse,
                  },
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: CustomScrollView(
                        slivers: [
                          SliverStickyHeader(
                            header: SingleChildScrollView(
                              controller: headerHorizontalController,
                              scrollDirection: Axis.horizontal,
                              child: _buildHeader(controller),
                            ),
                            sliver: SliverToBoxAdapter(
                              child: SingleChildScrollView(
                                controller: contentHorizontalController,
                                scrollDirection: Axis.horizontal,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: List.generate(
                                    controller.dayConfigs.length,
                                    (dayIndex) => controller.dayConfigs[dayIndex].isActive ? _buildDayRows(controller, dayIndex, context) : const SizedBox.shrink(),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    _buildTeacherPool(controller, context),
                  ],
                ),
              ),
            );
    });
  }

  Widget _buildSlot(ScheduleManagementController controller, int rowIndex, int colIndex, BuildContext context) {
    final index = rowIndex * controller.classes.length + colIndex;
    final slot = controller.schedule[rowIndex][colIndex];

    return Obx(() {
      final isEmpty = slot.value.isEmpty;
      final teacherName = isEmpty ? '' : controller.teachers[slot.value.teacherId]?.teacherCode ?? 'Teacher Code';
      final subjectName = isEmpty ? '' : controller.subjects[slot.value.subjectId]?.code ?? 'Subject Code';
      final color = isEmpty ? Theme.of(context).canvasColor : controller.teacherSubjectColors['${slot.value.teacherId}:${slot.value.subjectId}'] ?? Colors.teal[200]!;
      return Draggable<int>(
        data: index,
        feedback: Transform.scale(
          scale: 1.1,
          child: Material(
            elevation: 6.0,
            borderRadius: BorderRadius.circular(8.0),
            child: Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                color: color,
                border: Border.all(color: isEmpty ? Theme.of(context).canvasColor : color),
              ),
              child: Center(
                child: Text(
                  isEmpty ? 'Empty' : '$teacherName\n($subjectName)',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 10, color: isEmpty ? null : Colors.white),
                ),
              ),
            ),
          ),
        ),
        childWhenDragging: Container(
          width: 60,
          height: 60,
          margin: const EdgeInsets.all(2),
          color: Theme.of(context).canvasColor,
          child: Center(child: Text('Dragging', style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 10))),
        ),
        child: GestureDetector(
          onLongPress: () => controller.deleteSlot(rowIndex, colIndex),
          child: Stack(
            children: [
              Container(
                width: 60,
                height: 60,
                margin: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  color: color,
                  border: Border.all(color: isEmpty ? Theme.of(context).canvasColor : color),
                ),

                child: Center(
                  child: Text(
                    isEmpty ? 'Empty' : '$teacherName\n$subjectName',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 10, color: isEmpty ? null : null),
                  ),
                ),
              ),
              DragTarget<int>(
                onWillAccept: (data) => data != null && data != index,
                onAccept: (data) => controller.handleReorder(context, data, index),
                builder: (context, candidateData, rejectedData) => const SizedBox(width: 60, height: 60),
              ),
              DragTarget<ScheduleSlot>(
                onWillAccept: (data) {
                  if (data == null) return false;
                  TeachingAssignmentModel? assignment = controller.availableAssignments.firstWhereOrNull(
                    (a) => a.teacherId == data.teacherId && a.classroomId == data.classroomId,
                  );
                  return assignment != null;
                },
                onAccept: (data) {
                  String targetClassroomId = controller.classrooms.entries.firstWhere((entry) => entry.value.name == controller.classes[colIndex]).key;
                  TeachingAssignmentModel? assignment = controller.availableAssignments.firstWhereOrNull(
                    (a) => a.teacherId == data.teacherId && a.classroomId == data.classroomId,
                  );

                  if (assignment == null) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Invalid assignment data.'),
                        backgroundColor: Colors.red,
                        duration: Duration(seconds: 2),
                      ),
                    );
                    debugPrint('Rejected drop: No valid assignment found');
                    return;
                  }

                  String key = '${assignment.teacherId}:${assignment.classroomId}';
                  int currentCount = controller.teacherAssignmentCounts[key] ?? 0;
                  int maxMeetings = assignment.weeklyMeetings ?? 0;
                  if (currentCount >= maxMeetings) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'Teacher ${controller.teachers[assignment.teacherId!]?.name ?? 'Unknown'} has reached the maximum weekly meetings ($maxMeetings).',
                        ),
                        backgroundColor: Colors.red,
                        duration: const Duration(seconds: 2),
                      ),
                    );
                    debugPrint('Rejected drop: Max meetings reached - $currentCount >= $maxMeetings');
                    return;
                  }

                  if (assignment.classroomId != targetClassroomId) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'Cannot assign ${controller.teachers[assignment.teacherId!]?.name ?? 'Unknown'} to ${controller.classes[colIndex]} (Assigned to ${controller.classrooms[assignment.classroomId!]?.name ?? 'Unknown'})',
                        ),
                        backgroundColor: Colors.red,
                        duration: const Duration(seconds: 2),
                      ),
                    );
                    debugPrint('Rejected drop: Classroom mismatch - ${assignment.classroomId} != $targetClassroomId');
                    return;
                  }

                  if (controller.hasTeacherConflict(assignment.teacherId!, rowIndex, colIndex)) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'Teacher ${controller.teachers[assignment.teacherId!]?.name ?? 'Unknown'} has a scheduling conflict',
                        ),
                        backgroundColor: Colors.red,
                        duration: const Duration(seconds: 2),
                      ),
                    );
                    debugPrint('Rejected drop: Teacher conflict for ${assignment.teacherId} at row $rowIndex, col $colIndex');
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
                      final row = currentRow + slotNum - 1;
                      for (int col = 0; col < controller.classes.length; col++) {
                        final slot = controller.schedule[row][col].value;
                        if (!slot.isEmpty) {
                          String key = '${slot.teacherId}:${slot.classroomId}';
                          controller.teacherAssignmentCounts[key] = (controller.teacherAssignmentCounts[key] ?? 0) + 1;
                        }
                      }
                    }
                    currentRow += slotsPerDay;
                  }
                  controller.refreshTeacherPool();
                  debugPrint('Updated schedule in-memory: Teacher ${assignment.teacherId} at row $rowIndex, col $colIndex');
                },
                builder: (context, candidateData, rejectedData) => const SizedBox(width: 60, height: 60),
              ),
            ],
          ),
        ),
      );
    });
  }

  Widget _buildHeader(ScheduleManagementController controller) {
    return Container(
      height: 40,
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
      ),
      child: Row(
        children: [
          const SizedBox(width: 100),
          ...controller.classes.map(
            (className) => Container(
              width: 60,
              height: 40,
              alignment: Alignment.bottomCenter,
              margin: const EdgeInsets.all(2),
              child: Text(
                className,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 10, fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDayRows(ScheduleManagementController controller, int dayIndex, BuildContext context) {
    final startRow = controller.dayConfigs.take(dayIndex).fold(0, (sum, config) => sum + (config.isActive ? config.slots : 0));
    final slotsPerDay = controller.dayConfigs[dayIndex].slots;
    final breaks = controller.dayConfigs[dayIndex].breaks;
    final totalWidth = 100 + (controller.classes.length * 64);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.end,
      mainAxisSize: MainAxisSize.max,
      children: [
        Container(
          width: totalWidth.toDouble(),
          color: Theme.of(context).colorScheme.primary,
          padding: const EdgeInsets.all(4),
          child: Text(
            controller.dayConfigs[dayIndex].day,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w600,
              fontStyle: FontStyle.italic,
              fontSize: 13,
            ),
          ),
        ),
        ...List.generate(slotsPerDay, (slotIndex) {
          final rowIndex = startRow + slotIndex;
          final timeRange = controller.getTimeRangeForSlot(rowIndex);
          return Column(
            children: [
              Row(
                children: [
                  SizedBox(
                    width: 100,
                    height: 60,
                    child: Center(
                      child: Text(
                        'Slot ${slotIndex + 1}\n${timeRange.format(context)}',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 10),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                  ...List.generate(
                    controller.classes.length,
                    (colIndex) => _buildSlot(controller, rowIndex, colIndex, context),
                  ),
                ],
              ),
              ...breaks
                  .where((b) => b.afterSlot == slotIndex)
                  .map(
                    (breakConfig) => Container(
                      width: totalWidth.toDouble(),
                      padding: EdgeInsets.symmetric(horizontal: kSpacing),
                      alignment: Alignment.centerLeft,
                      height: 20,
                      color: breakConfig.color,
                      child: Text(
                        breakConfig.name,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 11, color: Colors.white, fontStyle: FontStyle.italic),
                      ),
                    ),
                  ),
            ],
          );
        }),
      ],
    );
  }

  Widget _buildTeacherPool(ScheduleManagementController controller, BuildContext context) {
    return Container(
      width: 200,
      color: Theme.of(context).canvasColor,
      child: Obx(
        () => Column(
          children: [
            Expanded(
              child: ListView.builder(
                itemCount: controller.availableAssignments.length,
                itemBuilder: (context, index) {
                  final assignment = controller.availableAssignments[index];
                  final teacherName = '${controller.teachers[assignment.teacherId!]?.name} (${controller.teachers[assignment.teacherId!]?.teacherCode})';
                  final subjectName = '${controller.subjects[assignment.subjectId!]?.name} (${controller.subjects[assignment.subjectId!]?.code})';
                  final classroomName = controller.classrooms[assignment.classroomId!]?.name ?? 'Unknown';
                  final weeklyMeetings = assignment.weeklyMeetings ?? 0;
                  final remainingHours = controller.getRemainingHours(assignment.teacherId!, assignment.classroomId!);
                  final isExhausted = remainingHours <= 0;
                  final baseColor = controller.teacherSubjectColors['${assignment.teacherId}:${assignment.subjectId}']!;
                  final tileColor = isExhausted ? Theme.of(context).cardColor : baseColor;
                  final slot = ScheduleSlot(
                    teacherId: assignment.teacherId,
                    subjectId: assignment.subjectId,
                    classroomId: assignment.classroomId,
                  );

                  Widget teacherTile = Container(
                    margin: const EdgeInsets.all(4),
                    padding: const EdgeInsets.all(8),
                    color: tileColor,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '$teacherName - $subjectName',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontSize: 11,
                            color: isExhausted ? Theme.of(context).colorScheme.onSurface.withOpacity(0.5) : null,
                          ),
                        ),
                        Text(
                          '$classroomName ($remainingHours/$weeklyMeetings hrs left)',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontSize: 10,
                            color: isExhausted ? Theme.of(context).colorScheme.onSurface.withOpacity(0.5) : null,
                          ),
                        ),
                      ],
                    ),
                  );

                  if (isExhausted) {
                    return teacherTile;
                  }

                  return Draggable<ScheduleSlot>(
                    data: slot,
                    feedback: Material(
                      elevation: 6.0,
                      child: Container(
                        width: 180,
                        height: 60,
                        color: tileColor,
                        child: Center(
                          child: Text(
                            '$teacherName\n$subjectName\n$classroomName ($remainingHours/$weeklyMeetings)',
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 10, color: Colors.white),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                    ),
                    childWhenDragging: Container(
                      margin: const EdgeInsets.all(4),
                      padding: const EdgeInsets.all(8),
                      color: Theme.of(context).cardColor,
                      child: Text(
                        '$teacherName\n$subjectName\n$classroomName ($remainingHours/$weeklyMeetings)',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 10, color: Colors.white),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    child: teacherTile,
                    onDragCompleted: () {
                      controller.refreshTeacherPool();
                    },
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(8.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    icon: const Icon(EvaIcons.saveOutline),
                    color: Theme.of(context).colorScheme.onSurface,
                    iconSize: 24,
                    onPressed: () async => await controller.saveAllSlotsToFirestore(context),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    icon: const Icon(EvaIcons.refreshOutline),
                    color: Theme.of(context).colorScheme.onSurface,
                    iconSize: 24,
                    onPressed: () => controller.resetSchedule(context),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    icon: const Icon(EvaIcons.flashOutline),
                    color: Theme.of(context).colorScheme.onSurface,
                    iconSize: 24,
                    onPressed: () => controller.autoOrderSchedule(context),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    icon: const Icon(EvaIcons.settingsOutline),
                    color: Theme.of(context).colorScheme.onSurface,
                    iconSize: 24,
                    onPressed: () => AppRoutes.pushGlobalScreen(child: ScheduleSettingsScreen(controller: controller)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
