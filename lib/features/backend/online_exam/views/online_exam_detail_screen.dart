import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/features/backend/online_exam/views/exam_monitor_screen.dart';
import 'package:universal_platform/universal_platform.dart'; // IMPORT DITAMBAHKAN
import 'package:skulhub/config/themes/app_theme.dart';
import 'package:skulhub/models/online_exam/exam_result_model.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/app_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import '../controllers/online_exam_detail_controller.dart';

class OnlineExamDetailScreen extends StatefulWidget {
  final String examId;
  const OnlineExamDetailScreen({super.key, required this.examId});

  @override
  State<OnlineExamDetailScreen> createState() => _OnlineExamDetailScreenState();
}

class _OnlineExamDetailScreenState extends State<OnlineExamDetailScreen> {
  late OnlineExamDetailController controller;

  // Variabel penampung Future agar tidak reload saat widget rebuild
  late Future<DateTime> _timeFuture;

  @override
  void initState() {
    super.initState();
    controller = Get.put(OnlineExamDetailController(examId: widget.examId), tag: widget.examId);

    // Inisialisasi waktu internet 1x saja saat layar dibuka
    _timeFuture = AppService.getInternetTime().then((value) => value ?? DateTime.now());
  }

  @override
  void dispose() {
    Get.delete<OnlineExamDetailController>(tag: widget.examId);
    super.dispose();
  }

  // ==========================================
  // LOGIKA PLATFORM CHECKER
  // ==========================================
  bool _isPlatformSupported(List<String> supportedPlatforms) {
    if (supportedPlatforms.isEmpty) return true; // Asumsi aman jika kosong

    for (String p in supportedPlatforms) {
      String platform = p.toLowerCase();
      if (platform == 'web' && UniversalPlatform.isWeb) return true;
      if (platform == 'android' && UniversalPlatform.isAndroid) return true;
      if ((platform == 'ios' || platform == 'apple') && UniversalPlatform.isIOS) return true;
      if (platform == 'windows' && UniversalPlatform.isWindows) return true;
      if (platform == 'macos' && UniversalPlatform.isMacOS) return true;
      if (platform == 'linux' && UniversalPlatform.isLinux) return true;
    }
    return false; // Platform saat ini tidak ada di daftar yang diizinkan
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
                    border: Border.all(color: Theme.of(context).primaryColor.withOpacity(0.8), width: 4),
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Center(
                    child: Text(
                      'Arahkan QR ke sini',
                      style: TextStyle(color: Colors.white.withOpacity(0.7), fontWeight: FontWeight.bold),
                    ),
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
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('Enter Exam Token', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          content: TextField(
            controller: tokenController,
            decoration: InputDecoration(
              hintText: 'Type token provided by proctor',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              filled: true,
              fillColor: Theme.of(context).colorScheme.surfaceContainerHighest.withOpacity(0.5),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Theme.of(context).primaryColor,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                elevation: 0,
              ),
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

  void _handleStudentAction(BuildContext context, Function(String) onSelected) async {
    final relevantClasses = controller.myRelevantClassIds;

    if (relevantClasses.isEmpty) {
      AppSnackbar.error(context, 'You are not assigned to any class for this exam.');
      return;
    }

    if (relevantClasses.length == 1) {
      final classId = relevantClasses.first;
      final isValid = await controller.validateExamAvailability(context, classId);
      if (isValid) onSelected(classId);
      return;
    }

    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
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
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                title: Text(controller.getClassName(classId), style: const TextStyle(fontWeight: FontWeight.w600)),
                trailing: Icon(EvaIcons.arrowForwardOutline, color: Theme.of(context).primaryColor),
                onTap: () async {
                  Navigator.pop(ctx);
                  final isValid = await controller.validateExamAvailability(context, classId);
                  if (isValid) onSelected(classId);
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

  BoxDecoration _softCardDecoration(BuildContext context) {
    return BoxDecoration(
      color: Theme.of(context).cardColor,
      borderRadius: BorderRadius.circular(24),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withOpacity(0.03),
          blurRadius: 20,
          offset: const Offset(0, 8),
        ),
      ],
    );
  }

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
        if (controller.errorMessage.isNotEmpty) {
          return Center(
            child: Text(controller.errorMessage.value, style: const TextStyle(color: Colors.red)),
          );
        }

        final exam = controller.exam.value;
        if (exam == null) return const Center(child: Text('Exam not found'));

        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // --- 1. KARTU INFO UTAMA ---
                  Container(
                    decoration: _softCardDecoration(context),
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(color: AppTheme.blue.withOpacity(0.08), borderRadius: BorderRadius.circular(20)),
                          child: Text(
                            controller.getSubjectName(),
                            style: TextStyle(color: AppTheme.blue, fontWeight: FontWeight.bold, fontSize: 12),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(exam.title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                        if (exam.description != null && exam.description!.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(exam.description!, style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 13, height: 1.5)),
                        ],

                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 20),
                          child: Divider(height: 1, color: Theme.of(context).dividerColor.withOpacity(0.3)),
                        ),

                        // GRID INFOMASI SINGKAT
                        ResponsiveBuilder(
                          mobileBuilder: (context, constraints) => _buildDetailsGrid(context, 2),
                          tabletBuilder: (context, constraints) => _buildDetailsGrid(context, 4),
                          desktopBuilder: (context, constraints) => _buildDetailsGrid(context, 4),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  // --- 2. KARTU RULES & SECURITY ---
                  Padding(
                    padding: const EdgeInsets.only(left: 8, bottom: 12),
                    child: Text('Security Features', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                  ),
                  Container(
                    decoration: _softCardDecoration(context),
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildSecurityRule(context, EvaIcons.cameraOutline, 'Proctoring Required', 'Scan the QR Code or enter the token to begin.'),

                        if (exam.enableSuspiciousProtection) _buildSecurityRule(context, EvaIcons.shieldOutline, 'Anti-Cheat Enabled', 'App switching is monitored. Disqualification occurs after ${exam.suspiciousTolerance} warnings.'),

                        if (exam.disableScreenCapture) _buildSecurityRule(context, EvaIcons.videoOffOutline, 'Screen Capture Disabled', 'Taking screenshots or screen recording is blocked and strictly prohibited.'),

                        if (exam.isRandomQuestion) _buildSecurityRule(context, EvaIcons.shuffle2Outline, 'Randomized Questions', 'The question order is randomized to prevent cheating.'),

                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          child: Divider(height: 1, color: Theme.of(context).dividerColor.withOpacity(0.3)),
                        ),

                        // Supported Platforms
                        Text('Supported Platforms', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                        const SizedBox(height: 16),
                        Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          children: exam.supportedPlatforms.map((platform) => _buildPlatformChip(context, platform)).toList(),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  // --- 3. KARTU HISTORY/ATTEMPTS ---
                  if (controller.isStudent) ...[
                    Padding(
                      padding: const EdgeInsets.only(left: 8, bottom: 12),
                      child: Text("Your Attempts", style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                    ),
                    if (controller.isFetchingResults.value)
                      const Center(
                        child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator()),
                      )
                    else if (controller.examResults.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(24),
                        decoration: _softCardDecoration(context),
                        child: Center(
                          child: Text("You haven't attempted this exam yet.", style: TextStyle(color: Theme.of(context).disabledColor)),
                        ),
                      )
                    else
                      ...controller.examResults.map((result) => _buildResultCard(context, result)),
                  ],

                  const SizedBox(height: 100), // Spasi scroll bawah
                ],
              ),
            ),
          ),
        );
      }),

      // --- 4. ACTION BUTTONS BOTTOM BAR ---
      bottomNavigationBar: Obx(() {
        if (controller.isLoading.value || controller.errorMessage.isNotEmpty || controller.exam.value == null) {
          return const SizedBox.shrink();
        }
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          decoration: BoxDecoration(
            color: Theme.of(context).scaffoldBackgroundColor,
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 20, offset: const Offset(0, -5))],
          ),
          child: SafeArea(
            child: controller.isStudent ? _buildStudentActionArea(context) : _buildTeacherAction(context),
          ),
        );
      }),
    );
  }

  // --- KOMPONEN BANTUAN UI ---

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
        _buildCompactInfo(EvaIcons.percentOutline, 'Pass: ${exam.passingGrade}%'),
        _buildCompactInfo(EvaIcons.questionMarkCircleOutline, '${exam.questions?.length ?? exam.numberOfQuestions ?? 0} Qs'),
        _buildCompactInfo(EvaIcons.repeatOutline, 'Max: ${exam.maxAttempts} Tries'),
      ],
    );
  }

  Widget _buildCompactInfo(IconData icon, String text) {
    return Row(
      children: [
        Icon(icon, size: 22, color: Theme.of(context).primaryColor),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  Widget _buildSecurityRule(BuildContext context, IconData icon, String title, String subtitle) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: Colors.orange.withOpacity(0.08), shape: BoxShape.circle),
            child: Icon(icon, size: 22, color: Colors.orange.shade700),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                const SizedBox(height: 4),
                Text(subtitle, style: TextStyle(color: Theme.of(context).disabledColor, height: 1.4, fontSize: 13)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlatformChip(BuildContext context, String platform) {
    IconData icon;
    Color color;

    switch (platform.toLowerCase()) {
      case 'web':
        icon = Icons.web;
        color = Colors.blue;
        break;
      case 'android':
        icon = Icons.android;
        color = Colors.green;
        break;
      case 'ios':
      case 'apple':
        icon = Icons.apple;
        color = Colors.grey.shade700;
        break;
      case 'windows':
        icon = EvaIcons.monitorOutline;
        color = Colors.lightBlue;
        break;
      default:
        icon = EvaIcons.hardDriveOutline;
        color = Colors.grey;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 6),
          Text(platform, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _buildResultCard(BuildContext context, ExamResultModel result) {
    final bool isCompleted = result.status == ExamResultStatus.submitted || result.status == ExamResultStatus.auto_submitted;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(20),
      decoration: _softCardDecoration(context),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    result.startAt != null ? DateFormat('dd MMM yyyy, HH:mm').format(result.startAt!.toDate()) : 'Unknown Date',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: isCompleted ? (result.passingStatus == ExamPassingStatus.passed ? AppTheme.successColor?.withOpacity(0.1) : AppTheme.red.withOpacity(0.1)) : Colors.orange.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      isCompleted ? (result.passingStatus == ExamPassingStatus.passed ? 'PASSED' : 'FAILED') : 'IN PROGRESS',
                      style: TextStyle(color: isCompleted ? (result.passingStatus == ExamPassingStatus.passed ? AppTheme.successColor : AppTheme.red) : Colors.orange, fontSize: 11, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
              if (isCompleted)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${result.markPercentage.toStringAsFixed(0)}%',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 22, color: Theme.of(context).primaryColor),
                    ),
                    Text('Final Score', style: TextStyle(fontSize: 11, color: Theme.of(context).disabledColor)),
                  ],
                ),
            ],
          ),
          if ((result.proctorMessage ?? '') != '')
            Container(
              margin: EdgeInsets.only(top: 10),
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.orange.withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  Icon(EvaIcons.alertTriangleOutline, size: 16, color: Colors.orange.shade800),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      result.proctorMessage,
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

  // ==========================================
  // WIDGET BANTUAN UNTUK INFORMASI STATUS
  // ==========================================
  Widget _buildInfoBox(IconData icon, Color color, String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              message,
              style: TextStyle(color: color, fontWeight: FontWeight.w500, fontSize: 13),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // ACTION AREA DENGAN FUTUREBUILDER & PLATFORM CHECKER
  // ==========================================
  Widget _buildStudentActionArea(BuildContext context) {
    final activeResult = controller.activeResult;
    final exam = controller.exam.value!;
    final relevantClasses = controller.myRelevantClassIds;

    // 1. Cek Dukungan Platform terlebih dahulu
    if (!_isPlatformSupported(exam.supportedPlatforms)) {
      return _buildInfoBox(EvaIcons.monitorOutline, AppTheme.red, "Your current device platform is not supported for this exam.");
    }

    // 2. Jika ada ujian yang tertunda (in-progress), tampilkan tombol Lanjutkan.
    if (activeResult != null) {
      return ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.orange.shade500,
          padding: const EdgeInsets.symmetric(vertical: 18),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          elevation: 0,
        ),
        onPressed: () => controller.continueExam(context, activeResult.id, activeResult.classroomId),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(EvaIcons.playCircleOutline, color: Colors.white),
            SizedBox(width: 8),
            Text(
              'Continue Exam',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
            ),
          ],
        ),
      );
    }

    // 3. Jika sudah mencapai batas maksimum percobaan
    if (!controller.canStartNew) {
      return _buildInfoBox(EvaIcons.alertCircleOutline, AppTheme.red, "Maximum attempts reached.");
    }

    // 4. Pengecekan Waktu Ujian Berdasarkan Internet Time (disimpan di _timeFuture)
    if (relevantClasses.isNotEmpty) {
      return FutureBuilder<DateTime>(
        future: _timeFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(8.0),
                child: CircularProgressIndicator(),
              ),
            );
          }

          final now = snapshot.data ?? DateTime.now();
          bool hasStarted = false;
          bool hasEnded = true;
          DateTime? earliestStart;

          for (var classId in relevantClasses) {
            final schedule = exam.classSchedules[classId];
            if (schedule != null) {
              if (now.isAfter(schedule.start)) hasStarted = true;
              if (now.isBefore(schedule.end)) hasEnded = false;

              if (earliestStart == null || schedule.start.isBefore(earliestStart)) {
                earliestStart = schedule.start;
              }
            }
          }

          // Jika belum mulai satupun
          if (!hasStarted && earliestStart != null) {
            String startDate = DateFormat('dd MMM yyyy, HH:mm').format(earliestStart);
            return _buildInfoBox(EvaIcons.clockOutline, Colors.blue, "Exam hasn't started yet.\nAvailable on $startDate");
          }

          // Jika seluruh jadwal di semua kelas sudah lewat (berakhir)
          if (hasEnded) {
            return _buildInfoBox(EvaIcons.closeCircleOutline, Colors.grey.shade600, "This exam has ended and is no longer available.");
          }

          // 5. Jika Sedang Aktif & Waktu Lolos Validasi (Tampilkan Tombol Start Normal)
          return Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest.withOpacity(0.3),
                    foregroundColor: Theme.of(context).textTheme.bodyLarge?.color,
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    elevation: 0,
                  ),
                  icon: const Icon(EvaIcons.keypadOutline, size: 20),
                  label: const Text('Manual Token', style: TextStyle(fontWeight: FontWeight.bold)),
                  onPressed: () => _handleStudentAction(context, (cId) => _openManualEntry(context, cId)),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Theme.of(context).primaryColor,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    elevation: 0,
                  ),
                  icon: const Icon(Icons.qr_code_scanner, size: 22),
                  label: const Text('Scan QR', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  onPressed: () => _handleStudentAction(context, (cId) => _openBarcodeScanner(context, cId)),
                ),
              ),
            ],
          );
        },
      );
    } else {
      // Tidak dimasukkan ke jadwal manapun
      return _buildInfoBox(EvaIcons.slashOutline, Colors.grey.shade600, "You don't have a schedule for this exam.");
    }
  }

  Widget _buildTeacherAction(BuildContext context) {
    return ElevatedButton.icon(
      style: ElevatedButton.styleFrom(
        backgroundColor: Theme.of(context).primaryColor,
        padding: const EdgeInsets.symmetric(vertical: 18),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        elevation: 0,
      ),
      onPressed: () => AppRoutes.pushGlobalScreen(child: ExamMonitorScreen(examId: widget.examId)),
      icon: const Icon(EvaIcons.gridOutline, color: Colors.white),
      label: Text(
        AppHelper.translate('monitor_exam').toTitleCase(),
        style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 16),
      ),
    );
  }
}
