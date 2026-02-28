import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:screenshot/screenshot.dart';
import 'package:skulhub/models/online_exam/online_exam_model.dart';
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

  // --- HELPER DIALOGS ---

  void _showTokenDialog(BuildContext context, OnlineExamModel exam) {
    final theme = Theme.of(context);
    bool showTokenText = false;

    // Create two separate controllers to prevent Duplicate GlobalKey errors in TabBarView
    final ScreenshotController startScreenshotController = ScreenshotController();
    final ScreenshotController endScreenshotController = ScreenshotController();

    showDialog(
      context: context,
      builder: (BuildContext dialogContext) {
        return Dialog(
          insetPadding: const EdgeInsets.all(20),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          child: StatefulBuilder(
            builder: (context, setState) {
              return DefaultTabController(
                length: 2,
                child: Container(
                  width: 400,
                  decoration: BoxDecoration(
                    color: theme.cardColor,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Header
                      Padding(
                        padding: const EdgeInsets.all(20.0),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Icon(Remix.key_2_fill, color: theme.colorScheme.primary),
                                const SizedBox(width: 12),
                                Text(
                                  "Exam Tokens",
                                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                                ),
                              ],
                            ),
                            IconButton(
                              icon: const Icon(EvaIcons.close),
                              onPressed: () => Navigator.of(dialogContext).pop(),
                            ),
                          ],
                        ),
                      ),
                      // TabBar
                      TabBar(
                        dividerColor: theme.dividerColor, // Subtle bottom border
                        labelColor: theme.colorScheme.primary,
                        unselectedLabelColor: theme.disabledColor,
                        indicatorColor: theme.colorScheme.primary,
                        tabs: const [
                          Tab(text: "Start Token"),
                          Tab(text: "End Token"),
                        ],
                      ),
                      // TabBarView
                      SizedBox(
                        height: 400, // Slightly increased height to accommodate content safely
                        child: TabBarView(
                          children: [
                            _buildTokenTabContent(
                              exam.startToken,
                              showTokenText,
                              (val) => setState(() => showTokenText = val),
                              startScreenshotController,
                              theme,
                            ),
                            _buildTokenTabContent(
                              exam.endToken,
                              showTokenText,
                              (val) => setState(() => showTokenText = val),
                              endScreenshotController,
                              theme,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildTokenTabContent(
    String? token,
    bool showText,
    ValueChanged<bool> onToggleText,
    ScreenshotController screenshotController,
    ThemeData theme,
  ) {
    if (token == null || token.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(EvaIcons.slashOutline, size: 48, color: theme.dividerColor),
            const SizedBox(height: 8),
            Text("Token not set for this exam", style: TextStyle(color: theme.dividerColor)),
          ],
        ),
      );
    }

    // Wrapped in SingleChildScrollView to prevent RenderFlex overflow on smaller dialog bounds
    return SingleChildScrollView(
      padding: const EdgeInsets.all(15),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: showText ? Colors.green.withOpacity(0.1) : theme.dividerColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: showText ? Colors.green.withOpacity(0.3) : theme.dividerColor.withOpacity(0.2),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        showText ? "Text Visible" : "Text Hidden",
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      Text(
                        showText ? "Students can see token text" : "Scan QR code only",
                        style: TextStyle(fontSize: 12, color: theme.textTheme.bodySmall?.color),
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: showText,
                  onChanged: onToggleText,
                  activeColor: Colors.white,
                  activeTrackColor: Colors.green,
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Screenshot(
            controller: screenshotController,
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 10, offset: const Offset(0, 4)),
                ],
              ),
              child: QrImageView(
                data: token,
                version: QrVersions.auto,
                size: 200,
                backgroundColor: Colors.white,
              ),
            ),
          ),
          const SizedBox(height: 24),
          if (showText)
            Text(
              token,
              style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold, letterSpacing: 4.0),
            )
          else
            const Text(
              "••••••",
              style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, letterSpacing: 8.0, color: Colors.grey),
            ),
        ],
      ),
    );
  }

  void _showBroadcastDialog(BuildContext context, String classId) {
    final txtController = TextEditingController();
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        insetPadding: EdgeInsets.all(20),
        title: const Text("Broadcast Message", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        content: TextField(
          controller: txtController,
          decoration: const InputDecoration(
            hintText: "Enter message for entire class...",
            border: OutlineInputBorder(),
          ),
          maxLines: 3,
        ),
        actions: [
          TextButton(onPressed: () => dialogContext.pop(), child: const Text("Cancel")),
          ElevatedButton(
            onPressed: () {
              if (txtController.text.trim().isNotEmpty) {
                controller.sendGlobalMessage(context, classId, txtController.text.trim());
              }
              dialogContext.pop();
            },
            child: const Text("Send"),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildAppBarActions(BuildContext context, OnlineExamModel exam) {
    return [
      IconButton(
        icon: const Icon(Remix.key_2_fill),
        tooltip: 'Show Tokens',
        onPressed: () => _showTokenDialog(context, exam),
      ),
      Builder(
        builder: (builderContext) {
          return IconButton(
            icon: const Icon(EvaIcons.messageSquareOutline),
            tooltip: 'Broadcast Message',
            onPressed: () {
              String targetClassId;
              if (controller.monitoredClasses.length > 1) {
                final tabController = DefaultTabController.maybeOf(builderContext);
                int index = tabController?.index ?? 0;
                targetClassId = controller.monitoredClasses[index].id ?? '';
              } else {
                targetClassId = controller.monitoredClasses.first.id ?? '';
              }
              _showBroadcastDialog(context, targetClassId);
            },
          );
        },
      ),
      const SizedBox(width: 8),
    ];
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
              actions: _buildAppBarActions(context, exam),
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
          actions: _buildAppBarActions(context, exam),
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

            return ListView.separated(
              padding: const EdgeInsets.all(15),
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
      backgroundColor: Theme.of(context).scaffoldBackgroundColor, // Adapts to light/dark mode better
      isScrollControlled: true, // Allows it to size correctly with our padding
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)), // Slightly softer radius
      ),
      builder: (bottomSheetContext) {
        final isFinished = liveData.status == ExamResultStatus.submitted || liveData.status == ExamResultStatus.auto_submitted;
        final theme = Theme.of(context);

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 24.0, top: 12.0, left: 24.0, right: 24.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Modern drag handle indicator
                Center(
                  child: Container(
                    width: 48,
                    height: 5,
                    margin: const EdgeInsets.only(bottom: 20),
                    decoration: BoxDecoration(
                      color: theme.dividerColor,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),

                // Clean Header
                Text(
                  "Manage Exam",
                  style: TextStyle(
                    fontSize: 13,
                    color: theme.disabledColor,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  student.name ?? "Unknown Student",
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),

                // Action Buttons
                _buildBottomSheetActionCard(
                  context: context,
                  icon: EvaIcons.messageCircleOutline,
                  color: Colors.blue,
                  title: "Send Message",
                  subtitle: "Send a warning or direct message",
                  onTap: () {
                    context.pop();
                    _showDirectMessageDialog(context, liveData);
                  },
                ),

                if (!isFinished) ...[
                  const SizedBox(height: 12),
                  _buildBottomSheetActionCard(
                    context: context,
                    icon: liveData.isPaused ? EvaIcons.playCircleOutline : EvaIcons.pauseCircleOutline,
                    color: Colors.orange,
                    title: liveData.isPaused ? "Resume Exam" : "Pause Exam",
                    subtitle: liveData.isPaused ? "Allow student to continue working" : "Temporarily block student's access",
                    onTap: () {
                      context.pop();
                      controller.toggleStudentPause(context, liveData);
                    },
                  ),
                  const SizedBox(height: 12),
                  _buildBottomSheetActionCard(
                    context: context,
                    icon: EvaIcons.stopCircleOutline,
                    color: Colors.red,
                    title: "Suspend Exam",
                    subtitle: "Force-submit immediately",
                    isDestructive: true,
                    onTap: () {
                      context.pop();
                      _showSuspendConfirmation(context, liveData);
                    },
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  // Helper widget to build the modern action cards
  Widget _buildBottomSheetActionCard({
    required BuildContext context,
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    bool isDestructive = false,
  }) {
    return Material(
      color: Theme.of(context).cardColor,
      borderRadius: BorderRadius.circular(16),
      elevation: 0,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.4)),
          ),
          child: Row(
            children: [
              // Circular icon background
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: color, size: 24),
              ),
              const SizedBox(width: 16),
              // Text Content
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: isDestructive ? Colors.red : null,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(context).disabledColor,
                      ),
                    ),
                  ],
                ),
              ),
              // Subdued right arrow indicating interactivity
              Icon(EvaIcons.arrowIosForwardOutline, color: Theme.of(context).disabledColor, size: 20),
            ],
          ),
        ),
      ),
    );
  }

  void _showDirectMessageDialog(BuildContext context, ExamResultModel liveData) {
    final txtController = TextEditingController(text: liveData.proctorMessage);
    showDialog(
      context: context,

      builder: (dialogContext) => AlertDialog(
        insetPadding: EdgeInsets.all(20),
        title: Text("Direct Message", style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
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
        insetPadding: EdgeInsets.all(20),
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
