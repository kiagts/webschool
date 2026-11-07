import 'dart:math' as math;

import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:percent_indicator/circular_percent_indicator.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/models/online_exam/exam_event_model.dart';
import 'package:skulhub/models/online_exam/online_exam_model.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../controllers/online_exam_event_detail_controller.dart';

// --- SOFT COLORFUL & MINIMALIST SUBJECT THEME PALETTE ---
class _ExamSubjectTheme {
  final Color primary;
  final Color softBg;
  final Color borderTint;
  final IconData icon;

  const _ExamSubjectTheme({
    required this.primary,
    required this.softBg,
    required this.borderTint,
    required this.icon,
  });
}

const List<_ExamSubjectTheme> _examSubjectThemes = [
  _ExamSubjectTheme(
    primary: Color(0xFF4F46E5),
    softBg: Color(0xFFEEF2FF),
    borderTint: Color(0xFFE0E7FF),
    icon: Remix.file_paper_2_line,
  ),
  _ExamSubjectTheme(
    primary: Color(0xFF0D9488),
    softBg: Color(0xFFF0FDFA),
    borderTint: Color(0xFFCCFBF1),
    icon: Remix.book_open_line,
  ),
  _ExamSubjectTheme(
    primary: Color(0xFF0284C7),
    softBg: Color(0xFFF0F9FF),
    borderTint: Color(0xFFE0F2FE),
    icon: Remix.compass_3_line,
  ),
  _ExamSubjectTheme(
    primary: Color(0xFF7C3AED),
    softBg: Color(0xFFF5F3FF),
    borderTint: Color(0xFFEDE9FE),
    icon: Remix.award_line,
  ),
  _ExamSubjectTheme(
    primary: Color(0xFFD97706),
    softBg: Color(0xFFFFFBEB),
    borderTint: Color(0xFFFEF3C7),
    icon: Remix.lightbulb_line,
  ),
  _ExamSubjectTheme(
    primary: Color(0xFFE11D48),
    softBg: Color(0xFFFFF1F2),
    borderTint: Color(0xFFFFE4E6),
    icon: Remix.article_line,
  ),
];

_ExamSubjectTheme _getExamTheme(OnlineExamModel exam, int index) {
  final hash = exam.id.isNotEmpty ? exam.id.hashCode.abs() : index;
  return _examSubjectThemes[hash % _examSubjectThemes.length];
}

// --- DELEGATE UNTUK STICKY TABBAR ---
class _StickyTabBarDelegate extends SliverPersistentHeaderDelegate {
  final Widget child;
  final double height;

  _StickyTabBarDelegate({required this.child, this.height = 46.0});

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return SizedBox.expand(child: child);
  }

  @override
  double get maxExtent => height;

  @override
  double get minExtent => height;

  @override
  bool shouldRebuild(covariant _StickyTabBarDelegate oldDelegate) {
    return oldDelegate.child != child || oldDelegate.height != height;
  }
}

class OnlineExamEventDetailScreen extends StatefulWidget {
  final String eventId;
  const OnlineExamEventDetailScreen({super.key, required this.eventId});

  @override
  State<OnlineExamEventDetailScreen> createState() => _OnlineExamEventDetailScreenState();
}

class _OnlineExamEventDetailScreenState extends State<OnlineExamEventDetailScreen> with TickerProviderStateMixin {
  late OnlineExamEventDetailController controller;
  late TabController _tabController;
  late AnimationController _orbitController;
  final ValueNotifier<int> _activeTabIndex = ValueNotifier<int>(0);
  final dateFormat = DateFormat('dd MMM yyyy');

  // Interactive 3D Canvas Tilt & Phase State
  double _rotX = 0.44;
  double _rotY = -0.26;
  double _extraConstellationPhase = 0.0;

  // Interactive Dual 3D Card-Stack Swipe State
  double _statusDeckDragOffset = 0.0;
  double _examCardDragOffset = 0.0;

  // Dedicated horizontal ScrollControllers for auto-scrolling pills without vertical page jump
  final ScrollController _statusStripScrollCtrl = ScrollController();
  final ScrollController _examStripScrollCtrl = ScrollController();
  final GlobalKey _statusStripViewportKey = GlobalKey();
  final GlobalKey _examStripViewportKey = GlobalKey();
  int _lastScrolledStatusIdx = -1;
  final Map<int, int> _lastScrolledExamByStatus = {};

  final Color _primarySoft = const Color(0xFF4F46E5);
  final Color _emeraldSoft = const Color(0xFF10B981);
  final Color _skySoft = const Color(0xFF0EA5E9);
  final Color _violetSoft = const Color(0xFF8B5CF6);

  // Interactive Grade Report Settings
  String _reportClassId = 'all';
  String _reportSubjectName = OnlineExamEventDetailController.allSubjectsKey;
  String _reportPdfMode = 'full';
  final bool _reportIncludeCharts = true;
  final bool _reportIncludeRanking = true;
  final bool _reportIncludeStaff = true;

  final TextEditingController _searchCtrl = TextEditingController();

  // Root Navigator Export / Print Loading Dialog State
  Worker? _exportWorker;
  Worker? _printWorker;
  Worker? _statusDeckWorker;
  BuildContext? _exportDialogContext;
  bool _isExportDialogShowing = false;

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      OnlineExamEventDetailController(
        context: context,
        eventId: widget.eventId,
      ),
    );

    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(() {
      if (_activeTabIndex.value != _tabController.index) {
        _activeTabIndex.value = _tabController.index;
        if (controller.currentStatusDeckIndex.value != _tabController.index) {
          controller.currentStatusDeckIndex.value = _tabController.index;
        }
      }
    });

    _statusDeckWorker = ever<int>(controller.currentStatusDeckIndex, (idx) {
      final clamped = idx.clamp(0, 2);
      if (_activeTabIndex.value != clamped) {
        _activeTabIndex.value = clamped;
      }
      if (_tabController.index != clamped && mounted) {
        _tabController.animateTo(clamped);
      }
    });

    _orbitController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 24),
    )..repeat();

    _exportWorker = ever(controller.isExporting, (_) => _syncExportLoadingDialog());
    _printWorker = ever(controller.isPrinting, (_) => _syncExportLoadingDialog());
  }

  @override
  void dispose() {
    _exportWorker?.dispose();
    _printWorker?.dispose();
    _statusDeckWorker?.dispose();
    if (_isExportDialogShowing && _exportDialogContext != null) {
      try {
        Navigator.of(_exportDialogContext!, rootNavigator: true).pop();
      } catch (_) {}
    }
    _tabController.dispose();
    _orbitController.dispose();
    _statusStripScrollCtrl.dispose();
    _examStripScrollCtrl.dispose();
    _activeTabIndex.dispose();
    _searchCtrl.dispose();
    Get.delete<OnlineExamEventDetailController>();
    super.dispose();
  }

  void _openExamDetail(OnlineExamModel exam) {
    context.push(
      '${AppUrl.onlineExamEvent}/${controller.eventId}/exam-details/${exam.id}',
    );
  }

  Color _getStatusColorForDeck(int deckIdx) {
    switch (deckIdx) {
      case 0:
        return _emeraldSoft; // Ongoing
      case 1:
        return _skySoft; // Upcoming
      case 2:
        return _violetSoft; // Finished
      default:
        return _primarySoft;
    }
  }

  IconData _getStatusIconForDeck(int deckIdx) {
    switch (deckIdx) {
      case 0:
        return Remix.pulse_line;
      case 1:
        return Remix.ri_calendar_schedule_line;
      case 2:
        return Remix.checkbox_circle_line;
      default:
        return Remix.file_list_3_line;
    }
  }

  String _getStatusTitleForDeck(int deckIdx) {
    switch (deckIdx) {
      case 0:
        return AppHelper.translate("status_ongoing");
      case 1:
        return AppHelper.translate("status_upcoming");
      case 2:
        return AppHelper.translate("status_finished");
      default:
        return AppHelper.translate("status_ongoing");
    }
  }

  void _scrollHorizontalStripToKey({
    required ScrollController scrollCtrl,
    required GlobalKey viewportKey,
    required GlobalObjectKey itemKey,
  }) {
    if (!scrollCtrl.hasClients) return;
    final itemCtx = itemKey.currentContext;
    final viewportCtx = viewportKey.currentContext;
    if (itemCtx == null || viewportCtx == null) return;

    final itemBox = itemCtx.findRenderObject() as RenderBox?;
    final viewportBox = viewportCtx.findRenderObject() as RenderBox?;
    if (itemBox == null || viewportBox == null || !itemBox.hasSize || !viewportBox.hasSize) {
      return;
    }

    final itemOffsetInViewport = itemBox.localToGlobal(Offset.zero, ancestor: viewportBox).dx;
    final desiredOffset = scrollCtrl.offset + itemOffsetInViewport - (viewportBox.size.width / 2) + (itemBox.size.width / 2);
    final clampedOffset = desiredOffset.clamp(0.0, scrollCtrl.position.maxScrollExtent);

    if ((clampedOffset - scrollCtrl.offset).abs() > 4.0) {
      scrollCtrl.animateTo(
        clampedOffset,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _ensureStatusPillVisible(int activeIdx) {
    if (_lastScrolledStatusIdx == activeIdx) return;
    _lastScrolledStatusIdx = activeIdx;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _scrollHorizontalStripToKey(
        scrollCtrl: _statusStripScrollCtrl,
        viewportKey: _statusStripViewportKey,
        itemKey: GlobalObjectKey(
          'status_pill_${widget.eventId}_$activeIdx',
        ),
      );
    });
  }

  void _ensureExamTabVisible(int statusIdx, int activeExamIdx) {
    if (_lastScrolledExamByStatus[statusIdx] == activeExamIdx) return;
    _lastScrolledExamByStatus[statusIdx] = activeExamIdx;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _scrollHorizontalStripToKey(
        scrollCtrl: _examStripScrollCtrl,
        viewportKey: _examStripViewportKey,
        itemKey: GlobalObjectKey(
          'exam_tab_${widget.eventId}_${statusIdx}_$activeExamIdx',
        ),
      );
    });
  }

  void _syncExportLoadingDialog() {
    final isBusy = controller.isExporting.value || controller.isPrinting.value;

    if (isBusy && !_isExportDialogShowing && mounted) {
      _isExportDialogShowing = true;
      showDialog(
        context: context,
        useRootNavigator: true,
        barrierDismissible: false,
        barrierColor: Colors.black.withOpacity(0.38),
        builder: (dialogCtx) {
          _exportDialogContext = dialogCtx;
          final isDark = Theme.of(dialogCtx).brightness == Brightness.dark;
          final cardBg = isDark ? const Color(0xFF1E293B) : Colors.white;
          final borderColor = isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
          final textMain = isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
          final textSub = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

          return PopScope(
            canPop: false,
            child: Center(
              child: Material(
                color: Colors.transparent,
                child: Container(
                  width: 260,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 18,
                  ),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: borderColor, width: 0.5),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.12),
                        blurRadius: 18,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(
                        width: 22,
                        height: 22,
                        child: LoadingAnimationWidget(),
                      ),
                      const SizedBox(height: 12),
                      Obx(() {
                        final printing = controller.isPrinting.value;
                        return Text(
                          printing ? AppHelper.translate("preparing_vector_pdf") : AppHelper.translate("preparing_modern_excel"),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: textMain,
                          ),
                        );
                      }),
                      const SizedBox(height: 4),
                      Obx(() {
                        final statusMsg = controller.exportStatusMessage.value;
                        return Text(
                          statusMsg.isNotEmpty ? statusMsg : AppHelper.translate("please_wait_a_moment"),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 10.5,
                            color: textSub,
                            height: 1.3,
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ).then((_) {
        _isExportDialogShowing = false;
        _exportDialogContext = null;
      });
    } else if (!isBusy && _isExportDialogShowing) {
      if (_exportDialogContext != null) {
        try {
          Navigator.of(_exportDialogContext!, rootNavigator: true).pop();
        } catch (_) {}
      } else if (mounted) {
        try {
          Navigator.of(context, rootNavigator: true).pop();
        } catch (_) {}
      }
      _isExportDialogShowing = false;
      _exportDialogContext = null;
    }
  }

  // ==========================================
  // BOTTOM SHEETS & INTERACTIVE DIALOGS
  // ==========================================

  void _showSubjectFilterBottomSheet(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final borderColor = isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
    final textMain = isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final textSub = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    const primaryColor = Color(0xFF4F46E5);

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) {
        return Align(
          alignment: Alignment.bottomCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480, maxHeight: 460),
            child: Container(
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(16),
                ),
                border: Border.all(color: borderColor, width: 0.5),
              ),
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Container(
                          width: 32,
                          height: 3,
                          decoration: BoxDecoration(
                            color: borderColor,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              AppHelper.translate("filter_subjects"),
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: textMain,
                              ),
                            ),
                            InkWell(
                              onTap: () => Navigator.pop(context),
                              borderRadius: BorderRadius.circular(20),
                              child: Padding(
                                padding: const EdgeInsets.all(4),
                                child: Icon(
                                  Remix.close_line,
                                  size: 17,
                                  color: textSub,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Divider(color: borderColor, height: 14, thickness: 0.5),
                      Flexible(
                        child: Obx(
                          () => ListView.builder(
                            shrinkWrap: true,
                            physics: const BouncingScrollPhysics(),
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            itemCount: controller.availableSubjects.length,
                            itemBuilder: (context, index) {
                              final subject = controller.availableSubjects[index];
                              final isSelected = controller.selectedSubjectFilter.value == subject;
                              final displayLabel = subject == OnlineExamEventDetailController.allSubjectsKey ? AppHelper.translate("all_subjects") : subject;

                              return Padding(
                                padding: const EdgeInsets.only(bottom: 2),
                                child: ListTile(
                                  dense: true,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  tileColor: isSelected ? primaryColor.withOpacity(0.06) : Colors.transparent,
                                  title: Text(
                                    displayLabel,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                                      color: isSelected ? primaryColor : textMain,
                                    ),
                                  ),
                                  trailing: isSelected
                                      ? const Icon(
                                          Remix.check_line,
                                          size: 16,
                                          color: primaryColor,
                                        )
                                      : null,
                                  onTap: () {
                                    controller.selectSubjectFilter(subject);
                                    Navigator.pop(context);
                                  },
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  void _showEventInfoBottomSheet(BuildContext context, ExamEventModel event) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final subtleBg = isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
    final borderColor = isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
    final textMain = isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final textSub = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Align(
          alignment: Alignment.bottomCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 500),
            child: Container(
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(16),
                ),
                border: Border.all(color: borderColor, width: 0.5),
              ),
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
              child: SafeArea(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 32,
                        height: 3,
                        decoration: BoxDecoration(
                          color: borderColor,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                AppHelper.translate("online_exam_details"),
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                  color: textMain,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                event.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: textSub,
                                ),
                              ),
                            ],
                          ),
                        ),
                        InkWell(
                          onTap: () => Navigator.pop(context),
                          borderRadius: BorderRadius.circular(20),
                          child: Padding(
                            padding: const EdgeInsets.all(4),
                            child: Icon(
                              Remix.close_line,
                              size: 17,
                              color: textSub,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        _buildCleanInfoPill(
                          icon: Remix.calendar_line,
                          text: "${dateFormat.format(event.startDate)} - ${dateFormat.format(event.endDate)}",
                          subtleBg: subtleBg,
                          borderColor: borderColor,
                          textSub: textSub,
                        ),
                        _buildCleanInfoPill(
                          icon: Remix.book_read_line,
                          text: AppHelper.translate(
                            "academic_year_sem",
                            args: [event.academicYear, event.semester],
                          ),
                          subtleBg: subtleBg,
                          borderColor: borderColor,
                          textSub: textSub,
                        ),
                        _buildCleanInfoPill(
                          icon: Remix.bookmark_line,
                          text: event.type.toUpperCase(),
                          subtleBg: subtleBg,
                          borderColor: borderColor,
                          textSub: textSub,
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      AppHelper.translate("description"),
                      style: TextStyle(
                        fontWeight: FontWeight.w500,
                        fontSize: 11.5,
                        color: textMain,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: subtleBg,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: borderColor, width: 0.5),
                      ),
                      child: Text(
                        (event.description == null || event.description!.trim().isEmpty) ? AppHelper.translate("no_description") : event.description!,
                        style: TextStyle(
                          fontSize: 11.5,
                          height: 1.4,
                          color: textSub,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildCleanInfoPill({
    required IconData icon,
    required String text,
    required Color subtleBg,
    required Color borderColor,
    required Color textSub,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3.5),
      decoration: BoxDecoration(
        color: subtleBg,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: borderColor, width: 0.5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11.5, color: textSub),
          const SizedBox(width: 4),
          Text(
            text,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w400,
              color: textSub,
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // GRADE REPORT MODAL (CLEAN & MINIMALIST)
  // ==========================================

  void _showInteractiveReportDialog(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final subtleBg = isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
    final borderColor = isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
    final textMain = isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final textSub = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    final sortedClasses = controller.classroomsMap.values.toList()..sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));

    _reportSubjectName = controller.selectedSubjectFilter.value;
    if (_reportClassId != 'all' && !controller.classroomsMap.containsKey(_reportClassId)) {
      _reportClassId = 'all';
    }

    showDialog(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Dialog(
              insetPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 20,
              ),
              backgroundColor: cardBg,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: borderColor, width: 0.5),
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            AppHelper.translate("report_center_title"),
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                              color: textMain,
                            ),
                          ),
                          InkWell(
                            onTap: () => Navigator.pop(dialogContext),
                            borderRadius: BorderRadius.circular(20),
                            child: Padding(
                              padding: const EdgeInsets.all(4),
                              child: Icon(
                                Remix.close_line,
                                size: 17,
                                color: textSub,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      // Scope Row: Class & Subject
                      Row(
                        children: [
                          Expanded(
                            child: _buildDropdownField(
                              context: context,
                              label: AppHelper.translate("select_class"),
                              value: _reportClassId,
                              subtleBg: subtleBg,
                              borderColor: borderColor,
                              textMain: textMain,
                              items: [
                                DropdownMenuItem(
                                  value: 'all',
                                  child: Text(
                                    AppHelper.translate("all_classes"),
                                    style: const TextStyle(fontSize: 11.5),
                                  ),
                                ),
                                ...sortedClasses.map(
                                  (c) => DropdownMenuItem(
                                    value: c.id ?? '',
                                    child: Text(
                                      c.name ?? AppHelper.translate("class_label"),
                                      style: const TextStyle(fontSize: 11.5),
                                    ),
                                  ),
                                ),
                              ],
                              onChanged: (v) {
                                if (v != null) {
                                  setModalState(() => _reportClassId = v);
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _buildDropdownField(
                              context: context,
                              label: AppHelper.translate("filter_subjects"),
                              value: controller.availableSubjects.contains(_reportSubjectName) ? _reportSubjectName : OnlineExamEventDetailController.allSubjectsKey,
                              subtleBg: subtleBg,
                              borderColor: borderColor,
                              textMain: textMain,
                              items: controller.availableSubjects.map((subj) {
                                final label = subj == OnlineExamEventDetailController.allSubjectsKey ? AppHelper.translate("all_subjects") : subj;
                                return DropdownMenuItem(
                                  value: subj,
                                  child: Text(
                                    label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 11.5),
                                  ),
                                );
                              }).toList(),
                              onChanged: (v) {
                                if (v != null) {
                                  setModalState(() => _reportSubjectName = v);
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // Simple Layout Mode Pill Selector
                      Row(
                        children: [
                          Expanded(
                            child: _buildSimpleModePill(
                              label: AppHelper.translate("report_mode_full"),
                              isSelected: _reportPdfMode == 'full',
                              onTap: () => setModalState(() => _reportPdfMode = 'full'),
                              borderColor: borderColor,
                              textMain: textMain,
                              textSub: textSub,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: _buildSimpleModePill(
                              label: AppHelper.translate("report_mode_matrix"),
                              isSelected: _reportPdfMode == 'matrix_only',
                              onTap: () => setModalState(
                                () => _reportPdfMode = 'matrix_only',
                              ),
                              borderColor: borderColor,
                              textMain: textMain,
                              textSub: textSub,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: _buildSimpleModePill(
                              label: AppHelper.translate("report_mode_detail"),
                              isSelected: _reportPdfMode == 'detail_only',
                              onTap: () => setModalState(
                                () => _reportPdfMode = 'detail_only',
                              ),
                              borderColor: borderColor,
                              textMain: textMain,
                              textSub: textSub,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),

                      // Action Buttons (Excel & PDF)
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () {
                                Navigator.pop(dialogContext);
                                controller.exportAllResultsToExcel(
                                  context,
                                  classFilterId: _reportClassId,
                                  subjectFilterName: _reportSubjectName,
                                  includeStaffInfo: _reportIncludeStaff,
                                  includeRanking: _reportIncludeRanking,
                                );
                              },
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 10,
                                  horizontal: 10,
                                ),
                                side: BorderSide(
                                  color: const Color(0xFF10B981).withOpacity(0.4),
                                  width: 0.8,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(6),
                                ),
                              ),
                              icon: const Icon(
                                Remix.file_excel_2_line,
                                size: 14,
                                color: Color(0xFF10B981),
                              ),
                              label: Text(
                                AppHelper.translate("export_excel"),
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: Color(0xFF10B981),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: () {
                                Navigator.pop(dialogContext);
                                controller.printDetailedReportPdf(
                                  context,
                                  classFilterId: _reportClassId,
                                  subjectFilterName: _reportSubjectName,
                                  reportMode: _reportPdfMode,
                                  includeVectorCharts: _reportIncludeCharts,
                                  includeStaffInfo: _reportIncludeStaff,
                                  includeRanking: _reportIncludeRanking,
                                );
                              },
                              style: FilledButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 10,
                                  horizontal: 10,
                                ),
                                backgroundColor: const Color(0xFF4F46E5),
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(6),
                                ),
                              ),
                              icon: const Icon(
                                Remix.printer_line,
                                size: 14,
                              ),
                              label: Text(
                                AppHelper.translate("print_pdf"),
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildSimpleModePill({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
    required Color borderColor,
    required Color textMain,
    required Color textSub,
  }) {
    const primaryColor = Color(0xFF4F46E5);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? primaryColor.withOpacity(0.08) : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: isSelected ? primaryColor : borderColor,
            width: 0.7,
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 11,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
            color: isSelected ? primaryColor : textSub,
          ),
        ),
      ),
    );
  }

  Widget _buildDropdownField({
    required BuildContext context,
    required String label,
    required String value,
    required Color subtleBg,
    required Color borderColor,
    required Color textMain,
    required List<DropdownMenuItem<String>> items,
    required ValueChanged<String?> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontWeight: FontWeight.w500,
            fontSize: 10.5,
            color: textMain,
          ),
        ),
        const SizedBox(height: 4),
        DropdownButtonFormField<String>(
          value: value,
          isExpanded: true,
          style: TextStyle(fontSize: 11.5, color: textMain),
          decoration: InputDecoration(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 8,
              vertical: 7,
            ),
            filled: true,
            fillColor: subtleBg,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(6),
              borderSide: BorderSide(color: borderColor, width: 0.5),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(6),
              borderSide: BorderSide(color: borderColor, width: 0.5),
            ),
            isDense: true,
          ),
          items: items,
          onChanged: onChanged,
        ),
      ],
    );
  }

  // =====================================================================
  // HERO HEADER, INTERACTIVE 3D EXAM CONSTELLATION CANVAS & PRIORITY BANNER
  // =====================================================================
  Widget _buildCleanEventHeader(
    BuildContext context,
    ExamEventModel event,
    bool isDark,
    bool isMobile,
  ) {
    final textMain = isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final textSub = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final borderColor = isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
    final subtleBg = isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);

    final int totalCount = controller.allExams.length;
    final int ongoingCount = controller.activeExams.length;
    final int upcomingCount = controller.upcomingExams.length;
    final int completedCount = controller.completedExams.length;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        isMobile ? 16 : 24,
        14,
        isMobile ? 16 : 24,
        10,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Row 1: Single Accent Badge + Metadata Text
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 7,
                  vertical: 2.5,
                ),
                decoration: BoxDecoration(
                  color: _primarySoft.withOpacity(0.10),
                  borderRadius: BorderRadius.circular(5),
                ),
                child: Text(
                  event.type.toUpperCase(),
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    color: _primarySoft,
                    letterSpacing: 0.3,
                  ),
                ),
              ),
              Text(
                "${dateFormat.format(event.startDate)} - ${dateFormat.format(event.endDate)}",
                style: TextStyle(
                  fontSize: 11,
                  color: textSub,
                ),
              ),
              Text(
                "|",
                style: TextStyle(fontSize: 10, color: textSub.withOpacity(0.4)),
              ),
              Text(
                AppHelper.translate(
                  "academic_year_sem",
                  args: [event.academicYear, event.semester],
                ),
                style: TextStyle(
                  fontSize: 11,
                  color: textSub,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),

          // Row 2: Event Title
          Text(
            event.title,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: isMobile ? 16 : 18,
              height: 1.25,
              color: textMain,
              letterSpacing: -0.2,
            ),
          ),

          if (event.description != null && event.description!.trim().isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              event.description!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                color: textSub,
              ),
            ),
          ],

          // Row 3: Interactive 3D Exam Constellation / Folio Canvas (Clean, No Drag Instructions)
          Obx(() {
            if (!controller.show3DHeroCanvas.value || totalCount == 0) {
              return const SizedBox.shrink();
            }
            return Padding(
              padding: const EdgeInsets.only(top: 12),
              child: _buildInteractive3DExamConstellationBanner(
                isDesktop: !isMobile,
                isDark: isDark,
                textMain: textMain,
                textSub: textSub,
                borderColor: borderColor,
              ),
            );
          }),

          // Row 4: One-Click Priority / Next Exam Banner
          _buildOneClickPriorityExamBanner(
            isDark: isDark,
            textMain: textMain,
            textSub: textSub,
          ),

          const SizedBox(height: 10),

          // Row 5: Modern Minimalist Metric Pills (Interactive Status Selectors)
          ValueListenableBuilder<int>(
            valueListenable: _activeTabIndex,
            builder: (context, activeIdx, _) {
              return Row(
                children: [
                  Expanded(
                    child: _buildModernMetricCard(
                      label: AppHelper.translate("total_exams_short"),
                      count: totalCount,
                      color: _primarySoft,
                      isActive: false,
                      onTap: null,
                      isDark: isDark,
                      textSub: textSub,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _buildModernMetricCard(
                      label: AppHelper.translate("status_ongoing"),
                      count: ongoingCount,
                      color: _emeraldSoft,
                      isActive: activeIdx == 0,
                      onTap: () {
                        setState(() => _extraConstellationPhase += 0.35);
                        controller.setStatusDeckIndex(0);
                      },
                      isDark: isDark,
                      textSub: textSub,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _buildModernMetricCard(
                      label: AppHelper.translate("status_upcoming"),
                      count: upcomingCount,
                      color: _skySoft,
                      isActive: activeIdx == 1,
                      onTap: () {
                        setState(() => _extraConstellationPhase += 0.35);
                        controller.setStatusDeckIndex(1);
                      },
                      isDark: isDark,
                      textSub: textSub,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _buildModernMetricCard(
                      label: AppHelper.translate("status_finished"),
                      count: completedCount,
                      color: _violetSoft,
                      isActive: activeIdx == 2,
                      onTap: () {
                        setState(() => _extraConstellationPhase += 0.35);
                        controller.setStatusDeckIndex(2);
                      },
                      isDark: isDark,
                      textSub: textSub,
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 10),

          // Row 6: Search Input + Subject Filter Trigger
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 36,
                  child: ValueListenableBuilder<TextEditingValue>(
                    valueListenable: _searchCtrl,
                    builder: (context, val, _) {
                      return TextField(
                        controller: _searchCtrl,
                        onChanged: controller.setSearchQuery,
                        style: TextStyle(fontSize: 12, color: textMain),
                        decoration: InputDecoration(
                          hintText: AppHelper.translate(
                            "search_exam_or_subject_hint",
                          ),
                          hintStyle: TextStyle(
                            fontSize: 11.5,
                            color: textSub.withOpacity(0.65),
                          ),
                          prefixIcon: Icon(
                            Remix.search_line,
                            size: 14,
                            color: textSub,
                          ),
                          suffixIcon: val.text.isNotEmpty
                              ? IconButton(
                                  padding: EdgeInsets.zero,
                                  icon: Icon(
                                    Remix.close_circle_fill,
                                    size: 14,
                                    color: textSub,
                                  ),
                                  onPressed: () {
                                    _searchCtrl.clear();
                                    controller.setSearchQuery('');
                                  },
                                )
                              : null,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 0,
                          ),
                          filled: true,
                          fillColor: subtleBg,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: BorderSide(color: borderColor, width: 0.6),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: BorderSide(color: borderColor, width: 0.6),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: BorderSide(
                              color: _primarySoft,
                              width: 1.0,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                onTap: () => _showSubjectFilterBottomSheet(context),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  height: 36,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: controller.selectedSubjectFilter.value != OnlineExamEventDetailController.allSubjectsKey ? _primarySoft.withOpacity(0.08) : subtleBg,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: controller.selectedSubjectFilter.value != OnlineExamEventDetailController.allSubjectsKey ? _primarySoft : borderColor,
                      width: 0.6,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Remix.filter_3_line,
                        size: 14,
                        color: controller.selectedSubjectFilter.value != OnlineExamEventDetailController.allSubjectsKey ? _primarySoft : textSub,
                      ),
                      if (!isMobile) ...[
                        const SizedBox(width: 6),
                        Text(
                          controller.selectedSubjectFilter.value == OnlineExamEventDetailController.allSubjectsKey ? AppHelper.translate("filter_subjects") : controller.selectedSubjectFilter.value,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: controller.selectedSubjectFilter.value != OnlineExamEventDetailController.allSubjectsKey ? _primarySoft : textMain,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),

          // Horizontal Subject Filter Chips
          if (controller.availableSubjects.length > 2) ...[
            const SizedBox(height: 6),
            SizedBox(
              height: 24,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                itemCount: controller.availableSubjects.length,
                separatorBuilder: (_, __) => const SizedBox(width: 5),
                itemBuilder: (context, idx) {
                  final subj = controller.availableSubjects[idx];
                  final isSelected = controller.selectedSubjectFilter.value == subj;
                  final label = subj == OnlineExamEventDetailController.allSubjectsKey ? AppHelper.translate("all_subjects") : subj;

                  return InkWell(
                    onTap: () => controller.selectSubjectFilter(subj),
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected ? _primarySoft.withOpacity(0.08) : Colors.transparent,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isSelected ? _primarySoft.withOpacity(0.4) : borderColor,
                          width: 0.5,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        label,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                          color: isSelected ? _primarySoft : textSub,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildInteractive3DExamConstellationBanner({
    required bool isDesktop,
    required bool isDark,
    required Color textMain,
    required Color textSub,
    required Color borderColor,
  }) {
    final activeDeck = controller.currentStatusDeckIndex.value.clamp(0, 2);
    final ongoingLen = controller.activeExams.length;
    final upcomingLen = controller.upcomingExams.length;
    final completedLen = controller.completedExams.length;
    final progress = controller.eventCompletionProgress;

    final Color activeColor = _getStatusColorForDeck(activeDeck);
    final String activeTitle = activeDeck == 0
        ? AppHelper.translate("ongoing_exams_deck_title")
        : activeDeck == 1
        ? AppHelper.translate("upcoming_exams_deck_title")
        : AppHelper.translate("finished_exams_deck_title");

    final deckExams = controller.getExamsForStatusDeck(activeDeck);
    final activeExIdx = controller.getActiveExamIndex(activeDeck, deckExams.length);
    final String activeExamSub = deckExams.isNotEmpty ? deckExams[activeExIdx].title : (controller.priorityRecommendedExam?.title ?? (controller.event.value?.title ?? ''));

    return GestureDetector(
      onPanUpdate: (details) {
        setState(() {
          _rotY = (_rotY + details.delta.dx * 0.011).clamp(-0.75, 0.75);
          _rotX = (_rotX - details.delta.dy * 0.011).clamp(0.18, 0.78);
          _extraConstellationPhase += details.delta.dx * 0.004;
        });
      },
      onTap: () {
        setState(() => _extraConstellationPhase += 0.35);
        controller.nextStatusDeck();
      },
      child: Container(
        height: 112,
        width: double.infinity,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: isDark
                ? [
                    const Color(0xFF131926),
                    const Color(0xFF1A2336),
                  ]
                : [
                    _primarySoft.withOpacity(0.05),
                    activeColor.withOpacity(0.03),
                  ],
          ),
          border: Border.all(
            color: activeColor.withOpacity(isDark ? 0.28 : 0.18),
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
                      painter: _Interactive3DExamConstellationPainter(
                        ongoingCount: ongoingLen,
                        upcomingCount: upcomingLen,
                        completedCount: completedLen,
                        activeStatusIdx: activeDeck,
                        idlePhase: (_orbitController.value * 4.0) + _extraConstellationPhase,
                        rotX: _rotX,
                        rotY: _rotY,
                        primaryColor: _primarySoft,
                        emeraldColor: _emeraldSoft,
                        skyColor: _skySoft,
                        violetColor: _violetSoft,
                        isDark: isDark,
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
                      percent: progress.isNaN ? 0.0 : progress.clamp(0.0, 1.0),
                      center: Text(
                        '${((progress.isNaN ? 0.0 : progress) * 100).toInt()}%',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 11,
                          color: textMain,
                        ),
                      ),
                      circularStrokeCap: CircularStrokeCap.round,
                      progressColor: activeColor,
                      backgroundColor: borderColor,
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
                              activeTitle.toUpperCase(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.5,
                                color: activeColor,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '$ongoingLen ${AppHelper.translate("status_ongoing")} • $upcomingLen ${AppHelper.translate("status_upcoming")} • $completedLen ${AppHelper.translate("status_finished")}',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: textMain,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 3),
                            Text(
                              activeExamSub,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w500,
                                color: textSub,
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

  Widget _buildOneClickPriorityExamBanner({
    required bool isDark,
    required Color textMain,
    required Color textSub,
  }) {
    return Obx(() {
      final nextExam = controller.priorityRecommendedExam;
      if (nextExam == null) return const SizedBox.shrink();

      final status = controller.determineExamStatus(nextExam);
      final isOngoing = status == ExamStatus.active;
      final isUpcoming = status == ExamStatus.upcoming;
      final Color accentColor = isOngoing
          ? _emeraldSoft
          : isUpcoming
          ? _skySoft
          : _violetSoft;

      final subjectName = controller.getSubjectName(nextExam.subjectId);
      final timeRange = controller.getExamTimeRangeText(nextExam);

      return Padding(
        padding: const EdgeInsets.only(top: 10),
        child: InkWell(
          onTap: () => _openExamDetail(nextExam),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: accentColor.withOpacity(isDark ? 0.10 : 0.05),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: accentColor.withOpacity(0.22),
                width: 0.7,
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6.5),
                  decoration: BoxDecoration(
                    color: accentColor.withOpacity(0.14),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    isOngoing ? Remix.pulse_line : Remix.play_fill,
                    color: accentColor,
                    size: 13,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${isOngoing ? AppHelper.translate("happening_now").toUpperCase() : AppHelper.translate("up_next").toUpperCase()} • $subjectName • $timeRange',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                          color: accentColor,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        nextExam.title,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: textMain,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: accentColor,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    (isOngoing ? AppHelper.translate("start") : AppHelper.translate("open")).toUpperCase(),
                    style: const TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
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

  Widget _buildModernMetricCard({
    required String label,
    required int count,
    required Color color,
    required bool isActive,
    required VoidCallback? onTap,
    required bool isDark,
    required Color textSub,
  }) {
    final bg = isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
    final borderColor = isActive ? color.withOpacity(0.6) : (isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0));

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: isActive ? color.withOpacity(isDark ? 0.12 : 0.05) : bg,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: borderColor,
            width: isActive ? 1.0 : 0.5,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 4.5,
                  height: 4.5,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
                      color: isActive ? color : textSub,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              '$count',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =====================================================================
  // DUAL 3D CARD-STACK SWIPE: STATUS DECKS & EXAMS (MINIMALIST & CLEAN)
  // =====================================================================
  Widget _buildSliver3DCardStackMode({
    required bool isDark,
    required bool isDesktop,
    required Color cardBg,
    required Color scaffoldBg,
    required Color borderColor,
    required Color textMain,
    required Color textSub,
  }) {
    final activeDeckIdx = controller.currentStatusDeckIndex.value.clamp(0, 2);
    _ensureStatusPillVisible(activeDeckIdx);

    final int nextDeckIdx = (activeDeckIdx + 1) % 3;
    final int thirdDeckIdx = (activeDeckIdx + 2) % 3;

    final Color activeStatusColor = _getStatusColorForDeck(activeDeckIdx);
    final Color nextStatusColor = _getStatusColorForDeck(nextDeckIdx);
    final Color thirdStatusColor = _getStatusColorForDeck(thirdDeckIdx);

    final double deckDragProgress = (_statusDeckDragOffset.abs() / 220.0).clamp(0.0, 1.0);
    final double deckDragRatio = (_statusDeckDragOffset / 240.0).clamp(-1.0, 1.0);

    return SliverToBoxAdapter(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          isDesktop ? 24 : 14,
          12,
          isDesktop ? 24 : 14,
          60,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Status Category Pills + View Mode Switcher (3D Stack / Grid / List)
            Row(
              children: [
                Expanded(
                  key: _statusStripViewportKey,
                  child: SingleChildScrollView(
                    controller: _statusStripScrollCtrl,
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    child: Row(
                      children: List.generate(3, (idx) {
                        final isSelected = idx == activeDeckIdx;
                        final statusColor = _getStatusColorForDeck(idx);
                        final count = controller.getExamsForStatusDeck(idx).length;

                        return Padding(
                          key: GlobalObjectKey(
                            'status_pill_${widget.eventId}_$idx',
                          ),
                          padding: const EdgeInsets.only(right: 6),
                          child: InkWell(
                            onTap: () {
                              setState(() => _extraConstellationPhase += 0.35);
                              controller.setStatusDeckIndex(idx);
                            },
                            borderRadius: BorderRadius.circular(18),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 160),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: isSelected ? statusColor.withOpacity(0.12) : scaffoldBg.withOpacity(0.75),
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                  color: isSelected ? statusColor.withOpacity(0.5) : borderColor,
                                  width: 0.7,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    _getStatusIconForDeck(idx),
                                    size: 11.5,
                                    color: statusColor,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    '${_getStatusTitleForDeck(idx)} ($count)',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                                      color: isSelected ? statusColor : textSub,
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
                _buildViewSwitcherPill(
                  borderColor: borderColor,
                  scaffoldBg: scaffoldBg,
                  textSub: textSub,
                ),
              ],
            ),

            const SizedBox(height: 16),

            // 3D TIERED & FANNED STATUS CATEGORY DECK (ONGOING / UPCOMING / FINISHED)
            SizedBox(
              height: isDesktop ? 500 : 520,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  // ── TIER 2 (Backmost Status Category Card) ──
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
                            color: isDark ? const Color(0xFF111622).withOpacity(0.88) : cardBg.withOpacity(0.84),
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(
                              color: thirdStatusColor.withOpacity(isDark ? 0.24 : 0.18),
                              width: 1.0,
                            ),
                          ),
                          alignment: Alignment.bottomCenter,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 4,
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                _getStatusIconForDeck(thirdDeckIdx),
                                size: 10,
                                color: thirdStatusColor.withOpacity(0.75),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                '${_getStatusTitleForDeck(thirdDeckIdx)} (${controller.getExamsForStatusDeck(thirdDeckIdx).length})',
                                style: TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w600,
                                  color: textSub.withOpacity(0.75),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),

                  // ── TIER 1 (Middle Status Category Card) ──
                  Positioned(
                    top: 12 - (12 * deckDragProgress),
                    left: 10 - (10 * deckDragProgress),
                    right: 14 - (14 * deckDragProgress),
                    bottom: 22 + (22 * deckDragProgress),
                    child: GestureDetector(
                      onTap: () {
                        setState(() => _extraConstellationPhase += 0.35);
                        controller.nextStatusDeck();
                      },
                      child: Transform.rotate(
                        angle: -0.020 * (1.0 - deckDragProgress),
                        alignment: Alignment.center,
                        child: Container(
                          decoration: BoxDecoration(
                            color: isDark ? const Color(0xFF151B29).withOpacity(0.96) : cardBg.withOpacity(0.96),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: nextStatusColor.withOpacity(isDark ? 0.32 : 0.24),
                              width: 1.0,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(isDark ? 0.22 : 0.05),
                                blurRadius: 14,
                                offset: const Offset(-2, 5),
                              ),
                            ],
                          ),
                          alignment: Alignment.bottomCenter,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 4,
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 1.5,
                                ),
                                decoration: BoxDecoration(
                                  color: nextStatusColor.withOpacity(0.12),
                                  borderRadius: BorderRadius.circular(5),
                                ),
                                child: Text(
                                  _getStatusTitleForDeck(nextDeckIdx),
                                  style: TextStyle(
                                    fontSize: 8.5,
                                    fontWeight: FontWeight.w700,
                                    color: nextStatusColor,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  '${controller.getExamsForStatusDeck(nextDeckIdx).length} ${AppHelper.translate("exams_count_label")}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color: textMain.withOpacity(0.8),
                                  ),
                                ),
                              ),
                              Icon(
                                Remix.arrow_right_s_line,
                                size: 13,
                                color: nextStatusColor,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),

                  // ── TIER 0 (Front Active Status Category Deck Card with 3D Drag & Flip) ──
                  Positioned(
                    top: 24,
                    left: 0,
                    right: 0,
                    bottom: 46,
                    child: GestureDetector(
                      onHorizontalDragUpdate: (details) {
                        setState(() {
                          _statusDeckDragOffset += details.delta.dx;
                        });
                      },
                      onHorizontalDragEnd: (details) {
                        final vx = details.primaryVelocity ?? 0.0;
                        if (_statusDeckDragOffset < -70 || vx < -500) {
                          setState(() => _extraConstellationPhase += 0.35);
                          controller.nextStatusDeck();
                        } else if (_statusDeckDragOffset > 70 || vx > 500) {
                          setState(() => _extraConstellationPhase += 0.35);
                          controller.prevStatusDeck();
                        }
                        setState(() {
                          _statusDeckDragOffset = 0.0;
                        });
                      },
                      child: TweenAnimationBuilder<double>(
                        key: ValueKey('front_exam_status_deck_$activeDeckIdx'),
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
                              ..translate(_statusDeckDragOffset, 0.0)
                              ..scale(entryScale)
                              ..rotateZ(entryRotZ + (deckDragRatio * 0.05))
                              ..rotateY(-deckDragRatio * 0.11),
                            child: child,
                          );
                        },
                        child: _buildStatusDeckFrontCard(
                          deckIndex: activeDeckIdx,
                          statusColor: activeStatusColor,
                          isDesktop: isDesktop,
                          isDark: isDark,
                          cardBg: cardBg,
                          scaffoldBg: scaffoldBg,
                          borderColor: borderColor,
                          textMain: textMain,
                          textSub: textSub,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildViewSwitcherPill({
    required Color borderColor,
    required Color scaffoldBg,
    required Color textSub,
  }) {
    return Obx(() {
      final mode = controller.examViewMode.value;
      return Container(
        padding: const EdgeInsets.all(2.5),
        decoration: BoxDecoration(
          color: scaffoldBg,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: borderColor, width: 0.6),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildMiniModeIcon(
              icon: Remix.stack_line,
              tooltip: AppHelper.translate("card_stack_mode"),
              isActive: mode == 'stack',
              onTap: () => controller.examViewMode.value = 'stack',
              textSub: textSub,
            ),
            _buildMiniModeIcon(
              icon: Remix.layout_grid_line,
              tooltip: AppHelper.translate("grid_view"),
              isActive: mode == 'grid',
              onTap: () => controller.examViewMode.value = 'grid',
              textSub: textSub,
            ),
            _buildMiniModeIcon(
              icon: Remix.list_check_2,
              tooltip: AppHelper.translate("list_view"),
              isActive: mode == 'list',
              onTap: () => controller.examViewMode.value = 'list',
              textSub: textSub,
            ),
          ],
        ),
      );
    });
  }

  Widget _buildMiniModeIcon({
    required IconData icon,
    required String tooltip,
    required bool isActive,
    required VoidCallback onTap,
    required Color textSub,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Container(
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            color: isActive ? _primarySoft : Colors.transparent,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Icon(
            icon,
            size: 13,
            color: isActive ? Colors.white : textSub,
          ),
        ),
      ),
    );
  }

  Widget _buildStatusDeckFrontCard({
    required int deckIndex,
    required Color statusColor,
    required bool isDesktop,
    required bool isDark,
    required Color cardBg,
    required Color scaffoldBg,
    required Color borderColor,
    required Color textMain,
    required Color textSub,
  }) {
    return Obx(() {
      final exams = controller.getExamsForStatusDeck(deckIndex);
      final totalExams = controller.allExams.length;
      final ratio = totalExams > 0 ? (exams.length / totalExams) : 0.0;
      final statusTitle = _getStatusTitleForDeck(deckIndex);

      return Container(
        padding: EdgeInsets.all(isDesktop ? 18 : 14),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF181F30) : cardBg,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: statusColor.withOpacity(isDark ? 0.35 : 0.25),
            width: 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(isDark ? 0.28 : 0.06),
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
                  color: statusColor.withOpacity(0.28),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4.5,
                  ),
                  decoration: BoxDecoration(
                    color: statusColor.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: statusColor.withOpacity(0.28),
                      width: 0.6,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _getStatusIconForDeck(deckIndex),
                        size: 11,
                        color: statusColor,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        statusTitle,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: statusColor,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    deckIndex == 0
                        ? AppHelper.translate("ongoing_exams_deck_title")
                        : deckIndex == 1
                        ? AppHelper.translate("upcoming_exams_deck_title")
                        : AppHelper.translate("finished_exams_deck_title"),
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: textMain,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3.5,
                  ),
                  decoration: BoxDecoration(
                    color: scaffoldBg,
                    borderRadius: BorderRadius.circular(7),
                    border: Border.all(color: borderColor, width: 0.6),
                  ),
                  child: Text(
                    '${exams.length} ${AppHelper.translate("exams_count_label")}',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: textSub,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: ratio.clamp(0.06, 1.0),
                minHeight: 3.5,
                backgroundColor: borderColor.withOpacity(0.6),
                valueColor: AlwaysStoppedAnimation<Color>(statusColor),
              ),
            ),

            const SizedBox(height: 12),

            // Inner 3D Online Exam Card-Stack Swiper
            Expanded(
              child: exams.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            _getStatusIconForDeck(deckIndex),
                            size: 30,
                            color: statusColor.withOpacity(0.32),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            deckIndex == 0
                                ? AppHelper.translate("no_active_exams_today")
                                : deckIndex == 1
                                ? AppHelper.translate("no_upcoming_exams")
                                : AppHelper.translate("no_exam_history"),
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: textSub,
                            ),
                          ),
                        ],
                      ),
                    )
                  : _buildInner3DExamCardStackSwiper(
                      deckIndex: deckIndex,
                      exams: exams,
                      statusColor: statusColor,
                      isDark: isDark,
                      cardBg: cardBg,
                      scaffoldBg: scaffoldBg,
                      borderColor: borderColor,
                      textMain: textMain,
                      textSub: textSub,
                    ),
            ),
          ],
        ),
      );
    });
  }

  Widget _buildInner3DExamCardStackSwiper({
    required int deckIndex,
    required List<OnlineExamModel> exams,
    required Color statusColor,
    required bool isDark,
    required Color cardBg,
    required Color scaffoldBg,
    required Color borderColor,
    required Color textMain,
    required Color textSub,
  }) {
    final total = exams.length;
    final activeExamIdx = controller.getActiveExamIndex(deckIndex, total);
    final exDragProgress = (_examCardDragOffset.abs() / 180.0).clamp(0.0, 1.0);
    final exDragRatio = (_examCardDragOffset / 200.0).clamp(-1.0, 1.0);

    _ensureExamTabVisible(deckIndex, activeExamIdx);

    final int nextExamIdx = total > 1 ? (activeExamIdx + 1) % total : activeExamIdx;
    final int thirdExamIdx = total > 2 ? (activeExamIdx + 2) % total : nextExamIdx;

    final OnlineExamModel currentExam = exams[activeExamIdx];
    final OnlineExamModel nextExam = exams[nextExamIdx];
    final OnlineExamModel thirdExam = exams[thirdExamIdx];

    final currentTheme = _getExamTheme(currentExam, activeExamIdx);
    final nextTheme = _getExamTheme(nextExam, nextExamIdx);
    final thirdTheme = _getExamTheme(thirdExam, thirdExamIdx);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. Horizontal Auto-Scrolling Quick-Orbit Exam Tab Strip
        SizedBox(
          height: 32,
          child: Row(
            children: [
              Expanded(
                key: _examStripViewportKey,
                child: SingleChildScrollView(
                  controller: _examStripScrollCtrl,
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  child: Row(
                    children: List.generate(total, (idx) {
                      final item = exams[idx];
                      final isCurrent = idx == activeExamIdx;
                      final itemTheme = _getExamTheme(item, idx);
                      final Color c = itemTheme.primary;

                      return Padding(
                        key: GlobalObjectKey(
                          'exam_tab_${widget.eventId}_${deckIndex}_$idx',
                        ),
                        padding: EdgeInsets.only(right: idx < total - 1 ? 6 : 0),
                        child: GestureDetector(
                          onTap: () => controller.setActiveExamIndex(
                            deckIndex,
                            idx,
                            total,
                          ),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            padding: EdgeInsets.symmetric(
                              horizontal: isCurrent ? 10 : 8,
                              vertical: 4.5,
                            ),
                            decoration: BoxDecoration(
                              color: isCurrent ? c.withOpacity(isDark ? 0.18 : 0.10) : scaffoldBg,
                              borderRadius: BorderRadius.circular(9),
                              border: Border.all(
                                color: isCurrent ? c.withOpacity(0.45) : borderColor,
                                width: isCurrent ? 1.0 : 0.6,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 5,
                                  height: 5,
                                  decoration: BoxDecoration(
                                    color: isCurrent ? c : textSub.withOpacity(0.35),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  '${idx + 1}',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: isCurrent ? c : textSub,
                                  ),
                                ),
                                if (isCurrent) ...[
                                  const SizedBox(width: 5),
                                  ConstrainedBox(
                                    constraints: const BoxConstraints(maxWidth: 120),
                                    child: Text(
                                      item.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w600,
                                        color: textMain,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                ),
              ),
              if (total > 1) ...[
                const SizedBox(width: 6),
                InkWell(
                  onTap: () => controller.setActiveExamIndex(
                    deckIndex,
                    activeExamIdx - 1,
                    total,
                  ),
                  borderRadius: BorderRadius.circular(7),
                  child: Container(
                    padding: const EdgeInsets.all(5.5),
                    decoration: BoxDecoration(
                      color: scaffoldBg,
                      borderRadius: BorderRadius.circular(7),
                      border: Border.all(color: borderColor, width: 0.6),
                    ),
                    child: Icon(
                      EvaIcons.arrowIosBack,
                      size: 12.5,
                      color: currentTheme.primary,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                InkWell(
                  onTap: () => controller.setActiveExamIndex(
                    deckIndex,
                    activeExamIdx + 1,
                    total,
                  ),
                  borderRadius: BorderRadius.circular(7),
                  child: Container(
                    padding: const EdgeInsets.all(5.5),
                    decoration: BoxDecoration(
                      color: scaffoldBg,
                      borderRadius: BorderRadius.circular(7),
                      border: Border.all(color: borderColor, width: 0.6),
                    ),
                    child: Icon(
                      EvaIcons.arrowIosForward,
                      size: 12.5,
                      color: currentTheme.primary,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),

        const SizedBox(height: 12),

        // 2. 3-TIERED & FANNED/ROTATED 3D EXAM CARD DECK
        Expanded(
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              // ── EXAM TIER 2 (Backmost Card) ──
              Positioned(
                top: 20 - (6 * exDragProgress),
                left: 16 - (6 * exDragProgress),
                right: 20 - (8 * exDragProgress),
                bottom: 0,
                child: IgnorePointer(
                  child: Transform.rotate(
                    angle: -0.035 * (1.0 - (0.5 * exDragProgress)),
                    alignment: Alignment.center,
                    child: Container(
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF131926).withOpacity(0.90) : scaffoldBg.withOpacity(0.85),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: thirdTheme.primary.withOpacity(isDark ? 0.24 : 0.18),
                          width: 1.0,
                        ),
                      ),
                    ),
                  ),
                ),
              ),

              // ── EXAM TIER 1 (Middle Card + Up Next Peek) ──
              Positioned(
                top: 10 - (10 * exDragProgress),
                left: 12 - (12 * exDragProgress),
                right: 8 - (8 * exDragProgress),
                bottom: 16 + (20 * exDragProgress),
                child: GestureDetector(
                  onTap: total > 1
                      ? () => controller.setActiveExamIndex(
                          deckIndex,
                          activeExamIdx + 1,
                          total,
                        )
                      : null,
                  child: Transform.rotate(
                    angle: 0.022 * (1.0 - exDragProgress),
                    alignment: Alignment.center,
                    child: Container(
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF182032).withOpacity(0.96) : cardBg.withOpacity(0.96),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: nextTheme.primary.withOpacity(isDark ? 0.34 : 0.24),
                          width: 1.0,
                        ),
                      ),
                      alignment: Alignment.bottomCenter,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1.5,
                            ),
                            decoration: BoxDecoration(
                              color: nextTheme.primary.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              AppHelper.translate("up_next"),
                              style: TextStyle(
                                fontSize: 8.5,
                                fontWeight: FontWeight.w700,
                                color: nextTheme.primary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 7),
                          Expanded(
                            child: Text(
                              nextExam.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: textMain.withOpacity(0.8),
                              ),
                            ),
                          ),
                          if (total > 1)
                            Icon(
                              Remix.arrow_right_s_line,
                              size: 13,
                              color: nextTheme.primary,
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // ── EXAM TIER 0 (Front Active Minimalist 3D Exam Card) ──
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                bottom: 36,
                child: GestureDetector(
                  onHorizontalDragUpdate: (details) {
                    setState(() {
                      _examCardDragOffset += details.delta.dx;
                    });
                  },
                  onHorizontalDragEnd: (details) {
                    final vx = details.primaryVelocity ?? 0.0;
                    if (_examCardDragOffset < -55 || vx < -400) {
                      controller.setActiveExamIndex(
                        deckIndex,
                        activeExamIdx + 1,
                        total,
                      );
                    } else if (_examCardDragOffset > 55 || vx > 400) {
                      controller.setActiveExamIndex(
                        deckIndex,
                        activeExamIdx - 1,
                        total,
                      );
                    }
                    setState(() {
                      _examCardDragOffset = 0.0;
                    });
                  },
                  child: TweenAnimationBuilder<double>(
                    key: ValueKey('minimal_3d_exam_${currentExam.id}'),
                    tween: Tween<double>(begin: 0.0, end: 1.0),
                    duration: const Duration(milliseconds: 420),
                    curve: Curves.easeOutBack,
                    builder: (context, animVal, child) {
                      final flipAngle = (1.0 - animVal) * 0.22;
                      final rotZ = (1.0 - animVal) * -0.03;
                      final scaleVal = 0.94 + (0.06 * animVal);
                      return Transform(
                        alignment: Alignment.center,
                        transform: Matrix4.identity()
                          ..setEntry(3, 2, 0.0014)
                          ..translate(_examCardDragOffset, 0.0)
                          ..scale(scaleVal)
                          ..rotateY(flipAngle + (-exDragRatio * 0.12))
                          ..rotateZ(rotZ + (exDragRatio * 0.04)),
                        child: child,
                      );
                    },
                    child: _buildSwipeable3DExamHeroCard(
                      exam: currentExam,
                      theme: currentTheme,
                      itemNumber: activeExamIdx + 1,
                      totalCount: total,
                      deckIndex: deckIndex,
                      statusColor: statusColor,
                      isDark: isDark,
                      cardBg: cardBg,
                      scaffoldBg: scaffoldBg,
                      borderColor: borderColor,
                      textMain: textMain,
                      textSub: textSub,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSwipeable3DExamHeroCard({
    required OnlineExamModel exam,
    required _ExamSubjectTheme theme,
    required int itemNumber,
    required int totalCount,
    required int deckIndex,
    required Color statusColor,
    required bool isDark,
    required Color cardBg,
    required Color scaffoldBg,
    required Color borderColor,
    required Color textMain,
    required Color textSub,
  }) {
    final relevantClassIds = controller.getRelevantClassIds(exam);
    final subjectName = controller.getSubjectName(exam.subjectId);
    final dateText = controller.getExamDateText(exam);
    final timeRangeText = controller.getExamTimeRangeText(exam);
    final classNames = controller.getClassNames(relevantClassIds);
    final teachers = controller.getTeachersForExamClass(exam, null);
    final qCount = exam.numberOfQuestions ?? exam.questions?.length ?? 0;
    final accentColor = theme.primary;

    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? accentColor.withOpacity(0.35) : theme.borderTint,
          width: 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: accentColor.withOpacity(isDark ? 0.12 : 0.06),
            blurRadius: 16,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Subtle 3px Top Colorful Accent Line
            Container(
              height: 3,
              color: accentColor.withOpacity(0.85),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(15),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Top Row: Soft Tinted Icon + Subject/Code & Status + Schedule
                    Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: isDark ? accentColor.withOpacity(0.16) : theme.softBg,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            theme.icon,
                            size: 18,
                            color: accentColor,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: isDark ? accentColor.withOpacity(0.16) : theme.softBg,
                                        borderRadius: BorderRadius.circular(5),
                                      ),
                                      child: Text(
                                        (exam.code != null && exam.code!.trim().isNotEmpty) ? '$subjectName • ${exam.code}' : subjectName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 9.5,
                                          fontWeight: FontWeight.w700,
                                          color: accentColor,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: statusColor.withOpacity(0.10),
                                      borderRadius: BorderRadius.circular(5),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Container(
                                          width: 4.5,
                                          height: 4.5,
                                          decoration: BoxDecoration(
                                            color: statusColor,
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          _getStatusTitleForDeck(deckIndex),
                                          style: TextStyle(
                                            fontSize: 9,
                                            fontWeight: FontWeight.w600,
                                            color: statusColor,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '$dateText • $timeRangeText',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w500,
                                  color: textSub,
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
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: textMain,
                        height: 1.25,
                        letterSpacing: -0.15,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Expanded(
                      child: Text(
                        '${AppHelper.translate("class_label")}: $classNames${teachers != "-" ? " • ${AppHelper.translate("teacher")}: $teachers" : ""}',
                        style: TextStyle(
                          fontSize: 11.5,
                          height: 1.4,
                          color: textSub,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),

                    // Clean Metadata Pills Row
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      child: Row(
                        children: [
                          _buildExamTelemetryChip(
                            icon: Remix.questionnaire_line,
                            text: '$qCount ${AppHelper.translate("questions_count")}',
                            accentColor: accentColor,
                            scaffoldBg: scaffoldBg,
                            borderColor: borderColor,
                            textMain: textMain,
                          ),
                          _buildExamTelemetryChip(
                            icon: Remix.timer_line,
                            text: '${exam.durationMinutes} ${AppHelper.translate("minutes_count")}',
                            accentColor: accentColor,
                            scaffoldBg: scaffoldBg,
                            borderColor: borderColor,
                            textMain: textMain,
                          ),
                          if (exam.passingGrade != null)
                            _buildExamTelemetryChip(
                              icon: Remix.award_line,
                              text: '${AppHelper.translate("passing_grade_short")} ${exam.passingGrade}',
                              accentColor: statusColor,
                              scaffoldBg: scaffoldBg,
                              borderColor: borderColor,
                              textMain: textMain,
                            ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 10),

                    // Primary Action Button + Next Card Quick Button
                    Row(
                      children: [
                        Expanded(
                          child: SizedBox(
                            height: 36,
                            child: ElevatedButton.icon(
                              onPressed: () => _openExamDetail(exam),
                              icon: Icon(
                                deckIndex == 0 ? Remix.play_fill : (deckIndex == 1 ? Remix.calendar_check_line : Remix.eye_line),
                                size: 14,
                                color: Colors.white,
                              ),
                              label: Text(
                                deckIndex == 0
                                    ? AppHelper.translate("start_exam")
                                    : deckIndex == 1
                                    ? AppHelper.translate("online_exam_details")
                                    : AppHelper.translate("review"),
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white,
                                ),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: deckIndex == 0 ? _emeraldSoft : accentColor,
                                elevation: 0,
                                padding: EdgeInsets.symmetric(vertical: 0),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                            ),
                          ),
                        ),
                        if (totalCount > 1) ...[
                          const SizedBox(width: 8),
                          InkWell(
                            onTap: () => controller.setActiveExamIndex(
                              deckIndex,
                              itemNumber,
                              totalCount,
                            ),
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              height: 36,
                              padding: const EdgeInsets.symmetric(horizontal: 10),
                              decoration: BoxDecoration(
                                color: isDark ? accentColor.withOpacity(0.14) : theme.softBg,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: accentColor.withOpacity(0.28),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    '$itemNumber/$totalCount',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      color: accentColor,
                                    ),
                                  ),
                                  const SizedBox(width: 3),
                                  Icon(
                                    Remix.arrow_right_s_line,
                                    size: 14,
                                    color: accentColor,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildExamTelemetryChip({
    required IconData icon,
    required String text,
    required Color accentColor,
    required Color scaffoldBg,
    required Color borderColor,
    required Color textMain,
  }) {
    return Container(
      margin: const EdgeInsets.only(right: 6),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
      decoration: BoxDecoration(
        color: scaffoldBg,
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: borderColor, width: 0.6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: accentColor),
          const SizedBox(width: 4),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 140),
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: textMain,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // =====================================================================
  // MODERN MINIMALIST GRID VIEW OR TIMELINE LIST VIEW FOR EXAMS
  // =====================================================================
  Widget _buildSliverTabContent(
    List<OnlineExamModel> exams,
    String emptyMsg,
    bool isDark,
    bool isGridMode,
  ) {
    if (exams.isEmpty) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Remix.stack_line,
                  size: 32,
                  color: Theme.of(context).colorScheme.onSurface.withOpacity(0.2),
                ),
                const SizedBox(height: 8),
                Text(
                  emptyMsg,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                    fontSize: 12,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ],
            ).animate().fade(duration: 200.ms),
          ),
        ),
      );
    }

    if (isGridMode) {
      return SliverPadding(
        padding: EdgeInsets.fromLTRB(
          16,
          12,
          16,
          ResponsiveBuilder.isDesktop(context) ? 24 : 70,
        ),
        sliver: SliverToBoxAdapter(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              int crossAxisCount = 1;
              if (width >= 960) {
                crossAxisCount = 3;
              } else if (width >= 580) {
                crossAxisCount = 2;
              }

              return GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: exams.length,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: crossAxisCount,
                  mainAxisExtent: 202,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                ),
                itemBuilder: (context, index) {
                  return _buildMinimalistExamGridCard(
                    context,
                    exams[index],
                    index,
                    isDark,
                  );
                },
              );
            },
          ),
        ),
      );
    }

    return SliverPadding(
      padding: EdgeInsets.fromLTRB(
        16,
        8,
        16,
        ResponsiveBuilder.isDesktop(context) ? 20 : 70,
      ),
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 920),
                  child: _buildColorfulMinimalTimelineCard(
                    context,
                    exams[index],
                    index,
                    isDark,
                  ),
                ),
              ),
            );
          },
          childCount: exams.length,
        ),
      ),
    );
  }

  Widget _buildMinimalistExamGridCard(
    BuildContext context,
    OnlineExamModel exam,
    int index,
    bool isDark,
  ) {
    final theme = _getExamTheme(exam, index);
    final relevantClassIds = controller.getRelevantClassIds(exam);
    final subjectName = controller.getSubjectName(exam.subjectId);
    final dateText = controller.getExamDateText(exam);
    final timeRangeText = controller.getExamTimeRangeText(exam);
    final status = controller.determineExamStatus(exam);
    final statusColor = status == ExamStatus.active ? _emeraldSoft : (status == ExamStatus.upcoming ? _skySoft : _violetSoft);
    final statusLabel = controller.getExamStatusBadgeText(exam);

    final textMain = isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final textSub = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final borderColor = isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
    final cardSurface = isDark ? const Color(0xFF1E293B) : const Color(0xFFFFFFFF);
    final subtleBg = isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
    final qCount = exam.numberOfQuestions ?? exam.questions?.length ?? 0;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _openExamDetail(exam),
        borderRadius: BorderRadius.circular(14),
        child: Container(
          decoration: BoxDecoration(
            color: cardSurface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isDark ? borderColor : theme.borderTint,
              width: 0.9,
            ),
            boxShadow: [
              BoxShadow(
                color: theme.primary.withOpacity(isDark ? 0.08 : 0.04),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Delicate 3px Top Accent Bar
                Container(
                  height: 3,
                  color: theme.primary.withOpacity(0.85),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 11, 14, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        // 1. Top Header: Soft Icon + Subject/Code + Status Badge
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: isDark ? theme.primary.withOpacity(0.16) : theme.softBg,
                                borderRadius: BorderRadius.circular(9),
                              ),
                              child: Icon(
                                theme.icon,
                                size: 16,
                                color: theme.primary,
                              ),
                            ),
                            const SizedBox(width: 9),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Flexible(
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 1.5,
                                          ),
                                          decoration: BoxDecoration(
                                            color: isDark ? theme.primary.withOpacity(0.16) : theme.softBg,
                                            borderRadius: BorderRadius.circular(4),
                                          ),
                                          child: Text(
                                            (exam.code != null && exam.code!.trim().isNotEmpty) ? '$subjectName • ${exam.code}' : subjectName,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: theme.primary,
                                              fontSize: 8.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6.5,
                                          vertical: 1.5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: statusColor.withOpacity(0.10),
                                          borderRadius: BorderRadius.circular(10),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Container(
                                              width: 4,
                                              height: 4,
                                              decoration: BoxDecoration(
                                                color: statusColor,
                                                shape: BoxShape.circle,
                                              ),
                                            ),
                                            const SizedBox(width: 3.5),
                                            Text(
                                              statusLabel,
                                              style: TextStyle(
                                                fontSize: 8,
                                                fontWeight: FontWeight.w600,
                                                color: statusColor,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    '$dateText • $timeRangeText',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: textSub,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w400,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),

                        // 2. Exam Title
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Text(
                            exam.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: textMain,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              height: 1.25,
                              letterSpacing: -0.1,
                            ),
                          ),
                        ),

                        // 3. Classes & Questions / Duration Footer Strip
                        Column(
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Remix.group_line,
                                  size: 11.5,
                                  color: textSub,
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    controller.getClassNames(relevantClassIds),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: textSub,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 7),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: subtleBg,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: borderColor,
                                  width: 0.5,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Remix.file_text_line,
                                    size: 11,
                                    color: textSub,
                                  ),
                                  const SizedBox(width: 3.5),
                                  Text(
                                    '$qCount ${AppHelper.translate("questions_count")}',
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w500,
                                      color: textSub,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Icon(
                                    Remix.time_line,
                                    size: 11,
                                    color: textSub,
                                  ),
                                  const SizedBox(width: 3.5),
                                  Text(
                                    '${exam.durationMinutes} ${AppHelper.translate("minutes_count")}',
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w500,
                                      color: textSub,
                                    ),
                                  ),
                                  const Spacer(),
                                  if (exam.passingGrade != null)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 5.5,
                                        vertical: 1.5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: isDark ? theme.primary.withOpacity(0.15) : theme.softBg,
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        '${AppHelper.translate("passing_grade_short")} ${exam.passingGrade}',
                                        style: TextStyle(
                                          fontSize: 9,
                                          fontWeight: FontWeight.w600,
                                          color: theme.primary,
                                        ),
                                      ),
                                    ),
                                  const SizedBox(width: 4),
                                  Icon(
                                    Remix.arrow_right_s_line,
                                    size: 13.5,
                                    color: theme.primary,
                                  ),
                                ],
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
      ),
    );
  }

  Widget _buildColorfulMinimalTimelineCard(
    BuildContext context,
    OnlineExamModel exam,
    int index,
    bool isDark,
  ) {
    final relevantClassIds = controller.getRelevantClassIds(exam);
    final subjectName = controller.getSubjectName(exam.subjectId);
    final textMain = isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final textSub = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final borderColor = isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
    final cardSurface = isDark ? const Color(0xFF1E293B) : const Color(0xFFFFFFFF);
    final leftStripBg = isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);

    final monthFormat = DateFormat('MMM');
    final dayFormat = DateFormat('dd');
    final timeFormat = DateFormat('HH:mm');

    DateTime? earliestStart;
    DateTime? latestEnd;
    for (var classId in relevantClassIds) {
      final schedule = exam.classSchedules[classId];
      if (schedule != null) {
        if (earliestStart == null || schedule.start.isBefore(earliestStart)) {
          earliestStart = schedule.start;
        }
        if (latestEnd == null || schedule.end.isAfter(latestEnd)) {
          latestEnd = schedule.end;
        }
      }
    }

    earliestStart ??= DateTime.now();
    latestEnd ??= earliestStart.add(Duration(minutes: exam.durationMinutes));

    final isDesktop = ResponsiveBuilder.isDesktop(context);
    final theme = _getExamTheme(exam, index);
    final Color accentColor = theme.primary;

    return Container(
      decoration: BoxDecoration(
        color: cardSurface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: borderColor, width: 0.6),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => _openExamDetail(exam),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    width: 3,
                    color: accentColor,
                  ),
                  Container(
                    width: 68,
                    decoration: BoxDecoration(
                      color: leftStripBg,
                      border: Border(
                        right: BorderSide(color: borderColor, width: 0.5),
                      ),
                    ),
                    padding: const EdgeInsets.symmetric(
                      vertical: 8,
                      horizontal: 4,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          monthFormat.format(earliestStart).toUpperCase(),
                          style: TextStyle(
                            fontSize: 8.5,
                            fontWeight: FontWeight.w600,
                            color: accentColor,
                            letterSpacing: 0.4,
                          ),
                        ),
                        Text(
                          dayFormat.format(earliestStart),
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: textMain,
                            height: 1.15,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          timeFormat.format(earliestStart),
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w400,
                            color: textSub,
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 1.5),
                          child: Icon(
                            Remix.arrow_down_line,
                            size: 10,
                            color: textSub.withOpacity(0.35),
                          ),
                        ),
                        Text(
                          timeFormat.format(latestEnd),
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w400,
                            color: textSub.withOpacity(0.7),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(10, 8, 8, 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: accentColor.withOpacity(0.08),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              (exam.code != null && exam.code!.trim().isNotEmpty) ? '$subjectName | ${exam.code}' : subjectName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w600,
                                color: accentColor,
                              ),
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            exam.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 12.5,
                              height: 1.25,
                              color: textMain,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Icon(
                                Remix.group_line,
                                size: 11.5,
                                color: textSub,
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  controller.getClassNames(relevantClassIds),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    color: textSub,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              Icon(
                                Remix.file_text_line,
                                size: 11.5,
                                color: textSub,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                "${exam.numberOfQuestions ?? exam.questions?.length ?? 0} ${AppHelper.translate("questions_count")}",
                                style: TextStyle(
                                  fontSize: 10.5,
                                  color: textSub,
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 5),
                                child: Text(
                                  "|",
                                  style: TextStyle(
                                    fontSize: 9,
                                    color: textSub.withOpacity(0.35),
                                  ),
                                ),
                              ),
                              Icon(
                                Remix.time_line,
                                size: 11.5,
                                color: textSub,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                "${exam.durationMinutes} ${AppHelper.translate("minutes_count")}",
                                style: TextStyle(
                                  fontSize: 10.5,
                                  color: textSub,
                                ),
                              ),
                              if (exam.passingGrade != null) ...[
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 5,
                                  ),
                                  child: Text(
                                    "|",
                                    style: TextStyle(
                                      fontSize: 9,
                                      color: textSub.withOpacity(0.35),
                                    ),
                                  ),
                                ),
                                Text(
                                  "${AppHelper.translate("passing_grade_short")} ${exam.passingGrade}",
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w500,
                                    color: textSub,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (isDesktop)
                    Padding(
                      padding: const EdgeInsets.only(right: 10),
                      child: Center(
                        child: Icon(
                          Remix.arrow_right_s_line,
                          color: textSub.withOpacity(0.35),
                          size: 16,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ==========================================
  // UI BUILDER UTAMA
  // ==========================================

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final bool isMobile = !isDesktop;
    final Color scaffoldBg = isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
    final Color cardBg = isDark ? const Color(0xFF1E293B) : const Color(0xFFFFFFFF);
    final Color borderColor = isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
    final Color textMain = isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final Color textSub = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    const primaryColor = Color(0xFF4F46E5);

    return Scaffold(
      backgroundColor: scaffoldBg,
      appBar: AppBar(
        title: Text(
          AppHelper.translate("exam_event_details_title"),
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: textSub,
            letterSpacing: 1.0,
          ),
        ),
        elevation: 0,
        backgroundColor: Colors.transparent,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(color: textMain),
        centerTitle: true,
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Remix.arrow_left_line, size: 19),
        ),
        actions: [
          Obx(() {
            if (controller.event.value == null) return const SizedBox.shrink();

            final event = controller.event.value!;
            final hasFilter = controller.selectedSubjectFilter.value != OnlineExamEventDetailController.allSubjectsKey;
            final canReport = controller.canAccessReports;
            final mode = controller.examViewMode.value;
            final active3D = controller.show3DHeroCanvas.value;

            return Padding(
              padding: const EdgeInsets.only(right: 6.0),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Cycle View Mode (3D Stack -> Grid -> List)
                  IconButton(
                    tooltip: mode == 'stack' ? AppHelper.translate("grid_view") : (mode == 'grid' ? AppHelper.translate("list_view") : AppHelper.translate("card_stack_mode")),
                    onPressed: () {
                      if (mode == 'stack') {
                        controller.examViewMode.value = 'grid';
                      } else if (mode == 'grid') {
                        controller.examViewMode.value = 'list';
                      } else {
                        controller.examViewMode.value = 'stack';
                      }
                    },
                    icon: Icon(
                      mode == 'stack' ? Remix.stack_line : (mode == 'grid' ? Remix.layout_grid_line : Remix.list_check_2),
                      color: primaryColor,
                      size: 18,
                    ),
                  ),
                  // 3D Hero Canvas Toggle
                  IconButton(
                    tooltip: AppHelper.translate("toggle_3d_view"),
                    onPressed: () => controller.show3DHeroCanvas.value = !active3D,
                    icon: Icon(
                      Remix.box_2_line,
                      color: active3D ? primaryColor : textSub,
                      size: 18,
                    ),
                  ),
                  IconButton(
                    tooltip: AppHelper.translate("online_exam_details"),
                    onPressed: () => _showEventInfoBottomSheet(context, event),
                    icon: Icon(
                      Remix.information_line,
                      color: textMain,
                      size: 18,
                    ),
                  ),
                  Stack(
                    alignment: Alignment.center,
                    children: [
                      Theme(
                        data: Theme.of(context).copyWith(
                          popupMenuTheme: PopupMenuThemeData(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                              side: BorderSide(color: borderColor, width: 0.5),
                            ),
                            elevation: 3,
                          ),
                        ),
                        child: PopupMenuButton<String>(
                          icon: Icon(
                            Remix.more_2_fill,
                            color: textMain,
                            size: 18,
                          ),
                          color: cardBg,
                          onSelected: (value) {
                            if (value == 'filter') {
                              _showSubjectFilterBottomSheet(context);
                            } else if (value == 'detail') {
                              _showEventInfoBottomSheet(context, event);
                            } else if (value == 'report_hub') {
                              _showInteractiveReportDialog(context);
                            } else if (value == 'export') {
                              controller.exportAllResultsToExcel(context);
                            } else if (value == 'print_detail_pdf') {
                              controller.printDetailedReportPdf(context);
                            }
                          },
                          itemBuilder: (context) => [
                            PopupMenuItem(
                              value: 'filter',
                              height: 36,
                              child: Row(
                                children: [
                                  Icon(
                                    Remix.filter_3_line,
                                    size: 14,
                                    color: textSub,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    AppHelper.translate("filter_subjects"),
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w400,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            PopupMenuItem(
                              value: 'detail',
                              height: 36,
                              child: Row(
                                children: [
                                  Icon(
                                    Remix.information_line,
                                    size: 14,
                                    color: textSub,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    AppHelper.translate("online_exam_details"),
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w400,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (canReport) ...[
                              PopupMenuDivider(height: 1, color: borderColor),
                              PopupMenuItem(
                                value: 'report_hub',
                                height: 36,
                                child: Row(
                                  children: [
                                    const Icon(
                                      Remix.bar_chart_grouped_line,
                                      size: 14,
                                      color: primaryColor,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      AppHelper.translate("report_center_title"),
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        color: primaryColor,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              PopupMenuItem(
                                value: 'export',
                                height: 36,
                                child: Row(
                                  children: [
                                    const Icon(
                                      Remix.file_excel_2_line,
                                      size: 14,
                                      color: Color(0xFF10B981),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      AppHelper.translate("recap_all_scores"),
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w400,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              PopupMenuItem(
                                value: 'print_detail_pdf',
                                height: 36,
                                child: Row(
                                  children: [
                                    const Icon(
                                      Remix.ri_file_pdf_2_line,
                                      size: 14,
                                      color: Color(0xFFEF4444),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      AppHelper.translate(
                                        "detailed_report_pdf",
                                      ),
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w400,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (hasFilter)
                        Positioned(
                          top: 10,
                          right: 10,
                          child: Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: primaryColor,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: scaffoldBg,
                                width: 1.2,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            );
          }),
        ],
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 980),
          child: Container(
            height: double.infinity,
            margin: EdgeInsets.symmetric(horizontal: isMobile ? 0 : 16),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(20),
              ),
              border: Border.all(color: borderColor, width: 0.6),
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(20),
              ),
              child: Stack(
                children: [
                  Obx(() {
                    if (controller.event.value == null && !controller.isLoading.value) {
                      return Center(
                        child: Text(AppHelper.translate("event_not_found")),
                      );
                    }

                    final event = controller.event.value;
                    if (event == null) return const SizedBox.shrink();

                    final activeList = controller.activeExams.toList();
                    final upcomingList = controller.upcomingExams.toList();
                    final completedList = controller.completedExams.toList();
                    final mode = controller.examViewMode.value;
                    final isStackMode = mode == 'stack';
                    final isGridMode = mode == 'grid';

                    return ValueListenableBuilder<int>(
                      valueListenable: _activeTabIndex,
                      builder: (context, tabIdx, _) {
                        return CustomScrollView(
                          physics: const BouncingScrollPhysics(),
                          slivers: [
                            // Hero Header + 3D Exam Constellation + Priority Banner
                            SliverToBoxAdapter(
                              child: _buildCleanEventHeader(
                                context,
                                event,
                                isDark,
                                isMobile,
                              ),
                            ),

                            if (isStackMode)
                              _buildSliver3DCardStackMode(
                                isDark: isDark,
                                isDesktop: isDesktop,
                                cardBg: cardBg,
                                scaffoldBg: scaffoldBg,
                                borderColor: borderColor,
                                textMain: textMain,
                                textSub: textSub,
                              )
                            else ...[
                              // Sticky TabBar for Grid & List Modes
                              SliverPersistentHeader(
                                pinned: true,
                                delegate: _StickyTabBarDelegate(
                                  height: 44.0,
                                  child: Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.only(right: 12),
                                    decoration: BoxDecoration(
                                      color: cardBg,
                                      border: Border(
                                        top: BorderSide(
                                          color: borderColor.withOpacity(0.5),
                                          width: 0.5,
                                        ),
                                        bottom: BorderSide(
                                          color: borderColor,
                                          width: 0.5,
                                        ),
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Align(
                                            alignment: Alignment.centerLeft,
                                            child: TabBar(
                                              controller: _tabController,
                                              isScrollable: !isMobile,
                                              tabAlignment: isMobile ? null : TabAlignment.start,
                                              indicatorSize: isMobile ? TabBarIndicatorSize.tab : TabBarIndicatorSize.label,
                                              dividerColor: Colors.transparent,
                                              indicatorWeight: 2.0,
                                              indicatorColor: primaryColor,
                                              labelColor: primaryColor,
                                              labelStyle: const TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 11.5,
                                              ),
                                              unselectedLabelColor: textSub,
                                              unselectedLabelStyle: const TextStyle(
                                                fontWeight: FontWeight.w400,
                                                fontSize: 11.5,
                                              ),
                                              padding: isMobile
                                                  ? EdgeInsets.zero
                                                  : const EdgeInsets.symmetric(
                                                      horizontal: 14,
                                                    ),
                                              tabs: [
                                                Tab(
                                                  text: '${AppHelper.translate("status_ongoing")} (${activeList.length})',
                                                ),
                                                Tab(
                                                  text: '${AppHelper.translate("status_upcoming")} (${upcomingList.length})',
                                                ),
                                                Tab(
                                                  text: '${AppHelper.translate("status_finished")} (${completedList.length})',
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                        _buildViewSwitcherPill(
                                          borderColor: borderColor,
                                          scaffoldBg: scaffoldBg,
                                          textSub: textSub,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),

                              // Tab Content (Grid or List)
                              _buildSliverTabContent(
                                tabIdx == 0
                                    ? activeList
                                    : tabIdx == 1
                                    ? upcomingList
                                    : completedList,
                                tabIdx == 0
                                    ? AppHelper.translate("no_active_exams_today")
                                    : tabIdx == 1
                                    ? AppHelper.translate("no_upcoming_exams")
                                    : AppHelper.translate("no_exam_history"),
                                isDark,
                                isGridMode,
                              ),
                            ],
                          ],
                        );
                      },
                    );
                  }),

                  // Initial Loading
                  Obx(() {
                    if (controller.isLoading.value) {
                      return Container(
                        color: cardBg.withOpacity(0.85),
                        child: const Center(
                          child: CupertinoActivityIndicator(),
                        ),
                      );
                    }
                    return const SizedBox.shrink();
                  }),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// =========================================================================
// INTERACTIVE 3D EXAM FOLIO & CONSTELLATION PAINTER
// =========================================================================
class _Interactive3DExamConstellationPainter extends CustomPainter {
  final int ongoingCount;
  final int upcomingCount;
  final int completedCount;
  final int activeStatusIdx;
  final double idlePhase;
  final double rotX;
  final double rotY;
  final Color primaryColor;
  final Color emeraldColor;
  final Color skyColor;
  final Color violetColor;
  final bool isDark;

  _Interactive3DExamConstellationPainter({
    required this.ongoingCount,
    required this.upcomingCount,
    required this.completedCount,
    required this.activeStatusIdx,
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
    final center = Offset(size.width - 78, size.height * 0.56);
    const double focalLength = 250.0;
    final double wavePhase = idlePhase * 2 * math.pi;
    final double floatY = math.sin(wavePhase * 0.5) * 3.0;

    Offset project(double x, double y, double z) {
      final ry = rotY + math.sin(wavePhase * 0.25) * 0.06;
      final rx = rotX + math.cos(wavePhase * 0.25) * 0.03;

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

    final Color activeColor = activeStatusIdx == 0
        ? emeraldColor
        : activeStatusIdx == 1
        ? skyColor
        : violetColor;

    // 1. Soft Ambient Glow under the 3D Exam Folio
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(center.dx, center.dy + 26),
        width: 126,
        height: 24,
      ),
      Paint()
        ..color = activeColor.withOpacity(isDark ? 0.18 : 0.10)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
    );

    // 2. 3D Open Exam Folio / Assessment Book
    const double pageW = 50.0;
    const double pageD = 30.0;

    Path buildSheetPath({
      required double side,
      required double liftAngle,
      required double yOffset,
      double widthFactor = 1.0,
      double archHeight = 6.5,
    }) {
      const int segs = 12;
      final List<Offset> topPts = [];
      final List<Offset> botPts = [];
      final double w = pageW * widthFactor;

      for (int i = 0; i <= segs; i++) {
        final t = i / segs;
        final arch = math.sin(t * math.pi) * archHeight;
        final dist = t * w;
        final x = side * dist * math.cos(liftAngle);
        final y = -dist * math.sin(liftAngle) - arch + yOffset;

        topPts.add(project(x, y, -pageD));
        botPts.add(project(x, y, pageD));
      }

      final path = Path()..moveTo(topPts.first.dx, topPts.first.dy);
      for (final p in topPts.skip(1)) {
        path.lineTo(p.dx, p.dy);
      }
      for (final p in botPts.reversed) {
        path.lineTo(p.dx, p.dy);
      }
      path.close();
      return path;
    }

    final coverFill = Paint()..color = isDark ? Color.alphaBlend(activeColor.withOpacity(0.32), const Color(0xFF0F172A)) : Color.alphaBlend(activeColor.withOpacity(0.18), Colors.white);
    final coverStroke = Paint()
      ..color = activeColor.withOpacity(isDark ? 0.70 : 0.50)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3;

    for (final double side in [-1.0, 1.0]) {
      final coverPath = buildSheetPath(
        side: side,
        liftAngle: 0.10,
        yOffset: 5.5,
        widthFactor: 1.05,
        archHeight: 3.2,
      );
      canvas.drawPath(coverPath, coverFill);
      canvas.drawPath(coverPath, coverStroke);
    }

    final leftSheetFill = Paint()..color = isDark ? const Color(0xFF243247) : const Color(0xFFFFFFFF);
    final rightSheetFill = Paint()..color = isDark ? const Color(0xFF1F2C3F) : const Color(0xFFF8FAFC);
    final topSheetStroke = Paint()
      ..color = activeColor.withOpacity(isDark ? 0.45 : 0.32)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;

    final leftOpenPath = buildSheetPath(
      side: -1.0,
      liftAngle: 0.22,
      yOffset: 0.0,
    );
    final rightOpenPath = buildSheetPath(
      side: 1.0,
      liftAngle: 0.22,
      yOffset: 0.0,
    );
    canvas.drawPath(leftOpenPath, leftSheetFill);
    canvas.drawPath(leftOpenPath, topSheetStroke);
    canvas.drawPath(rightOpenPath, rightSheetFill);
    canvas.drawPath(rightOpenPath, topSheetStroke);

    final textLinePaint = Paint()
      ..color = primaryColor.withOpacity(isDark ? 0.32 : 0.22)
      ..strokeWidth = 1.1
      ..strokeCap = StrokeCap.round;
    final accentLinePaint = Paint()
      ..color = activeColor.withOpacity(isDark ? 0.55 : 0.42)
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;

    for (final double side in [-1.0, 1.0]) {
      for (int lineIdx = 0; lineIdx < 5; lineIdx++) {
        final zFrac = -0.65 + (lineIdx * 0.32);
        final zPos = zFrac * pageD;
        const startT = 0.18;
        final endT = (lineIdx == 0) ? 0.58 : (lineIdx == 4 ? 0.68 : 0.84);

        Offset sheetPt(double t) {
          final arch = math.sin(t * math.pi) * 6.5;
          final dist = t * pageW;
          final x = side * dist * math.cos(0.22);
          final y = -dist * math.sin(0.22) - arch;
          return project(x, y, zPos);
        }

        canvas.drawLine(
          sheetPt(startT),
          sheetPt(endT),
          lineIdx == 0 ? accentLinePaint : textLinePaint,
        );
      }
    }

    // Smooth Flipping Exam Sheet
    final double rawCycle = (idlePhase * 0.55) % 1.0;
    final double smoothFlip = 0.5 - 0.5 * math.cos(rawCycle * 2 * math.pi);
    final double flipAngle = 0.22 + (smoothFlip * (math.pi - 0.44));

    const int flipSegs = 12;
    final List<Offset> flipTop = [];
    final List<Offset> flipBot = [];
    for (int i = 0; i <= flipSegs; i++) {
      final t = i / flipSegs;
      final dist = t * (pageW * 0.96);
      final airLift = math.sin(smoothFlip * math.pi);
      final curl = math.sin(t * math.pi) * (6.0 + 4.5 * airLift);
      final x = dist * math.cos(flipAngle);
      final y = -dist * math.sin(flipAngle) - curl * math.sin(flipAngle);
      flipTop.add(project(x, y, -pageD * 0.96));
      flipBot.add(project(x, y, pageD * 0.96));
    }

    final flipPath = Path()..moveTo(flipTop.first.dx, flipTop.first.dy);
    for (final p in flipTop.skip(1)) {
      flipPath.lineTo(p.dx, p.dy);
    }
    for (final p in flipBot.reversed) {
      flipPath.lineTo(p.dx, p.dy);
    }
    flipPath.close();

    canvas.drawPath(
      flipPath,
      Paint()..color = isDark ? const Color(0xFF2B3B54).withOpacity(0.92) : Colors.white.withOpacity(0.96),
    );
    canvas.drawPath(
      flipPath,
      Paint()
        ..color = activeColor.withOpacity(0.65)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    final spineTop = project(0, 1.0, -pageD * 1.04);
    final spineBot = project(0, 1.0, pageD * 1.04);
    canvas.drawLine(
      spineTop,
      spineBot,
      Paint()
        ..color = activeColor
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round,
    );

    final List<Color> statusColors = [emeraldColor, skyColor, violetColor];
    for (int i = 0; i < 3; i++) {
      final frac = i / 2.0;
      final spreadX = (frac - 0.5) * 60.0;
      final floatOffset = math.sin(wavePhase + (i * 1.2)) * 4.0;
      final waveY = -26.0 - (math.sin(frac * math.pi) * 9.0) + floatOffset;
      final spreadZ = (i.isEven ? -7.5 : 7.5);
      final pt = project(spreadX, waveY, spreadZ);

      final isSelected = i == activeStatusIdx;
      final badgeColor = statusColors[i];

      final originPt = project(spreadX * 0.25, -4.0, spreadZ * 0.3);
      canvas.drawLine(
        originPt,
        pt,
        Paint()
          ..color = badgeColor.withOpacity(isSelected ? 0.42 : 0.14)
          ..strokeWidth = isSelected ? 1.2 : 0.8,
      );

      canvas.drawCircle(
        pt,
        isSelected ? 4.4 : 3.0,
        Paint()..color = badgeColor,
      );
      if (isSelected) {
        canvas.drawCircle(
          pt,
          7.2,
          Paint()
            ..color = badgeColor.withOpacity(0.25)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.1,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _Interactive3DExamConstellationPainter oldDelegate) => true;
}
