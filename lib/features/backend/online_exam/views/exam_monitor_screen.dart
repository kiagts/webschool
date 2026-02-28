import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart'; // Added go_router import
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/models/online_exam/exam_result_model.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import '../controllers/exam_monitor_controller.dart';

class ExamMonitorScreen extends StatefulWidget {
  final String examId;
  const ExamMonitorScreen({super.key, required this.examId});

  @override
  State<ExamMonitorScreen> createState() => _ExamMonitorScreenState();
}

class _ExamMonitorScreenState extends State<ExamMonitorScreen> {
  late ExamMonitorController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.put(ExamMonitorController(examId: widget.examId));
  }

  @override
  void dispose() {
    Get.delete<ExamMonitorController>();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      if (controller.isLoading.value) {
        return const Scaffold(body: Center(child: LoadingAnimationWidget()));
      }

      if (controller.errorMessage.value.isNotEmpty) {
        return Scaffold(
          appBar: AppBar(elevation: 0),
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Text(
                controller.errorMessage.value,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.red, fontSize: 16),
              ),
            ),
          ),
        );
      }

      final exam = controller.exam.value;
      if (exam == null) return const Scaffold(body: Center(child: Text("Exam not found")));

      if (controller.monitoredClasses.length > 1) {
        return DefaultTabController(
          length: controller.monitoredClasses.length,
          child: Scaffold(
            appBar: AppBar(
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text("Live Monitor", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                  Text(
                    exam.title,
                    style: TextStyle(fontSize: 12, color: Theme.of(context).disabledColor, fontWeight: FontWeight.normal),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
              elevation: 0,
              scrolledUnderElevation: 0,
              bottom: TabBar(
                isScrollable: true,
                dividerColor: Colors.transparent,
                tabAlignment: TabAlignment.start,
                indicatorSize: TabBarIndicatorSize.label,
                indicatorWeight: 3,
                indicatorColor: Theme.of(context).primaryColor,
                labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                unselectedLabelColor: Theme.of(context).disabledColor,
                tabs: controller.monitoredClasses.map((c) => Tab(text: c.name ?? 'Unknown')).toList(),
              ),
            ),
            body: TabBarView(
              physics: const NeverScrollableScrollPhysics(),
              children: controller.monitoredClasses.map((c) {
                return _ClassMonitorTab(classId: c.id ?? '', controller: controller);
              }).toList(),
            ),
          ),
        );
      }

      final singleClass = controller.monitoredClasses.first;
      return Scaffold(
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text("${singleClass.name} Monitor", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
              Text(
                exam.title,
                style: TextStyle(fontSize: 12, color: Theme.of(context).disabledColor, fontWeight: FontWeight.normal),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
          elevation: 0,
        ),
        body: _ClassMonitorTab(classId: singleClass.id ?? '', controller: controller),
      );
    });
  }
}

class _ClassMonitorTab extends StatelessWidget {
  final String classId;
  final ExamMonitorController controller;

  const _ClassMonitorTab({required this.classId, required this.controller});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<UserModel>>(
      future: controller.getStudentsForClass(classId),
      builder: (context, userSnapshot) {
        if (userSnapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (userSnapshot.hasError) {
          return const Center(child: Text("Error loading students"));
        }

        final students = userSnapshot.data ?? [];

        if (students.isEmpty) {
          return _buildEmptyState(context);
        }

        return StreamBuilder<List<ExamResultModel>>(
          stream: controller.streamClassExamResults(classId),
          builder: (context, resultSnapshot) {
            final liveResults = resultSnapshot.data ?? [];
            final resultByStudentMap = {for (var result in liveResults) result.studentId: result};

            return Column(
              children: [
                // BROADCAST BUTTON
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                  child: ElevatedButton.icon(
                    onPressed: () => _showBroadcastDialog(context),
                    icon: const Icon(EvaIcons.messageSquareOutline),
                    label: const Text("Broadcast Message to Class"),
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size(double.infinity, 50),
                      backgroundColor: Theme.of(context).primaryColor.withOpacity(0.1),
                      foregroundColor: Theme.of(context).primaryColor,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),

                // STUDENT LIST
                Expanded(
                  child: ListView.separated(
                    padding: const EdgeInsets.all(20),
                    physics: const BouncingScrollPhysics(),
                    itemCount: students.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final student = students[index];
                      final liveData = resultByStudentMap[student.id];

                      final baseTotalQuestions = controller.exam.value?.numberOfQuestions ?? controller.exam.value?.questions?.length ?? 0;

                      ExamResultStatus displayStatus = ExamResultStatus.pending;
                      String progress = '0/$baseTotalQuestions';
                      bool isPaused = false;
                      String proctorMsg = '';

                      if (liveData != null) {
                        displayStatus = liveData.status;
                        progress = '${liveData.answeredCount}/${liveData.totalQuestionsCount > 0 ? liveData.totalQuestionsCount : baseTotalQuestions}';
                        isPaused = liveData.isPaused;
                        proctorMsg = liveData.proctorMessage;
                      }

                      return _buildStudentMonitorCard(
                        context,
                        student: student,
                        liveData: liveData,
                        status: displayStatus,
                        progress: progress,
                        isPaused: isPaused,
                        proctorMessage: proctorMsg,
                      );
                    },
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // ==========================================
  // WIDGETS & DIALOGS
  // ==========================================

  Widget _buildStudentMonitorCard(
    BuildContext context, {
    required UserModel student,
    required ExamResultModel? liveData,
    required ExamResultStatus status,
    required String progress,
    required bool isPaused,
    required String proctorMessage,
  }) {
    Color statusColor;
    IconData statusIcon;
    String statusText;

    if (isPaused) {
      statusColor = Colors.orange;
      statusIcon = EvaIcons.pauseCircleOutline;
      statusText = "Paused";
    } else {
      switch (status) {
        case ExamResultStatus.working:
          statusColor = Colors.blue;
          statusIcon = EvaIcons.edit2Outline;
          statusText = "Working";
          break;
        case ExamResultStatus.submitted:
          statusColor = Colors.green;
          statusIcon = EvaIcons.checkmarkCircle2Outline;
          statusText = "Submitted";
          break;
        case ExamResultStatus.auto_submitted:
          statusColor = Colors.teal;
          statusIcon = EvaIcons.doneAllOutline;
          statusText = "Auto-Submitted";
          break;
        case ExamResultStatus.disconnected:
          statusColor = Colors.red;
          statusIcon = EvaIcons.wifiOffOutline;
          statusText = "Disconnected";
          break;
        case ExamResultStatus.paused:
          statusColor = Colors.orange;
          statusIcon = EvaIcons.pauseCircleOutline;
          statusText = "Paused";
          break;
        case ExamResultStatus.pending:
        default:
          statusColor = Colors.grey;
          statusIcon = EvaIcons.clockOutline;
          statusText = "Pending";
          break;
      }
    }

    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
        border: isPaused ? Border.all(color: Colors.orange.withOpacity(0.5), width: 1.5) : null,
      ),
      child: Column(
        children: [
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            leading: CircleAvatar(
              backgroundColor: statusColor.withOpacity(0.1),
              child: Icon(statusIcon, color: statusColor),
            ),
            title: Text(student.name ?? 'Unknown Student', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: statusColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      statusText,
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: statusColor),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text("•  Answered: $progress", style: TextStyle(fontSize: 12, color: Theme.of(context).disabledColor)),
                ],
              ),
            ),
            trailing: IconButton(
              icon: const Icon(EvaIcons.moreVerticalOutline),
              onPressed: () {
                if (liveData == null) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text("Student hasn't started the exam yet."), behavior: SnackBarBehavior.floating),
                  );
                  return;
                }
                _showStudentActionsBottomSheet(context, student, liveData);
              },
            ),
          ),

          if (proctorMessage.isNotEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.orange.withOpacity(0.1),
                borderRadius: const BorderRadius.only(bottomLeft: Radius.circular(16), bottomRight: Radius.circular(16)),
              ),
              child: Row(
                children: [
                  Icon(EvaIcons.alertTriangleOutline, size: 16, color: Colors.orange.shade800),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      proctorMessage,
                      style: TextStyle(fontSize: 12, color: Colors.orange.shade800, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  void _showStudentActionsBottomSheet(BuildContext context, UserModel student, ExamResultModel liveData) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (bottomSheetContext) {
        // Use a specific context inside builder
        final isFinished = liveData.status == ExamResultStatus.submitted || liveData.status == ExamResultStatus.auto_submitted;

        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text("Manage ${student.name}'s Exam", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              ),
              const Divider(height: 1),

              ListTile(
                leading: const Icon(EvaIcons.messageCircleOutline, color: Colors.blue),
                title: const Text("Send Message / Warning"),
                onTap: () {
                  context.pop(); // Standard go_router pop
                  _showDirectMessageDialog(context, liveData);
                },
              ),

              if (!isFinished) ...[
                ListTile(
                  leading: Icon(liveData.isPaused ? EvaIcons.playCircleOutline : EvaIcons.pauseCircleOutline, color: Colors.orange),
                  title: Text(liveData.isPaused ? "Resume Exam" : "Pause Exam"),
                  onTap: () {
                    context.pop();
                    controller.toggleStudentPause(context, liveData);
                  },
                ),
                ListTile(
                  leading: const Icon(EvaIcons.stopCircleOutline, color: Colors.red),
                  title: const Text("Suspend Exam (Force Submit)"),
                  onTap: () {
                    context.pop();
                    _showSuspendConfirmation(context, liveData);
                  },
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  void _showBroadcastDialog(BuildContext context) {
    final txtController = TextEditingController();
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text("Broadcast Message"),
        content: TextField(
          controller: txtController,
          decoration: const InputDecoration(
            hintText: "Enter message for entire class...",
            border: OutlineInputBorder(),
          ),
          maxLines: 3,
        ),
        actions: [
          TextButton(onPressed: () => context.pop(), child: const Text("Cancel")),
          ElevatedButton(
            onPressed: () {
              if (txtController.text.trim().isNotEmpty) {
                controller.sendGlobalMessage(context, classId, txtController.text.trim());
              }
              context.pop();
            },
            child: const Text("Send"),
          ),
        ],
      ),
    );
  }

  void _showDirectMessageDialog(BuildContext context, ExamResultModel liveData) {
    final txtController = TextEditingController(text: liveData.proctorMessage);
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text("Direct Message"),
        content: TextField(
          controller: txtController,
          decoration: const InputDecoration(
            hintText: "Enter message/warning...",
            border: OutlineInputBorder(),
          ),
          maxLines: 3,
        ),
        actions: [
          TextButton(
            onPressed: () {
              controller.sendStudentMessage(context, liveData.id, ''); // Clear message
              context.pop();
            },
            child: const Text("Clear Existing", style: TextStyle(color: Colors.red)),
          ),
          ElevatedButton(
            onPressed: () {
              if (txtController.text.trim().isNotEmpty) {
                controller.sendStudentMessage(context, liveData.id, txtController.text.trim());
              }
              context.pop();
            },
            child: const Text("Send"),
          ),
        ],
      ),
    );
  }

  void _showSuspendConfirmation(BuildContext context, ExamResultModel liveData) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Row(
          children: [
            Icon(EvaIcons.alertTriangleOutline, color: Colors.red),
            SizedBox(width: 8),
            Text("Suspend Exam?"),
          ],
        ),
        content: const Text("This will force-submit the student's exam immediately. They will not be able to answer any more questions. Are you sure?"),
        actions: [
          TextButton(onPressed: () => context.pop(), child: const Text("Cancel")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () {
              controller.suspendStudentExam(context, liveData.id);
              context.pop();
            },
            child: const Text("Suspend Exam", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(EvaIcons.peopleOutline, size: 48, color: Theme.of(context).disabledColor.withOpacity(0.5)),
          const SizedBox(height: 16),
          Text("No students enrolled in this class.", style: TextStyle(color: Theme.of(context).disabledColor)),
        ],
      ),
    );
  }
}
