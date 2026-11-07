import 'dart:math' as math;

import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:percent_indicator/circular_percent_indicator.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/features/backend/online_exam/views/exam_monitor_screen.dart';
import 'package:skulhub/models/online_exam/exam_result_model.dart';
import 'package:skulhub/models/online_exam/online_exam_model.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:universal_platform/universal_platform.dart';

import '../components/exam_leaderboard_section.dart';
import '../controllers/online_exam_detail_controller.dart';

class _RuleCardItem {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final Color softBg;
  final List<String> tags;

  const _RuleCardItem({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.softBg,
    this.tags = const [],
  });
}

class OnlineExamDetailScreen extends StatefulWidget {
  final String examId;
  const OnlineExamDetailScreen({super.key, required this.examId});

  @override
  State<OnlineExamDetailScreen> createState() => _OnlineExamDetailScreenState();
}

class _OnlineExamDetailScreenState extends State<OnlineExamDetailScreen> with TickerProviderStateMixin {
  late OnlineExamDetailController controller;
  late TabController _tabController;
  late AnimationController _orbitController;

  // Interactive 3D Canvas Rotation & Phase State
  double _rotX = 0.42;
  double _rotY = -0.26;
  double _extraPhase = 0.0;

  // Dual 3D Card-Stack Drag State (Outer Overview Section Deck & Inner Item Cards)
  double _sectionDeckDragOffset = 0.0;
  double _innerCardDragOffset = 0.0;

  final Color _primarySoft = const Color(0xFF4F46E5);
  final Color _emeraldSoft = const Color(0xFF10B981);
  final Color _skySoft = const Color(0xFF0EA5E9);
  final Color _violetSoft = const Color(0xFF8B5CF6);
  final Color _amberSoft = const Color(0xFFD97706);
  final Color _roseSoft = const Color(0xFFE11D48);

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _scaffoldBg => Theme.of(context).scaffoldBackgroundColor;
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.08) : const Color(0xFFE2E8F0);
  Color get _textMain => _isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
  Color get _textSub => _isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      OnlineExamDetailController(examId: widget.examId),
      tag: widget.examId,
    );

    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (_tabController.index == 1) {
        controller.fetchLeaderboardIfNeeded();
      }
      if (mounted) setState(() {});
    });

    _orbitController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 24),
    )..repeat();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _orbitController.dispose();
    Get.delete<OnlineExamDetailController>(tag: widget.examId);
    super.dispose();
  }

  Color _getStatusColor(String status) {
    switch (status.toUpperCase()) {
      case 'ONGOING':
        return _emeraldSoft;
      case 'UPCOMING':
        return _skySoft;
      case 'FINISHED':
        return _violetSoft;
      default:
        return _primarySoft;
    }
  }

  String _getStatusLabel(String status) {
    switch (status.toUpperCase()) {
      case 'ONGOING':
        return AppHelper.translate("status_ongoing");
      case 'UPCOMING':
        return AppHelper.translate("status_upcoming");
      case 'FINISHED':
        return AppHelper.translate("status_finished");
      default:
        return AppHelper.translate("status_upcoming");
    }
  }

  List<_RuleCardItem> _buildRuleItems(OnlineExamModel exam) {
    final List<String> platforms = exam.supportedPlatforms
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
        .toList();

    final List<_RuleCardItem> items = [
      _RuleCardItem(
        icon: Remix.shield_keyhole_line,
        title: AppHelper.translate("active_proctoring"),
        subtitle: AppHelper.translate("active_proctoring_desc"),
        color: _primarySoft,
        softBg: const Color(0xFFEEF2FF),
        tags: platforms,
      ),
    ];

    if (exam.needsFaceVerification) {
      items.add(
        _RuleCardItem(
          icon: Remix.user_smile_line,
          title: AppHelper.translate("face_verification"),
          subtitle: AppHelper.translate("face_verification_rule_desc"),
          color: const Color(0xFF0D9488),
          softBg: const Color(0xFFF0FDFA),
        ),
      );
    }

    if (exam.enableSuspiciousProtection) {
      items.add(
        _RuleCardItem(
          icon: Remix.radar_line,
          title: AppHelper.translate("anti_cheating"),
          subtitle: AppHelper.translate(
            "anti_cheating_rule_desc",
            args: ['${exam.suspiciousTolerance}'],
          ),
          color: _amberSoft,
          softBg: const Color(0xFFFFFBEB),
        ),
      );
    }

    if (exam.disableScreenCapture) {
      items.add(
        _RuleCardItem(
          icon: Remix.eye_off_line,
          title: AppHelper.translate("block_screenshot"),
          subtitle: AppHelper.translate("block_screenshot_rule_desc"),
          color: _roseSoft,
          softBg: const Color(0xFFFFF1F2),
        ),
      );
    }

    if (exam.isRandomQuestion) {
      items.add(
        _RuleCardItem(
          icon: Remix.shuffle_line,
          title: AppHelper.translate("randomize_questions"),
          subtitle: AppHelper.translate("randomize_questions_rule_desc"),
          color: _violetSoft,
          softBg: const Color(0xFFF5F3FF),
        ),
      );
    }

    return items;
  }

  bool _isPlatformSupported(List<String> supportedPlatforms) {
    if (supportedPlatforms.isEmpty) return true;

    for (String p in supportedPlatforms) {
      String platform = p.toLowerCase();
      if (platform.contains('web') && UniversalPlatform.isWeb) return true;
      if (platform.contains('android') && UniversalPlatform.isAndroid) {
        return true;
      }
      if ((platform.contains('ios') || platform.contains('apple')) && UniversalPlatform.isIOS) {
        return true;
      }
      if (platform.contains('windows') && UniversalPlatform.isWindows) {
        return true;
      }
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
                      color: _primarySoft.withOpacity(0.85),
                      width: 3,
                    ),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Center(
                    child: Text(
                      AppHelper.translate("point_qr_here"),
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.75),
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
      controller.startExam(
        context,
        classroomId,
        examResultId: examResultId,
        enteredToken: result,
      );
    }
  }

  void _openManualEntry(
    BuildContext context,
    String classroomId, {
    String? examResultId,
  }) {
    final TextEditingController tokenController = TextEditingController();
    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: _cardBg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: _borderColor, width: 0.6),
          ),
          title: Text(
            AppHelper.translate("exam_token"),
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 15,
              color: _textMain,
            ),
          ),
          content: SizedBox(
            height: 44,
            child: TextField(
              controller: tokenController,
              textAlignVertical: TextAlignVertical.center,
              style: TextStyle(fontSize: 13, color: _textMain),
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
                hintStyle: TextStyle(fontSize: 12.5, color: _textSub),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: _borderColor, width: 0.6),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: _borderColor, width: 0.6),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: _primarySoft, width: 1.0),
                ),
                filled: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 0),
                fillColor: _scaffoldBg,
                prefixIcon: Icon(
                  EvaIcons.keypadOutline,
                  size: 17,
                  color: _primarySoft,
                ),
              ),
            ),
          ),
          actionsPadding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              style: TextButton.styleFrom(minimumSize: const Size(76, 40)),
              child: Text(
                AppHelper.translate("cancel_id"),
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 12.5,
                  color: _textSub,
                ),
              ),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: _primarySoft,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                elevation: 0,
                minimumSize: const Size(96, 40),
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
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 12.5,
                  color: Colors.white,
                ),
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
      backgroundColor: _cardBg,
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
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
                color: _textMain,
              ),
            ),
            const SizedBox(height: 14),
            ...relevantClasses.map(
              (classId) => Padding(
                padding: const EdgeInsets.only(bottom: 8.0),
                child: ListTile(
                  dense: true,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                    side: BorderSide(color: _borderColor, width: 0.6),
                  ),
                  tileColor: _primarySoft.withOpacity(0.05),
                  title: Text(
                    controller.getClassName(classId),
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 12.5,
                      color: _textMain,
                    ),
                  ),
                  trailing: Icon(
                    EvaIcons.arrowForwardOutline,
                    size: 16,
                    color: _primarySoft,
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
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: _textSub,
          letterSpacing: 1.0,
        ),
      ),
      actions: [
        Obx(() {
          if (controller.exam.value == null) return const SizedBox.shrink();
          final isStack = controller.overviewViewMode.value == 'stack';
          final active3D = controller.show3DHeroCanvas.value;

          return Padding(
            padding: const EdgeInsets.only(right: 8.0),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: isStack ? AppHelper.translate("grid_view") : AppHelper.translate("card_stack_mode"),
                  onPressed: () => controller.overviewViewMode.value = isStack ? 'grid' : 'stack',
                  icon: Icon(
                    isStack ? Remix.stack_line : Remix.layout_grid_line,
                    size: 18,
                    color: _primarySoft,
                  ),
                ),
                IconButton(
                  tooltip: AppHelper.translate("toggle_3d_view"),
                  onPressed: () => controller.show3DHeroCanvas.value = !active3D,
                  icon: Icon(
                    Remix.box_2_line,
                    size: 18,
                    color: active3D ? _primarySoft : _textSub,
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final double hPadding = isDesktop ? 28.0 : 16.0;

    return Scaffold(
      backgroundColor: _scaffoldBg,
      appBar: _buildCompactAppBar(),
      body: Obx(() {
        if (controller.isLoading.value) {
          return const Center(child: LoadingAnimationWidget());
        }
        if (controller.errorMessage.isNotEmpty) {
          return Center(
            child: Text(
              controller.errorMessage.value,
              style: const TextStyle(color: Colors.red, fontSize: 13),
            ),
          );
        }

        final exam = controller.exam.value;
        if (exam == null) {
          return Center(child: Text(AppHelper.translate("exam_not_found")));
        }

        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 980),
            child: Container(
              height: double.infinity,
              margin: EdgeInsets.symmetric(horizontal: isDesktop ? 20 : 0),
              decoration: BoxDecoration(
                color: _cardBg,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
                border: Border.all(color: _borderColor, width: 0.7),
              ),
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
                child: CustomScrollView(
                  physics: const BouncingScrollPhysics(),
                  slivers: [
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          hPadding,
                          18,
                          hPadding,
                          14,
                        ),
                        child: _buildHeaderInfo(exam, isDesktop),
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
                          labelStyle: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                          unselectedLabelStyle: const TextStyle(
                            fontSize: 12,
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
                      padding: EdgeInsets.symmetric(
                        horizontal: hPadding,
                        vertical: 18,
                      ),
                      sliver: _buildCurrentTabSliver(exam, isDesktop),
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

  // =====================================================================
  // HEADER INFO, INTERACTIVE 3D ASSESSMENT CANVAS & METRICS GRID
  // =====================================================================
  Widget _buildHeaderInfo(OnlineExamModel exam, bool isDesktop) {
    final timeStatus = controller.currentExamTimeStatus;
    final statusColor = _getStatusColor(timeStatus);
    final statusLabel = _getStatusLabel(timeStatus);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Top Badges Row (Subject, Category, Code, Live Time Status)
        Wrap(
          spacing: 6,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: _primarySoft.withOpacity(0.10),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                controller.getSubjectName().toUpperCase(),
                style: TextStyle(
                  color: _primarySoft,
                  fontWeight: FontWeight.w700,
                  fontSize: 10,
                  letterSpacing: 0.3,
                ),
              ),
            ),
            if (exam.category != null && exam.category.toString().trim().isNotEmpty)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: _scaffoldBg,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: _borderColor, width: 0.6),
                ),
                child: Text(
                  exam.category.toString(),
                  style: TextStyle(
                    color: _textSub,
                    fontWeight: FontWeight.w600,
                    fontSize: 10,
                  ),
                ),
              ),
            if (exam.code != null && exam.code!.trim().isNotEmpty)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: _scaffoldBg,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: _borderColor, width: 0.6),
                ),
                child: Text(
                  exam.code!,
                  style: TextStyle(
                    color: _textSub,
                    fontWeight: FontWeight.w600,
                    fontSize: 10,
                  ),
                ),
              ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: statusColor.withOpacity(0.10),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 5,
                    height: 5,
                    decoration: BoxDecoration(
                      color: statusColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    statusLabel,
                    style: TextStyle(
                      color: statusColor,
                      fontWeight: FontWeight.w700,
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),

        const SizedBox(height: 10),
        Text(
          exam.title,
          style: TextStyle(
            fontSize: isDesktop ? 19 : 17,
            fontWeight: FontWeight.w700,
            height: 1.25,
            color: _textMain,
            letterSpacing: -0.2,
          ),
        ),
        if (exam.description != null && exam.description!.trim().isNotEmpty) ...[
          const SizedBox(height: 5),
          Text(
            exam.description!,
            style: TextStyle(color: _textSub, fontSize: 12, height: 1.45),
          ),
        ],

        // Interactive 3D Exam Assessment Canvas (Clean, Minimalist, No Drag Text)
        Obx(() {
          if (!controller.show3DHeroCanvas.value) {
            return const SizedBox.shrink();
          }
          return Padding(
            padding: const EdgeInsets.only(top: 14),
            child: _buildInteractive3DExamDetailBanner(
              exam: exam,
              isDesktop: isDesktop,
              statusColor: statusColor,
              statusLabel: statusLabel,
            ),
          );
        }),

        const SizedBox(height: 14),
        ResponsiveBuilder(
          mobileBuilder: (context, constraints) => _buildDetailsGrid(context, 2),
          tabletBuilder: (context, constraints) => _buildDetailsGrid(context, 4),
          desktopBuilder: (context, constraints) => _buildDetailsGrid(context, 4),
        ),

        const SizedBox(height: 14),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: _scaffoldBg.withOpacity(0.6),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _borderColor, width: 0.6),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      controller.isStudent ? AppHelper.translate("your_exam_history") : AppHelper.translate("class_list"),
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: _textSub,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      controller.isStudent ? '${controller.examResults.length} / ${exam.maxAttempts} ${AppHelper.translate("attempts")}' : '${controller.myRelevantClassIds.length} ${AppHelper.translate("classes_label")}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: _textMain,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Flexible(
                child: controller.isStudent ? _buildStudentActionArea(context) : _buildTeacherAction(context),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildInteractive3DExamDetailBanner({
    required OnlineExamModel exam,
    required bool isDesktop,
    required Color statusColor,
    required String statusLabel,
  }) {
    final ratio = controller.heroProgressRatio;
    final hasAttempted = controller.isStudent && controller.examResults.isNotEmpty;
    final scheduleWindow = controller.currentExamScheduleWindowText;
    final activeDeck = controller.currentOverviewDeckIndex.value;

    return GestureDetector(
      onPanUpdate: (details) {
        setState(() {
          _rotY = (_rotY + details.delta.dx * 0.011).clamp(-0.75, 0.75);
          _rotX = (_rotX - details.delta.dy * 0.011).clamp(0.18, 0.78);
          _extraPhase += details.delta.dx * 0.004;
        });
      },
      onTap: () {
        setState(() => _extraPhase += 0.35);
        controller.nextOverviewDeck();
      },
      child: Container(
        height: 110,
        width: double.infinity,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: _isDark
                ? [
                    const Color(0xFF131926),
                    const Color(0xFF1A2336),
                  ]
                : [
                    _primarySoft.withOpacity(0.05),
                    statusColor.withOpacity(0.03),
                  ],
          ),
          border: Border.all(
            color: statusColor.withOpacity(_isDark ? 0.28 : 0.18),
            width: 0.8,
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Stack(
            children: [
              Positioned.fill(
                child: AnimatedBuilder(
                  animation: _orbitController,
                  builder: (context, _) {
                    return CustomPaint(
                      painter: _Interactive3DExamDetailPainter(
                        activeDeckIdx: activeDeck,
                        idlePhase: (_orbitController.value * 4.0) + _extraPhase,
                        rotX: _rotX,
                        rotY: _rotY,
                        primaryColor: _primarySoft,
                        emeraldColor: _emeraldSoft,
                        skyColor: _skySoft,
                        violetColor: _violetSoft,
                        isDark: _isDark,
                      ),
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    CircularPercentIndicator(
                      radius: 26,
                      lineWidth: 5.0,
                      animation: true,
                      animateFromLastPercent: true,
                      percent: ratio,
                      center: Text(
                        '${(ratio * 100).toInt()}%',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 11,
                          color: _textMain,
                        ),
                      ),
                      circularStrokeCap: CircularStrokeCap.round,
                      progressColor: hasAttempted ? _emeraldSoft : _primarySoft,
                      backgroundColor: _borderColor,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(right: isDesktop ? 160 : 125),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              (hasAttempted ? AppHelper.translate("best_score") : statusLabel).toUpperCase(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.5,
                                color: statusColor,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              hasAttempted
                                  ? '${AppHelper.translate("highest_score")}: ${controller.studentBestScore.toStringAsFixed(1)}% • ${AppHelper.translate("passing_grade_short")} ${exam.passingGrade}%'
                                  : '${exam.durationMinutes} ${AppHelper.translate("minutes_label")} • ${AppHelper.translate("passing_grade_short")} ${exam.passingGrade}%',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: _textMain,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 3),
                            Text(
                              scheduleWindow,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w500,
                                color: _textSub,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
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
      crossAxisSpacing: 10,
      mainAxisSpacing: 10,
      childAspectRatio: 2.5,
      physics: const NeverScrollableScrollPhysics(),
      children: [
        _buildMetricBox(
          icon: Remix.time_line,
          value: '${exam.durationMinutes} ${AppHelper.translate("minutes_label")}',
          label: AppHelper.translate("duration_label"),
          color: _primarySoft,
          softBg: const Color(0xFFEEF2FF),
        ),
        _buildMetricBox(
          icon: Remix.award_line,
          value: '${exam.passingGrade}%',
          label: AppHelper.translate("passing_boundary"),
          color: _emeraldSoft,
          softBg: const Color(0xFFECFDF5),
        ),
        _buildMetricBox(
          icon: Remix.questionnaire_line,
          value: '$displayQuestions',
          label: AppHelper.translate("questions_label"),
          color: _skySoft,
          softBg: const Color(0xFFF0F9FF),
        ),
        _buildMetricBox(
          icon: Remix.repeat_line,
          value: '${exam.maxAttempts}',
          label: AppHelper.translate("max_attempts_label"),
          color: _violetSoft,
          softBg: const Color(0xFFF5F3FF),
        ),
      ],
    );
  }

  Widget _buildMetricBox({
    required IconData icon,
    required String value,
    required String label,
    required Color color,
    required Color softBg,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: _isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: _borderColor, width: 0.7),
      ),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: _isDark ? color.withOpacity(0.16) : softBg,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 15, color: color),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: _textMain,
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 9.5,
                    color: _textSub,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCurrentTabSliver(OnlineExamModel exam, bool isDesktop) {
    if (_tabController.index == 0) {
      return _buildOverviewSliver(exam, isDesktop);
    } else {
      return _buildLeaderboardSliver();
    }
  }

  // =====================================================================
  // TAB 1: OVERVIEW (SUPPORTS 3D CARD-STACK SWIPE & MINIMALIST GRID VIEW)
  // =====================================================================
  Widget _buildOverviewSliver(OnlineExamModel exam, bool isDesktop) {
    return Obx(() {
      final isStackMode = controller.overviewViewMode.value == 'stack';
      if (isStackMode) {
        return SliverToBoxAdapter(
          child: _buildDual3DOverviewCardStack(exam, isDesktop),
        );
      }
      return SliverToBoxAdapter(
        child: _buildMinimalistOverviewGrid(exam, isDesktop),
      );
    });
  }

  String _getOverviewDeckTitle(int deckIdx) {
    switch (deckIdx) {
      case 0:
        return AppHelper.translate("rules_and_security");
      case 1:
        return AppHelper.translate("schedule_label");
      case 2:
        return AppHelper.translate("your_exam_history");
      default:
        return AppHelper.translate("rules_and_security");
    }
  }

  IconData _getOverviewDeckIcon(int deckIdx) {
    switch (deckIdx) {
      case 0:
        return Remix.shield_check_line;
      case 1:
        return Remix.ri_calendar_schedule_line;
      case 2:
        return Remix.history_line;
      default:
        return Remix.shield_check_line;
    }
  }

  Color _getOverviewDeckColor(int deckIdx) {
    switch (deckIdx) {
      case 0:
        return _primarySoft;
      case 1:
        return _skySoft;
      case 2:
        return _emeraldSoft;
      default:
        return _primarySoft;
    }
  }

  Widget _buildDual3DOverviewCardStack(OnlineExamModel exam, bool isDesktop) {
    final deckCount = controller.overviewDeckCount;
    final activeDeck = controller.currentOverviewDeckIndex.value.clamp(0, deckCount - 1);
    final nextDeck = (activeDeck + 1) % deckCount;
    final thirdDeck = (activeDeck + 2) % deckCount;

    final activeColor = _getOverviewDeckColor(activeDeck);
    final nextColor = _getOverviewDeckColor(nextDeck);
    final thirdColor = _getOverviewDeckColor(thirdDeck);

    final deckDragProgress = (_sectionDeckDragOffset.abs() / 220.0).clamp(0.0, 1.0);
    final deckDragRatio = (_sectionDeckDragOffset / 240.0).clamp(-1.0, 1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Top Overview Deck Pills + View Mode Switcher
        Row(
          children: [
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Row(
                  children: List.generate(deckCount, (idx) {
                    final isSelected = idx == activeDeck;
                    final c = _getOverviewDeckColor(idx);
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: InkWell(
                        onTap: () {
                          setState(() => _extraPhase += 0.35);
                          controller.setOverviewDeckIndex(idx);
                        },
                        borderRadius: BorderRadius.circular(18),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 5.5,
                          ),
                          decoration: BoxDecoration(
                            color: isSelected ? c.withOpacity(0.12) : _scaffoldBg,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: isSelected ? c.withOpacity(0.5) : _borderColor,
                              width: 0.7,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                _getOverviewDeckIcon(idx),
                                size: 12,
                                color: c,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                _getOverviewDeckTitle(idx),
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                                  color: isSelected ? c : _textSub,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              ),
            ),
            const SizedBox(width: 8),
            InkWell(
              onTap: () => controller.overviewViewMode.value = 'grid',
              borderRadius: BorderRadius.circular(9),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: _primarySoft.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: _primarySoft.withOpacity(0.25)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Remix.layout_grid_line,
                      size: 12.5,
                      color: _primarySoft,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      AppHelper.translate("grid_view"),
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: _primarySoft,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 16),

        // 3D TIERED & FANNED OVERVIEW SECTION DECK
        SizedBox(
          height: isDesktop ? 410 : 430,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              // ── TIER 2 (Backmost Section Card) ──
              Positioned(
                top: 2,
                left: 22 - (8 * deckDragProgress),
                right: 16 - (6 * deckDragProgress),
                bottom: 0,
                child: IgnorePointer(
                  child: Transform.rotate(
                    angle: 0.032 * (1.0 - (0.5 * deckDragProgress)),
                    alignment: Alignment.center,
                    child: Container(
                      decoration: BoxDecoration(
                        color: _isDark ? const Color(0xFF111622).withOpacity(0.88) : _cardBg.withOpacity(0.84),
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                          color: thirdColor.withOpacity(_isDark ? 0.24 : 0.18),
                          width: 1.0,
                        ),
                      ),
                    ),
                  ),
                ),
              ),

              // ── TIER 1 (Middle Section Card + Next Section Peek) ──
              Positioned(
                top: 12 - (12 * deckDragProgress),
                left: 10 - (10 * deckDragProgress),
                right: 14 - (14 * deckDragProgress),
                bottom: 22 + (22 * deckDragProgress),
                child: GestureDetector(
                  onTap: () {
                    setState(() => _extraPhase += 0.35);
                    controller.nextOverviewDeck();
                  },
                  child: Transform.rotate(
                    angle: -0.020 * (1.0 - deckDragProgress),
                    alignment: Alignment.center,
                    child: Container(
                      decoration: BoxDecoration(
                        color: _isDark ? const Color(0xFF151B29).withOpacity(0.96) : _cardBg.withOpacity(0.96),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: nextColor.withOpacity(_isDark ? 0.32 : 0.24),
                          width: 1.0,
                        ),
                      ),
                      alignment: Alignment.bottomCenter,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 4,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            _getOverviewDeckIcon(nextDeck),
                            size: 11,
                            color: nextColor,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              _getOverviewDeckTitle(nextDeck),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: _textMain.withOpacity(0.8),
                              ),
                            ),
                          ),
                          Icon(
                            Remix.arrow_right_s_line,
                            size: 13,
                            color: nextColor,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // ── TIER 0 (Front Active Overview Deck Card) ──
              Positioned(
                top: 24,
                left: 0,
                right: 0,
                bottom: 46,
                child: GestureDetector(
                  onHorizontalDragUpdate: (details) {
                    setState(() {
                      _sectionDeckDragOffset += details.delta.dx;
                    });
                  },
                  onHorizontalDragEnd: (details) {
                    final vx = details.primaryVelocity ?? 0.0;
                    if (_sectionDeckDragOffset < -70 || vx < -500) {
                      setState(() => _extraPhase += 0.35);
                      controller.nextOverviewDeck();
                    } else if (_sectionDeckDragOffset > 70 || vx > 500) {
                      setState(() => _extraPhase += 0.35);
                      controller.prevOverviewDeck();
                    }
                    setState(() {
                      _sectionDeckDragOffset = 0.0;
                    });
                  },
                  child: TweenAnimationBuilder<double>(
                    key: ValueKey('front_overview_deck_$activeDeck'),
                    tween: Tween<double>(begin: 0.0, end: 1.0),
                    duration: const Duration(milliseconds: 400),
                    curve: Curves.easeOutBack,
                    builder: (context, animVal, child) {
                      final entryScale = 0.95 + (0.05 * animVal);
                      final entryRotZ = (1.0 - animVal) * 0.03;
                      return Transform(
                        alignment: Alignment.center,
                        transform: Matrix4.identity()
                          ..setEntry(3, 2, 0.0012)
                          ..translate(_sectionDeckDragOffset, 0.0)
                          ..scale(entryScale)
                          ..rotateZ(entryRotZ + (deckDragRatio * 0.05))
                          ..rotateY(-deckDragRatio * 0.11),
                        child: child,
                      );
                    },
                    child: _buildOverviewDeckFrontContainer(
                      exam: exam,
                      deckIdx: activeDeck,
                      deckColor: activeColor,
                      isDesktop: isDesktop,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 30),
      ],
    );
  }

  Widget _buildOverviewDeckFrontContainer({
    required OnlineExamModel exam,
    required int deckIdx,
    required Color deckColor,
    required bool isDesktop,
  }) {
    final rules = _buildRuleItems(exam);
    final classIds = controller.myRelevantClassIds.isNotEmpty ? controller.myRelevantClassIds : exam.assignedClassIds;
    final results = controller.examResults;

    int itemCount = 0;
    if (deckIdx == 0) {
      itemCount = rules.length;
    } else if (deckIdx == 1) {
      itemCount = classIds.length;
    } else {
      itemCount = results.length;
    }

    return Container(
      padding: EdgeInsets.all(isDesktop ? 18 : 14),
      decoration: BoxDecoration(
        color: _isDark ? const Color(0xFF181F30) : _cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: deckColor.withOpacity(_isDark ? 0.35 : 0.25),
          width: 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(_isDark ? 0.28 : 0.06),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 3.5,
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                color: deckColor.withOpacity(0.28),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 4.5,
                ),
                decoration: BoxDecoration(
                  color: deckColor.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _getOverviewDeckIcon(deckIdx),
                      size: 12,
                      color: deckColor,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      _getOverviewDeckTitle(deckIdx),
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: deckColor,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 3.5,
                ),
                decoration: BoxDecoration(
                  color: _scaffoldBg,
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(color: _borderColor, width: 0.6),
                ),
                child: Text(
                  '$itemCount ${AppHelper.translate("items")}',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: _textSub,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: deckIdx == 0
                ? _buildInner3DRulesSwiper(rules)
                : deckIdx == 1
                ? _buildInner3DScheduleSwiper(exam, classIds)
                : _buildInner3DAttemptsSwiper(results),
          ),
        ],
      ),
    );
  }

  Widget _buildInner3DRulesSwiper(List<_RuleCardItem> rules) {
    if (rules.isEmpty) return const SizedBox.shrink();
    return Obx(() {
      final total = rules.length;
      final activeIdx = controller.activeRuleCardIndex.value.clamp(0, total - 1);
      final nextIdx = total > 1 ? (activeIdx + 1) % total : activeIdx;
      final currentRule = rules[activeIdx];
      final nextRule = rules[nextIdx];
      final dragRatio = (_innerCardDragOffset / 200.0).clamp(-1.0, 1.0);
      final dragProgress = (_innerCardDragOffset.abs() / 180.0).clamp(0.0, 1.0);

      return Column(
        children: [
          // Quick Pill Strip
          SizedBox(
            height: 30,
            child: Row(
              children: [
                Expanded(
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    itemCount: total,
                    separatorBuilder: (_, __) => const SizedBox(width: 6),
                    itemBuilder: (context, idx) {
                      final isCur = idx == activeIdx;
                      final item = rules[idx];
                      return GestureDetector(
                        onTap: () => controller.setRuleCardIndex(idx, total),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: isCur ? item.color.withOpacity(0.12) : _scaffoldBg,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: isCur ? item.color.withOpacity(0.45) : _borderColor,
                              width: 0.7,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(item.icon, size: 11, color: item.color),
                              const SizedBox(width: 4),
                              Text(
                                item.title,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: isCur ? FontWeight.w700 : FontWeight.w500,
                                  color: isCur ? _textMain : _textSub,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                if (total > 1) ...[
                  const SizedBox(width: 6),
                  InkWell(
                    onTap: () => controller.setRuleCardIndex(activeIdx + 1, total),
                    borderRadius: BorderRadius.circular(7),
                    child: Container(
                      padding: const EdgeInsets.all(5),
                      decoration: BoxDecoration(
                        color: _scaffoldBg,
                        borderRadius: BorderRadius.circular(7),
                        border: Border.all(color: _borderColor, width: 0.6),
                      ),
                      child: Icon(
                        EvaIcons.arrowIosForward,
                        size: 12,
                        color: currentRule.color,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                if (total > 1)
                  Positioned(
                    top: 10 - (10 * dragProgress),
                    left: 12 - (12 * dragProgress),
                    right: 8 - (8 * dragProgress),
                    bottom: 14 + (14 * dragProgress),
                    child: GestureDetector(
                      onTap: () => controller.setRuleCardIndex(activeIdx + 1, total),
                      child: Transform.rotate(
                        angle: 0.020 * (1.0 - dragProgress),
                        child: Container(
                          decoration: BoxDecoration(
                            color: _isDark ? const Color(0xFF182032).withOpacity(0.95) : _cardBg.withOpacity(0.95),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: nextRule.color.withOpacity(0.25),
                            ),
                          ),
                          alignment: Alignment.bottomCenter,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 4,
                          ),
                          child: Row(
                            children: [
                              Icon(
                                nextRule.icon,
                                size: 11,
                                color: nextRule.color,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  nextRule.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color: _textSub,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  bottom: total > 1 ? 32 : 0,
                  child: GestureDetector(
                    onHorizontalDragUpdate: (d) => setState(() => _innerCardDragOffset += d.delta.dx),
                    onHorizontalDragEnd: (d) {
                      final vx = d.primaryVelocity ?? 0.0;
                      if (_innerCardDragOffset < -50 || vx < -400) {
                        controller.setRuleCardIndex(activeIdx + 1, total);
                      } else if (_innerCardDragOffset > 50 || vx > 400) {
                        controller.setRuleCardIndex(activeIdx - 1, total);
                      }
                      setState(() => _innerCardDragOffset = 0.0);
                    },
                    child: TweenAnimationBuilder<double>(
                      key: ValueKey('rule_card_$activeIdx'),
                      tween: Tween<double>(begin: 0.0, end: 1.0),
                      duration: const Duration(milliseconds: 380),
                      curve: Curves.easeOutBack,
                      builder: (context, animVal, child) {
                        return Transform(
                          alignment: Alignment.center,
                          transform: Matrix4.identity()
                            ..setEntry(3, 2, 0.0014)
                            ..translate(_innerCardDragOffset, 0.0)
                            ..scale(0.95 + (0.05 * animVal))
                            ..rotateY(((1.0 - animVal) * 0.18) + (-dragRatio * 0.12)),
                          child: child,
                        );
                      },
                      child: Container(
                        decoration: BoxDecoration(
                          color: _isDark ? const Color(0xFF1E293B) : Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: currentRule.color.withOpacity(0.30),
                            width: 1.0,
                          ),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Container(
                                height: 3,
                                color: currentRule.color.withOpacity(0.85),
                              ),
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Container(
                                            width: 40,
                                            height: 40,
                                            decoration: BoxDecoration(
                                              color: _isDark ? currentRule.color.withOpacity(0.16) : currentRule.softBg,
                                              borderRadius: BorderRadius.circular(10),
                                            ),
                                            child: Icon(
                                              currentRule.icon,
                                              size: 19,
                                              color: currentRule.color,
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  currentRule.title,
                                                  style: TextStyle(
                                                    fontSize: 14.5,
                                                    fontWeight: FontWeight.w700,
                                                    color: _textMain,
                                                  ),
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  '${activeIdx + 1} / $total',
                                                  style: TextStyle(
                                                    fontSize: 10.5,
                                                    fontWeight: FontWeight.w600,
                                                    color: currentRule.color,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 12),
                                      Expanded(
                                        child: Text(
                                          currentRule.subtitle,
                                          style: TextStyle(
                                            fontSize: 12,
                                            height: 1.45,
                                            color: _textSub,
                                          ),
                                        ),
                                      ),
                                      if (currentRule.tags.isNotEmpty) ...[
                                        const SizedBox(height: 8),
                                        Wrap(
                                          spacing: 6,
                                          runSpacing: 6,
                                          children: currentRule.tags
                                              .map(
                                                (p) => _buildPlatformChip(
                                                  context,
                                                  p,
                                                ),
                                              )
                                              .toList(),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    });
  }

  Widget _buildInner3DScheduleSwiper(
    OnlineExamModel exam,
    List<String> classIds,
  ) {
    if (classIds.isEmpty) {
      return Center(
        child: Text(
          AppHelper.translate("no_exam_schedule_for_your_class"),
          style: TextStyle(fontSize: 12, color: _textSub),
        ),
      );
    }

    return Obx(() {
      final total = classIds.length;
      final activeIdx = controller.activeScheduleCardIndex.value.clamp(0, total - 1);
      final cId = classIds[activeIdx];
      final className = controller.getClassName(cId);
      final schedule = exam.classSchedules[cId];
      final now = controller.trueTimeNow;

      String statusKey = 'UPCOMING';
      if (schedule != null) {
        if (now.isAfter(schedule.start) && now.isBefore(schedule.end)) {
          statusKey = 'ONGOING';
        } else if (now.isAfter(schedule.end)) {
          statusKey = 'FINISHED';
        }
      }
      final statusColor = _getStatusColor(statusKey);

      return GestureDetector(
        onHorizontalDragUpdate: (d) => setState(() => _innerCardDragOffset += d.delta.dx),
        onHorizontalDragEnd: (d) {
          final vx = d.primaryVelocity ?? 0.0;
          if (_innerCardDragOffset < -50 || vx < -400) {
            controller.setScheduleCardIndex(activeIdx + 1, total);
          } else if (_innerCardDragOffset > 50 || vx > 400) {
            controller.setScheduleCardIndex(activeIdx - 1, total);
          }
          setState(() => _innerCardDragOffset = 0.0);
        },
        child: Container(
          decoration: BoxDecoration(
            color: _isDark ? const Color(0xFF1E293B) : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: statusColor.withOpacity(0.30),
              width: 1.0,
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(height: 3, color: statusColor),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: statusColor.withOpacity(0.12),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(
                                Remix.team_line,
                                size: 19,
                                color: statusColor,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    className,
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: _textMain,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    _getStatusLabel(statusKey),
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: statusColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (total > 1)
                              InkWell(
                                onTap: () => controller.setScheduleCardIndex(
                                  activeIdx + 1,
                                  total,
                                ),
                                borderRadius: BorderRadius.circular(8),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _scaffoldBg,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: _borderColor),
                                  ),
                                  child: Text(
                                    '${activeIdx + 1}/$total',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      color: _textMain,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: _scaffoldBg,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: _borderColor, width: 0.6),
                          ),
                          child: Column(
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    AppHelper.translate("start_time"),
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: _textSub,
                                    ),
                                  ),
                                  const Spacer(),
                                  Text(
                                    schedule != null ? DateFormat('dd MMM yyyy, HH:mm').format(schedule.start) : AppHelper.translate("not_set"),
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: _textMain,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Text(
                                    AppHelper.translate("finish_time"),
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: _textSub,
                                    ),
                                  ),
                                  const Spacer(),
                                  Text(
                                    schedule != null ? DateFormat('dd MMM yyyy, HH:mm').format(schedule.end) : AppHelper.translate("not_set"),
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: _textMain,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        Row(
                          children: [
                            Icon(
                              Remix.smartphone_line,
                              size: 13,
                              color: _textSub,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                '${AppHelper.translate("exam_device")}: ${controller.currentDeviceInfo.isNotEmpty ? controller.currentDeviceInfo : AppHelper.translate("online")}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: _textSub,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    });
  }

  Widget _buildInner3DAttemptsSwiper(List<ExamResultModel> results) {
    if (controller.isFetchingResults.value) {
      return const Center(
        child: SizedBox(
          width: 22,
          height: 22,
          child: LoadingAnimationWidget(),
        ),
      );
    }
    if (results.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              EvaIcons.inboxOutline,
              size: 32,
              color: _textSub.withOpacity(0.45),
            ),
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
      );
    }

    return Obx(() {
      final total = results.length;
      final activeIdx = controller.activeAttemptCardIndex.value.clamp(0, total - 1);
      final result = results[activeIdx];

      return GestureDetector(
        onHorizontalDragUpdate: (d) => setState(() => _innerCardDragOffset += d.delta.dx),
        onHorizontalDragEnd: (d) {
          final vx = d.primaryVelocity ?? 0.0;
          if (_innerCardDragOffset < -50 || vx < -400) {
            controller.setAttemptCardIndex(activeIdx + 1, total);
          } else if (_innerCardDragOffset > 50 || vx > 400) {
            controller.setAttemptCardIndex(activeIdx - 1, total);
          }
          setState(() => _innerCardDragOffset = 0.0);
        },
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Column(
            children: [
              if (total > 1)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        AppHelper.translate(
                          "attempt_number",
                          args: ['${total - activeIdx}'],
                        ),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: _primarySoft,
                        ),
                      ),
                      InkWell(
                        onTap: () => controller.setAttemptCardIndex(
                          activeIdx + 1,
                          total,
                        ),
                        borderRadius: BorderRadius.circular(7),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: _scaffoldBg,
                            borderRadius: BorderRadius.circular(7),
                            border: Border.all(color: _borderColor),
                          ),
                          child: Text(
                            '${activeIdx + 1}/$total',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: _textMain,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              _buildResultCard(context, result),
            ],
          ),
        ),
      );
    });
  }

  // =====================================================================
  // MODERN MINIMALIST GRID VIEW FOR OVERVIEW
  // =====================================================================
  Widget _buildMinimalistOverviewGrid(OnlineExamModel exam, bool isDesktop) {
    final rules = _buildRuleItems(exam);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              AppHelper.translate("rules_and_security"),
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: _textMain,
              ),
            ),
            InkWell(
              onTap: () => controller.overviewViewMode.value = 'stack',
              borderRadius: BorderRadius.circular(9),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: _primarySoft.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: _primarySoft.withOpacity(0.25)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Remix.stack_line,
                      size: 12.5,
                      color: _primarySoft,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      AppHelper.translate("card_stack_mode"),
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: _primarySoft,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final crossAxisCount = constraints.maxWidth >= 620 ? 2 : 1;
            return GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: rules.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: crossAxisCount,
                mainAxisExtent: 112,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
              ),
              itemBuilder: (context, index) {
                final r = rules[index];
                return Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: _isDark ? const Color(0xFF1E293B) : Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: _borderColor, width: 0.7),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: _isDark ? r.color.withOpacity(0.16) : r.softBg,
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Icon(r.icon, size: 17, color: r.color),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              r.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 12.5,
                                color: _textMain,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              r.subtitle,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: _textSub,
                                height: 1.35,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        ),
        if (exam.supportedPlatforms.isNotEmpty) ...[
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: _isDark ? const Color(0xFF1E293B) : Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: _borderColor, width: 0.7),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppHelper.translate("supported_platforms"),
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                    color: _textMain,
                  ),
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
                        if (lower.contains('ios') || lower.contains('apple')) {
                          return 'iOS';
                        }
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
        ],
        if (controller.isStudent) ...[
          const SizedBox(height: 24),
          Text(
            AppHelper.translate("your_exam_history"),
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: _textMain,
            ),
          ),
          const SizedBox(height: 12),
          if (controller.isFetchingResults.value)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: SizedBox(
                  height: 20,
                  width: 20,
                  child: LoadingAnimationWidget(),
                ),
              ),
            )
          else if (controller.examResults.isEmpty)
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: _isDark ? const Color(0xFF1E293B) : Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _borderColor, width: 0.7),
              ),
              child: Center(
                child: Column(
                  children: [
                    Icon(
                      EvaIcons.inboxOutline,
                      size: 32,
                      color: _textSub.withOpacity(0.5),
                    ),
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
            ...controller.examResults.map((r) => _buildResultCard(context, r)),
        ],
        const SizedBox(height: 40),
      ],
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
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: _scaffoldBg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _borderColor, width: 0.6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: _primarySoft),
          const SizedBox(width: 6),
          Text(
            platform,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: _textMain,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildResultCard(BuildContext context, ExamResultModel result) {
    final bool isCompleted = result.status == ExamResultStatus.submitted || result.status == ExamResultStatus.auto_submitted || result.status == ExamResultStatus.suspended;

    Color statusColor = _amberSoft;
    String statusText = AppHelper.translate("in_progress_caps");

    if (result.status == ExamResultStatus.suspended) {
      statusColor = _roseSoft;
      statusText = AppHelper.translate("suspended_caps");
    } else if (isCompleted) {
      if (result.passingStatus == ExamPassingStatus.passed) {
        statusColor = _emeraldSoft;
        statusText = AppHelper.translate("passed_caps");
      } else {
        statusColor = _roseSoft;
        statusText = AppHelper.translate("failed_caps");
      }
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _borderColor, width: 0.7),
      ),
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
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 12.5,
                      color: _textMain,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: statusColor.withOpacity(0.10),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      statusText,
                      style: TextStyle(
                        color: statusColor,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.4,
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
                        fontSize: 19,
                        color: _primarySoft,
                      ),
                    ),
                    Text(
                      AppHelper.translate("final_score"),
                      style: TextStyle(
                        fontSize: 10,
                        color: _textSub,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
            ],
          ),
          if ((result.proctorMessage ?? '').isNotEmpty)
            Container(
              margin: const EdgeInsets.only(top: 10),
              width: double.infinity,
              padding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 9,
              ),
              decoration: BoxDecoration(
                color: _amberSoft.withOpacity(0.08),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: _amberSoft.withOpacity(0.20)),
              ),
              child: Row(
                children: [
                  Icon(
                    EvaIcons.alertTriangleOutline,
                    size: 15,
                    color: _amberSoft,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      result.proctorMessage!,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: _amberSoft,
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
              padding: const EdgeInsets.only(top: 12),
              child: SizedBox(
                width: double.infinity,
                height: 36,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _primarySoft,
                    side: BorderSide(color: _primarySoft.withOpacity(0.35)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(9),
                    ),
                  ),
                  icon: const Icon(EvaIcons.pieChartOutline, size: 15),
                  label: Text(
                    AppHelper.translate("view_statistics_and_key"),
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 11.5,
                    ),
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
      padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: color.withOpacity(0.18)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 15),
          const SizedBox(width: 7),
          Flexible(
            child: Text(
              message,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.w600,
                fontSize: 11.5,
              ),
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
        _roseSoft,
        AppHelper.translate("device_not_supported"),
      );
    }

    if (activeResult != null) {
      if (controller.isLockedToAnotherDevice(activeResult)) {
        return _buildInfoBox(
          EvaIcons.lockOutline,
          _roseSoft,
          AppHelper.translate(
            "session_locked_on_other_device",
            args: [activeResult.deviceInfo ?? AppHelper.translate("unknown_label")],
          ),
        );
      }

      if (requiresToken) {
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: _primarySoft.withOpacity(0.10),
                foregroundColor: _primarySoft,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(9),
                ),
                elevation: 0,
                minimumSize: const Size(110, 38),
              ),
              icon: const Icon(EvaIcons.keypadOutline, size: 15),
              label: Text(
                AppHelper.translate("token_label"),
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 11.5,
                ),
              ),
              onPressed: () {
                final isValid = controller.validateExamAvailability(
                  context,
                  activeResult.classroomId,
                );
                if (isValid && context.mounted) {
                  _openManualEntry(
                    context,
                    activeResult.classroomId,
                    examResultId: activeResult.id,
                  );
                }
              },
            ),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: _amberSoft,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(9),
                ),
                elevation: 0,
                minimumSize: const Size(110, 38),
              ),
              icon: const Icon(Icons.qr_code_scanner, size: 15),
              label: Text(
                AppHelper.translate("scan_qr"),
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 11.5,
                ),
              ),
              onPressed: () {
                final isValid = controller.validateExamAvailability(
                  context,
                  activeResult.classroomId,
                );
                if (isValid && context.mounted) {
                  _openBarcodeScanner(
                    context,
                    activeResult.classroomId,
                    examResultId: activeResult.id,
                  );
                }
              },
            ),
          ],
        );
      } else {
        return FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: _emeraldSoft,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(9),
            ),
            elevation: 0,
            minimumSize: const Size(132, 38),
          ),
          icon: const Icon(EvaIcons.playCircleOutline, size: 15),
          label: Text(
            AppHelper.translate("continue_exam"),
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 12,
            ),
          ),
          onPressed: () {
            final isValid = controller.validateExamAvailability(
              context,
              activeResult.classroomId,
            );
            if (isValid && context.mounted) {
              controller.startExam(
                context,
                activeResult.classroomId,
                examResultId: activeResult.id,
              );
            }
          },
        );
      }
    }

    if (!controller.canStartNew) {
      return _buildInfoBox(
        EvaIcons.alertCircleOutline,
        _roseSoft,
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
          _skySoft,
          AppHelper.translate(
            "available_at_date",
            args: [DateFormat('dd MMM HH:mm').format(earliestStart)],
          ),
        );
      }

      if (hasEnded) {
        return _buildInfoBox(
          EvaIcons.closeCircleOutline,
          _textSub,
          AppHelper.translate("exam_time_has_ended"),
        );
      }

      if (requiresToken) {
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: _primarySoft.withOpacity(0.10),
                foregroundColor: _primarySoft,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(9),
                ),
                elevation: 0,
                minimumSize: const Size(110, 38),
              ),
              icon: const Icon(EvaIcons.keypadOutline, size: 15),
              label: Text(
                AppHelper.translate("manual_token"),
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 11.5,
                ),
              ),
              onPressed: () => _handleStudentAction(
                context,
                (cId) => _openManualEntry(context, cId),
              ),
            ),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: _primarySoft,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(9),
                ),
                elevation: 0,
                minimumSize: const Size(110, 38),
              ),
              icon: const Icon(Icons.qr_code_scanner, size: 15),
              label: Text(
                AppHelper.translate("scan_qr"),
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 11.5,
                ),
              ),
              onPressed: () => _handleStudentAction(
                context,
                (cId) => _openBarcodeScanner(context, cId),
              ),
            ),
          ],
        );
      } else {
        return FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: _primarySoft,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(9),
            ),
            elevation: 0,
            minimumSize: const Size(132, 38),
          ),
          icon: const Icon(EvaIcons.playCircleOutline, size: 15),
          label: Text(
            AppHelper.translate("start_exam"),
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 12,
            ),
          ),
          onPressed: () => _handleStudentAction(
            context,
            (cId) => controller.startExam(context, cId),
          ),
        );
      }
    } else {
      return _buildInfoBox(
        EvaIcons.slashOutline,
        _textSub,
        AppHelper.translate("not_registered_in_this_exam"),
      );
    }
  }

  Widget _buildTeacherAction(BuildContext context) {
    return FilledButton.icon(
      style: FilledButton.styleFrom(
        backgroundColor: _primarySoft,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(9),
        ),
        elevation: 0,
        minimumSize: const Size(140, 38),
      ),
      onPressed: () => AppRoutes.pushGlobalScreen(
        child: ExamMonitorScreen(examId: widget.examId),
      ),
      icon: const Icon(EvaIcons.gridOutline, color: Colors.white, size: 15),
      label: Text(
        AppHelper.translate("monitor_exam"),
        style: const TextStyle(
          fontWeight: FontWeight.w600,
          color: Colors.white,
          fontSize: 12,
        ),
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
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Container(
      color: backgroundColor,
      child: _tabBar,
    );
  }

  @override
  bool shouldRebuild(_SliverAppBarDelegate oldDelegate) => false;
}

// =========================================================================
// INTERACTIVE 3D EXAM DETAIL SHIELD & ASSESSMENT PRISM PAINTER
// =========================================================================
class _Interactive3DExamDetailPainter extends CustomPainter {
  final int activeDeckIdx;
  final double idlePhase;
  final double rotX;
  final double rotY;
  final Color primaryColor;
  final Color emeraldColor;
  final Color skyColor;
  final Color violetColor;
  final bool isDark;

  _Interactive3DExamDetailPainter({
    required this.activeDeckIdx,
    required this.idlePhase,
    required this.rotX,
    required this.rotY,
    required this.primaryColor,
    required this.emeraldColor,
    required this.skyColor,
    required this.violetColor,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width - 76, size.height * 0.54);
    const double focalLength = 250.0;
    final double wavePhase = idlePhase * 2 * math.pi;
    final double floatY = math.sin(wavePhase * 0.5) * 3.0;

    Offset project(double x, double y, double z) {
      final ry = rotY + math.sin(wavePhase * 0.25) * 0.07;
      final rx = rotX + math.cos(wavePhase * 0.25) * 0.035;

      final cosY = math.cos(ry);
      final sinY = math.sin(ry);
      final x1 = x * cosY - z * sinY;
      final z1 = z * cosY + x * sinY;

      final cosX = math.cos(rx);
      final sinX = math.sin(rx);
      final y2 = (y + floatY) * cosX - z1 * sinX;
      final z2 = z1 * cosX + (y + floatY) * sinX;

      final scale = focalLength / (focalLength + z2 + 100);
      return Offset(center.dx + x1 * scale, center.dy + y2 * scale);
    }

    final Color activeColor = activeDeckIdx == 0
        ? primaryColor
        : activeDeckIdx == 1
        ? skyColor
        : emeraldColor;

    // 1. Soft Ambient Glow
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(center.dx, center.dy + 25),
        width: 120,
        height: 22,
      ),
      Paint()
        ..color = activeColor.withOpacity(isDark ? 0.18 : 0.10)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
    );

    // 2. Three 3D Tilted Orbital Rings (Rules, Schedule, History)
    final List<({double radius, double tiltZ, Color color, int idx})> rings = [
      (radius: 33.0, tiltZ: 0.24, color: primaryColor, idx: 0),
      (radius: 44.0, tiltZ: -0.20, color: skyColor, idx: 1),
      (radius: 55.0, tiltZ: 0.12, color: emeraldColor, idx: 2),
    ];

    for (final ring in rings) {
      final isSelectedRing = ring.idx == activeDeckIdx;
      final path = Path();
      const int segs = 36;
      for (int i = 0; i <= segs; i++) {
        final a = (i / segs) * 2 * math.pi;
        final rx = math.cos(a) * ring.radius;
        final rz = math.sin(a) * ring.radius;
        final ry = math.sin(a) * ring.radius * ring.tiltZ;
        final pt = project(rx, ry, rz);
        if (i == 0) {
          path.moveTo(pt.dx, pt.dy);
        } else {
          path.lineTo(pt.dx, pt.dy);
        }
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = ring.color.withOpacity(
            isSelectedRing ? (isDark ? 0.55 : 0.42) : (isDark ? 0.20 : 0.14),
          )
          ..style = PaintingStyle.stroke
          ..strokeWidth = isSelectedRing ? 1.5 : 0.9,
      );

      final satAngle = wavePhase * (ring.idx == 0 ? 1.0 : (ring.idx == 1 ? -0.75 : 0.55)) + (ring.idx * 2.0);
      final sx = math.cos(satAngle) * ring.radius;
      final sz = math.sin(satAngle) * ring.radius;
      final sy = math.sin(satAngle) * ring.radius * ring.tiltZ;
      final satPt = project(sx, sy, sz);

      canvas.drawCircle(
        satPt,
        isSelectedRing ? 3.8 : 2.6,
        Paint()..color = ring.color,
      );
    }

    // 3. Central 3D Hexagonal / Shield Assessment Prism
    final double spin = math.sin(wavePhase * 0.5) * 0.20;
    Offset projShield(double lx, double ly, double lz) {
      final cx = lx * math.cos(spin) - lz * math.sin(spin);
      final cz = lz * math.cos(spin) + lx * math.sin(spin);
      return project(cx, ly, cz);
    }

    final List<Offset> frontPts = [
      projShield(0, -24, -4),
      projShield(19, -15, -4),
      projShield(16, 10, -4),
      projShield(0, 24, -4),
      projShield(-16, 10, -4),
      projShield(-19, -15, -4),
    ];

    final shieldPath = Path()..moveTo(frontPts.first.dx, frontPts.first.dy);
    for (final p in frontPts.skip(1)) {
      shieldPath.lineTo(p.dx, p.dy);
    }
    shieldPath.close();

    canvas.drawPath(
      shieldPath,
      Paint()..color = isDark ? const Color(0xFF1E293B).withOpacity(0.95) : Colors.white.withOpacity(0.96),
    );
    canvas.drawPath(
      shieldPath,
      Paint()
        ..color = activeColor.withOpacity(0.75)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );

    // Checkmark / Assessment Emblem inside the 3D Shield
    final c1 = projShield(-7, 0, -5);
    final c2 = projShield(-2, 6, -5);
    final c3 = projShield(8, -6, -5);
    final checkPath = Path()
      ..moveTo(c1.dx, c1.dy)
      ..lineTo(c2.dx, c2.dy)
      ..lineTo(c3.dx, c3.dy);
    canvas.drawPath(
      checkPath,
      Paint()
        ..color = activeColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _Interactive3DExamDetailPainter oldDelegate) => true;
}
