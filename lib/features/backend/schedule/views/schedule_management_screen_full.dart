// import 'dart:math'; // Required for min()
//
// import 'package:eva_icons_flutter/eva_icons_flutter.dart';
// import 'package:material_ui/material_ui.dart';
// import 'package:get/get.dart';
// import 'package:loading_overlay/loading_overlay.dart';
// import 'package:material_symbols_icons/symbols.dart';
// import 'package:skulhub/config/routes/app_routes.dart';
// import 'package:skulhub/features/backend/schedule/views/schedule_settings_screen.dart';
// import 'package:skulhub/models/teracher/teaching_assignment_model.dart';
// import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
// import 'package:skulhub/shared_components/responsive_builder.dart';
//
// import '../../../../models/schedule/academic_schedule_model.dart';
// import '../controllers/schedule_management_controller.dart';
//
// class ScheduleManagementScreenFull extends StatefulWidget {
//   const ScheduleManagementScreenFull({super.key});
//
//   @override
//   State<ScheduleManagementScreenFull> createState() => _ScheduleManagementScreenFullState();
// }
//
// class _ScheduleManagementScreenFullState extends State<ScheduleManagementScreenFull> with TickerProviderStateMixin {
//   final controller = Get.find<ScheduleManagementController>();
//
//   final TransformationController _transformationController = TransformationController();
//
//   // Design Constants
//   final double _cellSize = 60.0;
//   final double _timeColWidth = 70.0;
//
//   bool _isSidebarOpen = true;
//
//   @override
//   void dispose() {
//     _transformationController.dispose();
//     super.dispose();
//   }
//
//   void _resetZoom() {
//     final animationController = AnimationController(vsync: this, duration: const Duration(milliseconds: 300));
//
//     final animation =
//         Matrix4Tween(
//           begin: _transformationController.value,
//           end: Matrix4.identity(),
//         ).animate(
//           CurvedAnimation(
//             parent: animationController,
//             curve: Curves.easeOut,
//           ),
//         );
//
//     animation.addListener(() {
//       _transformationController.value = animation.value;
//     });
//
//     animationController.forward().whenComplete(() {
//       animationController.dispose();
//     });
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     return ResponsiveBuilder(
//       mobileBuilder: (context, constraints) {
//         return SizedBox(
//           height: MediaQuery.of(context).size.height * 0.7,
//           child: _buildScaffold(context, isMobile: true),
//         );
//       },
//       desktopBuilder: (context, constraints) => _buildScaffold(context, isMobile: false),
//     );
//   }
//
//   Widget _buildScaffold(BuildContext context, {required bool isMobile}) {
//     return Scaffold(
//       appBar: AppBar(),
//       body: Obx(() {
//         if (controller.isLoading.value) return LoadingAnimationWidget();
//
//         return LoadingOverlay(
//           isLoading: controller.isLoadingOperation.value,
//           color: Theme.of(context).cardColor.withOpacity(0.5),
//           progressIndicator: Material(
//             color: Colors.transparent,
//             child: Column(
//               mainAxisAlignment: MainAxisAlignment.center,
//               children: [
//                 LoadingAnimationWidget(),
//                 const SizedBox(height: 20),
//                 Container(
//                   padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
//                   decoration: BoxDecoration(
//                     color: Theme.of(context).cardColor,
//                     borderRadius: BorderRadius.circular(10),
//                     boxShadow: const [
//                       BoxShadow(
//                         color: Colors.black12,
//                         blurRadius: 10,
//                         offset: Offset(0, 5),
//                       ),
//                     ],
//                   ),
//                   child: Text(
//                     controller.operationStatus.value.isNotEmpty ? controller.operationStatus.value : "Processing...",
//                     style: Theme.of(context).textTheme.titleMedium?.copyWith(
//                       fontWeight: FontWeight.bold,
//                       color: Theme.of(context).colorScheme.primary,
//                     ),
//                   ),
//                 ),
//               ],
//             ),
//           ),
//           child: Row(
//             crossAxisAlignment: CrossAxisAlignment.start,
//             children: [
//               Expanded(
//                 child: Container(
//                   color: Theme.of(context).scaffoldBackgroundColor,
//                   child: Stack(
//                     children: [
//                       InteractiveViewer(
//                         transformationController: _transformationController,
//                         constrained: false,
//                         boundaryMargin: const EdgeInsets.all(0),
//                         minScale: 0.1,
//                         maxScale: 3.0,
//                         child: Column(
//                           crossAxisAlignment: CrossAxisAlignment.start,
//                           children: [
//                             _buildHeaderRow(controller),
//                             ...List.generate(
//                               controller.dayConfigs.length,
//                               (dayIndex) => controller.dayConfigs[dayIndex].isActive ? _buildDayRows(controller, dayIndex, context) : const SizedBox.shrink(),
//                             ),
//                           ],
//                         ),
//                       ),
//
//                       Positioned(
//                         bottom: 30,
//                         right: 30,
//                         child: Column(
//                           mainAxisSize: MainAxisSize.min,
//                           children: [
//                             if (!isMobile)
//                               FloatingActionButton.small(
//                                 heroTag: "toggleSidebar",
//                                 tooltip: _isSidebarOpen ? "Hide Teachers" : "Show Teachers",
//                                 backgroundColor: Theme.of(context).colorScheme.primary,
//                                 elevation: 4,
//                                 onPressed: () {
//                                   setState(() {
//                                     _isSidebarOpen = !_isSidebarOpen;
//                                   });
//                                 },
//                                 child: Icon(_isSidebarOpen ? EvaIcons.arrowRightOutline : EvaIcons.peopleOutline, color: Colors.white),
//                               ),
//                           ],
//                         ),
//                       ),
//                     ],
//                   ),
//                 ),
//               ),
//
//               if (!isMobile)
//                 AnimatedContainer(
//                   duration: const Duration(milliseconds: 300),
//                   curve: Curves.easeInOutCubic,
//                   width: _isSidebarOpen ? 260 : 0,
//                   child: _isSidebarOpen
//                       ? Container(
//                           decoration: BoxDecoration(
//                             color: Theme.of(context).cardColor,
//                             boxShadow: [
//                               BoxShadow(
//                                 color: Colors.black.withOpacity(0.08),
//                                 blurRadius: 10,
//                                 offset: const Offset(-2, 0),
//                               ),
//                             ],
//                           ),
//                           child: _buildTeacherPool(controller, context),
//                         )
//                       : const SizedBox.shrink(),
//                 ),
//             ],
//           ),
//         );
//       }),
//     );
//   }
//
//   Widget _buildHeaderRow(ScheduleManagementController controller) {
//     return Row(
//       children: [
//         SizedBox(width: _timeColWidth),
//         ...controller.classes.map(
//           (className) => Container(
//             width: _cellSize,
//             height: 40,
//             alignment: Alignment.center,
//             margin: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
//             decoration: BoxDecoration(
//               color: Theme.of(context).cardColor,
//               borderRadius: BorderRadius.circular(6),
//               boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 2, offset: const Offset(0, 1))],
//             ),
//             child: Text(
//               className,
//               style: Theme.of(context).textTheme.bodySmall?.copyWith(
//                 fontWeight: FontWeight.bold,
//                 color: Theme.of(context).colorScheme.primary,
//                 fontSize: 10,
//               ),
//               textAlign: TextAlign.center,
//               overflow: TextOverflow.ellipsis,
//             ),
//           ),
//         ),
//       ],
//     );
//   }
//
//   Widget _buildDayRows(ScheduleManagementController controller, int dayIndex, BuildContext context) {
//     final startRow = controller.dayConfigs.take(dayIndex).fold(0, (sum, config) => sum + (config.isActive ? config.slots : 0));
//     final slotsPerDay = controller.dayConfigs[dayIndex].slots;
//     final breaks = controller.dayConfigs[dayIndex].breaks;
//     final dayName = controller.dayConfigs[dayIndex].day;
//
//     final totalWidth = _timeColWidth + (controller.classes.length * (_cellSize + 4));
//
//     return Column(
//       crossAxisAlignment: CrossAxisAlignment.start,
//       children: [
//         Container(
//           width: totalWidth,
//           margin: const EdgeInsets.only(top: 16, bottom: 6),
//           padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 12),
//           decoration: BoxDecoration(
//             color: Theme.of(context).colorScheme.primary,
//             borderRadius: BorderRadius.circular(6),
//             boxShadow: [BoxShadow(color: Theme.of(context).colorScheme.primary.withOpacity(0.3), blurRadius: 4, offset: const Offset(0, 2))],
//           ),
//           child: Text(
//             dayName.toUpperCase(),
//             style: Theme.of(context).textTheme.labelSmall?.copyWith(
//               color: Colors.white,
//               fontWeight: FontWeight.bold,
//               letterSpacing: 1.2,
//             ),
//           ),
//         ),
//
//         ...List.generate(slotsPerDay, (slotIndex) {
//           final rowIndex = startRow + slotIndex;
//           final timeRange = controller.getTimeRangeForSlot(rowIndex);
//
//           return Column(
//             children: [
//               Row(
//                 children: [
//                   Container(
//                     width: _timeColWidth,
//                     height: _cellSize,
//                     alignment: Alignment.center,
//                     margin: const EdgeInsets.only(right: 4),
//                     child: Column(
//                       mainAxisAlignment: MainAxisAlignment.center,
//                       children: [
//                         Container(
//                           padding: const EdgeInsets.all(4),
//                           decoration: BoxDecoration(
//                             color: Theme.of(context).colorScheme.primary.withOpacity(0.1),
//                             shape: BoxShape.circle,
//                           ),
//                           child: Text(
//                             '${slotIndex + 1}',
//                             style: TextStyle(
//                               fontSize: 10,
//                               fontWeight: FontWeight.bold,
//                               color: Theme.of(context).colorScheme.primary,
//                             ),
//                           ),
//                         ),
//                         const SizedBox(height: 2),
//                         Text(
//                           timeRange.format(context),
//                           style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 8),
//                           textAlign: TextAlign.center,
//                         ),
//                       ],
//                     ),
//                   ),
//
//                   ...List.generate(
//                     controller.classes.length,
//                     (colIndex) => _buildSlot(controller, rowIndex, colIndex, context, dayName, slotIndex + 1),
//                   ),
//                 ],
//               ),
//
//               ...breaks
//                   .where((b) => b.afterSlot == slotIndex)
//                   .map(
//                     (breakConfig) => Container(
//                       width: totalWidth,
//                       margin: const EdgeInsets.symmetric(vertical: 6),
//                       padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
//                       decoration: BoxDecoration(
//                         color: breakConfig.color.withOpacity(0.9),
//                         borderRadius: BorderRadius.circular(4),
//                       ),
//                       child: Row(
//                         children: [
//                           const Icon(Symbols.coffee, color: Colors.white, size: 14),
//                           const SizedBox(width: 8),
//                           Text(
//                             'BREAK: ${breakConfig.name.toUpperCase()}',
//                             style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 10, color: Colors.white, fontWeight: FontWeight.bold, letterSpacing: 1.1),
//                           ),
//                         ],
//                       ),
//                     ),
//                   ),
//             ],
//           );
//         }),
//       ],
//     );
//   }
//
//   Widget _buildSlot(ScheduleManagementController controller, int rowIndex, int colIndex, BuildContext context, String dayFull, int slotNum) {
//     final index = rowIndex * controller.classes.length + colIndex;
//     final slot = controller.schedule[rowIndex][colIndex];
//
//     final shortDay = dayFull.length >= 3 ? dayFull.substring(0, 3).toUpperCase() : dayFull.toUpperCase();
//     final className = controller.classes[colIndex];
//
//     return Obx(() {
//       final isEmpty = slot.value.isEmpty;
//       final teacherName = isEmpty ? '' : controller.teachers[slot.value.teacherId]?.teacherCode ?? 'TC';
//       final subjectName = isEmpty ? '' : controller.subjects[slot.value.subjectId]?.code ?? 'SC';
//
//       final color = isEmpty ? Theme.of(context).cardColor : controller.teacherSubjectColors['${slot.value.teacherId}:${slot.value.subjectId}'] ?? Colors.teal[100]!;
//
//       Widget content = Container(
//         width: _cellSize,
//         height: _cellSize,
//         margin: const EdgeInsets.all(2),
//         decoration: BoxDecoration(
//           color: color,
//           borderRadius: BorderRadius.circular(8),
//           boxShadow: [
//             BoxShadow(
//               color: Colors.black.withOpacity(isEmpty ? 0.02 : 0.08),
//               blurRadius: isEmpty ? 1 : 4,
//               offset: Offset(0, isEmpty ? 0.5 : 2),
//             ),
//           ],
//           border: isEmpty ? Border.all(color: Theme.of(context).dividerColor.withOpacity(0.3)) : null,
//         ),
//         child: ClipRRect(
//           borderRadius: BorderRadius.circular(8),
//           child: Material(
//             color: Colors.transparent,
//             child: InkWell(
//               onLongPress: () => controller.deleteSlot(rowIndex, colIndex),
//               child: Center(
//                 child: isEmpty
//                     ? Column(
//                         mainAxisAlignment: MainAxisAlignment.center,
//                         children: [
//                           Text(
//                             '$shortDay-$slotNum',
//                             style: Theme.of(context).textTheme.bodySmall?.copyWith(
//                               fontSize: 9,
//                               fontWeight: FontWeight.bold,
//                               color: Theme.of(context).disabledColor.withOpacity(0.3),
//                             ),
//                           ),
//                           const SizedBox(height: 2),
//                           Padding(
//                             padding: const EdgeInsets.symmetric(horizontal: 2.0),
//                             child: Text(
//                               className,
//                               maxLines: 1,
//                               overflow: TextOverflow.ellipsis,
//                               style: Theme.of(context).textTheme.bodySmall?.copyWith(
//                                 fontSize: 7,
//                                 color: Theme.of(context).disabledColor.withOpacity(0.3),
//                               ),
//                               textAlign: TextAlign.center,
//                             ),
//                           ),
//                         ],
//                       )
//                     : Column(
//                         mainAxisAlignment: MainAxisAlignment.center,
//                         children: [
//                           Text(
//                             teacherName,
//                             style: const TextStyle(
//                               fontSize: 10,
//                               fontWeight: FontWeight.w800,
//                               color: Colors.black87,
//                             ),
//                             textAlign: TextAlign.center,
//                             maxLines: 1,
//                             overflow: TextOverflow.ellipsis,
//                           ),
//                           const SizedBox(height: 1),
//                           Container(
//                             padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 0.5),
//                             decoration: BoxDecoration(color: Colors.white.withOpacity(0.4), borderRadius: BorderRadius.circular(3)),
//                             child: Text(
//                               subjectName,
//                               style: const TextStyle(
//                                 fontSize: 8,
//                                 fontWeight: FontWeight.w600,
//                                 color: Colors.black87,
//                               ),
//                               textAlign: TextAlign.center,
//                               maxLines: 1,
//                               overflow: TextOverflow.ellipsis,
//                             ),
//                           ),
//                         ],
//                       ),
//               ),
//             ),
//           ),
//         ),
//       );
//
//       return Draggable<int>(
//         data: index,
//         feedback: Transform.scale(
//           scale: 1.1,
//           child: Material(
//             elevation: 8.0,
//             borderRadius: BorderRadius.circular(8),
//             color: Colors.transparent,
//             child: SizedBox(width: _cellSize, height: _cellSize, child: content),
//           ),
//         ),
//         childWhenDragging: Opacity(opacity: 0.3, child: content),
//         child: DragTarget<int>(
//           onWillAccept: (data) => data != null && data != index,
//           onAccept: (data) => controller.handleReorder(context, data, index),
//           builder: (context, candidateData, rejectedData) {
//             return DragTarget<ScheduleSlot>(
//               onWillAccept: (data) => data != null,
//               onAccept: (data) => _handleDrop(controller, data, rowIndex, colIndex),
//               builder: (context, candidateData, rejectedData) {
//                 if (candidateData.isNotEmpty) {
//                   return Container(
//                     width: _cellSize,
//                     height: _cellSize,
//                     margin: const EdgeInsets.all(2),
//                     decoration: BoxDecoration(
//                       border: Border.all(color: Theme.of(context).primaryColor, width: 2),
//                       borderRadius: BorderRadius.circular(8),
//                       color: Theme.of(context).primaryColor.withOpacity(0.1),
//                     ),
//                     child: const Center(child: Icon(EvaIcons.downloadOutline, size: 20)),
//                   );
//                 }
//                 return content;
//               },
//             );
//           },
//         ),
//       );
//     });
//   }
//
//   void _handleDrop(ScheduleManagementController controller, ScheduleSlot data, int rowIndex, int colIndex) {
//     String targetClassroomId = controller.classrooms.entries.firstWhere((entry) => entry.value.name == controller.classes[colIndex]).key;
//
//     TeachingAssignmentModel? assignment = controller.availableAssignments.firstWhereOrNull(
//       (a) => a.teacherId == data.teacherId && a.classroomId == data.classroomId,
//     );
//
//     if (assignment == null) return;
//
//     if (assignment.classroomId != targetClassroomId) {
//       ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text(AppHelper.translate("classroom_mismatch")), backgroundColor: Colors.red));
//       return;
//     }
//
//     if (controller.hasTeacherConflict(data.teacherId!, rowIndex, colIndex)) {
//       ScaffoldMessenger.of(context).showSnackBar(
//         SnackBar(
//           content: Text(
//             'Conflict: ${controller.teachers[data.teacherId]?.name ?? "Teacher"} is already teaching in this time slot!',
//           ),
//           backgroundColor: Colors.red,
//           duration: const Duration(seconds: 2),
//         ),
//       );
//       return;
//     }
//
//     String key = '${assignment.teacherId}:${assignment.classroomId}';
//     int currentCount = controller.teacherAssignmentCounts[key] ?? 0;
//     int maxMeetings = assignment.weeklyMeetings ?? 0;
//
//     if (currentCount >= maxMeetings) {
//       ScaffoldMessenger.of(context).showSnackBar(
//         SnackBar(
//           content: Text('${controller.teachers[assignment.teacherId]?.name ?? "Teacher"} has reached the limit ($maxMeetings hrs)'),
//           backgroundColor: Colors.orange,
//           duration: const Duration(seconds: 2),
//         ),
//       );
//       return;
//     }
//
//     controller.schedule[rowIndex][colIndex].value = ScheduleSlot(
//       teacherId: data.teacherId,
//       subjectId: data.subjectId,
//       classroomId: targetClassroomId,
//     );
//
//     controller.teacherAssignmentCounts.clear();
//
//     int currentRow = 0;
//     for (int dayIndex = 0; dayIndex < controller.dayConfigs.length; dayIndex++) {
//       if (!controller.dayConfigs[dayIndex].isActive) continue;
//       final slotsPerDay = controller.dayConfigs[dayIndex].slots;
//
//       for (int slotNum = 1; slotNum <= slotsPerDay; slotNum++) {
//         final r = currentRow + slotNum - 1;
//         for (int c = 0; c < controller.classes.length; c++) {
//           final slot = controller.schedule[r][c].value;
//           if (!slot.isEmpty) {
//             String k = '${slot.teacherId}:${slot.classroomId}';
//             controller.teacherAssignmentCounts[k] = (controller.teacherAssignmentCounts[k] ?? 0) + 1;
//           }
//         }
//       }
//       currentRow += slotsPerDay;
//     }
//
//     controller.refreshTeacherPool();
//   }
//
//   Widget _buildTeacherPool(ScheduleManagementController controller, BuildContext context) {
//     return Column(
//       children: [
//         // Sidebar Header - Info, Total, Remaining, Occupied
//         Container(
//           padding: const EdgeInsets.all(16),
//           decoration: BoxDecoration(
//             color: Theme.of(context).colorScheme.surface,
//             border: Border(bottom: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.5))),
//           ),
//           child: Column(
//             crossAxisAlignment: CrossAxisAlignment.start,
//             children: [
//               Row(
//                 children: [
//                   Text(
//                     "Info & Stats",
//                     style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
//                   ),
//                   const Spacer(),
//                   IconButton(
//                     icon: const Icon(EvaIcons.close),
//                     padding: EdgeInsets.zero,
//                     constraints: const BoxConstraints(),
//                     iconSize: 20,
//                     onPressed: () => setState(() => _isSidebarOpen = false),
//                   ),
//                 ],
//               ),
//               const SizedBox(height: 12),
//               // Calculation Logic for Header
//               Obx(() {
//                 int total = controller.getTotalRows() * controller.classes.length;
//                 int occupied = 0;
//                 for (var row in controller.schedule) {
//                   for (var slot in row) {
//                     if (!slot.value.isEmpty) occupied++;
//                   }
//                 }
//                 int remaining = total - occupied;
//
//                 return Row(
//                   mainAxisAlignment: MainAxisAlignment.spaceBetween,
//                   children: [
//                     _buildStatItem("Total", "$total", Colors.blue),
//                     _buildStatItem("Occupied", "$occupied", Colors.orange),
//                     _buildStatItem("Remaining", "$remaining", Colors.green),
//                   ],
//                 );
//               }),
//             ],
//           ),
//         ),
//
//         // List Content
//         Expanded(
//           child: Obx(
//             () {
//               final Map<String, List<TeachingAssignmentModel>> groupedAssignments = {};
//               for (var assignment in controller.availableAssignments) {
//                 if (assignment.teacherId != null) {
//                   groupedAssignments.putIfAbsent(assignment.teacherId!, () => []).add(assignment);
//                 }
//               }
//
//               final sortedTeacherIds = groupedAssignments.keys.toList();
//
//               sortedTeacherIds.sort((a, b) {
//                 final teacherA = controller.teachers[a];
//                 final teacherB = controller.teachers[b];
//                 final codeA = teacherA?.teacherCode ?? '';
//                 final codeB = teacherB?.teacherCode ?? '';
//                 final int? numA = int.tryParse(codeA);
//                 final int? numB = int.tryParse(codeB);
//
//                 if (numA != null && numB != null) {
//                   return numA.compareTo(numB);
//                 } else {
//                   int res = codeA.toLowerCase().compareTo(codeB.toLowerCase());
//                   if (res == 0) {
//                     return (teacherA?.name ?? '').toLowerCase().compareTo((teacherB?.name ?? '').toLowerCase());
//                   }
//                   return res;
//                 }
//               });
//
//               return ListView.builder(
//                 padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
//                 itemCount: sortedTeacherIds.length,
//                 itemBuilder: (context, index) {
//                   final teacherId = sortedTeacherIds[index];
//                   final assignments = groupedAssignments[teacherId]!;
//                   final teacher = controller.teachers[teacherId];
//                   final teacherName = teacher?.name ?? 'Unknown';
//                   final teacherCode = teacher?.teacherCode ?? 'N/A';
//
//                   // Calculate Overall Teacher Progress
//                   int teacherTotal = 0;
//                   int teacherRemaining = 0;
//                   for (var a in assignments) {
//                     teacherTotal += a.weeklyMeetings ?? 0;
//                     teacherRemaining += controller.getRemainingHours(teacherId, a.classroomId!);
//                   }
//                   final bool isFullyAssigned = teacherRemaining <= 0;
//
//                   return Padding(
//                     padding: const EdgeInsets.only(bottom: 8.0),
//                     child: Card(
//                       elevation: 0,
//                       color: isFullyAssigned ? Theme.of(context).disabledColor.withOpacity(0.05) : Theme.of(context).cardColor,
//                       shape: RoundedRectangleBorder(
//                         borderRadius: BorderRadius.circular(12),
//                         side: BorderSide(color: isFullyAssigned ? Theme.of(context).dividerColor.withOpacity(0.2) : Theme.of(context).dividerColor.withOpacity(0.5)),
//                       ),
//                       clipBehavior: Clip.antiAlias,
//                       child: Theme(
//                         data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
//                         child: ExpansionTile(
//                           initiallyExpanded: false,
//                           tilePadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
//                           childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
//                           leading: CircleAvatar(
//                             radius: 16,
//                             backgroundColor: isFullyAssigned ? Colors.grey.shade300 : Theme.of(context).colorScheme.primary.withOpacity(0.1),
//                             child: Text(
//                               teacherCode.isNotEmpty ? teacherCode.substring(0, min(2, teacherCode.length)) : 'T',
//                               style: TextStyle(fontSize: 10, color: isFullyAssigned ? Colors.grey : Theme.of(context).colorScheme.primary, fontWeight: FontWeight.bold),
//                             ),
//                           ),
//                           title: Text(
//                             teacherName,
//                             maxLines: 1,
//                             overflow: TextOverflow.ellipsis,
//                             style: Theme.of(context).textTheme.labelMedium?.copyWith(
//                               fontWeight: FontWeight.bold,
//                               color: isFullyAssigned ? Colors.grey : Theme.of(context).colorScheme.onSurface,
//                               decoration: isFullyAssigned ? TextDecoration.lineThrough : null,
//                             ),
//                           ),
//                           subtitle: Padding(
//                             padding: const EdgeInsets.only(top: 4),
//                             child: Text(
//                               'Assigned: ${teacherTotal - teacherRemaining} / $teacherTotal hrs',
//                               style: TextStyle(
//                                 fontSize: 11,
//                                 fontWeight: FontWeight.w600,
//                                 color: isFullyAssigned ? Colors.grey : Colors.green.shade700,
//                               ),
//                             ),
//                           ),
//                           children: assignments.map((assignment) {
//                             return _buildSingleAssignmentTile(controller, context, assignment);
//                           }).toList(),
//                         ),
//                       ),
//                     ),
//                   );
//                 },
//               );
//             },
//           ),
//         ),
//
//         // Action Buttons
//         Container(
//           padding: const EdgeInsets.all(16.0),
//           decoration: BoxDecoration(
//             border: Border(top: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.5))),
//             color: Theme.of(context).scaffoldBackgroundColor,
//           ),
//           child: Row(
//             mainAxisAlignment: MainAxisAlignment.spaceEvenly,
//             children: [
//               _buildActionButton(context, EvaIcons.saveOutline, () async => await controller.saveAllSlotsToFirestore(context), "Save"),
//               _buildActionButton(context, EvaIcons.refreshOutline, () => controller.resetSchedule(context), "Reset"),
//               _buildActionButton(context, EvaIcons.flashOutline, () => controller.autoOrderSchedule(context), "Auto"),
//               _buildActionButton(context, EvaIcons.settingsOutline, () => AppRoutes.pushGlobalScreen(child: ScheduleSettingsScreen(controller: controller)), "Settings"),
//             ],
//           ),
//         ),
//       ],
//     );
//   }
//
//   Widget _buildStatItem(String label, String value, Color color) {
//     return Column(
//       children: [
//         Text(
//           value,
//           style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: color),
//         ),
//         Text(
//           label,
//           style: const TextStyle(fontSize: 9, color: Colors.grey, fontWeight: FontWeight.w500),
//         ),
//       ],
//     );
//   }
//
//   Widget _buildActionButton(BuildContext context, IconData icon, VoidCallback onTap, String tooltip) {
//     return Tooltip(
//       message: tooltip,
//       child: InkWell(
//         onTap: onTap,
//         borderRadius: BorderRadius.circular(12),
//         child: Container(
//           padding: const EdgeInsets.all(10),
//           decoration: BoxDecoration(
//             color: Theme.of(context).cardColor,
//             borderRadius: BorderRadius.circular(12),
//             boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 4, offset: const Offset(0, 2))],
//             border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.5)),
//           ),
//           child: Icon(icon, size: 20, color: Theme.of(context).colorScheme.onSurface),
//         ),
//       ),
//     );
//   }
//
//   Widget _buildSingleAssignmentTile(
//     ScheduleManagementController controller,
//     BuildContext context,
//     TeachingAssignmentModel assignment,
//   ) {
//     final teacherCode = controller.teachers[assignment.teacherId!]?.teacherCode ?? 'TC';
//     final subjectCode = controller.subjects[assignment.subjectId!]?.code ?? 'SC';
//     final subjectName = '${controller.subjects[assignment.subjectId!]?.name} (${controller.subjects[assignment.subjectId!]?.code})';
//     final classroomName = controller.classrooms[assignment.classroomId!]?.name ?? 'Unknown';
//
//     final remainingHours = controller.getRemainingHours(assignment.teacherId!, assignment.classroomId!);
//     final totalHours = assignment.weeklyMeetings ?? 0;
//     final isExhausted = remainingHours <= 0;
//
//     final baseColor = controller.teacherSubjectColors['${assignment.teacherId}:${assignment.subjectId}']!;
//     final tileColor = isExhausted ? Theme.of(context).disabledColor.withOpacity(0.05) : baseColor;
//     final textColor = isExhausted ? Theme.of(context).disabledColor : Colors.black87;
//
//     final slot = ScheduleSlot(
//       teacherId: assignment.teacherId,
//       subjectId: assignment.subjectId,
//       classroomId: assignment.classroomId,
//     );
//
//     Widget tileContent = Container(
//       width: double.infinity,
//       margin: const EdgeInsets.only(top: 6),
//       padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
//       decoration: BoxDecoration(
//         color: tileColor,
//         borderRadius: BorderRadius.circular(8),
//         border: isExhausted ? Border.all(color: Theme.of(context).dividerColor.withOpacity(0.5)) : null,
//         boxShadow: isExhausted
//             ? null
//             : [
//                 BoxShadow(
//                   color: Colors.black.withOpacity(0.05),
//                   blurRadius: 2,
//                   offset: const Offset(0, 1),
//                 ),
//               ],
//       ),
//       child: Row(
//         children: [
//           Expanded(
//             child: Column(
//               crossAxisAlignment: CrossAxisAlignment.start,
//               children: [
//                 Text(
//                   subjectName,
//                   style: Theme.of(context).textTheme.bodySmall?.copyWith(
//                     fontSize: 12,
//                     fontWeight: FontWeight.w700,
//                     color: textColor,
//                     decoration: isExhausted ? TextDecoration.lineThrough : null,
//                   ),
//                 ),
//                 const SizedBox(height: 4),
//                 Row(
//                   children: [
//                     Icon(EvaIcons.homeOutline, size: 12, color: textColor.withOpacity(0.6)),
//                     const SizedBox(width: 4),
//                     Text(
//                       classroomName,
//                       style: Theme.of(context).textTheme.bodySmall?.copyWith(
//                         fontSize: 11,
//                         color: textColor.withOpacity(0.8),
//                       ),
//                     ),
//                     const Spacer(),
//                     Container(
//                       padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
//                       decoration: BoxDecoration(
//                         color: isExhausted ? Colors.transparent : Colors.white.withOpacity(0.4),
//                         borderRadius: BorderRadius.circular(10),
//                       ),
//                       child: Text(
//                         '${totalHours - remainingHours} / $totalHours hrs',
//                         style: Theme.of(context).textTheme.bodySmall?.copyWith(
//                           fontSize: 10,
//                           fontWeight: FontWeight.bold,
//                           color: isExhausted ? textColor : Theme.of(context).colorScheme.primary,
//                         ),
//                       ),
//                     ),
//                   ],
//                 ),
//               ],
//             ),
//           ),
//         ],
//       ),
//     );
//
//     if (isExhausted) return Opacity(opacity: 0.7, child: tileContent);
//
//     return Draggable<ScheduleSlot>(
//       data: slot,
//       feedback: Material(
//         elevation: 8.0,
//         borderRadius: BorderRadius.circular(8),
//         color: Colors.transparent,
//         child: Container(
//           width: _cellSize,
//           height: _cellSize,
//           decoration: BoxDecoration(
//             color: tileColor,
//             borderRadius: BorderRadius.circular(8),
//             boxShadow: [
//               BoxShadow(
//                 color: Colors.black.withOpacity(0.2),
//                 blurRadius: 4,
//                 offset: const Offset(0, 2),
//               ),
//             ],
//           ),
//           child: Center(
//             child: Column(
//               mainAxisAlignment: MainAxisAlignment.center,
//               children: [
//                 Text(
//                   teacherCode,
//                   style: const TextStyle(
//                     fontSize: 10,
//                     fontWeight: FontWeight.w800,
//                     color: Colors.black87,
//                   ),
//                   textAlign: TextAlign.center,
//                   maxLines: 1,
//                   overflow: TextOverflow.ellipsis,
//                 ),
//                 const SizedBox(height: 1),
//                 Container(
//                   padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 0.5),
//                   decoration: BoxDecoration(
//                     color: Colors.white.withOpacity(0.4),
//                     borderRadius: BorderRadius.circular(3),
//                   ),
//                   child: Text(
//                     subjectCode,
//                     style: const TextStyle(
//                       fontSize: 8,
//                       fontWeight: FontWeight.w600,
//                       color: Colors.black87,
//                     ),
//                     textAlign: TextAlign.center,
//                     maxLines: 1,
//                     overflow: TextOverflow.ellipsis,
//                   ),
//                 ),
//               ],
//             ),
//           ),
//         ),
//       ),
//       childWhenDragging: Opacity(opacity: 0.5, child: tileContent),
//       child: tileContent,
//       onDragCompleted: () => controller.refreshTeacherPool(),
//     );
//   }
// }
