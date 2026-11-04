import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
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

// --- SOFT MINIMALIST COLOR PALETTE ---
class _EventViewTheme {
  final Color primary;
  final Color secondary;
  final Color softBg;
  final Color badgeBg;
  final IconData artIcon;

  const _EventViewTheme({
    required this.primary,
    required this.secondary,
    required this.softBg,
    required this.badgeBg,
    required this.artIcon,
  });
}

const List<_EventViewTheme> _eventThemes = [
  // 1. Google Blue / Indigo
  _EventViewTheme(
    primary: Color(0xFF1A73E8),
    secondary: Color(0xFF1557B0),
    softBg: Color(0xFFEFF6FF),
    badgeBg: Color(0xFFDBEAFE),
    artIcon: Remix.book_read_line,
  ),
  // 2. Emerald Green
  _EventViewTheme(
    primary: Color(0xFF0F9D58),
    secondary: Color(0xFF0B8043),
    softBg: Color(0xFFECFDF5),
    badgeBg: Color(0xFFD1FAE5),
    artIcon: Remix.compass_3_line,
  ),
  // 3. Purple / Deep Violet
  _EventViewTheme(
    primary: Color(0xFF8E24AA),
    secondary: Color(0xFF6A1B9A),
    softBg: Color(0xFFFAF5FF),
    badgeBg: Color(0xFFF3E8FF),
    artIcon: Remix.award_line,
  ),
  // 4. Amber / Warm Tangerine
  _EventViewTheme(
    primary: Color(0xFFE37400),
    secondary: Color(0xFFBF360C),
    softBg: Color(0xFFFFFBEB),
    badgeBg: Color(0xFFFEF3C7),
    artIcon: Remix.history_line,
  ),
  // 5. Coral Crimson / Warm Rose
  _EventViewTheme(
    primary: Color(0xFFD93025),
    secondary: Color(0xFFB71C1C),
    softBg: Color(0xFFFFF1F2),
    badgeBg: Color(0xFFFFE4E6),
    artIcon: Remix.fire_line,
  ),
  // 6. Cyan / Sky Blue
  _EventViewTheme(
    primary: Color(0xFF0284C7),
    secondary: Color(0xFF0369A1),
    softBg: Color(0xFFF0F9FF),
    badgeBg: Color(0xFFE0F2FE),
    artIcon: Remix.computer_line,
  ),
  // 7. Royal Ink / Indigo
  _EventViewTheme(
    primary: Color(0xFF3F51B5),
    secondary: Color(0xFF283593),
    softBg: Color(0xFFEEF2FF),
    badgeBg: Color(0xFFE0E7FF),
    artIcon: Remix.government_line,
  ),
  // 8. Dark Slate / Petroleum
  _EventViewTheme(
    primary: Color(0xFF334155),
    secondary: Color(0xFF0F172A),
    softBg: Color(0xFFF8FAFC),
    badgeBg: Color(0xFFE2E8F0),
    artIcon: Remix.folders_line,
  ),
];

_EventViewTheme _getThemeForEvent(ExamEventModel event, int index) {
  final hash = event.id.isNotEmpty ? event.id.hashCode.abs() : index;
  return _eventThemes[hash % _eventThemes.length];
}

class OnlineExamEventViewScreen extends StatefulWidget {
  const OnlineExamEventViewScreen({super.key});

  @override
  State<OnlineExamEventViewScreen> createState() =>
      _OnlineExamEventViewScreenState();
}

class _OnlineExamEventViewScreenState
    extends State<OnlineExamEventViewScreen> {
  late OnlineExamEventViewController controller;
  late TextEditingController _searchTextController;
  Timer? _debounceTimer;

  @override
  void initState() {
    super.initState();
    if (Get.isRegistered<OnlineExamEventViewController>()) {
      controller = Get.find<OnlineExamEventViewController>();
    } else {
      controller =
          Get.put(OnlineExamEventViewController(context: context));
    }
    _searchTextController = TextEditingController();
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _searchTextController.dispose();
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

  Color _getStatusColor(String status) {
    switch (status.toUpperCase()) {
      case 'ONGOING':
        return const Color(0xFF0F9D58); // Emerald Green
      case 'UPCOMING':
        return const Color(0xFF1A73E8); // Google Blue
      case 'FINISHED':
        return const Color(0xFF64748B); // Slate Gray
      default:
        return const Color(0xFF64748B);
    }
  }

  void _showClassesBottomSheet(BuildContext context, List<String> classIds) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color cardBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final Color borderColor =
    isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
    final Color textMain =
    isDark ? const Color(0xFFF1F5F9) : const Color(0xFF0F172A);
    final Color textSub =
    isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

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
            borderRadius:
            const BorderRadius.vertical(top: Radius.circular(20)),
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
                  const Icon(
                    Remix.group_line,
                    color: Color(0xFF1A73E8),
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
                  future:
                  AcademyService.getClassroomByListId(classIds),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState ==
                        ConnectionState.waiting) {
                      return const Center(
                        child: CupertinoActivityIndicator(radius: 11),
                      );
                    }
                    if (snapshot.hasError) {
                      return Center(
                        child: Text(
                          AppHelper.translate(
                              "failed_to_load_classes"),
                          style: const TextStyle(
                            color: Color(0xFFEF4444),
                            fontSize: 11.5,
                          ),
                        ),
                      );
                    }
                    final classes = snapshot.data ?? [];
                    classes.sort((a, b) => (a.name ?? '')
                        .toLowerCase()
                        .compareTo((b.name ?? '').toLowerCase()));

                    return ListView.separated(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.only(
                        top: 12,
                        bottom: 20,
                      ),
                      itemCount: classes.length,
                      separatorBuilder: (_, __) =>
                      const SizedBox(height: 6),
                      itemBuilder: (context, index) {
                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(0xFF0F172A)
                                : const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(6),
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
                                  color: const Color(0xFF1A73E8)
                                      .withOpacity(0.08),
                                  borderRadius:
                                  BorderRadius.circular(5),
                                ),
                                child: const Icon(
                                  Remix.team_line,
                                  size: 12,
                                  color: Color(0xFF1A73E8),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  classes[index].name ??
                                      AppHelper.translate(
                                          "unknown_class"),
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
      desktopBuilder: (context, constraints) =>
          _buildLayout(isMobile: false),
    );
  }

  Widget _buildLayout({required bool isMobile}) {
    final theme = Theme.of(context);
    final bool isDark = theme.brightness == Brightness.dark;
    final Color borderColor = isDark ? Colors.white10 : Colors.grey.shade200;
    final Color textMain =
    isDark ? const Color(0xFFF1F5F9) : const Color(0xFF0F172A);
    final Color textSub =
    isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Container(
        decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor,
          borderRadius: isMobile
              ? BorderRadius.zero
              : const BorderRadius.vertical(top: Radius.circular(24)),
          border: isMobile
              ? null
              : Border.all(color: borderColor, width: 0.5),
          boxShadow: isMobile
              ? []
              : [
            BoxShadow(
              color: theme.shadowColor.withOpacity(0.02),
              blurRadius: 15,
              offset: const Offset(0, -2),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: isMobile
              ? BorderRadius.zero
              : const BorderRadius.vertical(top: Radius.circular(24)),
          child: Container(
            color: theme.cardColor,
            child: RefreshIndicator(
              onRefresh: controller.fetchStudentEvents,
              color: const Color(0xFF1A73E8),
              backgroundColor: theme.cardColor,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                slivers: [
                  // 1. Header Toolbar, KPI Summary & Search Filter
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        isMobile ? 16 : 24,
                        16,
                        isMobile ? 16 : 24,
                        14,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildHeaderToolbar(
                            isMobile: isMobile,
                            textMain: textMain,
                            textSub: textSub,
                          ),
                          const SizedBox(height: 12),
                          // KPI Summary Strip (Compact, Refined)
                          _buildKpiSummaryRow(isDark: isDark),
                          const SizedBox(height: 12),
                          // Search and Filter Bar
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

                  // Thin Divider below header
                  SliverToBoxAdapter(
                    child: Divider(
                      height: 1,
                      thickness: 0.5,
                      color: borderColor,
                    ),
                  ),

                  // 2. Main Content Grid (Box-wrapped Obx for 100% stability)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        isMobile ? 16 : 24,
                        14,
                        isMobile ? 16 : 24,
                        60,
                      ),
                      child: Obx(() {
                        // Direct reactive reads at top to guarantee active subscription
                        final loading = controller.isLoading.value;
                        final first = controller.firstLoading.value;
                        final items = controller.displayItems;
                        final _ = controller.allEvents.length;

                        if (loading && first) {
                          return Container(
                            height: 280,
                            alignment: Alignment.center,
                            child: const LoadingAnimationWidget(),
                          );
                        }

                        if (items.isEmpty) {
                          return _buildEmptyState(
                            textMain: textMain,
                            textSub: textSub,
                          );
                        }

                        return LayoutBuilder(
                          builder: (context, constraints) {
                            final width = constraints.maxWidth;
                            int crossAxisCount = 1;
                            if (width >= 1050) {
                              crossAxisCount = 3;
                            } else if (width >= 620) {
                              crossAxisCount = 2;
                            }

                            return GridView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: items.length,
                              gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: crossAxisCount,
                                mainAxisExtent: 228,
                                crossAxisSpacing: 12,
                                mainAxisSpacing: 12,
                              ),
                              itemBuilder: (context, index) {
                                final event = items[index];
                                final theme = _getThemeForEvent(event, index);
                                final timeStatus =
                                controller.getEventTimeStatus(event);
                                final statusColor =
                                _getStatusColor(timeStatus);
                                final examCount =
                                    controller.examCounts[event.id] ?? 0;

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
                                  onTap: () {
                                    if (AppUrl.onlineExamEvent.isNotEmpty) {
                                      try {
                                        context.push(
                                          '${AppUrl.onlineExamEvent}/${event.id}',
                                        );
                                        return;
                                      } catch (_) {}
                                    }
                                    AppRoutes.pushGlobalScreen(
                                      child: OnlineExamEventDetailScreen(
                                        eventId: event.id,
                                      ),
                                    );
                                  },
                                  onShowClasses: () =>
                                      _showClassesBottomSheet(
                                        context,
                                        event.targetClassIds,
                                      ),
                                );
                              },
                            );
                          },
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

  // --- HEADER TOOLBAR (REFINED TYPOGRAPHY) ---
  Widget _buildHeaderToolbar({
    required bool isMobile,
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
                  fontSize: isMobile ? 15 : 16,
                  fontWeight: FontWeight.w600,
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
        InkWell(
          onTap: controller.fetchStudentEvents,
          borderRadius: BorderRadius.circular(6),
          child: Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: const Color(0xFF1A73E8).withOpacity(0.08),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: const Color(0xFF1A73E8).withOpacity(0.2),
                width: 0.5,
              ),
            ),
            child: const Icon(
              Remix.refresh_line,
              size: 15,
              color: Color(0xFF1A73E8),
            ),
          ),
        ),
      ],
    );
  }

  // --- KPI SUMMARY ROW (COMPACT & REFINED) ---
  Widget _buildKpiSummaryRow({required bool isDark}) {
    return Obx(() {
      final _ = controller.allEvents.length;
      final total = controller.totalCount;
      final ongoing = controller.ongoingCount;
      final upcoming = controller.upcomingCount;
      final finished = controller.finishedCount;

      return LayoutBuilder(
        builder: (context, constraints) {
          final isSmall = constraints.maxWidth < 600;
          return GridView.count(
            crossAxisCount: isSmall ? 2 : 4,
            crossAxisSpacing: 8,
            mainAxisSpacing: 8,
            childAspectRatio: isSmall ? 2.6 : 2.8,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              _buildKpiCard(
                title: AppHelper.translate("total_events_kpi"),
                value: '$total',
                icon: Remix.calendar_event_line,
                color: const Color(0xFF1A73E8),
                bg: const Color(0xFFEFF6FF),
                isDark: isDark,
              ),
              _buildKpiCard(
                title: AppHelper.translate("ongoing_events_kpi"),
                value: '$ongoing',
                icon: Remix.pulse_line,
                color: const Color(0xFF0F9D58),
                bg: const Color(0xFFECFDF5),
                isDark: isDark,
                hasLiveDot: true,
              ),
              _buildKpiCard(
                title: AppHelper.translate("upcoming_events_kpi"),
                value: '$upcoming',
                icon: Remix.time_line,
                color: const Color(0xFF0284C7),
                bg: const Color(0xFFF0F9FF),
                isDark: isDark,
              ),
              _buildKpiCard(
                title: AppHelper.translate("finished_events_kpi"),
                value: '$finished',
                icon: Remix.checkbox_circle_line,
                color: const Color(0xFF64748B),
                bg: const Color(0xFFF8FAFC),
                isDark: isDark,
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
  }) {
    final cardBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final borderColor = isDark ? Colors.white10 : Colors.grey.shade200;
    final textMain =
    isDark ? const Color(0xFFF1F5F9) : const Color(0xFF0F172A);
    final textSub =
    isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: borderColor, width: 0.5),
      ),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: isDark ? color.withOpacity(0.15) : bg,
              borderRadius: BorderRadius.circular(6),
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
                        decoration: const BoxDecoration(
                          color: Color(0xFF0F9D58),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 3.5),
                    ],
                    Text(
                      value,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: textMain,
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
                    fontWeight: FontWeight.w400,
                    color: textSub,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --- SEARCH AND FILTER TOOLBAR ---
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
            // Compact Search Bar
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
                    prefixIcon:
                    Icon(Remix.search_2_line, size: 15, color: textSub),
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
                      borderRadius: BorderRadius.circular(6),
                      borderSide: BorderSide(color: borderColor, width: 0.5),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(6),
                      borderSide: const BorderSide(
                        color: Color(0xFF1A73E8),
                        width: 1.0,
                      ),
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
                padding: const EdgeInsets.symmetric(horizontal: 8),
                decoration: BoxDecoration(
                  color: inputBg,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: isFiltered
                        ? const Color(0xFF1A73E8)
                        : borderColor,
                    width: 0.5,
                  ),
                ),
                child: PopupMenuButton<String>(
                  tooltip: AppHelper.translate("filter_event_type"),
                  offset: const Offset(0, 38),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(6),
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
                          fontWeight: currentType == 'all'
                              ? FontWeight.w600
                              : FontWeight.w400,
                          color: currentType == 'all'
                              ? const Color(0xFF1A73E8)
                              : textMain,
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
                            fontWeight: currentType == type
                                ? FontWeight.w600
                                : FontWeight.w400,
                            color: currentType == type
                                ? const Color(0xFF1A73E8)
                                : textMain,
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
                        color: isFiltered
                            ? const Color(0xFF1A73E8)
                            : textSub,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        isFiltered
                            ? currentType.toUpperCase()
                            : AppHelper.translate("filter_event_type"),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: isFiltered
                              ? FontWeight.w600
                              : FontWeight.w400,
                          color: isFiltered
                              ? const Color(0xFF1A73E8)
                              : textSub,
                        ),
                      ),
                      const SizedBox(width: 2),
                      Icon(
                        Remix.arrow_down_s_line,
                        size: 13,
                        color: isFiltered
                            ? const Color(0xFF1A73E8)
                            : textSub,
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
            final active = controller.selectedStatusFilter.value;
            final _ = controller.allEvents.length;

            return Row(
              children: [
                _buildStatusPill(
                  label: AppHelper.translate("status_all"),
                  count: controller.totalCount,
                  isSelected: active == 'all',
                  onTap: () => controller.setStatusFilter('all'),
                  borderColor: borderColor,
                  cardBg: inputBg,
                  textMain: textMain,
                  textSub: textSub,
                ),
                const SizedBox(width: 6),
                _buildStatusPill(
                  label: AppHelper.translate("status_ongoing"),
                  count: controller.ongoingCount,
                  isSelected: active == 'ongoing',
                  onTap: () => controller.setStatusFilter('ongoing'),
                  accentColor: const Color(0xFF0F9D58),
                  borderColor: borderColor,
                  cardBg: inputBg,
                  textMain: textMain,
                  textSub: textSub,
                ),
                const SizedBox(width: 6),
                _buildStatusPill(
                  label: AppHelper.translate("status_upcoming"),
                  count: controller.upcomingCount,
                  isSelected: active == 'upcoming',
                  onTap: () => controller.setStatusFilter('upcoming'),
                  accentColor: const Color(0xFF1A73E8),
                  borderColor: borderColor,
                  cardBg: inputBg,
                  textMain: textMain,
                  textSub: textSub,
                ),
                const SizedBox(width: 6),
                _buildStatusPill(
                  label: AppHelper.translate("status_finished"),
                  count: controller.finishedCount,
                  isSelected: active == 'finished',
                  onTap: () => controller.setStatusFilter('finished'),
                  accentColor: const Color(0xFF64748B),
                  borderColor: borderColor,
                  cardBg: inputBg,
                  textMain: textMain,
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
    Color accentColor = const Color(0xFF1A73E8),
    required Color borderColor,
    required Color cardBg,
    required Color textMain,
    required Color textSub,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: isSelected ? accentColor : cardBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? accentColor : borderColor,
            width: 0.5,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                color: isSelected ? Colors.white : textSub,
              ),
            ),
            const SizedBox(width: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 4.5, vertical: 1),
              decoration: BoxDecoration(
                color: isSelected
                    ? Colors.white.withOpacity(0.25)
                    : textSub.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                '$count',
                style: TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w600,
                  color: isSelected ? Colors.white : textSub,
                ),
              ),
            ),
          ],
        ),
      ),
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
              color: const Color(0xFF1A73E8).withOpacity(0.08),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Remix.calendar_event_line,
              size: 24,
              color: Color(0xFF1A73E8),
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

// ==========================================
// STUDENT EVENT VIEW CARD (REFINED TYPOGRAPHY)
// ==========================================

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

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: borderColor, width: 0.5),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(isDark ? 0.15 : 0.03),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1. Sleek Banner (Height 98)
                Container(
                  height: 98,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [theme.primary, theme.secondary],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                  child: Stack(
                    children: [
                      // Watermark Icon
                      Positioned(
                        right: -10,
                        bottom: -12,
                        child: Icon(
                          theme.artIcon,
                          size: 80,
                          color: Colors.white.withOpacity(0.12),
                        ),
                      ),

                      // Content inside Banner
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 8, 10, 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            // Top Row: Type Badge + Live/Status Pill
                            Row(
                              mainAxisAlignment:
                              MainAxisAlignment.spaceBetween,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withOpacity(0.22),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    event.type.toUpperCase(),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 8.5,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: 0.4,
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withOpacity(0.18),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (timeStatus == 'ONGOING') ...[
                                        Container(
                                          width: 4.5,
                                          height: 4.5,
                                          decoration: const BoxDecoration(
                                            color: Color(0xFF34D399),
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                        const SizedBox(width: 3.5),
                                      ],
                                      Text(
                                        timeStatus == 'ONGOING'
                                            ? AppHelper.translate(
                                            "status_ongoing")
                                            .toUpperCase()
                                            : (timeStatus == 'UPCOMING'
                                            ? AppHelper.translate(
                                            "status_upcoming")
                                            .toUpperCase()
                                            : AppHelper.translate(
                                            "status_finished")
                                            .toUpperCase()),
                                        style: const TextStyle(
                                          fontSize: 8,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.white,
                                          letterSpacing: 0.3,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),

                            // Bottom Section: Title & Subtitle
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  event.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    height: 1.25,
                                    letterSpacing: -0.15,
                                  ),
                                ),
                                const SizedBox(height: 2),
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
                                    color: Colors.white.withOpacity(0.85),
                                    fontSize: 10,
                                    fontWeight: FontWeight.w400,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                // 2. Card Body Details (Refined, Not Bulky)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Date Range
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
                                      fontWeight: FontWeight.w400,
                                      color: textMain,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 5),

                            // Participating Classes & Exams Info Strip
                            Row(
                              children: [
                                // Classes Link Pill
                                InkWell(
                                  onTap: onShowClasses,
                                  borderRadius: BorderRadius.circular(4),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Remix.group_line,
                                        size: 12,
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
                                            event.targetClassIds
                                                .length
                                                .toString(),
                                          ],
                                        ),
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w400,
                                          color: textSub,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const Spacer(),
                                // Exams Count Badge
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 5,
                                    vertical: 1.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: theme.softBg,
                                    borderRadius: BorderRadius.circular(4),
                                    border: Border.all(
                                      color: theme.badgeBg,
                                      width: 0.5,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Remix.file_list_3_line,
                                        size: 10,
                                        color: theme.primary,
                                      ),
                                      const SizedBox(width: 3),
                                      Text(
                                        '$examCount ${AppHelper.translate("exams_label")}',
                                        style: TextStyle(
                                          fontSize: 9,
                                          fontWeight: FontWeight.w600,
                                          color: theme.primary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),

                        // Bottom Action Footer
                        Column(
                          children: [
                            Divider(
                              height: 1,
                              thickness: 0.5,
                              color: borderColor,
                            ),
                            const SizedBox(height: 6),
                            Row(
                              mainAxisAlignment:
                              MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  AppHelper.translate("open_exam_schedule"),
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w500,
                                    color: theme.primary,
                                  ),
                                ),
                                Icon(
                                  Remix.arrow_right_line,
                                  size: 13,
                                  color: theme.primary,
                                ),
                              ],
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