import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/features/backend/online_exam/views/exam_monitor_screen.dart';
import 'package:skulhub/models/online_exam/exam_result_model.dart';
import 'package:skulhub/models/online_exam/online_exam_model.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/config/themes/app_theme.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/app_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:universal_platform/universal_platform.dart';

import '../components/exam_leaderboard_section.dart';
import '../controllers/online_exam_detail_controller.dart';

List<Color> _softColorfulPair(String seed, {int fallbackIndex = 0}) {
  const pairs = [
    [Color(0xFF6366F1), Color(0xFF38BDF8)], // Soft Indigo -> Sky
    [Color(0xFF14B8A6), Color(0xFF34D399)], // Soft Teal -> Mint
    [Color(0xFFEC4899), Color(0xFFA78BFA)], // Soft Rose -> Lavender
    [Color(0xFFF59E0B), Color(0xFFFB7185)], // Soft Amber -> Coral
    [Color(0xFF8B5CF6), Color(0xFF60A5FA)], // Soft Violet -> Periwinkle
    [Color(0xFF0EA5E9), Color(0xFF2DD4BF)], // Soft Azure -> Aqua
  ];
  final hash = seed.isNotEmpty ? seed.hashCode.abs() : fallbackIndex;
  return pairs[hash % pairs.length];
}

IconData _getDetailWatermark(String keyStr) {
  const icons = [
    Remix.book_read_line,
    Remix.compass_3_line,
    Remix.award_line,
    Remix.computer_line,
    Remix.file_list_3_line,
    Remix.calendar_check_line,
  ];
  final hash = keyStr.isNotEmpty ? keyStr.hashCode.abs() : 0;
  return icons[hash % icons.length];
}

class _RuleItemData {
  final IconData icon;
  final String title;
  final String subtitle;

  const _RuleItemData({
    required this.icon,
    required this.title,
    required this.subtitle,
  });
}

class OnlineExamDetailScreen extends StatefulWidget {
  final String examId;
  const OnlineExamDetailScreen({super.key, required this.examId});

  @override
  State<OnlineExamDetailScreen> createState() => _OnlineExamDetailScreenState();
}

class _OnlineExamDetailScreenState extends State<OnlineExamDetailScreen> with SingleTickerProviderStateMixin {
  late OnlineExamDetailController controller;
  late TabController _tabController;
  final ValueNotifier<int> _activeTabIndex = ValueNotifier<int>(0);

  Color get _brandBlue => AppTheme.primary(context);
  Color get _ongoingGreen => AppTheme.successColor;

  bool get _isDark => AppTheme.isDark(context);
  Color get _cardBg => AppTheme.cardBg(context);
  Color get _scaffoldBg => AppTheme.scaffoldBg(context);
  Color get _subtleBg => AppTheme.subtleBg(context);
  Color get _borderColor => AppTheme.borderColor(context);
  Color get _textMain => AppTheme.textMain(context);
  Color get _textSub => AppTheme.textSub(context);

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      OnlineExamDetailController(examId: widget.examId),
      tag: widget.examId,
    );

    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (_activeTabIndex.value != _tabController.index) {
        _activeTabIndex.value = _tabController.index;
      }
      if (_tabController.index == 1) {
        controller.fetchLeaderboardIfNeeded();
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _activeTabIndex.dispose();
    Get.delete<OnlineExamDetailController>(tag: widget.examId);
    super.dispose();
  }

  String _getStatusLabel(String status) {
    switch (status.toUpperCase()) {
      case 'ONGOING':
        return AppHelper.translate("status_ongoing");
      case 'UPCOMING':
        return AppHelper.translate("status_upcoming");
      case 'FINISHED':
      default:
        return AppHelper.translate("status_finished");
    }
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
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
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
                    Navigator.pop(
                      scannerContext,
                      capture.barcodes.first.rawValue!,
                    );
                  }
                },
              ),
              Center(
                child: Container(
                  width: 240,
                  height: 240,
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: Colors.white.withOpacity(0.85),
                      width: 2.5,
                    ),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Center(
                    child: Text(
                      AppHelper.translate("point_qr_here"),
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.8),
                        fontWeight: FontWeight.w500,
                        fontSize: 12,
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
                      icon: const Icon(
                        Icons.flash_on,
                        color: Colors.white,
                        size: 26,
                      ),
                      onPressed: () => scannerController.toggleTorch(),
                    ),
                    const SizedBox(width: 40),
                    IconButton(
                      icon: const Icon(
                        Icons.flip_camera_ios,
                        color: Colors.white,
                        size: 26,
                      ),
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
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: _borderColor, width: 0.8),
          ),
          title: Text(
            AppHelper.translate("exam_token"),
            style: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 14.5,
              color: _textMain,
            ),
          ),
          content: SizedBox(
            height: 42,
            child: TextField(
              controller: tokenController,
              textAlignVertical: TextAlignVertical.center,
              style: TextStyle(fontSize: 12.5, color: _textMain),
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
                hintStyle: TextStyle(fontSize: 12, color: _textSub),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: _borderColor, width: 0.8),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: _borderColor, width: 0.8),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: _brandBlue, width: 1.0),
                ),
                filled: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
                fillColor: _subtleBg,
                prefixIcon: Icon(
                  EvaIcons.keypadOutline,
                  size: 16,
                  color: _textSub,
                ),
              ),
            ),
          ),
          actionsPadding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              style: TextButton.styleFrom(minimumSize: const Size(72, 36)),
              child: Text(
                AppHelper.translate("cancel_id"),
                style: TextStyle(
                  fontWeight: FontWeight.w500,
                  fontSize: 12,
                  color: _textSub,
                ),
              ),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: _brandBlue,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                elevation: 0,
                minimumSize: const Size(88, 36),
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
                  fontSize: 12,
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
      AppSnackbar.error(
        context,
        AppHelper.translate("not_registered_in_class_for_exam"),
      );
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
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppHelper.translate("select_class"),
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: _textMain,
                ),
              ),
              const SizedBox(height: 12),
              ...relevantClasses.map(
                (classId) => Padding(
                  padding: const EdgeInsets.only(bottom: 6.0),
                  child: ListTile(
                    dense: true,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                      side: BorderSide(color: _borderColor, width: 0.8),
                    ),
                    tileColor: _subtleBg,
                    title: Text(
                      controller.getClassName(classId),
                      style: TextStyle(
                        fontWeight: FontWeight.w500,
                        fontSize: 12.5,
                        color: _textMain,
                      ),
                    ),
                    trailing: Icon(
                      Remix.arrow_right_s_line,
                      size: 16,
                      color: _brandBlue,
                    ),
                    onTap: () {
                      Navigator.pop(ctx);
                      final isValid = controller.validateExamAvailability(
                        context,
                        classId,
                      );
                      if (isValid && context.mounted) onSelected(classId);
                    },
                  ),
                ),
              ),
            ],
          ),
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
        icon: const Icon(Remix.arrow_left_line, size: 19),
      ),
      title: Text(
        AppHelper.translate("exam_detail_caps"),
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: _textSub,
          letterSpacing: 1.0,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final double hPadding = isDesktop ? 24.0 : 14.0;

    return Scaffold(
      backgroundColor: _scaffoldBg,
      appBar: _buildCompactAppBar(),
      bottomNavigationBar: isDesktop
          ? null
          : Obx(() {
              if (controller.isLoading.value || controller.exam.value == null) {
                return const SizedBox.shrink();
              }
              return Container(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                decoration: BoxDecoration(
                  color: _cardBg,
                  border: Border(top: BorderSide(color: _borderColor, width: 0.8)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(_isDark ? 0.24 : 0.05),
                      blurRadius: 14,
                      offset: const Offset(0, -4),
                    ),
                  ],
                ),
                child: SafeArea(
                  top: false,
                  child: SizedBox(
                    width: double.infinity,
                    child: controller.isStudent ? _buildStudentActionArea(context, fullWidth: true) : _buildTeacherAction(context, fullWidth: true),
                  ),
                ),
              );
            }),
      body: Obx(() {
        if (controller.isLoading.value) {
          return const Center(child: LoadingAnimationWidget());
        }
        if (controller.errorMessage.isNotEmpty) {
          return Center(
            child: Text(
              controller.errorMessage.value,
              style: TextStyle(color: _textSub, fontSize: 12.5),
            ),
          );
        }

        final exam = controller.exam.value;
        if (exam == null) {
          return Center(
            child: Text(
              AppHelper.translate("exam_not_found"),
              style: TextStyle(fontSize: 12.5, color: _textSub),
            ),
          );
        }

        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 880),
            child: ValueListenableBuilder<int>(
              valueListenable: _activeTabIndex,
              builder: (context, tabIdx, _) {
                return CustomScrollView(
                  physics: const BouncingScrollPhysics(),
                  slivers: [
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(hPadding, 10, hPadding, 12),
                        child: _buildHeaderInfo(exam, isDesktop: isDesktop),
                      ),
                    ),
                    SliverPersistentHeader(
                      pinned: true,
                      delegate: _SliverPillTabDelegate(
                        backgroundColor: _scaffoldBg,
                        child: Padding(
                          padding: EdgeInsets.symmetric(horizontal: hPadding, vertical: 6),
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: _cardBg,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: _borderColor, width: 0.8),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: _buildPillTabButton(
                                    icon: Remix.dashboard_line,
                                    label: AppHelper.translate("overview_tab"),
                                    isActive: tabIdx == 0,
                                    onTap: () => _tabController.animateTo(0),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: _buildPillTabButton(
                                    icon: Remix.trophy_line,
                                    label: AppHelper.translate("leaderboard_tab"),
                                    isActive: tabIdx == 1,
                                    onTap: () => _tabController.animateTo(1),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(
                        hPadding,
                        12,
                        hPadding,
                        isDesktop ? 48 : 28,
                      ),
                      sliver: tabIdx == 0
                          ? _buildOverviewSliver(
                              exam,
                              isDesktop: isDesktop,
                            )
                          : _buildLeaderboardSliver(),
                    ),
                  ],
                );
              },
            ),
          ),
        );
      }),
    );
  }

  Widget _buildPillTabButton({
    required IconData icon,
    required String label,
    required bool isActive,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(9),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 8.5, horizontal: 12),
        decoration: BoxDecoration(
          color: isActive ? _brandBlue.withOpacity(_isDark ? 0.22 : 0.10) : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color: isActive ? _brandBlue.withOpacity(0.32) : Colors.transparent,
            width: 0.8,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 14.5,
              color: isActive ? _brandBlue : _textSub,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
                color: isActive ? _brandBlue : _textSub,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // GOOGLE CLASSROOM STYLE FUTURISTIC FLAT HEADER BANNER + METRIC STRIP
  // ===========================================================================

  Widget _buildHeaderInfo(OnlineExamModel exam, {required bool isDesktop}) {
    final timeStatus = controller.currentExamTimeStatus;
    final statusLabel = _getStatusLabel(timeStatus);
    final scheduleWindow = controller.currentExamScheduleWindowText;
    final isOngoing = timeStatus == 'ONGOING';
    final seedKey = exam.subjectId.isNotEmpty ? exam.subjectId : exam.id;
    final bannerColors = _softColorfulPair(seedKey);
    final bannerWatermark = _getDetailWatermark(seedKey);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. Modern Minimalist Exam Hero Card with Soft Ambient Overlay
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: bannerColors.first.withOpacity(_isDark ? 0.30 : 0.20), width: 0.8),
            boxShadow: [
              BoxShadow(
                color: bannerColors.first.withOpacity(_isDark ? 0.12 : 0.07),
                blurRadius: 18,
                spreadRadius: -4,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(13.5),
            child: Stack(
              children: [
                Positioned.fill(
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          bannerColors.first.withOpacity(_isDark ? 0.20 : 0.11),
                          bannerColors.last.withOpacity(_isDark ? 0.10 : 0.05),
                          Colors.transparent,
                        ],
                        begin: Alignment.topRight,
                        end: Alignment.bottomLeft,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  right: 16,
                  bottom: -6,
                  child: Icon(
                    bannerWatermark,
                    size: 68,
                    color: bannerColors.first.withOpacity(_isDark ? 0.09 : 0.055),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    isDesktop ? 20 : 14,
                    12,
                    isDesktop ? 20 : 14,
                    14,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Builder(
                        builder: (context) {
                          final statusBadge = AppTheme.statusBadge(context, timeStatus);
                          return Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7.5,
                                  vertical: 2.5,
                                ),
                                decoration: BoxDecoration(
                                  color: statusBadge.bg,
                                  borderRadius: BorderRadius.circular(5),
                                  border: Border.all(color: statusBadge.border, width: 0.7),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 5,
                                      height: 5,
                                      decoration: BoxDecoration(
                                        color: isOngoing ? statusBadge.dot : statusBadge.text,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      statusLabel,
                                      style: TextStyle(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w600,
                                        color: statusBadge.text,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7.5,
                                  vertical: 2.5,
                                ),
                                decoration: BoxDecoration(
                                  color: bannerColors.first.withOpacity(_isDark ? 0.18 : 0.10),
                                  borderRadius: BorderRadius.circular(5),
                                  border: Border.all(
                                    color: bannerColors.first.withOpacity(0.28),
                                    width: 0.7,
                                  ),
                                ),
                                child: Text(
                                  controller.getSubjectName(),
                                  style: TextStyle(
                                    color: bannerColors.first,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 9.5,
                                  ),
                                ),
                              ),
                              if (exam.category != null && exam.category.toString().trim().isNotEmpty)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 2.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _subtleBg,
                                    borderRadius: BorderRadius.circular(5),
                                    border: Border.all(color: _borderColor, width: 0.7),
                                  ),
                                  child: Text(
                                    exam.category.toString(),
                                    style: TextStyle(
                                      color: _textSub,
                                      fontWeight: FontWeight.w500,
                                      fontSize: 9.5,
                                    ),
                                  ),
                                ),
                              if (exam.code != null && exam.code!.trim().isNotEmpty)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 2.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _subtleBg,
                                    borderRadius: BorderRadius.circular(5),
                                    border: Border.all(color: _borderColor, width: 0.7),
                                  ),
                                  child: Text(
                                    exam.code!,
                                    style: TextStyle(
                                      color: _textSub,
                                      fontWeight: FontWeight.w500,
                                      fontSize: 9.5,
                                    ),
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 10),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              exam.title,
                              style: TextStyle(
                                fontSize: isDesktop ? 20 : 16.5,
                                fontWeight: FontWeight.w600,
                                height: 1.25,
                                color: _textMain,
                                letterSpacing: -0.25,
                              ),
                            ),
                          ),
                          if (isDesktop) ...[
                            const SizedBox(width: 16),
                            controller.isStudent ? _buildStudentActionArea(context) : _buildTeacherAction(context),
                          ],
                        ],
                      ),
                      const SizedBox(height: 5),
                      Row(
                        children: [
                          Icon(
                            Remix.calendar_event_line,
                            size: 13,
                            color: _textSub,
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              scheduleWindow,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w400,
                                color: _textSub,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (exam.description != null && exam.description!.trim().isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          exam.description!,
                          style: TextStyle(
                            color: _textSub,
                            fontSize: 11.5,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // 2. Proportional Modern Futuristic 4-Stat Cards (Full Width)
        _buildDetailsGrid(
          exam,
          accentColor: bannerColors.first,
          isDesktop: isDesktop,
        ),
      ],
    );
  }

  Widget _buildDetailsGrid(
    OnlineExamModel exam, {
    required Color accentColor,
    required bool isDesktop,
  }) {
    final int configuredCount = exam.numberOfQuestions ?? 0;
    final int actualAddedCount = (exam.questions ?? []).length;
    final int displayQuestions = (configuredCount > 0 && actualAddedCount > configuredCount) ? configuredCount : (configuredCount > 0 ? configuredCount : actualAddedCount);

    final String attemptsVal = controller.isStudent ? '${controller.examResults.length} / ${exam.maxAttempts}' : '${exam.maxAttempts}x';

    final items = [
      _buildFlatMetricBox(
        icon: Remix.timer_line,
        value: '${exam.durationMinutes} ${AppHelper.translate("minutes_label")}',
        label: AppHelper.translate("duration_label"),
        accentColor: const Color(0xFF6366F1),
      ),
      _buildFlatMetricBox(
        icon: Remix.medal_line,
        value: '${exam.passingGrade}%',
        label: AppHelper.translate("passing_boundary"),
        accentColor: const Color(0xFF10B981),
      ),
      _buildFlatMetricBox(
        icon: Remix.file_list_3_line,
        value: '$displayQuestions',
        label: AppHelper.translate("questions_label"),
        accentColor: const Color(0xFF0EA5E9),
      ),
      _buildFlatMetricBox(
        icon: Remix.repeat_line,
        value: attemptsVal,
        label: AppHelper.translate("max_attempts_label"),
        accentColor: const Color(0xFFF59E0B),
      ),
    ];

    if (!isDesktop) {
      return Column(
        children: [
          Row(
            children: [
              Expanded(child: items[0]),
              const SizedBox(width: 8),
              Expanded(child: items[1]),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: items[2]),
              const SizedBox(width: 8),
              Expanded(child: items[3]),
            ],
          ),
        ],
      );
    }

    return Row(
      children: [
        Expanded(child: items[0]),
        const SizedBox(width: 8),
        Expanded(child: items[1]),
        const SizedBox(width: 8),
        Expanded(child: items[2]),
        const SizedBox(width: 8),
        Expanded(child: items[3]),
      ],
    );
  }

  Widget _buildFlatMetricBox({
    required IconData icon,
    required String value,
    required String label,
    required Color accentColor,
  }) {
    return Container(
      constraints: const BoxConstraints(minHeight: 88),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: accentColor.withOpacity(_isDark ? 0.28 : 0.18),
          width: 0.8,
        ),
        gradient: LinearGradient(
          colors: [
            accentColor.withOpacity(_isDark ? 0.14 : 0.065),
            Colors.transparent,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: accentColor.withOpacity(_isDark ? 0.08 : 0.045),
            blurRadius: 12,
            spreadRadius: -3,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    color: _textSub,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: accentColor.withOpacity(_isDark ? 0.22 : 0.12),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(icon, size: 16, color: accentColor),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 17.5,
              color: _textMain,
              letterSpacing: -0.3,
              height: 1.15,
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // OVERVIEW TAB (CLEAN NEUTRAL STRUCTURED LAYOUT)
  // ==========================================

  Widget _buildOverviewSliver(OnlineExamModel exam, {required bool isDesktop}) {
    return SliverToBoxAdapter(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (controller.isStudent) ...[
            _buildStudentHistorySection(),
            const SizedBox(height: 14),
          ] else ...[
            _buildProctorOverviewCard(exam),
            const SizedBox(height: 14),
          ],
          _buildClassScheduleSection(exam),
          const SizedBox(height: 14),
          _buildRulesAndPlatformsSection(exam),
        ],
      ),
    );
  }

  Widget _buildClassScheduleSection(OnlineExamModel exam) {
    final classIds = controller.myRelevantClassIds.isNotEmpty ? controller.myRelevantClassIds : exam.assignedClassIds;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _borderColor, width: 0.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Remix.calendar_check_line,
                size: 14.5,
                color: _brandBlue,
              ),
              const SizedBox(width: 7),
              Text(
                AppHelper.translate("schedule_label"),
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: _textMain,
                ),
              ),
              const Spacer(),
              Text(
                '${classIds.length} ${AppHelper.translate("classes_label")}',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w400,
                  color: _textSub,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (classIds.isEmpty)
            Text(
              AppHelper.translate("no_classes_assigned"),
              style: TextStyle(fontSize: 11.5, color: _textSub),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: classIds.length,
              separatorBuilder: (_, __) => const SizedBox(height: 6),
              itemBuilder: (context, idx) {
                final cId = classIds[idx];
                final cName = controller.getClassName(cId);
                final sched = exam.classSchedules[cId];
                final st = controller.getClassScheduleStatus(cId);
                final badge = AppTheme.statusBadge(context, st);
                final stLabel = _getStatusLabel(st);
                final relText = controller.getClassScheduleRelativeText(cId);

                String dateWindow = AppHelper.translate("not_set");
                if (sched != null) {
                  final startSchool = AppService.toSchoolTime(sched.start);
                  final endSchool = AppService.toSchoolTime(sched.end);
                  final sameDay = startSchool.year == endSchool.year && startSchool.month == endSchool.month && startSchool.day == endSchool.day;
                  dateWindow = sameDay ? '${DateFormat('dd MMM yyyy').format(startSchool)} • ${DateFormat('HH:mm').format(startSchool)} - ${DateFormat('HH:mm').format(endSchool)}' : '${DateFormat('dd MMM HH:mm').format(startSchool)} - ${DateFormat('dd MMM HH:mm').format(endSchool)}';
                }

                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: _subtleBg,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: _borderColor, width: 0.6),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              cName,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: _textMain,
                              ),
                            ),
                            const SizedBox(height: 1.5),
                            Text(
                              dateWindow,
                              style: TextStyle(
                                fontSize: 10.5,
                                color: _textSub,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: badge.bg,
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(
                                color: badge.border,
                                width: 0.6,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 4.5,
                                  height: 4.5,
                                  decoration: BoxDecoration(
                                    color: badge.dot,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 3.5),
                                Text(
                                  stLabel,
                                  style: TextStyle(
                                    fontSize: 9,
                                    fontWeight: FontWeight.w500,
                                    color: badge.text,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (relText.isNotEmpty && st != 'FINISHED') ...[
                            const SizedBox(height: 2),
                            Text(
                              relText,
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w400,
                                color: _textSub,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _buildRulesAndPlatformsSection(OnlineExamModel exam) {
    final List<_RuleItemData> rules = [
      _RuleItemData(
        icon: Remix.shield_keyhole_line,
        title: AppHelper.translate("active_proctoring"),
        subtitle: AppHelper.translate("active_proctoring_desc"),
      ),
      if (exam.needsFaceVerification)
        _RuleItemData(
          icon: Remix.user_smile_line,
          title: AppHelper.translate("face_verification"),
          subtitle: AppHelper.translate("face_verification_rule_desc"),
        ),
      if (exam.enableSuspiciousProtection)
        _RuleItemData(
          icon: Remix.alarm_warning_line,
          title: AppHelper.translate("anti_cheating"),
          subtitle: AppHelper.translate(
            "anti_cheating_rule_desc",
            args: ['${exam.suspiciousTolerance}'],
          ),
        ),
      if (exam.disableScreenCapture)
        _RuleItemData(
          icon: EvaIcons.videoOffOutline,
          title: AppHelper.translate("block_screenshot"),
          subtitle: AppHelper.translate("block_screenshot_rule_desc"),
        ),
      if (exam.isRandomQuestion)
        _RuleItemData(
          icon: EvaIcons.shuffle2Outline,
          title: AppHelper.translate("randomize_questions"),
          subtitle: AppHelper.translate("randomize_questions_rule_desc"),
        ),
    ];

    final platforms = exam.supportedPlatforms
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

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _borderColor, width: 0.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Remix.shield_check_line,
                size: 14.5,
                color: _brandBlue,
              ),
              const SizedBox(width: 7),
              Text(
                AppHelper.translate("rules_and_security"),
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: _textMain,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: rules.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final r = rules[index];
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: _subtleBg,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: _borderColor, width: 0.6),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: _cardBg,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: _borderColor, width: 0.6),
                      ),
                      child: Icon(r.icon, size: 13.5, color: _textSub),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            r.title,
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                              color: _textMain,
                            ),
                          ),
                          const SizedBox(height: 1.5),
                          Text(
                            r.subtitle,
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
          ),
          if (platforms.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Divider(height: 1, thickness: 0.6, color: _borderColor),
            ),
            Text(
              AppHelper.translate("supported_platforms"),
              style: TextStyle(
                fontWeight: FontWeight.w500,
                fontSize: 11,
                color: _textSub,
              ),
            ),
            const SizedBox(height: 7),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: platforms.map<Widget>((p) => _buildPlatformChip(context, p)).toList(),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildProctorOverviewCard(OnlineExamModel exam) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _borderColor, width: 0.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                EvaIcons.gridOutline,
                size: 14.5,
                color: _brandBlue,
              ),
              const SizedBox(width: 7),
              Text(
                AppHelper.translate("performance_summary"),
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: _textMain,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: _subtleBg,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: _borderColor, width: 0.6),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildKeyValRow(
                  AppHelper.translate("subject_label"),
                  controller.getSubjectName(),
                ),
                const SizedBox(height: 6),
                _buildKeyValRow(
                  AppHelper.translate("exam_code"),
                  (exam.code != null && exam.code!.isNotEmpty) ? exam.code! : '-',
                ),
                const SizedBox(height: 6),
                _buildKeyValRow(
                  AppHelper.translate("academic_year_semester"),
                  '${exam.academicYear} / ${exam.semester}',
                ),
                const SizedBox(height: 6),
                _buildKeyValRow(
                  AppHelper.translate("passing_boundary"),
                  '${exam.passingGrade}%',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildKeyValRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w400,
            color: _textSub,
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: _textMain,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStudentHistorySection() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _borderColor, width: 0.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Remix.history_line,
                size: 14.5,
                color: _brandBlue,
              ),
              const SizedBox(width: 7),
              Text(
                AppHelper.translate("your_exam_history"),
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: _textMain,
                ),
              ),
              const Spacer(),
              if (controller.examResults.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 1.5,
                  ),
                  decoration: BoxDecoration(
                    color: _subtleBg,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: _borderColor, width: 0.6),
                  ),
                  child: Text(
                    '${controller.examResults.length}',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: _textSub,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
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
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
              decoration: BoxDecoration(
                color: _subtleBg,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _borderColor, width: 0.6),
              ),
              child: Column(
                children: [
                  Icon(
                    EvaIcons.inboxOutline,
                    size: 26,
                    color: _textSub.withOpacity(0.45),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    AppHelper.translate("you_never_attempted_this_exam"),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: _textSub,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                ],
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: controller.examResults.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, idx) {
                final attemptNum = controller.examResults.length - idx;
                return _buildResultCard(
                  context,
                  controller.examResults[idx],
                  attemptNum: attemptNum,
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _buildLeaderboardSliver() {
    return SliverToBoxAdapter(
      child: ExamLeaderboardSection(controller: controller),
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
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4.5),
      decoration: BoxDecoration(
        color: _subtleBg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: _borderColor, width: 0.6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: _textSub),
          const SizedBox(width: 5),
          Text(
            platform,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w500,
              color: _textMain,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildResultCard(
    BuildContext context,
    ExamResultModel result, {
    required int attemptNum,
  }) {
    final bool isCompleted = result.status == ExamResultStatus.submitted || result.status == ExamResultStatus.auto_submitted || result.status == ExamResultStatus.suspended;

    AppStatusTone tone = AppStatusTone.warning;
    String statusText = AppHelper.translate("in_progress_caps");

    if (result.status == ExamResultStatus.suspended) {
      tone = AppStatusTone.danger;
      statusText = AppHelper.translate("suspended_caps");
    } else if (isCompleted) {
      if (result.passingStatus == ExamPassingStatus.passed) {
        tone = AppStatusTone.success;
        statusText = AppHelper.translate("passed_caps");
      } else {
        tone = AppStatusTone.danger;
        statusText = AppHelper.translate("failed_caps");
      }
    }

    final badgeStyle = AppTheme.softBadge(context, tone);
    final Color badgeBg = badgeStyle.bg;
    final Color badgeText = badgeStyle.text;

    final durationText = '${(result.timeSpentSeconds / 60).floor()}m ${result.timeSpentSeconds % 60}s';

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _subtleBg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _borderColor, width: 0.7),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        AppHelper.translate(
                          "attempt_number",
                          args: ['$attemptNum'],
                        ),
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 12,
                          color: _textMain,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: badgeBg,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          statusText,
                          style: TextStyle(
                            color: badgeText,
                            fontSize: 8.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    result.startAt != null ? '${DateFormat('dd MMM yyyy, HH:mm').format(AppService.toSchoolTime(result.startAt!.toDate()))} • $durationText' : durationText,
                    style: TextStyle(
                      fontSize: 10.5,
                      color: _textSub,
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
                        fontWeight: FontWeight.w600,
                        fontSize: 15.5,
                        color: _textMain,
                      ),
                    ),
                    Text(
                      AppHelper.translate("final_score"),
                      style: TextStyle(
                        fontSize: 9.5,
                        color: _textSub,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ],
                ),
            ],
          ),
          if ((result.proctorMessage ?? '').isNotEmpty)
            Container(
              margin: const EdgeInsets.only(top: 8),
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: _cardBg,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: _borderColor, width: 0.7),
              ),
              child: Row(
                children: [
                  Icon(
                    EvaIcons.alertTriangleOutline,
                    size: 13.5,
                    color: _textSub,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      result.proctorMessage!,
                      style: TextStyle(
                        fontSize: 11,
                        color: _textMain,
                        fontWeight: FontWeight.w400,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (isCompleted && (controller.exam.value?.viewStatisticAfterExamFinish ?? false))
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: SizedBox(
                width: double.infinity,
                height: 34,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _brandBlue,
                    side: BorderSide(
                      color: _brandBlue.withOpacity(0.45),
                      width: 0.8,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(7),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                  ),
                  icon: Icon(
                    EvaIcons.pieChartOutline,
                    size: 13.5,
                    color: _brandBlue,
                  ),
                  label: Text(
                    AppHelper.translate("view_statistics_and_key"),
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 11,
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

  Widget _buildInfoBox(IconData icon, String message) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8.5, horizontal: 12),
      decoration: BoxDecoration(
        color: _subtleBg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _borderColor, width: 0.8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: _textSub, size: 14.5),
          const SizedBox(width: 7),
          Flexible(
            child: Text(
              message,
              style: TextStyle(
                color: _textSub,
                fontWeight: FontWeight.w500,
                fontSize: 11.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStudentActionArea(
    BuildContext context, {
    bool fullWidth = false,
  }) {
    final activeResult = controller.activeResult;
    final exam = controller.exam.value!;
    final relevantClasses = controller.myRelevantClassIds;

    final bool requiresToken = exam.startToken != null && exam.startToken!.trim().isNotEmpty;

    if (!_isPlatformSupported(exam.supportedPlatforms)) {
      return _buildInfoBox(
        EvaIcons.monitorOutline,
        AppHelper.translate("device_not_supported"),
      );
    }

    if (activeResult != null) {
      if (controller.isLockedToAnotherDevice(activeResult)) {
        return _buildInfoBox(
          EvaIcons.lockOutline,
          AppHelper.translate(
            "session_locked_on_other_device",
            args: [activeResult.deviceInfo ?? "Unknown"],
          ),
        );
      }

      if (requiresToken) {
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: _textMain,
                side: BorderSide(color: _borderColor, width: 0.9),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                minimumSize: const Size(110, 38),
              ),
              icon: Icon(EvaIcons.keypadOutline, size: 14.5, color: _textSub),
              label: Text(
                AppHelper.translate("token_label"),
                style: const TextStyle(
                  fontWeight: FontWeight.w500,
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
                backgroundColor: _brandBlue,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                elevation: 0,
                minimumSize: const Size(110, 38),
              ),
              icon: const Icon(Icons.qr_code_scanner, size: 14.5),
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
            backgroundColor: _ongoingGreen,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
            elevation: 0,
            minimumSize: Size(fullWidth ? double.infinity : 135, 38),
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
          AppHelper.translate(
            "available_at_date",
            args: [DateFormat('dd MMM HH:mm').format(AppService.toSchoolTime(earliestStart))],
          ),
        );
      }

      if (hasEnded) {
        return _buildInfoBox(
          EvaIcons.closeCircleOutline,
          AppHelper.translate("exam_time_has_ended"),
        );
      }

      if (requiresToken) {
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: _textMain,
                side: BorderSide(color: _borderColor, width: 0.9),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                minimumSize: const Size(110, 38),
              ),
              icon: Icon(EvaIcons.keypadOutline, size: 14.5, color: _textSub),
              label: Text(
                AppHelper.translate("manual_token"),
                style: const TextStyle(
                  fontWeight: FontWeight.w500,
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
                backgroundColor: _brandBlue,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                elevation: 0,
                minimumSize: const Size(110, 38),
              ),
              icon: const Icon(Icons.qr_code_scanner, size: 14.5),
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
            backgroundColor: _brandBlue,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
            elevation: 0,
            minimumSize: Size(fullWidth ? double.infinity : 135, 38),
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
        AppHelper.translate("not_registered_in_this_exam"),
      );
    }
  }

  Widget _buildTeacherAction(BuildContext context, {bool fullWidth = false}) {
    return FilledButton.icon(
      style: FilledButton.styleFrom(
        backgroundColor: _brandBlue,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        elevation: 0,
        minimumSize: Size(fullWidth ? double.infinity : 140, 38),
      ),
      onPressed: () => AppRoutes.pushGlobalScreen(
        child: ExamMonitorScreen(examId: widget.examId),
      ),
      icon: const Icon(EvaIcons.gridOutline, color: Colors.white, size: 14.5),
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

class _SliverPillTabDelegate extends SliverPersistentHeaderDelegate {
  final Widget child;
  final Color backgroundColor;
  final double height;

  _SliverPillTabDelegate({
    required this.child,
    required this.backgroundColor,
    this.height = 56,
  });

  @override
  double get minExtent => height;
  @override
  double get maxExtent => height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Container(
      color: backgroundColor,
      alignment: Alignment.center,
      child: child,
    );
  }

  @override
  bool shouldRebuild(_SliverPillTabDelegate oldDelegate) => oldDelegate.child != child || oldDelegate.backgroundColor != backgroundColor;
}
