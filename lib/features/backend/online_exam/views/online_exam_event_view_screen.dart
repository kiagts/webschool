import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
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
import 'package:skulhub/config/themes/app_theme.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/academy_service.dart';

import '../controllers/online_exam_event_view_controller.dart';
import 'online_exam_event_detail_screen.dart';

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

IconData _getEventWatermarkIcon(ExamEventModel event, int index) {
  const icons = [
    Remix.book_read_line,
    Remix.compass_3_line,
    Remix.award_line,
    Remix.computer_line,
    Remix.file_list_3_line,
    Remix.calendar_check_line,
  ];
  final hash = event.id.isNotEmpty ? event.id.hashCode.abs() : index;
  return icons[hash % icons.length];
}

class OnlineExamEventViewScreen extends StatefulWidget {
  const OnlineExamEventViewScreen({super.key});

  @override
  State<OnlineExamEventViewScreen> createState() => _OnlineExamEventViewScreenState();
}

class _OnlineExamEventViewScreenState extends State<OnlineExamEventViewScreen> {
  late OnlineExamEventViewController controller;
  late TextEditingController _searchTextController;
  Timer? _debounceTimer;

  Color get _brandBlue => AppTheme.primary(context);
  Color get _ongoingGreen => AppTheme.successColor;

  @override
  void initState() {
    super.initState();
    if (Get.isRegistered<OnlineExamEventViewController>()) {
      controller = Get.find<OnlineExamEventViewController>();
    } else {
      controller = Get.put(OnlineExamEventViewController(context: context));
    }
    _searchTextController = TextEditingController(
      text: controller.searchQuery.value,
    );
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
    _debounceTimer = Timer(const Duration(milliseconds: 300), () {
      controller.updateDisplayItems();
    });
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

  void _showClassesBottomSheet(BuildContext context, List<String> classIds) {
    final bool isDark = AppTheme.isDark(context);
    final Color cardBg = AppTheme.cardBg(context);
    final Color subtleBg = AppTheme.subtleBg(context);
    final Color borderColor = AppTheme.borderColor(context);
    final Color textMain = AppTheme.textMain(context);
    final Color textSub = AppTheme.textSub(context);

    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Align(
          alignment: Alignment.bottomCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 480,
              maxHeight: MediaQuery.of(ctx).size.height * 0.55,
            ),
            child: Container(
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
                border: Border.all(color: borderColor, width: 0.8),
              ),
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
              child: SafeArea(
                top: false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 32,
                        height: 3.5,
                        decoration: BoxDecoration(
                          color: borderColor,
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: _brandBlue.withOpacity(0.08),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Icon(
                            Remix.group_line,
                            color: _brandBlue,
                            size: 14,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            AppHelper.translate("participating_classes"),
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                              color: textMain,
                            ),
                          ),
                        ),
                        InkWell(
                          onTap: () => Navigator.pop(ctx),
                          borderRadius: BorderRadius.circular(16),
                          child: Padding(
                            padding: const EdgeInsets.all(4),
                            child: Icon(
                              Remix.close_line,
                              size: 16,
                              color: textSub,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Divider(color: borderColor, height: 1, thickness: 0.6),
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
                                    child: CupertinoActivityIndicator(radius: 10),
                                  );
                                }
                                if (snapshot.hasError) {
                                  return Center(
                                    child: Text(
                                      AppHelper.translate("failed_to_load_classes"),
                                      style: TextStyle(
                                        color: textSub,
                                        fontSize: 11.5,
                                      ),
                                    ),
                                  );
                                }
                                final classes = snapshot.data ?? [];
                                classes.sort((a, b) => (a.name ?? '').toLowerCase().compareTo((b.name ?? '').toLowerCase()));

                                return ListView.separated(
                                  physics: const BouncingScrollPhysics(),
                                  padding: const EdgeInsets.only(top: 10, bottom: 12),
                                  itemCount: classes.length,
                                  separatorBuilder: (_, __) => const SizedBox(height: 6),
                                  itemBuilder: (context, index) {
                                    return Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 8,
                                      ),
                                      decoration: BoxDecoration(
                                        color: subtleBg,
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(
                                          color: borderColor,
                                          width: 0.6,
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(
                                            Remix.team_line,
                                            size: 13,
                                            color: textSub,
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
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return ResponsiveBuilder(
      mobileBuilder: (context, constraints) => _buildLayout(isMobile: true),
      tabletBuilder: (context, constraints) => _buildLayout(isMobile: false),
      desktopBuilder: (context, constraints) => _buildLayout(isMobile: false),
    );
  }

  Widget _buildLayout({required bool isMobile}) {
    final theme = Theme.of(context);
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final bool isDark = AppTheme.isDark(context);
    final Color borderColor = AppTheme.borderColor(context);
    final Color textMain = AppTheme.textMain(context);
    final Color textSub = AppTheme.textSub(context);
    final Color surfaceBg = AppTheme.subtleBg(context);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SizedBox.expand(
        child: Container(
          width: double.infinity,
          height: double.infinity,
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            border: isDesktop ? Border.all(color: theme.dividerColor.withOpacity(0.04), width: 1.0) : null,
            boxShadow: !isDesktop
                ? [
                    BoxShadow(
                      color: theme.shadowColor.withOpacity(0.015),
                      blurRadius: 15,
                      offset: const Offset(0, -2),
                    ),
                  ]
                : null,
          ),
          child: ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            child: RefreshIndicator(
              onRefresh: controller.fetchStudentEvents,
              color: _brandBlue,
              backgroundColor: theme.cardColor,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        isMobile ? 14 : 24,
                        16,
                        isMobile ? 14 : 24,
                        12,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildHeaderToolbar(
                            isMobile: isMobile,
                            surfaceBg: surfaceBg,
                            borderColor: borderColor,
                            textMain: textMain,
                            textSub: textSub,
                          ),
                          const SizedBox(height: 12),
                          _buildKpiFilterRow(
                            isDark: isDark,
                            surfaceBg: surfaceBg,
                            borderColor: borderColor,
                            textMain: textMain,
                            textSub: textSub,
                          ),
                          const SizedBox(height: 10),
                          _buildOngoingSpotlightBanner(
                            isDark: isDark,
                            surfaceBg: surfaceBg,
                            borderColor: borderColor,
                            textMain: textMain,
                            textSub: textSub,
                          ),
                          _buildSearchAndFilterToolbar(
                            isMobile: isMobile,
                            isDark: isDark,
                            surfaceBg: surfaceBg,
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
                      thickness: 0.6,
                      color: borderColor,
                    ),
                  ),

                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        isMobile ? 14 : 24,
                        16,
                        isMobile ? 14 : 24,
                        60,
                      ),
                      child: Obx(() {
                        final loading = controller.isLoading.value;
                        final first = controller.firstLoading.value;
                        final items = controller.displayItems;
                        final statusFilter = controller.selectedStatusFilter.value;
                        final _ = controller.allEvents.length;
                        final __ = controller.examCounts.length;
                        final ___ = controller.ongoingExamCounts.length;

                        if (loading && first) {
                          return Container(
                            height: 260,
                            alignment: Alignment.center,
                            child: const LoadingAnimationWidget(),
                          );
                        }

                        if (items.isEmpty) {
                          return _buildEmptyState(
                            surfaceBg: surfaceBg,
                            borderColor: borderColor,
                            textMain: textMain,
                            textSub: textSub,
                          );
                        }

                        return LayoutBuilder(
                          builder: (context, constraints) {
                            final width = constraints.maxWidth;
                            final ongoingList = controller.ongoingEvents.toList();
                            final upcomingList = controller.upcomingEvents.toList();
                            final finishedList = controller.finishedEvents.toList();

                            final int nonEmptyCategories = (ongoingList.isNotEmpty ? 1 : 0) + (upcomingList.isNotEmpty ? 1 : 0) + (finishedList.isNotEmpty ? 1 : 0);

                            if (statusFilter == 'all' && nonEmptyCategories > 1) {
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (ongoingList.isNotEmpty) ...[
                                    _buildSectionGroupHeader(
                                      title: AppHelper.translate("ongoing_exam_events_title"),
                                      count: ongoingList.length,
                                      statusKey: 'ONGOING',
                                      isDark: isDark,
                                      textMain: textMain,
                                    ),
                                    const SizedBox(height: 10),
                                    _buildResponsiveEventsCollection(
                                      events: ongoingList,
                                      maxWidth: width,
                                      isDark: isDark,
                                      surfaceBg: surfaceBg,
                                      borderColor: borderColor,
                                      textMain: textMain,
                                      textSub: textSub,
                                    ),
                                    const SizedBox(height: 20),
                                  ],
                                  if (upcomingList.isNotEmpty) ...[
                                    _buildSectionGroupHeader(
                                      title: AppHelper.translate("upcoming_exam_events_title"),
                                      count: upcomingList.length,
                                      statusKey: 'UPCOMING',
                                      isDark: isDark,
                                      textMain: textMain,
                                    ),
                                    const SizedBox(height: 10),
                                    _buildResponsiveEventsCollection(
                                      events: upcomingList,
                                      maxWidth: width,
                                      isDark: isDark,
                                      surfaceBg: surfaceBg,
                                      borderColor: borderColor,
                                      textMain: textMain,
                                      textSub: textSub,
                                    ),
                                    const SizedBox(height: 20),
                                  ],
                                  if (finishedList.isNotEmpty) ...[
                                    _buildSectionGroupHeader(
                                      title: AppHelper.translate("finished_exam_events_title"),
                                      count: finishedList.length,
                                      statusKey: 'FINISHED',
                                      isDark: isDark,
                                      textMain: textMain,
                                    ),
                                    const SizedBox(height: 10),
                                    _buildResponsiveEventsCollection(
                                      events: finishedList,
                                      maxWidth: width,
                                      isDark: isDark,
                                      surfaceBg: surfaceBg,
                                      borderColor: borderColor,
                                      textMain: textMain,
                                      textSub: textSub,
                                    ),
                                  ],
                                ],
                              );
                            }

                            return _buildResponsiveEventsCollection(
                              events: items.toList(),
                              maxWidth: width,
                              isDark: isDark,
                              surfaceBg: surfaceBg,
                              borderColor: borderColor,
                              textMain: textMain,
                              textSub: textSub,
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

  Widget _buildHeaderToolbar({
    required bool isMobile,
    required Color surfaceBg,
    required Color borderColor,
    required Color textMain,
    required Color textSub,
  }) {
    return Row(
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: _brandBlue.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(
            Remix.calendar_check_line,
            size: 16,
            color: _brandBlue,
          ),
        ),
        const SizedBox(width: 10),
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
              const SizedBox(height: 1),
              Text(
                AppHelper.translate("view_student_exam_schedule"),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w400,
                  color: textSub,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        InkWell(
          onTap: controller.fetchStudentEvents,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            height: 32,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: surfaceBg,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: borderColor, width: 0.8),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Remix.refresh_line,
                  size: 13.5,
                  color: textSub,
                ),
                if (!isMobile) ...[
                  const SizedBox(width: 5),
                  Text(
                    AppHelper.translate("refresh"),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: textMain,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildKpiFilterRow({
    required bool isDark,
    required Color surfaceBg,
    required Color borderColor,
    required Color textMain,
    required Color textSub,
  }) {
    return Obx(() {
      final _ = controller.allEvents.length;
      final activeFilter = controller.selectedStatusFilter.value;
      final total = controller.totalCount;
      final ongoing = controller.ongoingCount;
      final upcoming = controller.upcomingCount;
      final finished = controller.finishedCount;

      return LayoutBuilder(
        builder: (context, constraints) {
          final isCompact = constraints.maxWidth < 560;
          final items = [
            _buildFlatKpiCard(
              icon: Remix.calendar_check_line,
              title: AppHelper.translate("total_events_kpi"),
              value: '$total',
              accentBarColor: const Color(0xFF6366F1),
              isSelected: activeFilter == 'all',
              onTap: () => controller.setStatusFilter('all'),
              isDark: isDark,
              surfaceBg: surfaceBg,
              borderColor: borderColor,
              textMain: textMain,
              textSub: textSub,
            ),
            _buildFlatKpiCard(
              icon: Remix.pulse_line,
              title: AppHelper.translate("ongoing_events_kpi"),
              value: '$ongoing',
              accentBarColor: const Color(0xFF10B981),
              hasLiveDot: ongoing > 0,
              isSelected: activeFilter == 'ongoing',
              onTap: () => controller.setStatusFilter(
                activeFilter == 'ongoing' ? 'all' : 'ongoing',
              ),
              isDark: isDark,
              surfaceBg: surfaceBg,
              borderColor: borderColor,
              textMain: textMain,
              textSub: textSub,
            ),
            _buildFlatKpiCard(
              icon: Remix.time_line,
              title: AppHelper.translate("upcoming_events_kpi"),
              value: '$upcoming',
              accentBarColor: const Color(0xFF0EA5E9),
              isSelected: activeFilter == 'upcoming',
              onTap: () => controller.setStatusFilter(
                activeFilter == 'upcoming' ? 'all' : 'upcoming',
              ),
              isDark: isDark,
              surfaceBg: surfaceBg,
              borderColor: borderColor,
              textMain: textMain,
              textSub: textSub,
            ),
            _buildFlatKpiCard(
              icon: Remix.checkbox_circle_line,
              title: AppHelper.translate("finished_events_kpi"),
              value: '$finished',
              accentBarColor: const Color(0xFF8B5CF6),
              isSelected: activeFilter == 'finished',
              onTap: () => controller.setStatusFilter(
                activeFilter == 'finished' ? 'all' : 'finished',
              ),
              isDark: isDark,
              surfaceBg: surfaceBg,
              borderColor: borderColor,
              textMain: textMain,
              textSub: textSub,
            ),
          ];

          if (isCompact) {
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
        },
      );
    });
  }

  Widget _buildFlatKpiCard({
    required IconData icon,
    required String title,
    required String value,
    required Color accentBarColor,
    required bool isSelected,
    required VoidCallback onTap,
    required bool isDark,
    required Color surfaceBg,
    required Color borderColor,
    required Color textMain,
    required Color textSub,
    bool hasLiveDot = false,
  }) {
    final cardBg = AppTheme.cardBg(context);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          constraints: const BoxConstraints(minHeight: 84),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(14),
            gradient: LinearGradient(
              colors: [
                accentBarColor.withOpacity(isSelected ? (isDark ? 0.20 : 0.11) : (isDark ? 0.12 : 0.055)),
                Colors.transparent,
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            border: Border.all(
              color: isSelected ? accentBarColor.withOpacity(0.65) : accentBarColor.withOpacity(isDark ? 0.28 : 0.18),
              width: isSelected ? 1.0 : 0.8,
            ),
            boxShadow: [
              BoxShadow(
                color: accentBarColor.withOpacity(isDark ? 0.08 : 0.045),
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
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                        color: isSelected ? accentBarColor : textSub,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: accentBarColor.withOpacity(isDark ? 0.22 : 0.12),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Icon(icon, size: 16, color: accentBarColor),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                value,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: textMain,
                  letterSpacing: -0.3,
                  height: 1.1,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOngoingSpotlightBanner({
    required bool isDark,
    required Color surfaceBg,
    required Color borderColor,
    required Color textMain,
    required Color textSub,
  }) {
    return Obx(() {
      final ongoingList = controller.ongoingEvents;
      if (ongoingList.isEmpty) return const SizedBox.shrink();

      final targetEvent = controller.priorityRecommendedEvent ?? ongoingList.first;
      if (controller.getEventTimeStatus(targetEvent) != 'ONGOING') {
        return const SizedBox.shrink();
      }

      final liveExams = controller.ongoingExamCounts[targetEvent.id] ?? 0;
      final totalExams = controller.examCounts[targetEvent.id] ?? 0;
      final relTime = controller.getEventRelativeTimeText(targetEvent);
      final ongoingBadge = AppTheme.statusBadge(context, 'ONGOING');

      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => _openEventDetail(targetEvent),
            borderRadius: BorderRadius.circular(8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: surfaceBg,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: borderColor, width: 0.8),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6.5,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: ongoingBadge.bg,
                      borderRadius: BorderRadius.circular(5),
                      border: Border.all(
                        color: ongoingBadge.border,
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
                            color: ongoingBadge.dot,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          AppHelper.translate("happening_now"),
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w600,
                            color: ongoingBadge.text,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      targetEvent.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: textMain,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (liveExams > 0) ...[
                    Text(
                      '$liveExams ${AppHelper.translate("exams_label")} • $relTime',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w400,
                        color: textSub,
                      ),
                    ),
                    const SizedBox(width: 6),
                  ] else if (totalExams > 0) ...[
                    Text(
                      '$totalExams ${AppHelper.translate("exams_label")} • $relTime',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w400,
                        color: textSub,
                      ),
                    ),
                    const SizedBox(width: 6),
                  ],
                  Icon(
                    Remix.arrow_right_s_line,
                    size: 15,
                    color: _brandBlue,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    });
  }

  Widget _buildSearchAndFilterToolbar({
    required bool isMobile,
    required bool isDark,
    required Color surfaceBg,
    required Color borderColor,
    required Color textMain,
    required Color textSub,
  }) {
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
                    fillColor: surfaceBg,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
                    prefixIcon: Icon(Remix.search_2_line, size: 14, color: textSub),
                    suffixIcon: ValueListenableBuilder<TextEditingValue>(
                      valueListenable: _searchTextController,
                      builder: (context, value, child) {
                        return value.text.isNotEmpty
                            ? IconButton(
                                padding: EdgeInsets.zero,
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
                      borderSide: BorderSide(color: borderColor, width: 0.8),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: _brandBlue, width: 1.0),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),

            Obx(() {
              final types = controller.availableTypes;
              final currentType = controller.selectedTypeFilter.value;
              if (types.isEmpty) return const SizedBox.shrink();
              final isFiltered = currentType != 'all';

              return Container(
                height: 36,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: isFiltered ? _brandBlue.withOpacity(0.08) : surfaceBg,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: isFiltered ? _brandBlue : borderColor,
                    width: 0.8,
                  ),
                ),
                child: PopupMenuButton<String>(
                  tooltip: AppHelper.translate("filter_event_type"),
                  offset: const Offset(0, 38),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                    side: BorderSide(color: borderColor, width: 0.8),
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
                          color: currentType == 'all' ? _brandBlue : textMain,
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
                            color: currentType == type ? _brandBlue : textMain,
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
                        color: isFiltered ? _brandBlue : textSub,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        isFiltered ? currentType.toUpperCase() : AppHelper.translate("filter_event_type"),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: isFiltered ? FontWeight.w600 : FontWeight.w400,
                          color: isFiltered ? _brandBlue : textSub,
                        ),
                      ),
                      const SizedBox(width: 2),
                      Icon(
                        Remix.arrow_down_s_line,
                        size: 13,
                        color: isFiltered ? _brandBlue : textSub,
                      ),
                    ],
                  ),
                ),
              );
            }),
          ],
        ),
      ],
    );
  }

  Widget _buildSectionGroupHeader({
    required String title,
    required int count,
    required String statusKey,
    required bool isDark,
    required Color textMain,
  }) {
    final badgeStyle = AppTheme.statusBadge(context, statusKey);

    return Row(
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(
            color: badgeStyle.dot,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 7),
        Text(
          title,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: textMain,
          ),
        ),
        const SizedBox(width: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
          decoration: BoxDecoration(
            color: badgeStyle.bg,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: badgeStyle.border, width: 0.6),
          ),
          child: Text(
            '$count',
            style: TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w600,
              color: badgeStyle.text,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildResponsiveEventsCollection({
    required List<ExamEventModel> events,
    required double maxWidth,
    required bool isDark,
    required Color surfaceBg,
    required Color borderColor,
    required Color textMain,
    required Color textSub,
  }) {
    int crossAxisCount = 1;
    if (maxWidth >= 1020) {
      crossAxisCount = 3;
    } else if (maxWidth >= 620) {
      crossAxisCount = 2;
    }

    if (crossAxisCount == 1) {
      return ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: events.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, index) => _buildEventCardItem(
          event: events[index],
          index: index,
          isDark: isDark,
          surfaceBg: surfaceBg,
          borderColor: borderColor,
          textMain: textMain,
          textSub: textSub,
        ),
      );
    }

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: events.length,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: crossAxisCount,
        mainAxisExtent: 186,
        crossAxisSpacing: 14,
        mainAxisSpacing: 14,
      ),
      itemBuilder: (context, index) => _buildEventCardItem(
        event: events[index],
        index: index,
        isDark: isDark,
        surfaceBg: surfaceBg,
        borderColor: borderColor,
        textMain: textMain,
        textSub: textSub,
      ),
    );
  }

  Widget _buildEventCardItem({
    required ExamEventModel event,
    required int index,
    required bool isDark,
    required Color surfaceBg,
    required Color borderColor,
    required Color textMain,
    required Color textSub,
  }) {
    final bannerColors = _softColorfulPair(event.id, fallbackIndex: index);
    final watermarkIcon = _getEventWatermarkIcon(event, index);
    final timeStatus = controller.getEventTimeStatus(event);
    final statusStyle = AppTheme.statusBadge(context, timeStatus);
    final statusLabel = _getStatusLabel(timeStatus);
    final relativeTime = controller.getEventRelativeTimeText(event);
    final examCount = controller.examCounts[event.id] ?? 0;
    final liveExamCount = controller.ongoingExamCounts[event.id] ?? 0;

    return _GoogleClassroomFlatEventCard(
      key: ValueKey('exam_event_${event.id}'),
      event: event,
      bannerColors: bannerColors,
      watermarkIcon: watermarkIcon,
      timeStatus: timeStatus,
      statusLabel: statusLabel,
      statusStyle: statusStyle,
      relativeTime: relativeTime,
      examCount: examCount,
      liveExamCount: liveExamCount,
      isDark: isDark,
      surfaceBg: surfaceBg,
      borderColor: borderColor,
      textMain: textMain,
      textSub: textSub,
      onTap: () => _openEventDetail(event),
      onShowClasses: () => _showClassesBottomSheet(context, event.targetClassIds),
    );
  }

  Widget _buildEmptyState({
    required Color surfaceBg,
    required Color borderColor,
    required Color textMain,
    required Color textSub,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 20),
      alignment: Alignment.center,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: surfaceBg,
              shape: BoxShape.circle,
              border: Border.all(color: borderColor, width: 0.8),
            ),
            child: Icon(
              Remix.calendar_event_line,
              size: 20,
              color: textSub,
            ),
          ),
          const SizedBox(height: 10),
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

// =============================================================================
// GOOGLE CLASSROOM INSPIRED FUTURISTIC FLAT CARD
// - Top Banner: Cohesive flat theme color + subtle geometric vector shapes
// - Body: 100% clean neutral white/slate surface with zero competing colors
// =============================================================================

class _GoogleClassroomFlatEventCard extends StatelessWidget {
  final ExamEventModel event;
  final List<Color> bannerColors;
  final IconData watermarkIcon;
  final String timeStatus;
  final String statusLabel;
  final ({Color bg, Color border, Color text, Color dot}) statusStyle;
  final String relativeTime;
  final int examCount;
  final int liveExamCount;
  final bool isDark;
  final Color surfaceBg;
  final Color borderColor;
  final Color textMain;
  final Color textSub;
  final VoidCallback onTap;
  final VoidCallback onShowClasses;

  const _GoogleClassroomFlatEventCard({
    super.key,
    required this.event,
    required this.bannerColors,
    required this.watermarkIcon,
    required this.timeStatus,
    required this.statusLabel,
    required this.statusStyle,
    required this.relativeTime,
    required this.examCount,
    required this.liveExamCount,
    required this.isDark,
    required this.surfaceBg,
    required this.borderColor,
    required this.textMain,
    required this.textSub,
    required this.onTap,
    required this.onShowClasses,
  });

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('dd MMM yyyy');
    final cardBg = AppTheme.cardBg(context);
    final isOngoing = timeStatus == 'ONGOING';

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: bannerColors.first.withOpacity(isDark ? 0.30 : 0.20), width: 0.8),
            boxShadow: [
              BoxShadow(
                color: bannerColors.first.withOpacity(isDark ? 0.10 : 0.06),
                blurRadius: 16,
                spreadRadius: -4,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(11),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1. CATCHY SUBTLE AMBIENT OVERLAY HEADER (THIN BORDER, ZERO NOISE)
                Stack(
                  children: [
                    Positioned.fill(
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              bannerColors.first.withOpacity(isDark ? 0.20 : 0.11),
                              bannerColors.last.withOpacity(isDark ? 0.10 : 0.05),
                              Colors.transparent,
                            ],
                            begin: Alignment.topRight,
                            end: Alignment.bottomLeft,
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      right: 10,
                      bottom: 2,
                      child: Icon(
                        watermarkIcon,
                        size: 42,
                        color: bannerColors.first.withOpacity(isDark ? 0.10 : 0.06),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(13, 12, 13, 4),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              if (event.type.trim().isNotEmpty)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 2.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: surfaceBg,
                                    borderRadius: BorderRadius.circular(5),
                                    border: Border.all(color: borderColor, width: 0.7),
                                  ),
                                  child: Text(
                                    event.type.toUpperCase(),
                                    style: TextStyle(
                                      color: textSub,
                                      fontSize: 9,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: 0.4,
                                    ),
                                  ),
                                )
                              else
                                const SizedBox.shrink(),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7.5,
                                  vertical: 2.5,
                                ),
                                decoration: BoxDecoration(
                                  color: statusStyle.bg,
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: statusStyle.border, width: 0.7),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 5,
                                      height: 5,
                                      decoration: BoxDecoration(
                                        color: isOngoing ? statusStyle.dot : statusStyle.text,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      statusLabel,
                                      style: TextStyle(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w600,
                                        color: statusStyle.text,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            event.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: textMain,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              letterSpacing: -0.15,
                              height: 1.25,
                            ),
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
                              color: textSub,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w400,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                // 2. CLEAN NEUTRAL BODY (Zero competing colors, crisp flat structure)
                Padding(
                  padding: const EdgeInsets.fromLTRB(13, 10, 13, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      // Row 1: Date Range & Relative Countdown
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
                          const SizedBox(width: 6),
                          Text(
                            relativeTime,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w400,
                              color: textSub,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),

                      // Row 2: Participating Classes + Neutral Exam Count + Soft Live Badge
                      Row(
                        children: [
                          InkWell(
                            onTap: onShowClasses,
                            borderRadius: BorderRadius.circular(4),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 1),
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
                                              event.targetClassIds.length.toString(),
                                            ],
                                          ),
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w400,
                                      color: textSub,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const Spacer(),
                          if (liveExamCount > 0) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 1.5,
                              ),
                              decoration: BoxDecoration(
                                color: statusStyle.bg,
                                borderRadius: BorderRadius.circular(4),
                                border: Border.all(
                                  color: statusStyle.border,
                                  width: 0.6,
                                ),
                              ),
                              child: Text(
                                '$liveExamCount ${AppHelper.translate("status_ongoing")}',
                                style: TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w500,
                                  color: statusStyle.text,
                                ),
                              ),
                            ),
                            const SizedBox(width: 5),
                          ],
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1.5,
                            ),
                            decoration: BoxDecoration(
                              color: surfaceBg,
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(color: borderColor, width: 0.6),
                            ),
                            child: Text(
                              '$examCount ${AppHelper.translate("exams_label")}',
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w500,
                                color: textSub,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 9),
                      Divider(height: 1, thickness: 0.6, color: borderColor),
                      const SizedBox(height: 7),

                      // Row 3: Crisp Action Footer
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            AppHelper.translate("open_exam_schedule"),
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w500,
                              color: textMain,
                            ),
                          ),
                          Icon(
                            Remix.arrow_right_line,
                            size: 13,
                            color: textSub,
                          ),
                        ],
                      ),
                    ],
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
