// class_statistic_component.dart
import 'dart:ui';
import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

class ClassStatisticController extends GetxController {
  final String classroomId;
  ClassStatisticController({required this.classroomId});

  final dbRefs = Get.find<FirestoreReferences>();
  InstitutionSettingController setting = Get.find();

  final isLoading = true.obs;

  // Data State
  final teacherCount = 0.obs;
  final studentCount = 0.obs;
  final subjectCount = 0.obs;
  final studyProgramCount = 0.obs;
  final activeQuizCount = 0.obs;
  final activeTaskCount = 0.obs;

  @override
  void onInit() {
    super.onInit();
    fetchStatistics();
  }

  Future<void> fetchStatistics() async {
    try {
      isLoading.value = true;
      final runningYear = setting.schoolSetting.value?.runningYear ?? fiEqualSafety;

      // 1. Fetch Teachers & Subjects (Distinct)
      final taSnap = await dbRefs.teachingAssignmentRef.where('running_year', isEqualTo: runningYear).where('classroom_id', isEqualTo: classroomId).get();

      Set<String> uniqueTeachers = {};
      Set<String> uniqueSubjects = {};
      for (var doc in taSnap.docs) {
        final data = doc.data() as Map<String, dynamic>;
        if (data['teacher_id'] != null) uniqueTeachers.add(data['teacher_id']);
        if (data['subject_id'] != null) uniqueSubjects.add(data['subject_id']);
      }
      teacherCount.value = uniqueTeachers.length;
      subjectCount.value = uniqueSubjects.length;

      // 2. Fetch Active Students
      final studentSnap = await dbRefs.studentAdmissionRef.where('running_year', isEqualTo: runningYear).where('admission_status', isEqualTo: 'active').where('classroom_id', isEqualTo: classroomId).get();
      studentCount.value = studentSnap.docs.length;

      // 3. Fetch Study Programs
      final spSnap = await dbRefs.studyProgramRef.where('assignedClassIds', arrayContains: classroomId).get();
      studyProgramCount.value = spSnap.docs.length;

      // 4. Fetch Active Activities (Tasks & Quizzes)
      final activitySnap = await dbRefs.activityRef.where('assignedClassIds', arrayContains: classroomId).where('type', whereIn: ['quiz', 'task']).get();

      int tempQuiz = 0;
      int tempTask = 0;
      final today = DateTime.now();

      for (var doc in activitySnap.docs) {
        final data = doc.data() as Map<String, dynamic>;
        final schedules = data['classSchedules'] as Map<String, dynamic>?;

        if (schedules != null && schedules[classroomId] != null) {
          final classSchedule = schedules[classroomId];
          if (classSchedule['endTime'] is Timestamp) {
            DateTime endTime = (classSchedule['endTime'] as Timestamp).toDate();
            // Menghitung aktivitas yang masih aktif atau baru lewat 1 hari
            if (endTime.isAfter(today.subtract(const Duration(days: 1)))) {
              if (data['type'] == 'quiz') {
                tempQuiz++;
              } else {
                tempTask++;
              }
            }
          }
        }
      }
      activeQuizCount.value = tempQuiz;
      activeTaskCount.value = tempTask;
    } catch (e) {
      debugPrint("Error fetching class stats: $e");
    } finally {
      isLoading.value = false;
    }
  }
}

class ClassStatisticComponent extends StatefulWidget {
  final String classroomId;
  const ClassStatisticComponent({super.key, required this.classroomId});

  @override
  State<ClassStatisticComponent> createState() => _ClassStatisticComponentState();
}

class _ClassStatisticComponentState extends State<ClassStatisticComponent> {
  late ClassStatisticController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.put(ClassStatisticController(classroomId: widget.classroomId), tag: 'stat_${widget.classroomId}');
  }

  @override
  void dispose() {
    Get.delete<ClassStatisticController>(tag: 'stat_${widget.classroomId}');
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      if (controller.isLoading.value) {
        return Container(
          height: 120,
          margin: const EdgeInsets.only(bottom: kSpacing * 1.5),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(16),
          ),
          child: const Center(child: LoadingAnimationWidget()),
        );
      }

      return ResponsiveBuilder(
        mobileBuilder: (context, constraints) => _buildMobileLayout(context),
        tabletBuilder: (context, constraints) => _buildDesktopLayout(context),
        desktopBuilder: (context, constraints) => _buildDesktopLayout(context),
      );
    });
  }

  // ===========================================================================
  // MOBILE LAYOUT (Clean, Stacked & Proportionate)
  // ===========================================================================
  Widget _buildMobileLayout(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      margin: const EdgeInsets.only(bottom: kSpacing * 1.5),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.dividerColor.withOpacity(0.05)),
        boxShadow: [
          BoxShadow(
            color: theme.shadowColor.withOpacity(0.02),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          // Baris Atas: Donut Chart & Keterangan
          Row(
            children: [
              SizedBox(
                height: 60,
                width: 60,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CustomPaint(
                      size: const Size(60, 60),
                      painter: _FuturisticDonutChartPainter(
                        quizCount: controller.activeQuizCount.value,
                        taskCount: controller.activeTaskCount.value,
                      ),
                    ),
                    Text(
                      "${controller.activeQuizCount.value + controller.activeTaskCount.value}",
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppHelper.translate("class_activity"),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: theme.colorScheme.onSurface.withOpacity(0.9),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        _buildLegendItem("Quiz", const Color(0xFF8B5CF6)),
                        const SizedBox(width: 12),
                        _buildLegendItem("Task", const Color(0xFF06B6D4)),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),

          Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Divider(height: 1, color: theme.dividerColor.withOpacity(0.05)),
          ),

          // Baris Bawah: 4 Statistik Minimalis
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildMinimalStatCard(Remix.team_line, "Students", controller.studentCount.value.toString(), const Color(0xFF10B981)),
              _buildMinimalStatCard(Remix.user_star_line, "Teachers", controller.teacherCount.value.toString(), const Color(0xFFF59E0B)),
              _buildMinimalStatCard(Remix.book_open_line, "Subjects", controller.subjectCount.value.toString(), const Color(0xFF3B82F6)),
              _buildMinimalStatCard(Remix.file_list_3_line, "Programs", controller.studyProgramCount.value.toString(), const Color(0xFFF43F5E)),
            ],
          ),
        ],
      ),
    );
  }

  // Layout sangat compact untuk memuat 4 item dalam 1 baris
  Widget _buildMinimalStatCard(IconData icon, String title, String value, Color color) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: color.withOpacity(0.08),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 16, color: color),
        ),
        const SizedBox(height: 6),
        Text(
          value,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.bold,
            color: theme.colorScheme.onSurface,
          ),
        ),
        Text(
          title,
          style: TextStyle(
            fontSize: 10,
            color: theme.colorScheme.onSurface.withOpacity(0.5),
          ),
        ),
      ],
    );
  }

  // ===========================================================================
  // DESKTOP/TABLET LAYOUT (Lebar & Terbagi 2)
  // ===========================================================================
  Widget _buildDesktopLayout(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      margin: const EdgeInsets.only(bottom: kSpacing * 1.5),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: theme.shadowColor.withOpacity(0.02),
            blurRadius: 15,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: isDark ? Colors.white.withOpacity(0.02) : theme.cardColor,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: theme.dividerColor.withOpacity(0.05),
                width: 1,
              ),
            ),
            child: Row(
              children: [
                // --- KIRI: Futuristic Chart ---
                Expanded(
                  flex: 4,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(
                        height: 80,
                        width: 80,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            CustomPaint(
                              size: const Size(80, 80),
                              painter: _FuturisticDonutChartPainter(
                                quizCount: controller.activeQuizCount.value,
                                taskCount: controller.activeTaskCount.value,
                              ),
                            ),
                            Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  "${controller.activeQuizCount.value + controller.activeTaskCount.value}",
                                  style: TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                    color: theme.colorScheme.onSurface,
                                    height: 1.1,
                                  ),
                                ),
                                Text(
                                  "Active",
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w500,
                                    color: theme.colorScheme.onSurface.withOpacity(0.5),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _buildLegendItem("Quiz", const Color(0xFF8B5CF6)),
                          const SizedBox(width: 8),
                          _buildLegendItem("Task", const Color(0xFF06B6D4)),
                        ],
                      ),
                    ],
                  ),
                ),

                Container(
                  width: 1,
                  height: 100,
                  margin: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        theme.dividerColor.withOpacity(0.0),
                        theme.dividerColor.withOpacity(0.1),
                        theme.dividerColor.withOpacity(0.0),
                      ],
                    ),
                  ),
                ),

                // --- KANAN: Statistic Grid ---
                Expanded(
                  flex: 6,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Row(
                        children: [
                          Expanded(child: _buildMiniStatCard(Remix.team_line, "Students", controller.studentCount.value.toString(), const Color(0xFF10B981))),
                          const SizedBox(width: 12),
                          Expanded(child: _buildMiniStatCard(Remix.user_star_line, "Teachers", controller.teacherCount.value.toString(), const Color(0xFFF59E0B))),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(child: _buildMiniStatCard(Remix.book_open_line, "Subjects", controller.subjectCount.value.toString(), const Color(0xFF3B82F6))),
                          const SizedBox(width: 12),
                          Expanded(child: _buildMiniStatCard(Remix.file_list_3_line, "Programs", controller.studyProgramCount.value.toString(), const Color(0xFFF43F5E))),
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

  Widget _buildLegendItem(String label, Color color) {
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            boxShadow: [BoxShadow(color: color.withOpacity(0.4), blurRadius: 4, offset: const Offset(0, 0))],
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w500,
            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
          ),
        ),
      ],
    );
  }

  Widget _buildMiniStatCard(IconData icon, String title, String value, Color color) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: isDark ? color.withOpacity(0.05) : color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: color),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w500,
                    color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}

class _FuturisticDonutChartPainter extends CustomPainter {
  final int quizCount;
  final int taskCount;

  _FuturisticDonutChartPainter({required this.quizCount, required this.taskCount});

  @override
  void paint(Canvas canvas, Size size) {
    // Menyesuaikan ketebalan garis secara dinamis berdasarkan ukuran widget
    final double strokeWidth = size.width * 0.12;
    final double radius = (size.width - strokeWidth) / 2;
    final Offset center = Offset(size.width / 2, size.height / 2);

    final Paint bgPaint = Paint()
      ..color = Colors.grey.withOpacity(0.1)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    // Gambar background ring
    canvas.drawCircle(center, radius, bgPaint);

    int total = quizCount + taskCount;
    if (total == 0) return;

    double startAngle = -math.pi / 2;

    void drawSegment(int count, Color color) {
      if (count == 0) return;
      double sweepAngle = (count / total) * 2 * math.pi;

      if (quizCount > 0 && taskCount > 0) {
        sweepAngle -= 0.15; // Memberi jarak antar busur
      }

      final Paint glowPaint = Paint()
        ..color = color.withOpacity(0.3)
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth * 1.5
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6)
        ..strokeCap = StrokeCap.round;

      final Paint solidPaint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;

      canvas.drawArc(Rect.fromCircle(center: center, radius: radius), startAngle, sweepAngle, false, glowPaint);
      canvas.drawArc(Rect.fromCircle(center: center, radius: radius), startAngle, sweepAngle, false, solidPaint);

      startAngle += sweepAngle + 0.15;
    }

    drawSegment(quizCount, const Color(0xFF8B5CF6));
    drawSegment(taskCount, const Color(0xFF06B6D4));
  }

  @override
  bool shouldRepaint(covariant _FuturisticDonutChartPainter oldDelegate) {
    return oldDelegate.quizCount != quizCount || oldDelegate.taskCount != taskCount;
  }
}
