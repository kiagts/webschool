import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/features/backend/online_exam/views/exam_monitor_screen.dart';
import 'package:skulhub/models/online_exam/exam_result_model.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:universal_platform/universal_platform.dart';

import '../components/exam_leaderboard_section.dart';
import '../controllers/online_exam_detail_controller.dart';

class OnlineExamDetailScreen extends StatefulWidget {
  final String examId;
  const OnlineExamDetailScreen({super.key, required this.examId});

  @override
  State<OnlineExamDetailScreen> createState() => _OnlineExamDetailScreenState();
}

class _OnlineExamDetailScreenState extends State<OnlineExamDetailScreen> with SingleTickerProviderStateMixin {
  late OnlineExamDetailController controller;
  late TabController _tabController;

  final Color _primarySoft = const Color(0xFF5B8DEF);

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _scaffoldBg => Theme.of(context).scaffoldBackgroundColor;
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.06) : Theme.of(context).dividerColor.withOpacity(0.08);
  Color get _textMain => Theme.of(context).colorScheme.onSurface;
  Color get _textSub => Theme.of(context).colorScheme.onSurface.withOpacity(0.55);

  @override
  void initState() {
    super.initState();
    controller = Get.put(OnlineExamDetailController(examId: widget.examId), tag: widget.examId);

    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (_tabController.index == 1) {
        controller.fetchLeaderboardIfNeeded();
      }
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    Get.delete<OnlineExamDetailController>(tag: widget.examId);
    super.dispose();
  }

  bool _isPlatformSupported(List<String> supportedPlatforms) {
    if (supportedPlatforms.isEmpty) return true;

    for (String p in supportedPlatforms) {
      String platform = p.toLowerCase();
      if (platform.contains('web') && UniversalPlatform.isWeb) return true;
      if (platform.contains('android') && UniversalPlatform.isAndroid) return true;
      if ((platform.contains('ios') || platform.contains('apple')) && UniversalPlatform.isIOS) {
        return true;
      }
      if (platform.contains('windows') && UniversalPlatform.isWindows) return true;
      if (platform.contains('macos') && UniversalPlatform.isMacOS) return true;
      if (platform.contains('linux') && UniversalPlatform.isLinux) return true;
    }
    return false;
  }

  void _openBarcodeScanner(
    BuildContext context,
    String classroomId, {
    String? examResultId,
  }) async {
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
            title: Text(
              AppHelper.translate("scan_qr_code"),
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
            ),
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
                    border: Border.all(
                      color: Theme.of(context).primaryColor.withOpacity(0.8),
                      width: 4,
                    ),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Center(
                    child: Text(
                      AppHelper.translate("point_qr_here"),
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.7),
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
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
                      icon: const Icon(Icons.flash_on, color: Colors.white, size: 28),
                      onPressed: () => scannerController.toggleTorch(),
                    ),
                    const SizedBox(width: 40),
                    IconButton(
                      icon: const Icon(Icons.flip_camera_ios, color: Colors.white, size: 28),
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
      controller.startExam(context, classroomId, examResultId: examResultId, enteredToken: result);
    }
  }

  void _openManualEntry(BuildContext context, String classroomId, {String? examResultId}) {
    final TextEditingController tokenController = TextEditingController();
    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Text(
            AppHelper.translate("exam_token"),
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
          ),
          content: SizedBox(
            height: 46,
            child: TextField(
              controller: tokenController,
              textAlignVertical: TextAlignVertical.center,
              style: const TextStyle(fontSize: 13.5),
              onSubmitted: (val) {
                final code = val.trim();
                if (code.isNotEmpty) {
                  Navigator.pop(dialogContext);
                  controller.startExam(
                    context,
                    classroomId,
                    examResultId: examResultId,
                    enteredToken: code,
                  );
                }
              },
              decoration: InputDecoration(
                hintText: AppHelper.translate("enter_exam_token_hint"),
                hintStyle: TextStyle(fontSize: 13, color: Theme.of(context).disabledColor),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                filled: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 0),
                fillColor: Theme.of(context).colorScheme.surfaceContainerHighest.withOpacity(0.5),
                prefixIcon: const Icon(EvaIcons.keypadOutline, size: 18),
              ),
            ),
          ),
          actionsPadding: const EdgeInsets.all(16),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              style: TextButton.styleFrom(minimumSize: const Size(80, 44)),
              child: Text(
                AppHelper.translate("cancel_id"),
                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
              ),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(context).primaryColor,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                elevation: 0,
                minimumSize: const Size(100, 44),
              ),
              onPressed: () {
                final code = tokenController.text.trim();
                if (code.isNotEmpty) {
                  Navigator.pop(dialogContext);
                  controller.startExam(
                    context,
                    classroomId,
                    examResultId: examResultId,
                    enteredToken: code,
                  );
                }
              },
              child: Text(
                AppHelper.translate("send_id"),
                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
              ),
            ),
          ],
        );
      },
    );
  }

  void _handleStudentAction(BuildContext context, Function(String) onSelected) {
    final relevantClasses = controller.myRelevantClassIds;

    if (relevantClasses.isEmpty) {
      AppSnackbar.error(context, AppHelper.translate("not_registered_in_class_for_exam"));
      return;
    }

    if (relevantClasses.length == 1) {
      final classId = relevantClasses.first;
      final isValid = controller.validateExamAvailability(context, classId);
      if (isValid) onSelected(classId);
      return;
    }

    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppHelper.translate("select_class"),
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 16),
            ...relevantClasses.map(
              (classId) => Padding(
                padding: const EdgeInsets.only(bottom: 8.0),
                child: ListTile(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  tileColor: Theme.of(context).primaryColor.withOpacity(0.06),
                  title: Text(
                    controller.getClassName(classId),
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                  ),
                  trailing: Icon(
                    EvaIcons.arrowForwardOutline,
                    size: 18,
                    color: Theme.of(context).primaryColor,
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    final isValid = controller.validateExamAvailability(context, classId);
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
      color: _isDark ? const Color(0xFF1E222B) : _cardBg,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: _borderColor, width: 1),
    );
  }

  PreferredSizeWidget _buildCompactAppBar() {
    return AppBar(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      iconTheme: IconThemeData(color: _textMain),
      leading: IconButton(
        onPressed: () => context.pop(),
        icon: const Icon(Remix.arrow_left_s_line, size: 22),
      ),
      title: Text(
        AppHelper.translate("exam_detail_caps"),
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: _textSub,
          letterSpacing: 1.2,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final double hPadding = isDesktop ? 32.0 : 18.0;

    return Scaffold(
      backgroundColor: _scaffoldBg,
      appBar: _buildCompactAppBar(),
      body: Obx(() {
        if (controller.isLoading.value) return const Center(child: LoadingAnimationWidget());
        if (controller.errorMessage.isNotEmpty) {
          return Center(
            child: Text(
              controller.errorMessage.value,
              style: const TextStyle(color: Colors.red, fontSize: 13),
            ),
          );
        }

        final exam = controller.exam.value;
        if (exam == null) return Center(child: Text(AppHelper.translate("exam_not_found")));

        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 980),
            child: Container(
              height: double.infinity,
              margin: EdgeInsets.symmetric(horizontal: isDesktop ? 24 : 0),
              decoration: BoxDecoration(
                color: _cardBg,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                boxShadow: [
                  if (isDesktop && !_isDark)
                    BoxShadow(
                      color: _primarySoft.withOpacity(0.08),
                      blurRadius: 36,
                      spreadRadius: -4,
                      offset: const Offset(0, 10),
                    ),
                ],
                border: Border.all(color: _borderColor, width: 1),
              ),
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                child: CustomScrollView(
                  physics: const BouncingScrollPhysics(),
                  slivers: [
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.symmetric(horizontal: hPadding, vertical: 24),
                        child: _buildHeaderInfo(exam),
                      ),
                    ),
                    SliverPersistentHeader(
                      pinned: true,
                      delegate: _SliverAppBarDelegate(
                        TabBar(
                          controller: _tabController,
                          labelColor: _primarySoft,
                          unselectedLabelColor: _textSub,
                          indicatorColor: _primarySoft,
                          indicatorSize: TabBarIndicatorSize.label,
                          dividerColor: _borderColor,
                          labelStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                          unselectedLabelStyle: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                          ),
                          tabs: [
                            Tab(text: AppHelper.translate("overview_tab")),
                            Tab(text: AppHelper.translate("leaderboard_tab")),
                          ],
                        ),
                        _cardBg,
                      ),
                    ),
                    SliverPadding(
                      padding: EdgeInsets.symmetric(horizontal: hPadding, vertical: 24),
                      sliver: _buildCurrentTabSliver(exam),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }),
    );
  }

  // ==========================================
  // WIDGET & SLIVER HELPERS
  // ==========================================

  Widget _buildHeaderInfo(dynamic exam) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: Theme.of(context).primaryColor.withOpacity(0.08),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                controller.getSubjectName().toUpperCase(),
                style: TextStyle(
                  color: Theme.of(context).primaryColor,
                  fontWeight: FontWeight.w700,
                  fontSize: 11,
                  letterSpacing: 0.4,
                ),
              ),
            ),
            if (exam.category != null && exam.category.toString().isNotEmpty) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: _isDark ? Colors.white.withOpacity(0.06) : Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  exam.category.toString(),
                  style: TextStyle(
                    color: _textSub,
                    fontWeight: FontWeight.w600,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 12),
        Text(
          exam.title,
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            height: 1.3,
            color: _textMain,
          ),
        ),
        if (exam.description != null && exam.description!.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            exam.description!,
            style: TextStyle(color: _textSub, fontSize: 13, height: 1.5),
          ),
        ],
        const SizedBox(height: 20),
        ResponsiveBuilder(
          mobileBuilder: (context, constraints) => _buildDetailsGrid(context, 2),
          tabletBuilder: (context, constraints) => _buildDetailsGrid(context, 4),
          desktopBuilder: (context, constraints) => _buildDetailsGrid(context, 4),
        ),
        const SizedBox(height: 20),
        Align(
          alignment: Alignment.centerRight,
          child: controller.isStudent ? _buildStudentActionArea(context) : _buildTeacherAction(context),
        ),
      ],
    );
  }

  Widget _buildCurrentTabSliver(dynamic exam) {
    if (_tabController.index == 0) {
      return _buildOverviewSliver(exam);
    } else {
      return _buildLeaderboardSliver();
    }
  }

  Widget _buildOverviewSliver(dynamic exam) {
    return SliverToBoxAdapter(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppHelper.translate("rules_and_security"),
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.2,
              color: _textMain,
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: _softCardDecoration(context),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildSecurityRule(
                  context,
                  EvaIcons.cameraOutline,
                  AppHelper.translate("active_proctoring"),
                  AppHelper.translate("active_proctoring_desc"),
                  Colors.blue,
                ),
                if (exam.needsFaceVerification)
                  _buildSecurityRule(
                    context,
                    EvaIcons.personDoneOutline,
                    AppHelper.translate("face_verification"),
                    AppHelper.translate("face_verification_rule_desc"),
                    Colors.teal,
                  ),
                if (exam.enableSuspiciousProtection)
                  _buildSecurityRule(
                    context,
                    EvaIcons.shieldOutline,
                    AppHelper.translate("anti_cheating"),
                    AppHelper.translate(
                      "anti_cheating_rule_desc",
                      args: ['${exam.suspiciousTolerance}'],
                    ),
                    Colors.orange,
                  ),
                if (exam.disableScreenCapture)
                  _buildSecurityRule(
                    context,
                    EvaIcons.videoOffOutline,
                    AppHelper.translate("block_screenshot"),
                    AppHelper.translate("block_screenshot_rule_desc"),
                    Colors.red,
                  ),
                if (exam.isRandomQuestion)
                  _buildSecurityRule(
                    context,
                    EvaIcons.shuffle2Outline,
                    AppHelper.translate("randomize_questions"),
                    AppHelper.translate("randomize_questions_rule_desc"),
                    Colors.purple,
                  ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Divider(height: 1, color: _borderColor),
                ),
                Text(
                  AppHelper.translate("supported_platforms"),
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: _textMain),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: exam.supportedPlatforms
                      .map<String>((p) {
                        final lower = p.toString().toLowerCase();
                        if (lower.contains('web')) return 'Web';
                        if (lower.contains('android')) return 'Android';
                        if (lower.contains('ios') || lower.contains('apple')) return 'iOS';
                        if (lower.contains('windows')) return 'Windows';
                        return p.toString();
                      })
                      .toSet()
                      .where((String p) => p.isNotEmpty)
                      .map<Widget>((p) => _buildPlatformChip(context, p))
                      .toList(),
                ),
              ],
            ),
          ),
          const SizedBox(height: 28),
          if (controller.isStudent) ...[
            Text(
              AppHelper.translate("your_exam_history"),
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.2,
                color: _textMain,
              ),
            ),
            const SizedBox(height: 12),
            if (controller.isFetchingResults.value)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: SizedBox(height: 20, width: 20, child: LoadingAnimationWidget()),
                ),
              )
            else if (controller.examResults.isEmpty)
              Container(
                padding: const EdgeInsets.all(24),
                decoration: _softCardDecoration(context),
                child: Center(
                  child: Column(
                    children: [
                      Icon(EvaIcons.inboxOutline, size: 36, color: _textSub.withOpacity(0.5)),
                      const SizedBox(height: 8),
                      Text(
                        AppHelper.translate("you_never_attempted_this_exam"),
                        style: TextStyle(
                          fontSize: 12,
                          color: _textSub,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              ...controller.examResults.asMap().entries.map((entry) {
                return _buildResultCard(context, entry.value);
              }),
            const SizedBox(height: 50),
          ],
        ],
      ),
    );
  }

  Widget _buildLeaderboardSliver() {
    return SliverToBoxAdapter(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExamLeaderboardSection(controller: controller),
          const SizedBox(height: 50),
        ],
      ),
    );
  }

  Widget _buildDetailsGrid(BuildContext context, int crossAxisCount) {
    final exam = controller.exam.value!;
    final int configuredCount = exam.numberOfQuestions ?? 0;
    final int actualAddedCount = (exam.questions ?? []).length;
    final int displayQuestions = (configuredCount > 0 && actualAddedCount > configuredCount) ? configuredCount : actualAddedCount;

    return GridView.count(
      shrinkWrap: true,
      crossAxisCount: crossAxisCount,
      crossAxisSpacing: 12,
      mainAxisSpacing: 12,
      childAspectRatio: 2.25,
      physics: const NeverScrollableScrollPhysics(),
      children: [
        _buildMetricBox(
          EvaIcons.clockOutline,
          '${exam.durationMinutes} ${AppHelper.translate("minutes_label")}',
          AppHelper.translate("duration_label"),
        ),
        _buildMetricBox(
          EvaIcons.percentOutline,
          '${exam.passingGrade}%',
          AppHelper.translate("passing_boundary"),
        ),
        _buildMetricBox(
          EvaIcons.fileTextOutline,
          '$displayQuestions',
          AppHelper.translate("questions_label"),
        ),
        _buildMetricBox(
          EvaIcons.repeatOutline,
          '${exam.maxAttempts}',
          AppHelper.translate("max_attempts_label"),
        ),
      ],
    );
  }

  Widget _buildMetricBox(IconData icon, String value, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: _isDark ? const Color(0xFF1E222B) : Theme.of(context).colorScheme.surfaceContainerHighest.withOpacity(0.32),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: _primarySoft),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11, color: _textSub, fontWeight: FontWeight.w500),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: _textMain),
          ),
        ],
      ),
    );
  }

  Widget _buildSecurityRule(
    BuildContext context,
    IconData icon,
    String title,
    String subtitle,
    Color accentColor,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: accentColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 18, color: accentColor),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: _textMain),
                ),
                const SizedBox(height: 2),
                Text(subtitle, style: TextStyle(color: _textSub, height: 1.4, fontSize: 11.5)),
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
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: _isDark ? Colors.white.withOpacity(0.05) : Theme.of(context).colorScheme.surfaceContainerHighest.withOpacity(0.4),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: _textMain.withOpacity(0.75)),
          const SizedBox(width: 6),
          Text(
            platform,
            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: _textMain),
          ),
        ],
      ),
    );
  }

  Widget _buildResultCard(BuildContext context, ExamResultModel result) {
    final bool isCompleted = result.status == ExamResultStatus.submitted || result.status == ExamResultStatus.auto_submitted || result.status == ExamResultStatus.suspended;

    Color statusColor = Colors.orange;
    String statusText = AppHelper.translate("in_progress_caps");

    if (result.status == ExamResultStatus.suspended) {
      statusColor = Colors.red;
      statusText = AppHelper.translate("suspended_caps");
    } else if (isCompleted) {
      if (result.passingStatus == ExamPassingStatus.passed) {
        statusColor = Colors.green;
        statusText = AppHelper.translate("passed_caps");
      } else {
        statusColor = Colors.red;
        statusText = AppHelper.translate("failed_caps");
      }
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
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
                    result.startAt != null ? DateFormat('dd MMM yyyy, HH:mm').format(result.startAt!.toDate()) : '-',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5, color: _textMain),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: statusColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      statusText,
                      style: TextStyle(
                        color: statusColor,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5,
                      ),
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
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 20,
                        color: _primarySoft,
                      ),
                    ),
                    Text(
                      AppHelper.translate("final_score"),
                      style: TextStyle(fontSize: 10.5, color: _textSub, fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
            ],
          ),
          if ((result.proctorMessage ?? '').isNotEmpty)
            Container(
              margin: const EdgeInsets.only(top: 12),
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.orange.withOpacity(0.06),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.orange.withOpacity(0.15)),
              ),
              child: Row(
                children: [
                  Icon(EvaIcons.alertTriangleOutline, size: 16, color: Colors.orange.shade800),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      result.proctorMessage!,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: Colors.orange.shade800,
                        fontWeight: FontWeight.w500,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (isCompleted && (controller.exam.value?.viewStatisticAfterExamFinish ?? false))
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: SizedBox(
                width: double.infinity,
                height: 40,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _primarySoft,
                    side: BorderSide(color: _primarySoft.withOpacity(0.45)),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  icon: const Icon(EvaIcons.pieChartOutline, size: 16),
                  label: Text(
                    AppHelper.translate("view_statistics_and_key"),
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
                  ),
                  onPressed: () => controller.routeToStatistic(context, result),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildInfoBox(IconData icon, Color color, String message) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 14),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withOpacity(0.15)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 16),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              message,
              style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 12),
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

    final bool requiresToken = exam.startToken != null && exam.startToken!.trim().isNotEmpty;

    if (!_isPlatformSupported(exam.supportedPlatforms)) {
      return _buildInfoBox(
        EvaIcons.monitorOutline,
        Colors.red,
        AppHelper.translate("device_not_supported"),
      );
    }

    if (activeResult != null) {
      if (controller.isLockedToAnotherDevice(activeResult)) {
        return _buildInfoBox(
          EvaIcons.lockOutline,
          Colors.red,
          AppHelper.translate(
            "session_locked_on_other_device",
            args: [activeResult.deviceInfo ?? "Unknown"],
          ),
        );
      }

      if (requiresToken) {
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(context).primaryColor.withOpacity(0.08),
                foregroundColor: Theme.of(context).primaryColor,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                elevation: 0,
                minimumSize: const Size(120, 44),
              ),
              icon: const Icon(EvaIcons.keypadOutline, size: 16),
              label: Text(
                AppHelper.translate("token_label"),
                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
              ),
              onPressed: () {
                final isValid = controller.validateExamAvailability(context, activeResult.classroomId);
                if (isValid && context.mounted) {
                  _openManualEntry(context, activeResult.classroomId, examResultId: activeResult.id);
                }
              },
            ),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.orange.shade600,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                elevation: 0,
                minimumSize: const Size(120, 44),
              ),
              icon: const Icon(Icons.qr_code_scanner, size: 16),
              label: Text(
                AppHelper.translate("scan_qr"),
                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
              ),
              onPressed: () {
                final isValid = controller.validateExamAvailability(context, activeResult.classroomId);
                if (isValid && context.mounted) {
                  _openBarcodeScanner(context, activeResult.classroomId, examResultId: activeResult.id);
                }
              },
            ),
          ],
        );
      } else {
        return FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: Theme.of(context).primaryColor,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            elevation: 0,
            minimumSize: const Size(140, 44),
          ),
          icon: const Icon(EvaIcons.playCircleOutline, size: 16),
          label: Text(
            AppHelper.translate("continue_exam"),
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5),
          ),
          onPressed: () {
            final isValid = controller.validateExamAvailability(context, activeResult.classroomId);
            if (isValid && context.mounted) {
              controller.startExam(context, activeResult.classroomId, examResultId: activeResult.id);
            }
          },
        );
      }
    }

    if (!controller.canStartNew) {
      return _buildInfoBox(
        EvaIcons.alertCircleOutline,
        Colors.red,
        AppHelper.translate("attempts_exhausted"),
      );
    }

    if (relevantClasses.isNotEmpty) {
      final now = controller.trueTimeNow;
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
        return _buildInfoBox(
          EvaIcons.clockOutline,
          Colors.blue,
          AppHelper.translate(
            "available_at_date",
            args: [DateFormat('dd MMM HH:mm').format(earliestStart)],
          ),
        );
      }

      if (hasEnded) {
        return _buildInfoBox(
          EvaIcons.closeCircleOutline,
          Colors.grey.shade600,
          AppHelper.translate("exam_time_has_ended"),
        );
      }

      if (requiresToken) {
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(context).primaryColor.withOpacity(0.08),
                foregroundColor: Theme.of(context).primaryColor,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                elevation: 0,
                minimumSize: const Size(120, 44),
              ),
              icon: const Icon(EvaIcons.keypadOutline, size: 16),
              label: Text(
                AppHelper.translate("manual_token"),
                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
              ),
              onPressed: () => _handleStudentAction(context, (cId) => _openManualEntry(context, cId)),
            ),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(context).primaryColor,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                elevation: 0,
                minimumSize: const Size(120, 44),
              ),
              icon: const Icon(Icons.qr_code_scanner, size: 16),
              label: Text(
                AppHelper.translate("scan_qr"),
                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
              ),
              onPressed: () => _handleStudentAction(context, (cId) => _openBarcodeScanner(context, cId)),
            ),
          ],
        );
      } else {
        return FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: Theme.of(context).primaryColor,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            elevation: 0,
            minimumSize: const Size(140, 44),
          ),
          icon: const Icon(EvaIcons.playCircleOutline, size: 16),
          label: Text(
            AppHelper.translate("start_exam"),
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5),
          ),
          onPressed: () => _handleStudentAction(context, (cId) => controller.startExam(context, cId)),
        );
      }
    } else {
      return _buildInfoBox(
        EvaIcons.slashOutline,
        Colors.grey.shade600,
        AppHelper.translate("not_registered_in_this_exam"),
      );
    }
  }

  Widget _buildTeacherAction(BuildContext context) {
    return FilledButton.icon(
      style: FilledButton.styleFrom(
        backgroundColor: Theme.of(context).primaryColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        elevation: 0,
        minimumSize: const Size(150, 44),
      ),
      onPressed: () => AppRoutes.pushGlobalScreen(child: ExamMonitorScreen(examId: widget.examId)),
      icon: const Icon(EvaIcons.gridOutline, color: Colors.white, size: 16),
      label: Text(
        AppHelper.translate("monitor_exam"),
        style: const TextStyle(fontWeight: FontWeight.w600, color: Colors.white, fontSize: 12.5),
      ),
    );
  }
}

class _SliverAppBarDelegate extends SliverPersistentHeaderDelegate {
  _SliverAppBarDelegate(this._tabBar, this.backgroundColor);

  final TabBar _tabBar;
  final Color backgroundColor;

  @override
  double get minExtent => _tabBar.preferredSize.height;
  @override
  double get maxExtent => _tabBar.preferredSize.height;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return Container(
      color: backgroundColor,
      child: _tabBar,
    );
  }

  @override
  bool shouldRebuild(_SliverAppBarDelegate oldDelegate) => false;
}
