import 'dart:async';
import 'dart:math' as math;

import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:percent_indicator/circular_percent_indicator.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/online_exam/exam_event_model.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/academy_service.dart';

import '../controllers/online_exam_event_view_controller.dart';
import 'online_exam_event_detail_screen.dart';

// --- SOFT COLORFUL & MINIMALIST PALETTE (COLORFUL YET CALM, NOT NOISY) ---
class _EventViewTheme {
  final Color primary;
  final Color softBg;
  final Color borderTint;
  final IconData artIcon;

  const _EventViewTheme({
    required this.primary,
    required this.softBg,
    required this.borderTint,
    required this.artIcon,
  });
}

const List<_EventViewTheme> _eventThemes = [
  // 1. Soft Indigo Blue
  _EventViewTheme(
    primary: Color(0xFF4F46E5),
    softBg: Color(0xFFEEF2FF),
    borderTint: Color(0xFFE0E7FF),
    artIcon: Remix.book_read_line,
  ),
  // 2. Soft Emerald Teal
  _EventViewTheme(
    primary: Color(0xFF0D9488),
    softBg: Color(0xFFF0FDFA),
    borderTint: Color(0xFFCCFBF1),
    artIcon: Remix.compass_3_line,
  ),
  // 3. Soft Violet
  _EventViewTheme(
    primary: Color(0xFF7C3AED),
    softBg: Color(0xFFF5F3FF),
    borderTint: Color(0xFFEDE9FE),
    artIcon: Remix.award_line,
  ),
  // 4. Soft Amber
  _EventViewTheme(
    primary: Color(0xFFD97706),
    softBg: Color(0xFFFFFBEB),
    borderTint: Color(0xFFFEF3C7),
    artIcon: Remix.file_list_3_line,
  ),
  // 5. Soft Rose
  _EventViewTheme(
    primary: Color(0xFFE11D48),
    softBg: Color(0xFFFFF1F2),
    borderTint: Color(0xFFFFE4E6),
    artIcon: Remix.calendar_check_line,
  ),
  // 6. Soft Sky Blue
  _EventViewTheme(
    primary: Color(0xFF0284C7),
    softBg: Color(0xFFF0F9FF),
    borderTint: Color(0xFFE0F2FE),
    artIcon: Remix.computer_line,
  ),
];

_EventViewTheme _getThemeForEvent(ExamEventModel event, int index) {
  final hash = event.id.isNotEmpty ? event.id.hashCode.abs() : index;
  return _eventThemes[hash % _eventThemes.length];
}

class OnlineExamEventViewScreen extends StatefulWidget {
  const OnlineExamEventViewScreen({super.key});

  @override
  State<OnlineExamEventViewScreen> createState() => _OnlineExamEventViewScreenState();
}

class _OnlineExamEventViewScreenState extends State<OnlineExamEventViewScreen> with TickerProviderStateMixin {
  late OnlineExamEventViewController controller;
  late TextEditingController _searchTextController;
  late AnimationController _orbitController;
  Timer? _debounceTimer;

  // Interactive 3D Canvas Rotation & Phase State
  double _rotX = 0.42;
  double _rotY = -0.28;
  double _extraPhase = 0.0;

  // Dual 3D Card-Stack Drag State
  double _statusDeckDragOffset = 0.0;
  double _eventCardDragOffset = 0.0;

  // Auto-scrolling horizontal strip controllers
  final ScrollController _eventStripScrollCtrl = ScrollController();
  final GlobalKey _eventStripViewportKey = GlobalKey();
  final Map<int, int> _lastScrolledEventByDeck = {};

  final Color _primarySoft = const Color(0xFF4F46E5);
  final Color _emeraldSoft = const Color(0xFF10B981);
  final Color _skySoft = const Color(0xFF0EA5E9);
  final Color _violetSoft = const Color(0xFF8B5CF6);

  @override
  void initState() {
    super.initState();
    if (Get.isRegistered<OnlineExamEventViewController>()) {
      controller = Get.find<OnlineExamEventViewController>();
    } else {
      controller = Get.put(OnlineExamEventViewController(context: context));
    }
    _searchTextController = TextEditingController();

    _orbitController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 24),
    )..repeat();
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _searchTextController.dispose();
    _orbitController.dispose();
    _eventStripScrollCtrl.dispose();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (Get.isRegistered<OnlineExamEventViewController>()) {
        Get.delete<OnlineExamEventViewController>(force: true);
      }
    });
    super.dispose();
  }

  void _onSearchTextChanged(String text) {
    _debounceTimer?.cancel();
    controller.searchQuery.value = text;
    _debounceTimer = Timer(const Duration(milliseconds: 350), () {
      controller.updateDisplayItems();
    });
  }

  void _openEventDetail(ExamEventModel event) {
    if (AppUrl.onlineExamEvent.isNotEmpty) {
      try {
        context.push('${AppUrl.onlineExamEvent}/${event.id}');
        return;
      } catch (_) {}
    }
    AppRoutes.pushGlobalScreen(
      child: OnlineExamEventDetailScreen(eventId: event.id),
    );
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
        return const Color(0xFF64748B);
    }
  }

  IconData _getStatusIcon(String status) {
    switch (status.toUpperCase()) {
      case 'ONGOING':
        return Remix.pulse_line;
      case 'UPCOMING':
        return Remix.ri_calendar_schedule_line;
      case 'FINISHED':
        return Remix.checkbox_circle_line;
      default:
        return Remix.calendar_event_line;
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
        return AppHelper.translate("status_all");
    }
  }

  void _ensureEventTabVisible(int deckIdx, int activeEventIdx) {
    if (_lastScrolledEventByDeck[deckIdx] == activeEventIdx) return;
    _lastScrolledEventByDeck[deckIdx] = activeEventIdx;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_eventStripScrollCtrl.hasClients) return;
      final itemKey = GlobalObjectKey('ev_tab_${deckIdx}_$activeEventIdx');
      final itemCtx = itemKey.currentContext;
      final viewportCtx = _eventStripViewportKey.currentContext;
      if (itemCtx == null || viewportCtx == null) return;

      final itemBox = itemCtx.findRenderObject() as RenderBox?;
      final viewportBox = viewportCtx.findRenderObject() as RenderBox?;
      if (itemBox == null || viewportBox == null || !itemBox.hasSize || !viewportBox.hasSize) {
        return;
      }

      final itemOffsetInViewport = itemBox.localToGlobal(Offset.zero, ancestor: viewportBox).dx;
      final desiredOffset = _eventStripScrollCtrl.offset + itemOffsetInViewport - (viewportBox.size.width / 2) + (itemBox.size.width / 2);
      final clampedOffset = desiredOffset.clamp(
        0.0,
        _eventStripScrollCtrl.position.maxScrollExtent,
      );

      if ((clampedOffset - _eventStripScrollCtrl.offset).abs() > 4.0) {
        _eventStripScrollCtrl.animateTo(
          clampedOffset,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  void _showClassesBottomSheet(BuildContext context, List<String> classIds) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color cardBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final Color borderColor = isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
    final Color textMain = isDark ? const Color(0xFFF1F5F9) : const Color(0xFF0F172A);
    final Color textSub = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          height: MediaQuery.of(ctx).size.height * 0.5,
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            border: Border.all(color: borderColor, width: 0.5),
          ),
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 32,
                  height: 3.5,
                  decoration: BoxDecoration(
                    color: borderColor,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Icon(
                    Remix.group_line,
                    color: _primarySoft,
                    size: 16,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    AppHelper.translate("participating_classes"),
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                      color: textMain,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Divider(color: borderColor, height: 1, thickness: 0.5),
              Expanded(
                child: classIds.isEmpty
                    ? Center(
                        child: Text(
                          AppHelper.translate("no_classes_assigned"),
                          style: TextStyle(color: textSub, fontSize: 11.5),
                        ),
                      )
                    : FutureBuilder<List<ClassroomModel>>(
                        future: AcademyService.getClassroomByListId(classIds),
                        builder: (context, snapshot) {
                          if (snapshot.connectionState == ConnectionState.waiting) {
                            return const Center(
                              child: CupertinoActivityIndicator(radius: 11),
                            );
                          }
                          if (snapshot.hasError) {
                            return Center(
                              child: Text(
                                AppHelper.translate("failed_to_load_classes"),
                                style: const TextStyle(
                                  color: Color(0xFFEF4444),
                                  fontSize: 11.5,
                                ),
                              ),
                            );
                          }
                          final classes = snapshot.data ?? [];
                          classes.sort((a, b) => (a.name ?? '').toLowerCase().compareTo((b.name ?? '').toLowerCase()));

                          return ListView.separated(
                            physics: const BouncingScrollPhysics(),
                            padding: const EdgeInsets.only(
                              top: 12,
                              bottom: 20,
                            ),
                            itemCount: classes.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 6),
                            itemBuilder: (context, index) {
                              return Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: borderColor,
                                    width: 0.5,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(4.5),
                                      decoration: BoxDecoration(
                                        color: _primarySoft.withOpacity(0.1),
                                        borderRadius: BorderRadius.circular(5),
                                      ),
                                      child: Icon(
                                        Remix.team_line,
                                        size: 12,
                                        color: _primarySoft,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        classes[index].name ?? AppHelper.translate("unknown_class"),
                                        style: TextStyle(
                                          fontWeight: FontWeight.w500,
                                          fontSize: 11.5,
                                          color: textMain,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return ResponsiveBuilder(
      mobileBuilder: (context, constraints) => _buildLayout(isMobile: true),
      desktopBuilder: (context, constraints) => _buildLayout(isMobile: false),
    );
  }

  Widget _buildLayout({required bool isMobile}) {
    final theme = Theme.of(context);
    final bool isDark = theme.brightness == Brightness.dark;
    final Color borderColor = isDark ? Colors.white.withOpacity(0.08) : const Color(0xFFE2E8F0);
    final Color textMain = isDark ? const Color(0xFFF1F5F9) : const Color(0xFF0F172A);
    final Color textSub = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final Color cardBg = theme.cardColor;
    final Color scaffoldBg = theme.scaffoldBackgroundColor;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Container(
        decoration: BoxDecoration(
          color: scaffoldBg,
          borderRadius: isMobile ? BorderRadius.zero : const BorderRadius.vertical(top: Radius.circular(24)),
          border: isMobile ? null : Border.all(color: borderColor, width: 0.8),
        ),
        child: ClipRRect(
          borderRadius: isMobile ? BorderRadius.zero : const BorderRadius.vertical(top: Radius.circular(24)),
          child: Container(
            color: cardBg,
            child: RefreshIndicator(
              onRefresh: controller.fetchStudentEvents,
              color: _primarySoft,
              backgroundColor: cardBg,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                slivers: [
                  // 1. Header Toolbar, 3D Hero Banner, Priority Banner, KPI Strip & Search Filter
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        isMobile ? 16 : 24,
                        16,
                        isMobile ? 16 : 24,
                        12,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildHeaderToolbar(
                            isMobile: isMobile,
                            isDark: isDark,
                            borderColor: borderColor,
                            textMain: textMain,
                            textSub: textSub,
                          ),
                          Obx(() {
                            if (!controller.show3DHeroCanvas.value || controller.allEvents.isEmpty) {
                              return const SizedBox.shrink();
                            }
                            return Padding(
                              padding: const EdgeInsets.only(top: 12),
                              child: _buildInteractive3DExamHubBanner(
                                isDesktop: !isMobile,
                                isDark: isDark,
                                textMain: textMain,
                                textSub: textSub,
                                borderColor: borderColor,
                              ),
                            );
                          }),
                          _buildPriorityEventQuickBanner(
                            isDark: isDark,
                            textMain: textMain,
                            textSub: textSub,
                          ),
                          const SizedBox(height: 12),
                          _buildKpiSummaryRow(isDark: isDark),
                          const SizedBox(height: 12),
                          _buildSearchAndFilterBar(
                            isMobile: isMobile,
                            isDark: isDark,
                            borderColor: borderColor,
                            textMain: textMain,
                            textSub: textSub,
                          ),
                        ],
                      ),
                    ),
                  ),

                  SliverToBoxAdapter(
                    child: Divider(
                      height: 1,
                      thickness: 0.5,
                      color: borderColor,
                    ),
                  ),

                  // 2. Main Content: 3D Card-Stack Swipe OR Modern Minimalist Grid
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        isMobile ? 14 : 24,
                        14,
                        isMobile ? 14 : 24,
                        60,
                      ),
                      child: Obx(() {
                        final loading = controller.isLoading.value;
                        final first = controller.firstLoading.value;
                        final items = controller.displayItems;
                        final isStack = controller.viewMode.value == 'stack';
                        final _ = controller.allEvents.length;

                        if (loading && first) {
                          return Container(
                            height: 280,
                            alignment: Alignment.center,
                            child: const LoadingAnimationWidget(),
                          );
                        }

                        if (controller.allEvents.isEmpty) {
                          return _buildEmptyState(
                            textMain: textMain,
                            textSub: textSub,
                          );
                        }

                        if (isStack) {
                          return _buildDual3DStatusAndEventCardStack(
                            isDesktop: !isMobile,
                            isDark: isDark,
                            cardBg: cardBg,
                            scaffoldBg: scaffoldBg,
                            borderColor: borderColor,
                            textMain: textMain,
                            textSub: textSub,
                          );
                        }

                        if (items.isEmpty) {
                          return _buildEmptyState(
                            textMain: textMain,
                            textSub: textSub,
                          );
                        }

                        return _buildModernGridView(
                          items: items,
                          isDark: isDark,
                          borderColor: borderColor,
                          textMain: textMain,
                          textSub: textSub,
                        );
                      }),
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

  // =========================================================================
  // HEADER TOOLBAR (CLEAN MINIMALIST, NO NOISY LABELS)
  // =========================================================================
  Widget _buildHeaderToolbar({
    required bool isMobile,
    required bool isDark,
    required Color borderColor,
    required Color textMain,
    required Color textSub,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppHelper.translate("my_exam_schedule"),
                style: TextStyle(
                  fontSize: isMobile ? 15.5 : 17,
                  fontWeight: FontWeight.w700,
                  color: textMain,
                  letterSpacing: -0.2,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                AppHelper.translate("view_student_exam_schedule"),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w400,
                  color: textSub,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // View Mode Switcher (3D Stack vs Modern Minimalist Grid)
            Obx(() {
              final isStack = controller.viewMode.value == 'stack';
              return Container(
                padding: const EdgeInsets.all(2.5),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: borderColor, width: 0.6),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildHeaderModeIconBtn(
                      icon: Remix.stack_line,
                      tooltip: AppHelper.translate("card_stack_mode"),
                      isActive: isStack,
                      onTap: () => controller.viewMode.value = 'stack',
                      textSub: textSub,
                    ),
                    _buildHeaderModeIconBtn(
                      icon: Remix.layout_grid_line,
                      tooltip: AppHelper.translate("grid_view"),
                      isActive: !isStack,
                      onTap: () => controller.viewMode.value = 'grid',
                      textSub: textSub,
                    ),
                  ],
                ),
              );
            }),
            const SizedBox(width: 6),
            // 3D Hero Canvas Toggle
            Obx(() {
              final active3D = controller.show3DHeroCanvas.value;
              return Tooltip(
                message: AppHelper.translate("toggle_3d_view"),
                child: InkWell(
                  onTap: () => controller.show3DHeroCanvas.value = !active3D,
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: active3D ? _primarySoft.withOpacity(0.10) : Colors.transparent,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: active3D ? _primarySoft.withOpacity(0.30) : borderColor,
                        width: 0.6,
                      ),
                    ),
                    child: Icon(
                      Remix.box_2_line,
                      size: 15,
                      color: active3D ? _primarySoft : textSub,
                    ),
                  ),
                ),
              );
            }),
            const SizedBox(width: 6),
            // Refresh Button
            Tooltip(
              message: AppHelper.translate("refresh"),
              child: InkWell(
                onTap: controller.fetchStudentEvents,
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: _primarySoft.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: _primarySoft.withOpacity(0.20),
                      width: 0.6,
                    ),
                  ),
                  child: Icon(
                    Remix.refresh_line,
                    size: 15,
                    color: _primarySoft,
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildHeaderModeIconBtn({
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
            size: 13.5,
            color: isActive ? Colors.white : textSub,
          ),
        ),
      ),
    );
  }

  // =========================================================================
  // INTERACTIVE 3D EXAM HUB BANNER (MINIMALIST & CLEAN, NO DRAG INSTRUCTIONS)
  // =========================================================================
  Widget _buildInteractive3DExamHubBanner({
    required bool isDesktop,
    required bool isDark,
    required Color textMain,
    required Color textSub,
    required Color borderColor,
  }) {
    final ongoing = controller.ongoingCount;
    final upcoming = controller.upcomingCount;
    final finished = controller.finishedCount;
    final activeDeck = controller.currentStatusDeckIndex.value.clamp(0, 2);
    final ratio = controller.overallEventCompletionRatio;

    final deckEvents = controller.getEventsForStatusDeck(activeDeck);
    final activeCardIdx = controller.getActiveEventIndex(activeDeck, deckEvents.length);
    final activeEventTitle = deckEvents.isNotEmpty ? deckEvents[activeCardIdx].title : (controller.priorityRecommendedEvent?.title ?? AppHelper.translate("my_exam_schedule"));

    final String activeDeckTitle = activeDeck == 0
        ? AppHelper.translate("ongoing_exam_events_title")
        : activeDeck == 1
        ? AppHelper.translate("upcoming_exam_events_title")
        : AppHelper.translate("finished_exam_events_title");

    final Color activeDeckColor = activeDeck == 0
        ? _emeraldSoft
        : activeDeck == 1
        ? _skySoft
        : _violetSoft;

    return GestureDetector(
      onPanUpdate: (details) {
        setState(() {
          _rotY = (_rotY + details.delta.dx * 0.011).clamp(-0.78, 0.78);
          _rotX = (_rotX - details.delta.dy * 0.011).clamp(0.16, 0.78);
          _extraPhase += details.delta.dx * 0.004;
        });
      },
      onTap: () {
        setState(() => _extraPhase += 0.35);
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
                    activeDeckColor.withOpacity(0.03),
                  ],
          ),
          border: Border.all(
            color: activeDeckColor.withOpacity(isDark ? 0.28 : 0.18),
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
                      painter: _Interactive3DExamHubPainter(
                        ongoingCount: ongoing,
                        upcomingCount: upcoming,
                        finishedCount: finished,
                        activeStatusIdx: activeDeck,
                        idlePhase: (_orbitController.value * 4.0) + _extraPhase,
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
                      percent: ratio,
                      center: Text(
                        '${(ratio * 100).toInt()}%',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 11,
                          color: textMain,
                        ),
                      ),
                      circularStrokeCap: CircularStrokeCap.round,
                      progressColor: activeDeckColor,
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
                              activeDeckTitle.toUpperCase(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.5,
                                color: activeDeckColor,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '$ongoing ${AppHelper.translate("status_ongoing")} • $upcoming ${AppHelper.translate("status_upcoming")} • $finished ${AppHelper.translate("status_finished")}',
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
                              activeEventTitle,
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

  // =========================================================================
  // ONE-CLICK PRIORITY / NEXT EXAM EVENT QUICK LAUNCH BANNER
  // =========================================================================
  Widget _buildPriorityEventQuickBanner({
    required bool isDark,
    required Color textMain,
    required Color textSub,
  }) {
    return Obx(() {
      final recEvent = controller.priorityRecommendedEvent;
      if (recEvent == null) return const SizedBox.shrink();

      final status = controller.getEventTimeStatus(recEvent);
      final statusColor = _getStatusColor(status);
      final isOngoing = status == 'ONGOING';
      final relTime = controller.getEventRelativeTimeText(recEvent);

      return Padding(
        padding: const EdgeInsets.only(top: 10),
        child: InkWell(
          onTap: () => _openEventDetail(recEvent),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: statusColor.withOpacity(isDark ? 0.10 : 0.05),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: statusColor.withOpacity(0.22),
                width: 0.7,
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6.5),
                  decoration: BoxDecoration(
                    color: statusColor.withOpacity(0.14),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    isOngoing ? Remix.pulse_line : Remix.play_fill,
                    color: statusColor,
                    size: 13,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${isOngoing ? AppHelper.translate("happening_now").toUpperCase() : AppHelper.translate("up_next").toUpperCase()} • ${recEvent.type.toUpperCase()} • $relTime',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                          color: statusColor,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        recEvent.title,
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
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: statusColor,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    AppHelper.translate("open").toUpperCase(),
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

  // =========================================================================
  // KPI SUMMARY ROW (MINIMALIST & SOFT COLORFUL)
  // =========================================================================
  Widget _buildKpiSummaryRow({required bool isDark}) {
    return Obx(() {
      final _ = controller.allEvents.length;
      final total = controller.totalCount;
      final ongoing = controller.ongoingCount;
      final upcoming = controller.upcomingCount;
      final finished = controller.finishedCount;
      final activeFilter = controller.selectedStatusFilter.value;

      return LayoutBuilder(
        builder: (context, constraints) {
          final isSmall = constraints.maxWidth < 600;
          return GridView.count(
            padding: EdgeInsets.zero,
            crossAxisCount: isSmall ? 2 : 4,
            crossAxisSpacing: 8,
            mainAxisSpacing: 8,
            childAspectRatio: isSmall ? 2.7 : 2.9,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              _buildKpiCard(
                title: AppHelper.translate("total_events_kpi"),
                value: '$total',
                icon: Remix.calendar_event_line,
                color: _primarySoft,
                bg: const Color(0xFFEEF2FF),
                isDark: isDark,
                isSelected: activeFilter == 'all',
                onTap: () => controller.setStatusFilter('all'),
              ),
              _buildKpiCard(
                title: AppHelper.translate("ongoing_events_kpi"),
                value: '$ongoing',
                icon: Remix.pulse_line,
                color: _emeraldSoft,
                bg: const Color(0xFFECFDF5),
                isDark: isDark,
                hasLiveDot: true,
                isSelected: activeFilter == 'ongoing',
                onTap: () => controller.setStatusDeckIndex(0),
              ),
              _buildKpiCard(
                title: AppHelper.translate("upcoming_events_kpi"),
                value: '$upcoming',
                icon: Remix.time_line,
                color: _skySoft,
                bg: const Color(0xFFF0F9FF),
                isDark: isDark,
                isSelected: activeFilter == 'upcoming',
                onTap: () => controller.setStatusDeckIndex(1),
              ),
              _buildKpiCard(
                title: AppHelper.translate("finished_events_kpi"),
                value: '$finished',
                icon: Remix.checkbox_circle_line,
                color: _violetSoft,
                bg: const Color(0xFFF5F3FF),
                isDark: isDark,
                isSelected: activeFilter == 'finished',
                onTap: () => controller.setStatusDeckIndex(2),
              ),
            ],
          );
        },
      );
    });
  }

  Widget _buildKpiCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
    required Color bg,
    required bool isDark,
    bool hasLiveDot = false,
    bool isSelected = false,
    VoidCallback? onTap,
  }) {
    final cardBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final borderColor = isSelected ? color.withOpacity(0.6) : (isDark ? Colors.white10 : const Color(0xFFE2E8F0));
    final textMain = isDark ? const Color(0xFFF1F5F9) : const Color(0xFF0F172A);
    final textSub = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? color.withOpacity(isDark ? 0.12 : 0.05) : cardBg,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: borderColor,
            width: isSelected ? 1.0 : 0.6,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: isDark ? color.withOpacity(0.16) : bg,
                borderRadius: BorderRadius.circular(7),
              ),
              child: Icon(icon, size: 14, color: color),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Row(
                    children: [
                      if (hasLiveDot) ...[
                        Container(
                          width: 5,
                          height: 5,
                          decoration: BoxDecoration(
                            color: _emeraldSoft,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 3.5),
                      ],
                      Text(
                        value,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: isSelected ? color : textMain,
                          height: 1.1,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 1),
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                      color: isSelected ? color : textSub,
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

  // =========================================================================
  // SEARCH AND FILTER TOOLBAR
  // =========================================================================
  Widget _buildSearchAndFilterBar({
    required bool isMobile,
    required bool isDark,
    required Color borderColor,
    required Color textMain,
    required Color textSub,
  }) {
    final inputBg = isDark ? const Color(0xFF1E293B) : Colors.white;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 36,
                child: TextField(
                  controller: _searchTextController,
                  onChanged: _onSearchTextChanged,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w400,
                    color: textMain,
                  ),
                  decoration: InputDecoration(
                    hintText: AppHelper.translate("search_exams"),
                    hintStyle: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w400,
                      color: textSub,
                    ),
                    filled: true,
                    fillColor: inputBg,
                    contentPadding: const EdgeInsets.symmetric(vertical: 0),
                    prefixIcon: Icon(Remix.search_2_line, size: 15, color: textSub),
                    suffixIcon: ValueListenableBuilder<TextEditingValue>(
                      valueListenable: _searchTextController,
                      builder: (context, value, child) {
                        return value.text.isNotEmpty
                            ? IconButton(
                                icon: Icon(
                                  Remix.close_circle_fill,
                                  size: 14,
                                  color: textSub,
                                ),
                                onPressed: () {
                                  _searchTextController.clear();
                                  controller.searchQuery.value = '';
                                  controller.updateDisplayItems();
                                },
                              )
                            : const SizedBox.shrink();
                      },
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: borderColor, width: 0.6),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: _primarySoft, width: 1.0),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),

            // Type Filter Menu (UAS, UTS, TRY OUT, etc.)
            Obx(() {
              final types = controller.availableTypes;
              final currentType = controller.selectedTypeFilter.value;
              if (types.isEmpty) {
                return const SizedBox.shrink();
              }
              final isFiltered = currentType != 'all';

              return Container(
                height: 36,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: inputBg,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: isFiltered ? _primarySoft : borderColor,
                    width: 0.6,
                  ),
                ),
                child: PopupMenuButton<String>(
                  tooltip: AppHelper.translate("filter_event_type"),
                  offset: const Offset(0, 38),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                    side: BorderSide(color: borderColor, width: 0.5),
                  ),
                  color: isDark ? const Color(0xFF1E293B) : Colors.white,
                  onSelected: (val) => controller.setTypeFilter(val),
                  itemBuilder: (context) => [
                    PopupMenuItem(
                      value: 'all',
                      height: 32,
                      child: Text(
                        AppHelper.translate("filter_all_types"),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: currentType == 'all' ? FontWeight.w600 : FontWeight.w400,
                          color: currentType == 'all' ? _primarySoft : textMain,
                        ),
                      ),
                    ),
                    ...types.map(
                      (type) => PopupMenuItem(
                        value: type,
                        height: 32,
                        child: Text(
                          type.toUpperCase(),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: currentType == type ? FontWeight.w600 : FontWeight.w400,
                            color: currentType == type ? _primarySoft : textMain,
                          ),
                        ),
                      ),
                    ),
                  ],
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Remix.filter_3_line,
                        size: 13,
                        color: isFiltered ? _primarySoft : textSub,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        isFiltered ? currentType.toUpperCase() : AppHelper.translate("filter_event_type"),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: isFiltered ? FontWeight.w600 : FontWeight.w400,
                          color: isFiltered ? _primarySoft : textSub,
                        ),
                      ),
                      const SizedBox(width: 2),
                      Icon(
                        Remix.arrow_down_s_line,
                        size: 13,
                        color: isFiltered ? _primarySoft : textSub,
                      ),
                    ],
                  ),
                ),
              );
            }),
          ],
        ),
        const SizedBox(height: 8),

        // Status Filter Chips
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          child: Obx(() {
            final isStack = controller.viewMode.value == 'stack';
            final active = controller.selectedStatusFilter.value;
            final deckIdx = controller.currentStatusDeckIndex.value;
            final _ = controller.allEvents.length;

            return Row(
              children: [
                if (!isStack) ...[
                  _buildStatusPill(
                    label: AppHelper.translate("status_all"),
                    count: controller.totalCount,
                    isSelected: active == 'all',
                    onTap: () => controller.setStatusFilter('all'),
                    accentColor: _primarySoft,
                    borderColor: borderColor,
                    cardBg: inputBg,
                    textSub: textSub,
                  ),
                  const SizedBox(width: 6),
                ],
                _buildStatusPill(
                  label: AppHelper.translate("status_ongoing"),
                  count: controller.ongoingEvents.length,
                  isSelected: isStack ? deckIdx == 0 : active == 'ongoing',
                  onTap: () {
                    setState(() => _extraPhase += 0.35);
                    controller.setStatusDeckIndex(0);
                  },
                  accentColor: _emeraldSoft,
                  borderColor: borderColor,
                  cardBg: inputBg,
                  textSub: textSub,
                ),
                const SizedBox(width: 6),
                _buildStatusPill(
                  label: AppHelper.translate("status_upcoming"),
                  count: controller.upcomingEvents.length,
                  isSelected: isStack ? deckIdx == 1 : active == 'upcoming',
                  onTap: () {
                    setState(() => _extraPhase += 0.35);
                    controller.setStatusDeckIndex(1);
                  },
                  accentColor: _skySoft,
                  borderColor: borderColor,
                  cardBg: inputBg,
                  textSub: textSub,
                ),
                const SizedBox(width: 6),
                _buildStatusPill(
                  label: AppHelper.translate("status_finished"),
                  count: controller.finishedEvents.length,
                  isSelected: isStack ? deckIdx == 2 : active == 'finished',
                  onTap: () {
                    setState(() => _extraPhase += 0.35);
                    controller.setStatusDeckIndex(2);
                  },
                  accentColor: _violetSoft,
                  borderColor: borderColor,
                  cardBg: inputBg,
                  textSub: textSub,
                ),
              ],
            );
          }),
        ),
      ],
    );
  }

  Widget _buildStatusPill({
    required String label,
    required int count,
    required bool isSelected,
    required VoidCallback onTap,
    required Color accentColor,
    required Color borderColor,
    required Color cardBg,
    required Color textSub,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4.5),
        decoration: BoxDecoration(
          color: isSelected ? accentColor.withOpacity(0.12) : cardBg,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isSelected ? accentColor.withOpacity(0.5) : borderColor,
            width: 0.7,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 5,
              height: 5,
              decoration: BoxDecoration(
                color: isSelected ? accentColor : textSub.withOpacity(0.4),
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: isSelected ? accentColor : textSub,
              ),
            ),
            const SizedBox(width: 5),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(
                color: isSelected ? accentColor.withOpacity(0.16) : textSub.withOpacity(0.08),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                '$count',
                style: TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                  color: isSelected ? accentColor : textSub,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =========================================================================
  // DUAL 3D CARD-STACK SWIPE: MINIMALIST & CLEAN
  // =========================================================================
  Widget _buildDual3DStatusAndEventCardStack({
    required bool isDesktop,
    required bool isDark,
    required Color cardBg,
    required Color scaffoldBg,
    required Color borderColor,
    required Color textMain,
    required Color textSub,
  }) {
    final int activeDeckIdx = controller.currentStatusDeckIndex.value.clamp(0, 2);
    final int nextDeckIdx = (activeDeckIdx + 1) % 3;
    final int thirdDeckIdx = (activeDeckIdx + 2) % 3;

    final String activeStatusKey = controller.getStatusDeckKey(activeDeckIdx);
    final String nextStatusKey = controller.getStatusDeckKey(nextDeckIdx);
    final String thirdStatusKey = controller.getStatusDeckKey(thirdDeckIdx);

    final Color activeStatusColor = _getStatusColor(activeStatusKey);
    final Color nextStatusColor = _getStatusColor(nextStatusKey);
    final Color thirdStatusColor = _getStatusColor(thirdStatusKey);

    final double deckDragProgress = (_statusDeckDragOffset.abs() / 220.0).clamp(0.0, 1.0);
    final double deckDragRatio = (_statusDeckDragOffset / 240.0).clamp(-1.0, 1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Top Status Deck Navigation Bar & View Mode Toggle
        Row(
          children: [
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    InkWell(
                      onTap: () {
                        setState(() => _extraPhase += 0.35);
                        controller.prevStatusDeck();
                      },
                      borderRadius: BorderRadius.circular(9),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: scaffoldBg,
                          borderRadius: BorderRadius.circular(9),
                          border: Border.all(color: borderColor),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              EvaIcons.arrowIosBack,
                              size: 12,
                              color: activeStatusColor,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              AppHelper.translate("prev_category"),
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: textMain,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: activeStatusColor.withOpacity(0.10),
                        borderRadius: BorderRadius.circular(9),
                        border: Border.all(
                          color: activeStatusColor.withOpacity(0.25),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _getStatusIcon(activeStatusKey),
                            size: 11,
                            color: activeStatusColor,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '${activeDeckIdx + 1}/3 • ${_getStatusLabel(activeStatusKey)}',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: activeStatusColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    InkWell(
                      onTap: () {
                        setState(() => _extraPhase += 0.35);
                        controller.nextStatusDeck();
                      },
                      borderRadius: BorderRadius.circular(9),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: scaffoldBg,
                          borderRadius: BorderRadius.circular(9),
                          border: Border.all(color: borderColor),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              AppHelper.translate("next_category"),
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: textMain,
                              ),
                            ),
                            const SizedBox(width: 3),
                            Icon(
                              EvaIcons.arrowIosForward,
                              size: 12,
                              color: activeStatusColor,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            InkWell(
              onTap: () => controller.viewMode.value = 'grid',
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

        // 3D TIERED & FANNED STATUS CATEGORY DECK (ONGOING / UPCOMING / FINISHED)
        SizedBox(
          height: isDesktop ? 490 : 510,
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
                            _getStatusIcon(thirdStatusKey),
                            size: 10,
                            color: thirdStatusColor.withOpacity(0.75),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            '${_getStatusLabel(thirdStatusKey)} (${controller.getEventsForStatusDeck(thirdDeckIdx).length})',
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
                    setState(() => _extraPhase += 0.35);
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
                              _getStatusLabel(nextStatusKey),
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
                              '${controller.getEventsForStatusDeck(nextDeckIdx).length} ${AppHelper.translate("exams_label")}',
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

              // ── TIER 0 (Front Active Status Category Card with 3D Drag & Flip) ──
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
                      setState(() => _extraPhase += 0.35);
                      controller.nextStatusDeck();
                    } else if (_statusDeckDragOffset > 70 || vx > 500) {
                      setState(() => _extraPhase += 0.35);
                      controller.prevStatusDeck();
                    }
                    setState(() {
                      _statusDeckDragOffset = 0.0;
                    });
                  },
                  child: TweenAnimationBuilder<double>(
                    key: ValueKey('front_status_deck_$activeDeckIdx'),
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
                    child: _buildStatusCategoryDeckContainer(
                      deckIndex: activeDeckIdx,
                      statusKey: activeStatusKey,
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
    );
  }

  Widget _buildStatusCategoryDeckContainer({
    required int deckIndex,
    required String statusKey,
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
      final eventsInDeck = controller.getEventsForStatusDeck(deckIndex);
      final totalEvents = controller.totalCount;
      final deckRatio = totalEvents > 0 ? (eventsInDeck.length / totalEvents) : 0.0;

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
            // Deck Header Row (Minimalist & Clean)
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
                        _getStatusIcon(statusKey),
                        size: 11,
                        color: statusColor,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        _getStatusLabel(statusKey),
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
                    statusKey == 'ONGOING'
                        ? AppHelper.translate("ongoing_exam_events_title")
                        : statusKey == 'UPCOMING'
                        ? AppHelper.translate("upcoming_exam_events_title")
                        : AppHelper.translate("finished_exam_events_title"),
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
                    '${eventsInDeck.length} ${AppHelper.translate("events_label")}',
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
                value: deckRatio.clamp(0.06, 1.0),
                minHeight: 3.5,
                backgroundColor: borderColor.withOpacity(0.6),
                valueColor: AlwaysStoppedAnimation<Color>(statusColor),
              ),
            ),

            const SizedBox(height: 12),

            // Inner 3D Event Card-Stack Swiper
            Expanded(
              child: eventsInDeck.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            _getStatusIcon(statusKey),
                            size: 30,
                            color: statusColor.withOpacity(0.32),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            statusKey == 'ONGOING'
                                ? AppHelper.translate("no_active_exams_today")
                                : statusKey == 'UPCOMING'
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
                  : _buildInner3DEventCardStackSwiper(
                      deckIndex: deckIndex,
                      events: eventsInDeck,
                      statusKey: statusKey,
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

  Widget _buildInner3DEventCardStackSwiper({
    required int deckIndex,
    required List<ExamEventModel> events,
    required String statusKey,
    required Color statusColor,
    required bool isDark,
    required Color cardBg,
    required Color scaffoldBg,
    required Color borderColor,
    required Color textMain,
    required Color textSub,
  }) {
    final total = events.length;
    final activeIdx = controller.getActiveEventIndex(deckIndex, total);
    final evDragProgress = (_eventCardDragOffset.abs() / 180.0).clamp(0.0, 1.0);
    final evDragRatio = (_eventCardDragOffset / 200.0).clamp(-1.0, 1.0);

    _ensureEventTabVisible(deckIndex, activeIdx);

    final int nextIdx = total > 1 ? (activeIdx + 1) % total : activeIdx;
    final int thirdIdx = total > 2 ? (activeIdx + 2) % total : nextIdx;

    final ExamEventModel currentEvent = events[activeIdx];
    final ExamEventModel nextEvent = events[nextIdx];
    final ExamEventModel thirdEvent = events[thirdIdx];

    final currentTheme = _getThemeForEvent(currentEvent, activeIdx);
    final nextTheme = _getThemeForEvent(nextEvent, nextIdx);
    final thirdTheme = _getThemeForEvent(thirdEvent, thirdIdx);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. Horizontal Auto-Scrolling Quick-Orbit Event Tab Strip
        SizedBox(
          height: 32,
          child: Row(
            children: [
              Expanded(
                key: _eventStripViewportKey,
                child: SingleChildScrollView(
                  controller: _eventStripScrollCtrl,
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  child: Row(
                    children: List.generate(total, (idx) {
                      final item = events[idx];
                      final isCurrent = idx == activeIdx;
                      final itemTheme = _getThemeForEvent(item, idx);
                      final Color c = itemTheme.primary;

                      return Padding(
                        key: GlobalObjectKey('ev_tab_${deckIndex}_$idx'),
                        padding: EdgeInsets.only(right: idx < total - 1 ? 6 : 0),
                        child: GestureDetector(
                          onTap: () => controller.setActiveEventIndex(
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
                  onTap: () => controller.setActiveEventIndex(
                    deckIndex,
                    activeIdx - 1,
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
                  onTap: () => controller.setActiveEventIndex(
                    deckIndex,
                    activeIdx + 1,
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

        // 2. 3-TIERED & FANNED/ROTATED 3D EXAM EVENT CARD DECK
        Expanded(
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              // ── EVENT TIER 2 (Backmost Card) ──
              Positioned(
                top: 20 - (6 * evDragProgress),
                left: 16 - (6 * evDragProgress),
                right: 20 - (8 * evDragProgress),
                bottom: 0,
                child: IgnorePointer(
                  child: Transform.rotate(
                    angle: -0.035 * (1.0 - (0.5 * evDragProgress)),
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

              // ── EVENT TIER 1 (Middle Card + Up Next Peek) ──
              Positioned(
                top: 10 - (10 * evDragProgress),
                left: 12 - (12 * evDragProgress),
                right: 8 - (8 * evDragProgress),
                bottom: 16 + (20 * evDragProgress),
                child: GestureDetector(
                  onTap: total > 1
                      ? () => controller.setActiveEventIndex(
                          deckIndex,
                          activeIdx + 1,
                          total,
                        )
                      : null,
                  child: Transform.rotate(
                    angle: 0.022 * (1.0 - evDragProgress),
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
                              nextEvent.title,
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

              // ── EVENT TIER 0 (Front Active Minimalist 3D Event Card) ──
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                bottom: 36,
                child: GestureDetector(
                  onHorizontalDragUpdate: (details) {
                    setState(() {
                      _eventCardDragOffset += details.delta.dx;
                    });
                  },
                  onHorizontalDragEnd: (details) {
                    final vx = details.primaryVelocity ?? 0.0;
                    if (_eventCardDragOffset < -55 || vx < -400) {
                      controller.setActiveEventIndex(
                        deckIndex,
                        activeIdx + 1,
                        total,
                      );
                    } else if (_eventCardDragOffset > 55 || vx > 400) {
                      controller.setActiveEventIndex(
                        deckIndex,
                        activeIdx - 1,
                        total,
                      );
                    }
                    setState(() {
                      _eventCardDragOffset = 0.0;
                    });
                  },
                  child: TweenAnimationBuilder<double>(
                    key: ValueKey('minimal_3d_ev_${currentEvent.id}'),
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
                          ..translate(_eventCardDragOffset, 0.0)
                          ..scale(scaleVal)
                          ..rotateY(flipAngle + (-evDragRatio * 0.12))
                          ..rotateZ(rotZ + (evDragRatio * 0.04)),
                        child: child,
                      );
                    },
                    child: _buildSwipeable3DEventHeroCard(
                      event: currentEvent,
                      theme: currentTheme,
                      itemNumber: activeIdx + 1,
                      totalCount: total,
                      deckIndex: deckIndex,
                      statusKey: statusKey,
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

  Widget _buildSwipeable3DEventHeroCard({
    required ExamEventModel event,
    required _EventViewTheme theme,
    required int itemNumber,
    required int totalCount,
    required int deckIndex,
    required String statusKey,
    required Color statusColor,
    required bool isDark,
    required Color cardBg,
    required Color scaffoldBg,
    required Color borderColor,
    required Color textMain,
    required Color textSub,
  }) {
    final dateFormat = DateFormat('dd MMM yyyy');
    final examCount = controller.examCounts[event.id] ?? 0;
    final relTime = controller.getEventRelativeTimeText(event);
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
                    // Top Row: Soft Icon Container + Event Type & Relative Time + Classes Button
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
                            theme.artIcon,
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
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isDark ? accentColor.withOpacity(0.16) : theme.softBg,
                                      borderRadius: BorderRadius.circular(5),
                                    ),
                                    child: Text(
                                      event.type.toUpperCase(),
                                      style: TextStyle(
                                        fontSize: 9,
                                        fontWeight: FontWeight.w700,
                                        color: accentColor,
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
                                          relTime,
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
                                AppHelper.translate(
                                  "academic_year_sem",
                                  args: [event.academicYear, event.semester],
                                ),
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
                        InkWell(
                          onTap: () => _showClassesBottomSheet(
                            context,
                            event.targetClassIds,
                          ),
                          borderRadius: BorderRadius.circular(9),
                          child: Container(
                            padding: const EdgeInsets.all(7),
                            decoration: BoxDecoration(
                              color: scaffoldBg,
                              borderRadius: BorderRadius.circular(9),
                              border: Border.all(color: borderColor, width: 0.6),
                            ),
                            child: Icon(
                              Remix.group_line,
                              size: 14,
                              color: accentColor,
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 10),
                    Text(
                      event.title,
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
                        (event.description ?? '').trim().isNotEmpty ? event.description! : AppHelper.translate("no_description_provided"),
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
                          _buildTelemetryChip(
                            icon: Remix.calendar_2_line,
                            text: '${dateFormat.format(event.startDate)} - ${dateFormat.format(event.endDate)}',
                            accentColor: accentColor,
                            scaffoldBg: scaffoldBg,
                            borderColor: borderColor,
                            textMain: textMain,
                          ),
                          _buildTelemetryChip(
                            icon: Remix.group_line,
                            text: event.targetClassIds.isEmpty
                                ? AppHelper.translate("all_classes_participating")
                                : AppHelper.translate(
                                    "target_classes_count",
                                    args: [event.targetClassIds.length.toString()],
                                  ),
                            accentColor: accentColor,
                            scaffoldBg: scaffoldBg,
                            borderColor: borderColor,
                            textMain: textMain,
                          ),
                          _buildTelemetryChip(
                            icon: Remix.file_list_3_line,
                            text: '$examCount ${AppHelper.translate("exams_label")}',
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
                              onPressed: () => _openEventDetail(event),
                              icon: const Icon(
                                Remix.arrow_right_up_line,
                                size: 14,
                                color: Colors.white,
                              ),
                              label: Text(
                                AppHelper.translate("open_exam_schedule"),
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white,
                                ),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: accentColor,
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
                            onTap: () => controller.setActiveEventIndex(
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

  Widget _buildTelemetryChip({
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
            constraints: const BoxConstraints(maxWidth: 160),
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

  // =========================================================================
  // MODERN MINIMALIST RESPONSIVE GRID VIEW (COLORFUL YET CALM, NOT NOISY)
  // =========================================================================
  Widget _buildModernGridView({
    required List<ExamEventModel> items,
    required bool isDark,
    required Color borderColor,
    required Color textMain,
    required Color textSub,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        int crossAxisCount = 1;
        if (width >= 1020) {
          crossAxisCount = 3;
        } else if (width >= 600) {
          crossAxisCount = 2;
        }

        return GridView.builder(
          shrinkWrap: true,
          padding: EdgeInsets.zero,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: items.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            mainAxisExtent: 204,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
          ),
          itemBuilder: (context, index) {
            final event = items[index];
            final theme = _getThemeForEvent(event, index);
            final timeStatus = controller.getEventTimeStatus(event);
            final statusColor = _getStatusColor(timeStatus);
            final examCount = controller.examCounts[event.id] ?? 0;

            return _StudentEventViewCard(
              event: event,
              theme: theme,
              timeStatus: timeStatus,
              statusColor: statusColor,
              examCount: examCount,
              isDark: isDark,
              borderColor: borderColor,
              textMain: textMain,
              textSub: textSub,
              onTap: () => _openEventDetail(event),
              onShowClasses: () => _showClassesBottomSheet(
                context,
                event.targetClassIds,
              ),
            );
          },
        );
      },
    );
  }

  // --- EMPTY STATE ---
  Widget _buildEmptyState({
    required Color textMain,
    required Color textSub,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 50, horizontal: 20),
      alignment: Alignment.center,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: _primarySoft.withOpacity(0.08),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Remix.calendar_event_line,
              size: 24,
              color: _primarySoft,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            AppHelper.translate("no_exams_scheduled"),
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: textMain,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            AppHelper.translate("try_adjusting_search"),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w400,
              color: textSub,
            ),
          ),
        ],
      ),
    );
  }
}

// =========================================================================
// MODERN MINIMALIST GRID CARD (SOFT COLORFUL ACCENTS, CLEAN SURFACE)
// =========================================================================
class _StudentEventViewCard extends StatelessWidget {
  final ExamEventModel event;
  final _EventViewTheme theme;
  final String timeStatus;
  final Color statusColor;
  final int examCount;
  final bool isDark;
  final Color borderColor;
  final Color textMain;
  final Color textSub;
  final VoidCallback onTap;
  final VoidCallback onShowClasses;

  const _StudentEventViewCard({
    required this.event,
    required this.theme,
    required this.timeStatus,
    required this.statusColor,
    required this.examCount,
    required this.isDark,
    required this.borderColor,
    required this.textMain,
    required this.textSub,
    required this.onTap,
    required this.onShowClasses,
  });

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('dd MMM yyyy');
    final cardBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final subtleBg = isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);

    final String statusText = timeStatus == 'ONGOING' ? AppHelper.translate("status_ongoing") : (timeStatus == 'UPCOMING' ? AppHelper.translate("status_upcoming") : AppHelper.translate("status_finished"));

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          decoration: BoxDecoration(
            color: cardBg,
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
                // Delicate 3px Top Accent Bar (Colorful yet Minimalist)
                Container(
                  height: 3,
                  color: theme.primary.withOpacity(0.85),
                ),

                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        // 1. Top Header: Soft Tinted Icon + Type & Academic Year + Status Badge
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: isDark ? theme.primary.withOpacity(0.16) : theme.softBg,
                                borderRadius: BorderRadius.circular(9),
                              ),
                              child: Icon(
                                theme.artIcon,
                                size: 17,
                                color: theme.primary,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 1.5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: isDark ? theme.primary.withOpacity(0.16) : theme.softBg,
                                          borderRadius: BorderRadius.circular(4),
                                        ),
                                        child: Text(
                                          event.type.toUpperCase(),
                                          style: TextStyle(
                                            color: theme.primary,
                                            fontSize: 8.5,
                                            fontWeight: FontWeight.w700,
                                            letterSpacing: 0.3,
                                          ),
                                        ),
                                      ),
                                      const Spacer(),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 7,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: statusColor.withOpacity(0.10),
                                          borderRadius: BorderRadius.circular(10),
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
                                              statusText,
                                              style: TextStyle(
                                                fontSize: 8.5,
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
                                    AppHelper.translate(
                                      "academic_year_sem",
                                      args: [
                                        event.academicYear,
                                        event.semester,
                                      ],
                                    ),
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

                        // 2. Event Title
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Text(
                            event.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: textMain,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              height: 1.25,
                              letterSpacing: -0.15,
                            ),
                          ),
                        ),

                        // 3. Date Range & Classes / Exams Metadata Strip
                        Column(
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Remix.calendar_2_line,
                                  size: 12,
                                  color: textSub,
                                ),
                                const SizedBox(width: 5),
                                Expanded(
                                  child: Text(
                                    '${dateFormat.format(event.startDate)} - ${dateFormat.format(event.endDate)}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w500,
                                      color: textSub,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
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
                                  InkWell(
                                    onTap: onShowClasses,
                                    borderRadius: BorderRadius.circular(4),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Remix.group_line,
                                          size: 11.5,
                                          color: textSub,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          event.targetClassIds.isEmpty
                                              ? AppHelper.translate(
                                                  "all_classes_participating",
                                                )
                                              : AppHelper.translate(
                                                  "target_classes_count",
                                                  args: [
                                                    event.targetClassIds.length.toString(),
                                                  ],
                                                ),
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w500,
                                            color: textSub,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const Spacer(),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 1.5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isDark ? theme.primary.withOpacity(0.15) : theme.softBg,
                                      borderRadius: BorderRadius.circular(5),
                                    ),
                                    child: Text(
                                      '$examCount ${AppHelper.translate("exams_label")}',
                                      style: TextStyle(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w600,
                                        color: theme.primary,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Icon(
                                    Remix.arrow_right_s_line,
                                    size: 14,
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
}

// =========================================================================
// INTERACTIVE 3D EXAM HUB CHRONO-PRISM & ORBITAL PAINTER
// =========================================================================
class _Interactive3DExamHubPainter extends CustomPainter {
  final int ongoingCount;
  final int upcomingCount;
  final int finishedCount;
  final int activeStatusIdx;
  final double idlePhase;
  final double rotX;
  final double rotY;
  final Color primaryColor;
  final Color emeraldColor;
  final Color skyColor;
  final Color violetColor;
  final bool isDark;

  _Interactive3DExamHubPainter({
    required this.ongoingCount,
    required this.upcomingCount,
    required this.finishedCount,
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
    final center = Offset(size.width - 78, size.height * 0.54);
    const double focalLength = 250.0;
    final double wavePhase = idlePhase * 2 * math.pi;
    final double floatY = math.sin(wavePhase * 0.5) * 3.0;

    Offset project(double x, double y, double z) {
      final ry = rotY + math.sin(wavePhase * 0.25) * 0.08;
      final rx = rotX + math.cos(wavePhase * 0.25) * 0.04;

      final cosY = math.cos(ry);
      final sinY = math.sin(ry);
      final x1 = x * cosY - z * sinY;
      final z1 = z * cosY + x * sinY;

      final cosX = math.cos(rx);
      final sinX = math.sin(rx);
      final y2 = (y + floatY) * cosX - z1 * sinX;
      final z2 = z1 * cosX + (y + floatY) * sinX;

      final scale = focalLength / (focalLength + z2 + 105);
      return Offset(center.dx + x1 * scale, center.dy + y2 * scale);
    }

    final Color activeColor = activeStatusIdx == 0
        ? emeraldColor
        : activeStatusIdx == 1
        ? skyColor
        : violetColor;

    // 1. Soft Ambient Glow under the 3D Exam Podium
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(center.dx, center.dy + 26),
        width: 124,
        height: 24,
      ),
      Paint()
        ..color = activeColor.withOpacity(isDark ? 0.18 : 0.10)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
    );

    // 2. Three 3D Tilted Orbital Rings (Ongoing, Upcoming, Finished)
    final List<({double radius, double tiltZ, Color color, int idx})> rings = [
      (radius: 34.0, tiltZ: 0.25, color: emeraldColor, idx: 0),
      (radius: 46.0, tiltZ: -0.22, color: skyColor, idx: 1),
      (radius: 58.0, tiltZ: 0.12, color: violetColor, idx: 2),
    ];

    for (final ring in rings) {
      final isSelectedRing = ring.idx == activeStatusIdx;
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

      final satAngle = wavePhase * (ring.idx == 0 ? 1.0 : (ring.idx == 1 ? -0.75 : 0.55)) + (ring.idx * 1.8);
      final sx = math.cos(satAngle) * ring.radius;
      final sz = math.sin(satAngle) * ring.radius;
      final sy = math.sin(satAngle) * ring.radius * ring.tiltZ;
      final satPt = project(sx, sy, sz);

      canvas.drawCircle(
        satPt,
        isSelectedRing ? 4.0 : 2.8,
        Paint()..color = ring.color,
      );
      if (isSelectedRing) {
        canvas.drawCircle(
          satPt,
          6.8,
          Paint()
            ..color = ring.color.withOpacity(0.28)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.1,
        );
      }
    }

    // 3. Central 3D Floating Isometric Exam Tablet
    const double w = 20.0;
    const double h = 26.0;
    const double d = 5.5;

    final double spin = math.sin(wavePhase * 0.5) * 0.22;
    Offset projCube(double lx, double ly, double lz) {
      final cx = lx * math.cos(spin) - lz * math.sin(spin);
      final cz = lz * math.cos(spin) + lx * math.sin(spin);
      return project(cx, ly, cz);
    }

    final fTL = projCube(-w, -h, -d);
    final fTR = projCube(w, -h, -d);
    final fBR = projCube(w, h, -d);
    final fBL = projCube(-w, h, -d);

    final bTL = projCube(-w, -h, d);
    final bTR = projCube(w, -h, d);
    final bBR = projCube(w, h, d);

    final rightSide = Path()
      ..moveTo(fTR.dx, fTR.dy)
      ..lineTo(bTR.dx, bTR.dy)
      ..lineTo(bBR.dx, bBR.dy)
      ..lineTo(fBR.dx, fBR.dy)
      ..close();
    canvas.drawPath(
      rightSide,
      Paint()..color = activeColor.withOpacity(isDark ? 0.30 : 0.20),
    );

    final topSide = Path()
      ..moveTo(fTL.dx, fTL.dy)
      ..lineTo(bTL.dx, bTL.dy)
      ..lineTo(bTR.dx, bTR.dy)
      ..lineTo(fTR.dx, fTR.dy)
      ..close();
    canvas.drawPath(
      topSide,
      Paint()..color = activeColor.withOpacity(isDark ? 0.38 : 0.26),
    );

    final frontPath = Path()
      ..moveTo(fTL.dx, fTL.dy)
      ..lineTo(fTR.dx, fTR.dy)
      ..lineTo(fBR.dx, fBR.dy)
      ..lineTo(fBL.dx, fBL.dy)
      ..close();
    canvas.drawPath(
      frontPath,
      Paint()..color = isDark ? const Color(0xFF1E293B).withOpacity(0.95) : Colors.white.withOpacity(0.96),
    );
    canvas.drawPath(
      frontPath,
      Paint()
        ..color = activeColor.withOpacity(0.75)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3,
    );

    for (int i = 0; i < 4; i++) {
      final ly = -h * 0.55 + (i * 9.8);
      final p1 = projCube(-w * 0.65, ly, -d - 0.5);
      final p2 = projCube(i == 0 ? w * 0.25 : w * 0.65, ly, -d - 0.5);
      canvas.drawLine(
        p1,
        p2,
        Paint()
          ..color = (i == 0 ? activeColor : primaryColor).withOpacity(i == 0 ? 0.75 : 0.35)
          ..strokeWidth = i == 0 ? 1.8 : 1.2
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _Interactive3DExamHubPainter oldDelegate) => true;
}
