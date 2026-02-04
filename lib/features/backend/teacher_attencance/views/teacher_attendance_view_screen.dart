import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';

import '../controllers/teacher_attendance_view_controller.dart';

class TeacherAttendanceViewScreen extends StatefulWidget {
  const TeacherAttendanceViewScreen({super.key});

  @override
  State<TeacherAttendanceViewScreen> createState() => _TeacherAttendanceViewScreenState();
}

class _TeacherAttendanceViewScreenState extends State<TeacherAttendanceViewScreen> {
  // Using lazyPut or finding the existing controller is often safer,
  // but keeping your pattern:
  final TeacherAttendanceViewController controller = Get.put(TeacherAttendanceViewController(context: Get.context!));

  @override
  void dispose() {
    Get.delete<TeacherAttendanceViewController>();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: Obx(() {
        if (controller.isLoading.value) {
          return const LoadingAnimationWidget();
        }

        if (controller.groupedAttendance.isEmpty) {
          return Center(
            child: Text(
              'No attendance records found.',
              style: TextStyle(
                fontSize: 16,
                color: Theme.of(context).hintColor,
              ),
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.symmetric(vertical: 16.0, horizontal: 8.0),
          itemCount: controller.groupedAttendance.length,
          itemBuilder: (context, dateIndex) {
            final dateEntry = controller.groupedAttendance[dateIndex];
            final date = dateEntry.keys.first;
            final records = dateEntry[date]!;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Date Header
                Padding(
                  padding: const EdgeInsets.only(left: 16.0, right: 16.0, top: 16.0, bottom: 8.0),
                  child: Text(
                    date,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                ),
                // Custom Timeline Rows
                ...records.asMap().entries.map((entry) {
                  final recordIndex = entry.key;
                  final record = entry.value;
                  final isFirst = recordIndex == 0;
                  final isLast = recordIndex == records.length - 1;

                  return _CustomTimelineRow(
                    isFirst: isFirst,
                    isLast: isLast,
                    status: record.status,
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 100),
                      margin: const EdgeInsets.only(bottom: 16.0),
                      padding: const EdgeInsets.all(16.0),
                      decoration: BoxDecoration(
                        color: Theme.of(context).cardColor,
                        borderRadius: BorderRadius.circular(12.0),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.05),
                            spreadRadius: 1,
                            blurRadius: 5,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  record.subjectName,
                                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
                                decoration: BoxDecoration(
                                  color: record.status == 'present' ? Colors.green : Colors.red,
                                  borderRadius: BorderRadius.circular(12.0),
                                ),
                                child: Text(
                                  record.status.toUpperCase(),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8.0),
                          Text(
                            'Classroom: ${record.classroomName}',
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: Theme.of(context).hintColor,
                            ),
                          ),
                          if (record.note != null && record.note!.isNotEmpty) ...[
                            const SizedBox(height: 8.0),
                            Text(
                              'Admin Note: ${record.note}',
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                fontStyle: FontStyle.italic,
                                color: Theme.of(context).textTheme.bodySmall?.color?.withOpacity(0.7),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                }),
              ],
            );
          },
        );
      }),
    );
  }
}

class _CustomTimelineRow extends StatelessWidget {
  final bool isFirst;
  final bool isLast;
  final String status;
  final Widget child;

  const _CustomTimelineRow({
    required this.isFirst,
    required this.isLast,
    required this.status,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final lineColor = Theme.of(context).dividerColor;
    final statusColor = status == 'present' ? Colors.green : Colors.red;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Timeline Indicator Column
          SizedBox(
            width: 50,
            child: Column(
              children: [
                // Top Line
                Expanded(
                  flex: 1,
                  child: isFirst
                      ? const SizedBox()
                      : Container(
                          width: 2,
                          color: lineColor,
                        ),
                ),
                // Dot
                Container(
                  margin: const EdgeInsets.symmetric(vertical: 4),
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(
                    color: statusColor,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Theme.of(context).scaffoldBackgroundColor,
                      width: 2,
                    ),
                  ),
                  child: Center(
                    child: Icon(
                      status == 'present' ? Icons.check : Icons.close,
                      size: 8,
                      color: Colors.white,
                    ),
                  ),
                ),
                // Bottom Line
                Expanded(
                  flex: 5,
                  child: isLast
                      ? const SizedBox()
                      : Container(
                          width: 2,
                          color: lineColor,
                        ),
                ),
              ],
            ),
          ),
          // Content
          Expanded(child: child),
        ],
      ),
    );
  }
}
