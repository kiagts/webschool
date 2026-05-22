import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/features/backend/online_exam/views/exam_monitor_screen.dart';
import 'package:skulhub/features/backend/online_exam/views/exam_result_statistic_screen.dart';
import 'package:universal_platform/universal_platform.dart';
import 'package:skulhub/config/themes/app_theme.dart';
import 'package:skulhub/models/online_exam/exam_result_model.dart';
import 'package:skulhub/models/user/user_model.dart'; // <-- IMPORT BARU UNTUK DUMMY STUDENT
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/app_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import '../controllers/online_exam_detail_controller.dart';
// <-- Pastikan import file exam_player_screen.dart

const Color pastelGreen = Color(0xFF81C784);

class OnlineExamDetailScreen extends StatefulWidget {
  final String examId;
  const OnlineExamDetailScreen({super.key, required this.examId});

  @override
  State<OnlineExamDetailScreen> createState() => _OnlineExamDetailScreenState();
}

class _OnlineExamDetailScreenState extends State<OnlineExamDetailScreen> {
  late OnlineExamDetailController controller;
  late Future<DateTime> _timeFuture;

  @override
  void initState() {
    super.initState();
    controller = Get.put(OnlineExamDetailController(examId: widget.examId), tag: widget.examId);
    _timeFuture = AppService.getInternetTime().then((value) => value ?? DateTime.now());
  }

  @override
  void dispose() {
    Get.delete<OnlineExamDetailController>(tag: widget.examId);
    super.dispose();
  }

  bool _isPlatformSupported(List<String> supportedPlatforms) {
    if (supportedPlatforms.isEmpty) return true;

    for (String p in supportedPlatforms) {
      String platform = p.toLowerCase();
      if (platform == 'web' && UniversalPlatform.isWeb) return true;
      if (platform == 'android' && UniversalPlatform.isAndroid) return true;
      if ((platform == 'ios' || platform == 'apple') && UniversalPlatform.isIOS) return true;
      if (platform == 'windows' && UniversalPlatform.isWindows) return true;
      if (platform == 'macos' && UniversalPlatform.isMacOS) return true;
      if (platform == 'linux' && UniversalPlatform.isLinux) return true;
    }
    return false;
  }

  void _openBarcodeScanner(BuildContext context, String classroomId, {String? examResultId}) async {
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
      if (!context.mounted) return;
      controller.verifyBarcodeAndStartExam(context, result, classroomId, examResultId: examResultId);
    }
  }

  void _openManualEntry(BuildContext context, String classroomId, {String? examResultId}) {
    final TextEditingController tokenController = TextEditingController();
    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: const Text('Enter Exam Token', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
          content: TextField(
            controller: tokenController,
            decoration: InputDecoration(
              hintText: 'Type token provided by proctor',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
              filled: true,
              fillColor: Theme.of(context).colorScheme.surfaceContainerHighest.withOpacity(0.5),
              prefixIcon: const Icon(EvaIcons.keypadOutline),
            ),
          ),
          actionsPadding: const EdgeInsets.only(right: 16, bottom: 16),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(context).primaryColor,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                elevation: 0,
              ),
              onPressed: () {
                final code = tokenController.text.trim();
                if (code.isNotEmpty) {
                  Navigator.pop(dialogContext);
                  controller.verifyBarcodeAndStartExam(context, code, classroomId, examResultId: examResultId);
                }
              },
              child: const Text('Submit', style: TextStyle(fontWeight: FontWeight.bold)),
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
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text("Select Your Class", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            ...relevantClasses.map(
              (classId) => Padding(
                padding: const EdgeInsets.only(bottom: 8.0),
                child: ListTile(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  tileColor: Theme.of(context).primaryColor.withOpacity(0.05),
                  title: Text(controller.getClassName(classId), style: const TextStyle(fontWeight: FontWeight.w600)),
                  trailing: Icon(EvaIcons.arrowForwardOutline, color: Theme.of(context).primaryColor),
                  onTap: () async {
                    Navigator.pop(ctx);
                    final isValid = await controller.validateExamAvailability(context, classId);
                    if (isValid && context.mounted) onSelected(classId);
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  BoxDecoration _softCardDecoration(BuildContext context) {
    return BoxDecoration(
      color: Theme.of(context).cardColor,
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.1), width: 1),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withOpacity(0.02),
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
        scrolledUnderElevation: 0,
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
            constraints: const BoxConstraints(maxWidth: 900),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(15),
              physics: const BouncingScrollPhysics(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // --- 1. KARTU INFO UTAMA & ACTION AREA ---
                  Container(
                    decoration: _softCardDecoration(context),
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(color: Theme.of(context).primaryColor.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
                          child: Text(
                            controller.getSubjectName(),
                            style: TextStyle(color: Theme.of(context).primaryColor, fontWeight: FontWeight.bold, fontSize: 12, letterSpacing: 0.5),
                          ),
                        ),
                        const SizedBox(height: 16),

                        Hero(
                          tag: 'exam-title-${exam.id}',
                          flightShuttleBuilder: (flightContext, animation, flightDirection, fromHeroContext, toHeroContext) {
                            return DefaultTextStyle(
                              style: DefaultTextStyle.of(toHeroContext).style,
                              child: toHeroContext.widget,
                            );
                          },
                          child: Text(exam.title, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800, height: 1.3)),
                        ),

                        if (exam.description != null && exam.description!.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Text(exam.description!, style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 13, height: 1.5)),
                        ],

                        ResponsiveBuilder(
                          mobileBuilder: (context, constraints) => _buildDetailsGrid(context, 2),
                          tabletBuilder: (context, constraints) => _buildDetailsGrid(context, 4),
                          desktopBuilder: (context, constraints) => _buildDetailsGrid(context, 4),
                        ),

                        Align(
                          alignment: Alignment.centerRight,
                          child: controller.isStudent ? _buildStudentActionArea(context) : _buildTeacherAction(context),
                        ),
                      ],
                    ),
                  ).animate().fade(duration: 400.ms).slideY(begin: 0.05, curve: Curves.easeOutQuart),

                  // --- 2. KARTU STATISTICS (UNTUK TEACHER/ADMIN) ---
                  if (!controller.isStudent) ...[
                    const SizedBox(height: 24),
                    _buildTeacherStatistics(context).animate().fade(delay: 50.ms, duration: 400.ms).slideY(begin: 0.05, curve: Curves.easeOutQuart),
                  ],

                  const SizedBox(height: 24),

                  // --- 3. KARTU RULES & SECURITY ---
                  Padding(
                    padding: const EdgeInsets.only(left: 8, bottom: 12),
                    child: Text('Security & Rules', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                  ).animate().fade(delay: 100.ms),

                  Container(
                    decoration: _softCardDecoration(context),
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildSecurityRule(context, EvaIcons.cameraOutline, 'Proctoring Required', 'Scan the QR Code or enter the token to begin.', AppTheme.blue),
                        if (exam.enableSuspiciousProtection) _buildSecurityRule(context, EvaIcons.shieldOutline, 'Anti-Cheat Enabled', 'App switching is monitored. Disqualification occurs after ${exam.suspiciousTolerance} warnings.', Colors.orange),
                        if (exam.disableScreenCapture) _buildSecurityRule(context, EvaIcons.videoOffOutline, 'Screen Capture Disabled', 'Taking screenshots or screen recording is blocked and strictly prohibited.', AppTheme.red),
                        if (exam.isRandomQuestion) _buildSecurityRule(context, EvaIcons.shuffle2Outline, 'Randomized Questions', 'The question order is randomized to prevent cheating.', Colors.purple),

                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          child: Divider(height: 1, color: Theme.of(context).dividerColor.withOpacity(0.2)),
                        ),

                        const Text('Supported Platforms', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                        const SizedBox(height: 16),
                        Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          children: exam.supportedPlatforms.map((platform) => _buildPlatformChip(context, platform)).toList(),
                        ),
                      ],
                    ),
                  ).animate().fade(delay: 150.ms, duration: 400.ms).slideY(begin: 0.05, curve: Curves.easeOutQuart),

                  const SizedBox(height: 24),

                  // --- 4. KARTU HISTORY/ATTEMPTS (STUDENT ONLY) ---
                  if (controller.isStudent) ...[
                    Padding(
                      padding: const EdgeInsets.only(left: 8, bottom: 12),
                      child: Text("Your Attempts", style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                    ).animate().fade(delay: 200.ms),

                    if (controller.isFetchingResults.value)
                      const Center(
                        child: Padding(
                          padding: EdgeInsets.all(16),
                          child: SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(),
                          ),
                        ),
                      )
                    else if (controller.examResults.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(32),
                        decoration: _softCardDecoration(context),
                        child: Center(
                          child: Column(
                            children: [
                              Icon(EvaIcons.inboxOutline, size: 48, color: Theme.of(context).disabledColor.withOpacity(0.5)),
                              const SizedBox(height: 12),
                              Text(
                                "You haven't attempted this exam yet.",
                                style: TextStyle(color: Theme.of(context).disabledColor, fontWeight: FontWeight.w500),
                              ),
                            ],
                          ),
                        ),
                      ).animate().fade(delay: 250.ms)
                    else
                      ...controller.examResults.asMap().entries.map((entry) {
                        return _buildResultCard(context, entry.value).animate().fade(delay: (300 + (entry.key * 50)).ms).slideY(begin: 0.05);
                      }),
                  ],

                  // --- 5. LEADERBOARD SECTION ---
                  const SizedBox(height: 32),
                  _buildLeaderboardSection(context),
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ),
        );
      }),
    );
  }

  // ==========================================
  // LEADERBOARD & PODIUM WIDGETS
  // ==========================================
  Widget _buildLeaderboardSection(BuildContext context) {
    return Obx(() {
      if (controller.isLeaderboardLoading.value) {
        return Container(
          decoration: _softCardDecoration(context),
          padding: const EdgeInsets.all(32),
          child: const Center(child: CircularProgressIndicator()),
        );
      }

      final allItems = controller.leaderboard;
      if (allItems.isEmpty) {
        return const SizedBox.shrink();
      }

      final currentUser = controller.userController.userData.value;

      // Separate Top 3 (Podium) and 4-10 (List)
      final podiumItems = allItems.take(3).toList();
      final restOfTop10 = allItems.skip(3).take(7).toList();

      // Check if student is outside top 10
      LeaderboardItem? myItemOutsideTop10;
      if (controller.isStudent) {
        // PERUBAHAN: Gunakan item.result.studentId
        final myIndex = allItems.indexWhere((i) => i.result.studentId == currentUser?.id);
        if (myIndex >= 10) {
          myItemOutsideTop10 = allItems[myIndex];
        }
      }

      return Container(
        decoration: _softCardDecoration(context),
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(EvaIcons.awardOutline, color: Colors.orange.shade500),
                const SizedBox(width: 8),
                Text(
                  'Top Performers',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 24),

            // --- 1. PODIUM (Top 3) ---
            _buildPodium(context, podiumItems),
            const SizedBox(height: 16),

            // --- 2. REST OF TOP 10 ---
            if (restOfTop10.isNotEmpty)
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: restOfTop10.length,
                separatorBuilder: (context, index) => Divider(color: Theme.of(context).dividerColor.withOpacity(0.1), height: 1),
                itemBuilder: (context, index) {
                  return _buildLeaderboardRow(context, restOfTop10[index]);
                },
              ),

            // --- 3. MY SPECIFIC RANK (If outside Top 10) ---
            if (myItemOutsideTop10 != null) ...[
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Center(
                  child: Text('• • •', style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 24, letterSpacing: 4)),
                ),
              ),
              _buildLeaderboardRow(context, myItemOutsideTop10),
            ],

            // --- 4. SHOW FULL LIST BUTTON (Teacher/Admin Only) ---
            if (!controller.isStudent && allItems.length > 10) ...[
              SizedBox(
                width: double.infinity,
                child: TextButton(
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest.withOpacity(0.3),
                  ),
                  onPressed: () => _showFullLeaderboardBottomSheet(context, allItems),
                  child: const Text('Show Full Leaderboard', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ],
        ),
      ).animate().fade(delay: 400.ms).slideY(begin: 0.05);
    });
  }

  // --- PODIUM BUILDER ---
  Widget _buildPodium(BuildContext context, List<LeaderboardItem> top3) {
    if (top3.isEmpty) return const SizedBox.shrink();

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (top3.length > 1) Expanded(child: _buildPodiumStep(context, top3[1], 120, Colors.grey.shade400, '2')),
        if (top3.isNotEmpty) Expanded(child: _buildPodiumStep(context, top3[0], 150, Colors.amber.shade400, '1')),
        if (top3.length > 2) Expanded(child: _buildPodiumStep(context, top3[2], 100, Colors.brown.shade400, '3')),
      ],
    );
  }

  Widget _buildPodiumStep(BuildContext context, LeaderboardItem item, double height, Color medalColor, String rankText) {
    final currentUser = controller.userController.userData.value;

    // PERUBAHAN: Gunakan item.result untuk semua identitas siswa
    final bool isMe = item.result.studentId == currentUser?.id;
    final bool hideScore = controller.isStudent && !isMe;

    // Fallback nama dan nama kelas
    final String actualName = item.result.studentName.isNotEmpty ? item.result.studentName : 'Unknown';
    final String actualClass = item.result.classroomName.isNotEmpty ? item.result.classroomName : controller.getClassName(item.result.classroomId);

    final String displayName = isMe ? "You" : actualName.split(' ').first;
    final double avatarSize = rankText == '1' ? 48 : 40;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: controller.isStudent ? null : () => _showTeacherActionForStudent(context, item),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              // Avatar (Diambil dari Result)
              ImageWidget(
                width: avatarSize,
                height: avatarSize,
                imageUrl: item.result.studentImage,
                borderRadius: avatarSize / 2,
                bgColor: AppHelper.getBgImageColor(item.result.studentId),
                initial: AppHelper.getInitials(displayName),
                initialFontSize: rankText == '1' ? 20 : 16,
              ),
              const SizedBox(height: 8),

              // Name
              Text(
                displayName,
                style: TextStyle(fontWeight: isMe ? FontWeight.w900 : FontWeight.w600, fontSize: 13),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),

              // Class Name (Diambil dari Result)
              Text(
                actualClass,
                style: TextStyle(fontSize: 10, color: Theme.of(context).disabledColor, fontWeight: FontWeight.w500),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),

              const SizedBox(height: 4),

              // Score
              if (!hideScore)
                Text(
                  item.result.markPercentage.toStringAsFixed(0),
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: Theme.of(context).primaryColor),
                )
              else
                Icon(EvaIcons.lockOutline, size: 12, color: Theme.of(context).disabledColor),

              const SizedBox(height: 8),

              // Podium Block
              Container(
                height: height,
                width: double.infinity,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [medalColor.withOpacity(0.4), medalColor.withOpacity(0.1)],
                  ),
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
                  border: Border.all(color: medalColor.withOpacity(0.5), width: 1.5),
                ),
                child: Center(
                  child: Text(
                    rankText,
                    style: TextStyle(fontSize: 32, fontWeight: FontWeight.w900, color: medalColor.withOpacity(0.5)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // --- LIST ROW BUILDER ---
  Widget _buildLeaderboardRow(BuildContext context, LeaderboardItem item) {
    final currentUser = controller.userController.userData.value;

    // PERUBAHAN: Gunakan data dari Result
    final bool isMe = item.result.studentId == currentUser?.id;
    final bool hideScore = controller.isStudent && !isMe;

    // Fallback nama dan kelas
    final String actualName = item.result.studentName.isNotEmpty ? item.result.studentName : 'Unknown Student';
    final String actualClass = item.result.classroomName.isNotEmpty ? item.result.classroomName : controller.getClassName(item.result.classroomId);

    final String displayName = isMe ? "You" : actualName;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: controller.isStudent ? null : () => _showTeacherActionForStudent(context, item),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
          decoration: isMe
              ? BoxDecoration(
                  color: Theme.of(context).primaryColor.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Theme.of(context).primaryColor.withOpacity(0.3)),
                )
              : null,
          child: Row(
            children: [
              SizedBox(
                width: 32,
                child: Center(
                  child: Text(
                    '${item.rank}',
                    style: TextStyle(fontWeight: FontWeight.bold, color: Theme.of(context).disabledColor, fontSize: 14),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              ImageWidget(
                width: 32,
                height: 32,
                imageUrl: item.result.studentImage,
                borderRadius: 16,
                bgColor: AppHelper.getBgImageColor(item.result.studentId),
                initial: AppHelper.getInitials(displayName),
                initialFontSize: 12,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      displayName,
                      style: TextStyle(fontWeight: isMe ? FontWeight.bold : FontWeight.w600, color: isMe ? Theme.of(context).primaryColor : null),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      actualClass,
                      style: TextStyle(fontSize: 11, color: Theme.of(context).disabledColor),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              if (hideScore)
                Row(
                  children: [
                    Icon(EvaIcons.lockOutline, size: 14, color: Theme.of(context).disabledColor),
                    const SizedBox(width: 4),
                    Text(
                      'Hidden',
                      style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ],
                )
              else
                Row(
                  children: [
                    Text(
                      item.result.markPercentage.toStringAsFixed(0),
                      style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: isMe ? Theme.of(context).primaryColor : null),
                    ),
                    if (!controller.isStudent) ...[
                      const SizedBox(width: 8),
                      Icon(EvaIcons.arrowIosForwardOutline, size: 16, color: Theme.of(context).disabledColor.withOpacity(0.5)),
                    ],
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  // --- TEACHER ACTIONS ---
  void _showTeacherActionForStudent(BuildContext context, LeaderboardItem item) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) {
        final timeMins = (item.result.timeSpentSeconds / 60).floor();
        final timeSecs = item.result.timeSpentSeconds % 60;
        final hasViolations = item.result.suspiciousAttempts > 0;

        // Dapatkan nama dari Result
        final String actualName = item.result.studentName.isNotEmpty ? item.result.studentName : 'Unknown Student';

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 24),
                    decoration: BoxDecoration(
                      color: Theme.of(context).dividerColor.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                Text(actualName, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text(
                  'Performance Details',
                  style: TextStyle(color: Theme.of(context).disabledColor, fontWeight: FontWeight.w600, fontSize: 13),
                ),
                const SizedBox(height: 24),

                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceContainerHighest.withOpacity(0.3),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.1)),
                  ),
                  child: Column(
                    children: [
                      _buildDetailRow(context, 'Final Score', '${item.result.markPercentage.toStringAsFixed(1)}', EvaIcons.percentOutline, Theme.of(context).primaryColor),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Divider(height: 1, color: Theme.of(context).dividerColor.withOpacity(0.1)),
                      ),
                      _buildDetailRow(context, 'Time Spent', '${timeMins}m ${timeSecs}s', EvaIcons.clockOutline, Colors.orange.shade600),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Divider(height: 1, color: Theme.of(context).dividerColor.withOpacity(0.1)),
                      ),
                      _buildDetailRow(context, 'Suspicious Attempts', '${item.result.suspiciousAttempts}', EvaIcons.shieldOutline, hasViolations ? Colors.red.shade600 : pastelGreen),
                    ],
                  ),
                ),

                const SizedBox(height: 24),

                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: Theme.of(context).primaryColor.withOpacity(0.1),
                      foregroundColor: Theme.of(context).primaryColor,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      elevation: 0,
                    ),
                    icon: const Icon(EvaIcons.pieChartOutline),
                    label: const Text('View Full Statistics', style: TextStyle(fontWeight: FontWeight.bold)),
                    onPressed: () {
                      Navigator.pop(ctx);

                      // PERUBAHAN: Buat Dummy UserModel menggunakan data Result denormalisasi
                      // untuk di-passing ke Screen Analitik Guru agar tidak terjadi error
                      final dummyStudent = UserModel(
                        id: item.result.studentId,
                        name: item.result.studentName,
                        image: item.result.studentImage,
                      );

                      AppRoutes.pushGlobalScreen(
                        child: ExamResultStatisticScreen(result: item.result, student: dummyStudent),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildDetailRow(BuildContext context, String label, String value, IconData icon, Color color) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 16, color: color),
        ),
        const SizedBox(width: 12),
        Text(
          label,
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Theme.of(context).disabledColor),
        ),
        const Spacer(),
        Text(
          value,
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: color),
        ),
      ],
    );
  }

  void _showFullLeaderboardBottomSheet(BuildContext context, List<LeaderboardItem> items) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) {
        return DraggableScrollableSheet(
          initialChildSize: 0.7,
          minChildSize: 0.5,
          maxChildSize: 0.95,
          expand: false,
          builder: (context, scrollController) {
            return Column(
              children: [
                Container(
                  margin: const EdgeInsets.only(top: 12, bottom: 8),
                  height: 4,
                  width: 40,
                  decoration: BoxDecoration(
                    color: Theme.of(context).dividerColor.withOpacity(0.3),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Text("Full Leaderboard", style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
                ),
                Expanded(
                  child: ListView.separated(
                    controller: scrollController,
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                    itemCount: items.length,
                    separatorBuilder: (context, index) => Divider(color: Theme.of(context).dividerColor.withOpacity(0.1)),
                    itemBuilder: (context, index) {
                      return _buildLeaderboardRow(context, items[index]);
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
  // EXISTING WIDGETS
  // ==========================================

  Widget _buildTeacherStatistics(BuildContext context) {
    return Obx(() {
      if (controller.isStatsLoading.value) {
        return Container(
          decoration: _softCardDecoration(context),
          padding: const EdgeInsets.all(32),
          child: const Center(child: CircularProgressIndicator()),
        );
      }

      if (controller.totalStudents.value == 0) {
        return const SizedBox.shrink();
      }

      final total = controller.totalStudents.value;
      final submitted = controller.submittedCount.value;
      final working = controller.workingCount.value;
      final missing = controller.missingCount.value;

      final submittedPct = total > 0 ? (submitted / total) * 100 : 0.0;

      return Container(
        decoration: _softCardDecoration(context),
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Live Statistics Overview',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(color: pastelGreen.withOpacity(0.1), borderRadius: BorderRadius.circular(6)),
                  child: Text(
                    '${submittedPct.toStringAsFixed(1)}% Done',
                    style: const TextStyle(color: pastelGreen, fontSize: 11, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: total > 0 ? (submitted / total) : 0,
                minHeight: 8,
                backgroundColor: Theme.of(context).dividerColor.withOpacity(0.1),
                color: pastelGreen,
              ),
            ),
            const SizedBox(height: 20),

            ResponsiveBuilder(
              mobileBuilder: (context, constraints) => _buildStatsRow(context, total, submitted, working, missing, 2),
              tabletBuilder: (context, constraints) => _buildStatsRow(context, total, submitted, working, missing, 4),
              desktopBuilder: (context, constraints) => _buildStatsRow(context, total, submitted, working, missing, 4),
            ),
          ],
        ),
      );
    });
  }

  Widget _buildStatsRow(BuildContext context, int total, int submitted, int working, int missing, int crossAxisCount) {
    return StaggeredGrid.count(
      crossAxisCount: crossAxisCount,
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      children: [
        _buildStatBox(context, 'Total', total.toString(), EvaIcons.peopleOutline, Theme.of(context).primaryColor),
        _buildStatBox(context, 'Submitted', submitted.toString(), EvaIcons.checkmarkCircle2Outline, pastelGreen),
        _buildStatBox(context, 'Working', working.toString(), EvaIcons.edit2Outline, Colors.blue.shade400),
        _buildStatBox(context, 'Missing', missing.toString(), EvaIcons.clockOutline, Colors.grey.shade500),
      ],
    );
  }

  Widget _buildStatBox(BuildContext context, String label, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.15)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: color),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(fontSize: 11, color: color.withOpacity(0.8), fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            value,
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: color),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailsGrid(BuildContext context, int crossAxisCount) {
    final exam = controller.exam.value!;
    return GridView.count(
      shrinkWrap: true,
      crossAxisCount: crossAxisCount,
      crossAxisSpacing: 16,
      mainAxisSpacing: 16,
      childAspectRatio: ResponsiveBuilder.isMobile(context) ? 1.8 : 1.8,
      physics: const NeverScrollableScrollPhysics(),
      children: [
        _buildMetricBox(EvaIcons.clockOutline, '${exam.durationMinutes} Mins', 'Duration'),
        _buildMetricBox(EvaIcons.percentOutline, '${exam.passingGrade}%', 'Pass Mark'),
        _buildMetricBox(EvaIcons.questionMarkCircleOutline, '${exam.questions?.length ?? exam.numberOfQuestions ?? 0}', 'Questions'),
        _buildMetricBox(EvaIcons.repeatOutline, '${exam.maxAttempts}', 'Max Attempts'),
      ],
    );
  }

  Widget _buildMetricBox(IconData icon, String value, String label) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest.withOpacity(0.3),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: Theme.of(context).primaryColor),
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(fontSize: 12, color: Theme.of(context).disabledColor, fontWeight: FontWeight.w600),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(value, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        ],
      ),
    );
  }

  Widget _buildSecurityRule(BuildContext context, IconData icon, String title, String subtitle, Color accentColor) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: accentColor.withOpacity(isDark ? 0.2 : 0.1), borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, size: 22, color: accentColor),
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

    switch (platform.toLowerCase()) {
      case 'web':
        icon = Icons.web;
        break;
      case 'android':
        icon = Icons.android;
        break;
      case 'ios':
      case 'apple':
        icon = Icons.apple;
        break;
      case 'windows':
        icon = EvaIcons.monitorOutline;
        break;
      default:
        icon = EvaIcons.hardDriveOutline;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest.withOpacity(0.4),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: Theme.of(context).textTheme.bodyLarge?.color),
          const SizedBox(width: 6),
          Text(platform, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _buildResultCard(BuildContext context, ExamResultModel result) {
    final bool isCompleted = result.status == ExamResultStatus.submitted || result.status == ExamResultStatus.auto_submitted || result.status == ExamResultStatus.suspended;

    Color statusColor = Colors.orange;
    String statusText = 'IN PROGRESS';

    if (result.status == ExamResultStatus.suspended) {
      statusColor = AppTheme.red; // Menggunakan warna merah
      statusText = 'SUSPENDED';
    } else if (isCompleted) {
      if (result.passingStatus == ExamPassingStatus.passed) {
        statusColor = AppTheme.successColor ?? Colors.green;
        statusText = 'PASSED';
      } else {
        statusColor = AppTheme.red;
        statusText = 'FAILED';
      }
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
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
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: statusColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      statusText,
                      style: TextStyle(color: statusColor, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 0.5),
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
                      style: TextStyle(fontWeight: FontWeight.w900, fontSize: 24, color: Theme.of(context).primaryColor),
                    ),
                    Text(
                      'Final Score',
                      style: TextStyle(fontSize: 11, color: Theme.of(context).disabledColor, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
            ],
          ),
          if ((result.proctorMessage ?? '') != '')
            Container(
              margin: const EdgeInsets.only(top: 16),
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.orange.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.orange.withOpacity(0.2)),
              ),
              child: Row(
                children: [
                  Icon(EvaIcons.alertTriangleOutline, size: 18, color: Colors.orange.shade800),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      result.proctorMessage!,
                      style: TextStyle(fontSize: 13, color: Colors.orange.shade800, fontWeight: FontWeight.w600, height: 1.4),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildInfoBox(IconData icon, Color color, String message) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              message,
              style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStudentActionArea(BuildContext context) {
    final activeResult = controller.activeResult;
    final exam = controller.exam.value!;
    final relevantClasses = controller.myRelevantClassIds;

    if (!_isPlatformSupported(exam.supportedPlatforms)) {
      return _buildInfoBox(EvaIcons.monitorOutline, AppTheme.red, "Your device platform is not supported.");
    }

    if (activeResult != null) {
      return Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).primaryColor.withOpacity(0.1),
              foregroundColor: Theme.of(context).primaryColor,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              elevation: 0,
            ),
            icon: const Icon(EvaIcons.keypadOutline, size: 20),
            label: const Text('Token (Continue)', style: TextStyle(fontWeight: FontWeight.bold)),
            onPressed: () async {
              final isValid = await controller.validateExamAvailability(context, activeResult.classroomId);
              if (isValid && context.mounted) {
                _openManualEntry(context, activeResult.classroomId, examResultId: activeResult.id);
              }
            },
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.orange.shade600,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              elevation: 0,
            ),
            icon: const Icon(Icons.qr_code_scanner, size: 20),
            label: const Text('Scan QR (Continue)', style: TextStyle(fontWeight: FontWeight.bold)),
            onPressed: () async {
              final isValid = await controller.validateExamAvailability(context, activeResult.classroomId);
              if (isValid && context.mounted) {
                _openBarcodeScanner(context, activeResult.classroomId, examResultId: activeResult.id);
              }
            },
          ),
        ],
      );
    }

    if (!controller.canStartNew) {
      return _buildInfoBox(EvaIcons.alertCircleOutline, AppTheme.red, "Maximum attempts reached.");
    }

    if (relevantClasses.isNotEmpty) {
      return FutureBuilder<DateTime>(
        future: _timeFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const SizedBox(
              height: 20,
              width: 20,
              child: CircularProgressIndicator(),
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

          if (!hasStarted && earliestStart != null) {
            String startDate = DateFormat('dd MMM yyyy, HH:mm').format(earliestStart);
            return _buildInfoBox(EvaIcons.clockOutline, Colors.blue, "Available on $startDate");
          }

          if (hasEnded) {
            return _buildInfoBox(EvaIcons.closeCircleOutline, Colors.grey.shade600, "This exam has ended.");
          }

          return Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: Theme.of(context).primaryColor.withOpacity(0.1),
                  foregroundColor: Theme.of(context).primaryColor,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  elevation: 0,
                ),
                icon: const Icon(EvaIcons.keypadOutline, size: 20),
                label: const Text('Manual Token', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
                onPressed: () => _handleStudentAction(context, (cId) => _openManualEntry(context, cId)),
              ),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: Theme.of(context).primaryColor,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  elevation: 0,
                ),
                icon: const Icon(Icons.qr_code_scanner, size: 20),
                label: const Text('Scan QR', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
                onPressed: () => _handleStudentAction(context, (cId) => _openBarcodeScanner(context, cId)),
              ),
            ],
          );
        },
      );
    } else {
      return _buildInfoBox(EvaIcons.slashOutline, Colors.grey.shade600, "You don't have a schedule for this exam.");
    }
  }

  Widget _buildTeacherAction(BuildContext context) {
    return FilledButton.icon(
      style: FilledButton.styleFrom(
        backgroundColor: Theme.of(context).primaryColor,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        elevation: 0,
      ),
      onPressed: () => AppRoutes.pushGlobalScreen(child: ExamMonitorScreen(examId: widget.examId)),
      icon: const Icon(EvaIcons.gridOutline, color: Colors.white),
      label: Text(
        AppHelper.translate('monitor_exam').toTitleCase(),
        style: const TextStyle(fontWeight: FontWeight.w600, color: Colors.white, fontSize: 13),
      ),
    );
  }
}
