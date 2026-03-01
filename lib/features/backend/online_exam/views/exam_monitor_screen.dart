import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:screenshot/screenshot.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/online_exam/online_exam_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/models/online_exam/exam_result_model.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import '../controllers/exam_monitor_controller.dart';
import 'exam_result_statistic_screen.dart';
import 'exam_result_validation_screen.dart';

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

  List<Widget> _buildAppBarActions(BuildContext context, OnlineExamModel exam) {
    return [
      IconButton(
        icon: const Icon(Remix.key_2_fill),
        tooltip: 'Show Tokens',
        onPressed: () => _showTokenDialog(context, exam),
      ),
      Builder(
        builder: (builderContext) {
          return Obx(() {
            return IconButton(
              icon: controller.isExporting.value ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(EvaIcons.downloadOutline), // Or Remix.file_excel_2_line
              tooltip: 'Export to Excel',
              onPressed: controller.isExporting.value
                  ? null
                  : () {
                      // Determine the active tab ID exactly like the Broadcast Message
                      String targetClassId;
                      if (controller.monitoredClasses.length > 1) {
                        final tabController = DefaultTabController.maybeOf(builderContext);
                        int index = tabController?.index ?? 0;
                        targetClassId = controller.monitoredClasses[index].id ?? '';
                      } else {
                        targetClassId = controller.monitoredClasses.first.id ?? '';
                      }
                      controller.exportClassToExcel(context, targetClassId);
                    },
            );
          });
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

                final examValue = controller.exam.value;
                final int numQ = examValue?.numberOfQuestions ?? 0;
                final int lenQ = examValue?.questions?.length ?? 0;

                int baseTotalQuestions;
                if (numQ > 0 && lenQ > 0) {
                  // Jika keduanya ada nilainya, ambil yang paling kecil
                  baseTotalQuestions = numQ < lenQ ? numQ : lenQ;
                } else {
                  // Jika salah satu 0 atau null, ambil nilai yang tersedia
                  baseTotalQuestions = numQ > 0 ? numQ : lenQ;
                }

                ExamResultStatus displayStatus = ExamResultStatus.pending;
                int answeredCount = 0;
                int totalCount = baseTotalQuestions;
                bool isPaused = false;
                String proctorMsg = '';

                if (liveData != null) {
                  displayStatus = liveData.status;
                  answeredCount = liveData.answeredCount;
                  totalCount = liveData.totalQuestionsCount > 0 ? liveData.totalQuestionsCount : baseTotalQuestions;
                  isPaused = liveData.isPaused;
                  proctorMsg = liveData.proctorMessage;
                }

                return _buildStudentMonitorCard(
                  context,
                  student: student,
                  liveData: liveData,
                  status: displayStatus,
                  answeredCount: answeredCount,
                  totalCount: totalCount,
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
    required int answeredCount,
    required int totalCount,
    required bool isPaused,
    required String proctorMessage,
  }) {
    Color statusColor;
    IconData statusIcon;
    String statusText;

    // Menghitung persentase progress
    double progressPercentage = totalCount > 0 ? (answeredCount / totalCount) : 0.0;

    // Menentukan warna progress bar (Hijau jika selesai, Biru jika sedang mengerjakan, Abu-abu jika belum)
    Color progressColor;
    if (progressPercentage >= 1.0 || status == ExamResultStatus.submitted || status == ExamResultStatus.auto_submitted) {
      progressColor = Colors.green;
    } else if (progressPercentage > 0.0) {
      progressColor = Colors.blue;
    } else {
      progressColor = Colors.grey.shade300;
    }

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
            contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            visualDensity: VisualDensity.compact,
            leading: CircleAvatar(
              backgroundColor: statusColor.withOpacity(0.1),
              child: Icon(statusIcon, color: statusColor),
            ),
            title: Text(student.name ?? 'Unknown Student', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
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
                      Text("•  Answered: $answeredCount/$totalCount", style: TextStyle(fontSize: 12, color: Theme.of(context).disabledColor)),
                    ],
                  ),
                  if (status != ExamResultStatus.pending) ...[
                    const SizedBox(height: 8),
                    // LINEAR PROGRESS BAR
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: progressPercentage,
                        minHeight: 6,
                        backgroundColor: Theme.of(context).dividerColor.withOpacity(0.1),
                        valueColor: AlwaysStoppedAnimation<Color>(progressColor),
                      ),
                    ),
                  ],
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
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (bottomSheetContext) {
        final isFinished = liveData.status == ExamResultStatus.submitted || liveData.status == ExamResultStatus.auto_submitted;
        final theme = Theme.of(context);

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 24.0, top: 12.0, left: kSpacing, right: kSpacing),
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

                // Header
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
                  subtitle: "Kirim pesan peringatan / arahan",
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
                    subtitle: liveData.isPaused ? "Izinkan siswa melanjutkan ujian" : "Blokir sementara akses ujian",
                    onTap: () {
                      context.pop();
                      if (liveData.isPaused) {
                        controller.toggleStudentPause(context, liveData);
                      } else {
                        _showPauseDialog(context, liveData);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  _buildBottomSheetActionCard(
                    context: context,
                    icon: EvaIcons.checkmarkCircle2Outline,
                    color: Colors.green,
                    title: "Mark as Done",
                    subtitle: "Selesaikan ujian siswa secara manual",
                    onTap: () {
                      context.pop();
                      _showMarkAsDoneConfirmation(context, liveData);
                    },
                  ),
                  const SizedBox(height: 12),
                  _buildBottomSheetActionCard(
                    context: context,
                    icon: EvaIcons.stopCircleOutline,
                    color: Colors.red,
                    title: "Suspend Exam",
                    subtitle: "Hentikan dan kumpulkan paksa ujian siswa",
                    isDestructive: true,
                    onTap: () {
                      context.pop();
                      _showSuspendConfirmation(context, liveData);
                    },
                  ),
                ],

                // RESET EXAM (Tersedia walaupun sudah Finished)
                const SizedBox(height: 12),
                _buildBottomSheetActionCard(
                  context: context,
                  icon: EvaIcons.refreshOutline,
                  color: Colors.purple,
                  title: "Reset Exam",
                  subtitle: "Kosongkan jawaban & izinkan mengulang",
                  onTap: () {
                    context.pop();
                    _showResetConfirmation(context, liveData);
                  },
                ),

                if (isFinished) ...[
                  // NEW: STATISTICS SCREEN
                  const SizedBox(height: 12),
                  _buildBottomSheetActionCard(
                    context: context,
                    icon: EvaIcons.pieChartOutline,
                    color: Colors.blueAccent,
                    title: "View Statistics",
                    subtitle: "Lihat ringkasan dan detail jawaban ujian",
                    onTap: () {
                      context.pop();
                      AppRoutes.pushGlobalScreen(
                        child: ExamResultStatisticScreen(result: liveData, student: student),
                      );
                    },
                  ),

                  // NEW: VALIDATION SCREEN
                  const SizedBox(height: 12),
                  _buildBottomSheetActionCard(
                    context: context,
                    icon: EvaIcons.edit2Outline,
                    color: Colors.teal,
                    title: "Validate Result",
                    subtitle: "Koreksi jawaban dan berikan nilai manual",
                    onTap: () {
                      context.pop();
                      AppRoutes.pushGlobalScreen(
                        child: ExamResultValidationScreen(result: liveData, student: student),
                      );
                    },
                  ),

                  // DELETE EXAM (Baru ditambahkan, tersedia walaupun sudah Finished)
                  const SizedBox(height: 12),
                  _buildBottomSheetActionCard(
                    context: context,
                    icon: EvaIcons.trash2Outline,
                    color: Colors.redAccent,
                    title: "Delete Exam",
                    subtitle: "Hapus permanen riwayat ujian ini",
                    isDestructive: true,
                    onTap: () {
                      context.pop();
                      _showDeleteConfirmation(context, liveData);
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
          padding: const EdgeInsets.all(kSpacing),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.04)),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: color, size: 24),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 15,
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
              Icon(EvaIcons.arrowIosForwardOutline, color: Theme.of(context).disabledColor, size: 20),
            ],
          ),
        ),
      ),
    );
  }

  void _showPauseDialog(BuildContext context, ExamResultModel liveData) {
    final txtController = TextEditingController();
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        insetPadding: const EdgeInsets.all(20),
        title: const Text("Pause Exam", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        content: TextField(
          controller: txtController,
          decoration: const InputDecoration(
            hintText: "Alasan melakukan pause (opsional)...",
            border: OutlineInputBorder(),
          ),
          maxLines: 2,
        ),
        actions: [
          TextButton(onPressed: () => dialogContext.pop(), child: const Text("Batal")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
            onPressed: () {
              controller.toggleStudentPause(context, liveData, pauseMessage: txtController.text.trim());
              dialogContext.pop();
            },
            child: const Text("Pause", style: TextStyle(color: Colors.white)),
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
        insetPadding: const EdgeInsets.all(20),
        title: const Text("Pesan Langsung", style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        content: TextField(
          controller: txtController,
          decoration: const InputDecoration(
            hintText: "Masukkan pesan / teguran...",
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
            child: const Text("Hapus Pesan", style: TextStyle(color: Colors.red)),
          ),
          ElevatedButton(
            onPressed: () {
              if (txtController.text.trim().isNotEmpty) {
                controller.sendStudentMessage(context, liveData.id, txtController.text.trim());
              }
              context.pop();
            },
            child: const Text("Kirim"),
          ),
        ],
      ),
    );
  }

  void _showSuspendConfirmation(BuildContext context, ExamResultModel liveData) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        insetPadding: const EdgeInsets.all(20),
        title: const Row(
          children: [
            Icon(EvaIcons.alertTriangleOutline, color: Colors.red),
            SizedBox(width: 8),
            Text("Suspend Exam?"),
          ],
        ),
        content: const Text("Tindakan ini akan menghentikan secara paksa ujian siswa, dan status akan diubah menjadi auto-submitted. Apakah Anda yakin?"),
        actions: [
          TextButton(onPressed: () => context.pop(), child: const Text("Batal")),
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

  void _showMarkAsDoneConfirmation(BuildContext context, ExamResultModel liveData) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        insetPadding: const EdgeInsets.all(20),
        title: const Row(
          children: [
            Icon(EvaIcons.checkmarkCircle2Outline, color: Colors.green),
            SizedBox(width: 8),
            Text("Mark as Done?"),
          ],
        ),
        content: const Text("Tindakan ini akan menandai status ujian siswa menjadi selesai/Submitted. Apakah Anda yakin?"),
        actions: [
          TextButton(onPressed: () => context.pop(), child: const Text("Batal")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
            onPressed: () {
              controller.markExamAsDone(context, liveData.id);
              context.pop();
            },
            child: const Text("Selesaikan", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _showResetConfirmation(BuildContext context, ExamResultModel liveData) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        insetPadding: const EdgeInsets.all(20),
        title: const Row(
          children: [
            Icon(EvaIcons.refreshOutline, color: Colors.purple),
            SizedBox(width: 8),
            Text("Reset Exam?"),
          ],
        ),
        content: const Text("Tindakan ini akan MENGOSONGKAN SELURUH JAWABAN siswa dan mengembalikan status ke pending. Apakah Anda yakin?"),
        actions: [
          TextButton(onPressed: () => context.pop(), child: const Text("Batal")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.purple),
            onPressed: () {
              controller.resetStudentExam(context, liveData.id);
              context.pop();
            },
            child: const Text("Reset Exam", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _showDeleteConfirmation(BuildContext context, ExamResultModel liveData) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        insetPadding: const EdgeInsets.all(20),
        title: const Row(
          children: [
            Icon(EvaIcons.trash2Outline, color: Colors.redAccent),
            SizedBox(width: 8),
            Text("Hapus Data Ujian?"),
          ],
        ),
        content: const Text(
          "Tindakan ini akan MENGHAPUS PERMANEN seluruh data ujian, jawaban, dan riwayat siswa ini. Siswa harus mengerjakan ujian ini dari awal.\n\nApakah Anda yakin?",
        ),
        actions: [
          TextButton(onPressed: () => context.pop(), child: const Text("Batal")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () {
              controller.deleteStudentExam(context, liveData.id);
              context.pop();
            },
            child: const Text("Hapus Permanen", style: TextStyle(color: Colors.white)),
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
