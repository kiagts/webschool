import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:skulhub/config/themes/app_theme.dart';
import 'package:skulhub/models/online_exam/exam_result_model.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import '../controllers/online_exam_detail_controller.dart';

class OnlineExamDetailScreen extends StatefulWidget {
  final String examId;
  const OnlineExamDetailScreen({super.key, required this.examId});

  @override
  State<OnlineExamDetailScreen> createState() => _OnlineExamDetailScreenState();
}

class _OnlineExamDetailScreenState extends State<OnlineExamDetailScreen> {
  late OnlineExamDetailController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.put(OnlineExamDetailController(examId: widget.examId));
  }

  @override
  void dispose() {
    Get.delete<OnlineExamDetailController>();
    super.dispose();
  }

  // ==========================================
  // SCANNER & MANUAL ENTRY LOGIC
  // ==========================================
  void _openBarcodeScanner(BuildContext context, String classroomId) async {
    final MobileScannerController scannerController = MobileScannerController(
      detectionSpeed: DetectionSpeed.noDuplicates,
      facing: CameraFacing.back,
    );

    String? result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (scannerContext) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            title: const Text('Scan QR Code', style: TextStyle(fontWeight: FontWeight.bold)),
            backgroundColor: Colors.transparent,
            foregroundColor: Colors.white,
            elevation: 0,
            leading: IconButton(
              icon: const Icon(Icons.close, color: Colors.white),
              onPressed: () => Navigator.pop(scannerContext),
            ),
          ),
          extendBodyBehindAppBar: true,
          body: Stack(
            children: [
              MobileScanner(
                controller: scannerController,
                onDetect: (capture) {
                  if (capture.barcodes.isNotEmpty && capture.barcodes.first.rawValue != null) {
                    Navigator.pop(scannerContext, capture.barcodes.first.rawValue!);
                  }
                },
              ),
              Center(
                child: Container(
                  width: 250,
                  height: 250,
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.white.withOpacity(0.5), width: 3),
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Center(
                    child: Text('Arahkan QR ke sini', style: TextStyle(color: Colors.white.withOpacity(0.5))),
                  ),
                ),
              ),
              Positioned(
                bottom: 40,
                left: 0,
                right: 0,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.flash_on, color: Colors.white, size: 32),
                      onPressed: () => scannerController.toggleTorch(),
                    ),
                    const SizedBox(width: 40),
                    IconButton(
                      icon: const Icon(Icons.flip_camera_ios, color: Colors.white, size: 32),
                      onPressed: () => scannerController.switchCamera(),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );

    scannerController.dispose();
    if (result != null && result.isNotEmpty) {
      controller.verifyBarcodeAndStartExam(context, result, classroomId);
    }
  }

  void _openManualEntry(BuildContext context, String classroomId) {
    final TextEditingController tokenController = TextEditingController();
    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text('Enter Exam Token', style: TextStyle(fontWeight: FontWeight.bold)),
          content: TextField(
            controller: tokenController,
            decoration: InputDecoration(
              hintText: 'Type token provided by proctor',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              filled: true,
              fillColor: Theme.of(context).scaffoldBackgroundColor,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.successColor ?? Colors.green),
              onPressed: () {
                final code = tokenController.text.trim();
                if (code.isNotEmpty) {
                  Navigator.pop(dialogContext);
                  controller.verifyBarcodeAndStartExam(context, code, classroomId);
                }
              },
              child: const Text('Submit', style: TextStyle(color: Colors.white)),
            ),
          ],
        );
      },
    );
  }

  void _handleStudentAction(BuildContext context, Function(String) onSelected) {
    final relevantClasses = controller.myRelevantClassIds;
    if (relevantClasses.isEmpty) return;
    if (relevantClasses.length == 1) {
      onSelected(relevantClasses.first);
      return;
    }
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text("Select Your Class", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            ...relevantClasses.map(
              (classId) => ListTile(
                title: Text(controller.getClassName(classId)),
                trailing: const Icon(EvaIcons.arrowForwardOutline),
                onTap: () {
                  Navigator.pop(ctx);
                  onSelected(classId);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // WIDGET UI COMPONENTS
  // ==========================================
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Exam Details', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        centerTitle: true,
        elevation: 0,
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      ),
      body: Obx(() {
        if (controller.isLoading.value) return const Center(child: LoadingAnimationWidget());
        if (controller.errorMessage.isNotEmpty)
          return Center(
            child: Text(controller.errorMessage.value, style: const TextStyle(color: Colors.red)),
          );

        final exam = controller.exam.value;
        if (exam == null) return const Center(child: Text('Exam not found'));

        return ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 800), // COMPACT DESKTOP SUPPORT
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // --- KARTU INFO UTAMA ---
                Container(
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardColor,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10, offset: const Offset(0, 4))],
                  ),
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(color: AppTheme.blue.withOpacity(0.1), borderRadius: BorderRadius.circular(12)),
                        child: Text(
                          controller.getSubjectName(),
                          style: TextStyle(color: AppTheme.blue, fontWeight: FontWeight.bold, fontSize: 12),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(exam.title, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 6),
                      Text(exam.description ?? 'No description provided.', style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 13, height: 1.4)),
                      const Divider(height: 32),
                      ResponsiveBuilder(
                        mobileBuilder: (context, constraints) => _buildDetailsGrid(context, 2),
                        tabletBuilder: (context, constraints) => _buildDetailsGrid(context, 4),
                        desktopBuilder: (context, constraints) => _buildDetailsGrid(context, 4),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 24),

                // --- KARTU HISTORY/ATTEMPTS ---
                if (controller.isStudent) ...[
                  Text("Your Attempts", style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  if (controller.isFetchingResults.value)
                    const Center(
                      child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator()),
                    )
                  else if (controller.examResults.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: Theme.of(context).cardColor,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Theme.of(context).dividerColor),
                      ),
                      child: Center(
                        child: Text("You haven't attempted this exam yet.", style: TextStyle(color: Theme.of(context).disabledColor)),
                      ),
                    )
                  else
                    ...controller.examResults.map((result) => _buildResultCard(context, result)),
                ],

                const SizedBox(height: 32),

                // --- ACTION BUTTONS ---
                if (controller.isStudent) _buildStudentActionArea(context) else _buildTeacherAction(context),

                const SizedBox(height: 32),
              ],
            ),
          ),
        );
      }),
    );
  }

  Widget _buildDetailsGrid(BuildContext context, int crossAxisCount) {
    final exam = controller.exam.value!;
    return GridView.count(
      shrinkWrap: true,
      crossAxisCount: crossAxisCount,
      crossAxisSpacing: 16,
      mainAxisSpacing: 16,
      childAspectRatio: 2.5,
      physics: const NeverScrollableScrollPhysics(),
      children: [
        _buildCompactInfo(EvaIcons.clockOutline, '${exam.durationMinutes} Mins'),
        _buildCompactInfo(EvaIcons.percentOutline, 'Pass: ${exam.passingGrade}'),
        _buildCompactInfo(EvaIcons.questionMarkCircleOutline, '${exam.questions?.length ?? exam.numberOfQuestions ?? 0} Qs'),
        _buildCompactInfo(EvaIcons.repeatOutline, 'Max: ${exam.maxAttempts} Tries'),
      ],
    );
  }

  Widget _buildCompactInfo(IconData icon, String text) {
    return Row(
      children: [
        Icon(icon, size: 20, color: Theme.of(context).disabledColor),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  Widget _buildResultCard(BuildContext context, ExamResultModel result) {
    final bool isCompleted = result.status == ExamResultStatus.submitted || result.status == ExamResultStatus.auto_submitted;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Theme.of(context).dividerColor),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                result.startAt != null ? DateFormat('dd MMM yyyy, HH:mm').format(result.startAt!.toDate()) : 'Unknown Date',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              ),
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: isCompleted ? (result.passingStatus == ExamPassingStatus.passed ? AppTheme.successColor?.withOpacity(0.1) : AppTheme.red.withOpacity(0.1)) : Colors.orange.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  isCompleted ? (result.passingStatus == ExamPassingStatus.passed ? 'PASSED' : 'FAILED') : 'IN PROGRESS',
                  style: TextStyle(color: isCompleted ? (result.passingStatus == ExamPassingStatus.passed ? AppTheme.successColor : AppTheme.red) : Colors.orange, fontSize: 10, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          if (isCompleted)
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '${result.markPercentage}%',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Theme.of(context).primaryColor),
                ),
                Text('Score', style: TextStyle(fontSize: 10, color: Theme.of(context).disabledColor)),
              ],
            ),
        ],
      ),
    );
  }

  // ==========================================
  // ACTION AREA (RESUME vs START NEW)
  // ==========================================
  Widget _buildStudentActionArea(BuildContext context) {
    final activeResult = controller.activeResult;

    // KONDISI 1: ADA UJIAN YANG BELUM SELESAI -> CONTINUE
    if (activeResult != null) {
      return ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.orange.shade600,
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
        onPressed: () => controller.continueExam(context, activeResult.id, activeResult.classroomId),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(EvaIcons.playCircleOutline, color: Colors.white),
            SizedBox(width: 8),
            Text(
              'Continue Exam',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.white),
            ),
          ],
        ),
      );
    }
    // KONDISI 2: BELUM MENCAPAI BATAS MAX -> START BARU
    else if (controller.canStartNew) {
      return Row(
        children: [
          Expanded(
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: Theme.of(context).dividerColor.withOpacity(0.2),
                foregroundColor: Theme.of(context).textTheme.bodyLarge?.color,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                elevation: 0,
              ),
              icon: const Icon(EvaIcons.keypadOutline, size: 20),
              label: const Text('Manual Token', style: TextStyle(fontWeight: FontWeight.bold)),
              onPressed: () => _handleStudentAction(context, (cId) => _openManualEntry(context, cId)),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.successColor ?? Colors.green,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                elevation: 4,
              ),
              icon: const Icon(EvaIcons.maximizeOutline, size: 20),
              label: const Text('Scan QR', style: TextStyle(fontWeight: FontWeight.bold)),
              onPressed: () => _handleStudentAction(context, (cId) => _openBarcodeScanner(context, cId)),
            ),
          ),
        ],
      );
    }
    // KONDISI 3: BATAS MAX TERCAPAI
    else {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: AppTheme.red.withOpacity(0.1), borderRadius: BorderRadius.circular(16)),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(EvaIcons.alertCircleOutline, color: AppTheme.red),
            SizedBox(width: 8),
            Text(
              "Maximum attempts reached.",
              style: TextStyle(color: AppTheme.red, fontWeight: FontWeight.bold),
            ),
          ],
        ),
      );
    }
  }

  Widget _buildTeacherAction(BuildContext context) {
    return ElevatedButton.icon(
      style: ElevatedButton.styleFrom(
        backgroundColor: Theme.of(context).primaryColor,
        padding: const EdgeInsets.symmetric(vertical: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      onPressed: () {
        /* Navigasi ke Halaman Manajemen Guru */
      },
      icon: const Icon(EvaIcons.gridOutline, color: Colors.white),
      label: Text(
        AppHelper.translate('manage_exam_result').toTitleCase(),
        style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
      ),
    );
  }
}
