import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/config/themes/app_theme.dart';
import 'package:skulhub/models/marketplace/competition/competition_participant_model.dart';
import 'package:skulhub/models/marketplace/competition/competition_stage_model.dart';
import 'package:skulhub/models/marketplace/competition/competition_stage_result_model.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../controllers/competition_monitoring_controller.dart';

class CompetitionMonitoringScreen extends StatefulWidget {
  final String competitionId;
  final String stageId;

  const CompetitionMonitoringScreen({super.key, required this.competitionId, required this.stageId});

  @override
  State<CompetitionMonitoringScreen> createState() => _CompetitionMonitoringScreenState();
}

class _CompetitionMonitoringScreenState extends State<CompetitionMonitoringScreen> with SingleTickerProviderStateMixin {
  late final CompetitionMonitoringController controller;

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _scaffoldBg => Theme.of(context).scaffoldBackgroundColor;
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.08) : Theme.of(context).dividerColor.withOpacity(0.1);
  Color get _textMain => Theme.of(context).colorScheme.onSurface;
  Color get _textSub => Theme.of(context).colorScheme.onSurface.withOpacity(0.6);
  Color get _primaryColor => Theme.of(context).primaryColor;

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      CompetitionMonitoringController(competitionId: widget.competitionId, stageId: widget.stageId),
      tag: widget.stageId,
    );
  }

  @override
  void dispose() {
    Get.delete<CompetitionMonitoringController>(tag: widget.stageId);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = ResponsiveBuilder.isDesktop(context);
    final scaffoldBgColor = isDesktop ? _scaffoldBg : _cardBg;

    return Scaffold(
      backgroundColor: scaffoldBgColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        iconTheme: IconThemeData(color: _textMain),
        leading: IconButton(
          icon: const Icon(Remix.arrow_left_s_line, size: 22),
          onPressed: () => context.pop(),
        ),
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              AppHelper.translate("live_monitoring"),
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 1.0, color: _textMain),
            ),
            const SizedBox(width: 8),
            _buildMinimalistLiveBadge(),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16.0, top: 10.0, bottom: 10.0),
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.successColor,
                elevation: 0,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              onPressed: () => controller.finalizeStage(context),
              icon: const Icon(Remix.check_line, size: 14),
              label: Text(AppHelper.translate("finalize"), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 11)),
            ),
          ),
        ],
      ),
      body: Obx(() {
        if (controller.isLoading.value) {
          return const Center(child: LoadingAnimationWidget());
        }

        final viewMode = controller.viewMode.value;
        Widget contentSliver;

        if (viewMode == 'individual') {
          final list = controller.processedData;
          if (list.isEmpty) {
            contentSliver = _buildEmptyState();
          } else {
            contentSliver = SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              sliver: SliverList.builder(
                itemCount: list.length,
                itemBuilder: (context, index) {
                  final data = list[index];
                  return SmoothRankShift(
                    key: ValueKey(data.participant.userId),
                    currentRank: data.rank,
                    previousRank: data.previousRank,
                    child: _ModernMonitoringCard(data: data, controller: controller),
                  );
                },
              ),
            );
          }
        } else if (viewMode == 'room') {
          final groups = controller.groupedProcessedData;
          if (groups.isEmpty || groups.every((g) => g.members.isEmpty)) {
            contentSliver = _buildEmptyState();
          } else {
            contentSliver = SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              sliver: SliverList.builder(
                itemCount: groups.length,
                itemBuilder: (context, index) {
                  final group = groups[index];
                  if (group.members.isEmpty) return const SizedBox.shrink();

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: CustomPaint(
                      painter: _FuturisticArenaPainter(
                        color: _primaryColor,
                        bgColor: _isDark ? const Color(0xFF1E1E26) : Colors.white,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(6),
                                  decoration: BoxDecoration(color: _primaryColor.withOpacity(0.1), borderRadius: BorderRadius.circular(6)),
                                  child: Icon(Remix.radar_line, size: 14, color: _primaryColor),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        group.title.toUpperCase(),
                                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: _textMain, letterSpacing: 0.5),
                                      ),
                                      Text(
                                        '${group.members.length} KOMBATAN AKTIF',
                                        style: TextStyle(fontSize: 9, fontWeight: FontWeight.w600, color: _textSub, letterSpacing: 1.0),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            ...group.members.map((m) {
                              return SmoothRankShift(
                                key: ValueKey('room_${group.id}_${m.participant.userId}'),
                                currentRank: m.rank,
                                previousRank: m.previousRank,
                                child: _ModernMonitoringCard(data: m, controller: controller),
                              );
                            }).toList(),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            );
          }
        } else {
          final groups = controller.groupedProcessedData;
          if (groups.isEmpty || groups.every((g) => g.members.isEmpty)) {
            contentSliver = _buildEmptyState();
          } else {
            contentSliver = SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              sliver: SliverList.builder(
                itemCount: groups.length,
                itemBuilder: (context, index) {
                  final group = groups[index];
                  if (group.members.isEmpty) return const SizedBox.shrink();

                  return SmoothRankShift(
                    key: ValueKey('team_${group.id}'),
                    currentRank: group.rank,
                    previousRank: group.previousRank,
                    child: _ExpandableTeamMonitoringCard(group: group, controller: controller),
                  );
                },
              ),
            );
          }
        }

        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1000),
            child: Container(
              height: isDesktop ? MediaQuery.of(context).size.height : null,
              margin: EdgeInsets.symmetric(horizontal: isDesktop ? 24 : 0),
              decoration: isDesktop
                  ? BoxDecoration(
                      color: _cardBg,
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                      boxShadow: [if (!_isDark) BoxShadow(color: _primaryColor.withOpacity(0.03), blurRadius: 20, offset: const Offset(0, 5))],
                      border: Border.all(color: _borderColor, width: 1),
                    )
                  : null,
              child: ClipRRect(
                borderRadius: isDesktop ? const BorderRadius.vertical(top: Radius.circular(20)) : BorderRadius.zero,
                child: CustomScrollView(
                  physics: const BouncingScrollPhysics(),
                  slivers: [
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 16, bottom: 8),
                        child: _buildMonitorStatsBoard(isDesktop),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        child: _buildModernViewModeToggle(),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              AppHelper.translate("operative_list"),
                              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _textMain),
                            ),
                            _buildSortDropdown(),
                          ],
                        ),
                      ),
                    ),
                    contentSliver,
                    const SliverToBoxAdapter(child: SizedBox(height: 60)),
                  ],
                ),
              ),
            ),
          ),
        );
      }),
    );
  }

  Widget _buildEmptyState() {
    return SliverFillRemaining(
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Remix.search_line, size: 48, color: _textSub.withOpacity(0.3)),
            const SizedBox(height: 12),
            Text(
              AppHelper.translate("no_operative_match_filter"),
              style: TextStyle(color: _textSub, fontWeight: FontWeight.w500, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMinimalistLiveBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      decoration: BoxDecoration(color: AppTheme.red.withOpacity(0.1), borderRadius: BorderRadius.circular(6)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: const BoxDecoration(color: AppTheme.red, shape: BoxShape.circle),
          ).animate(onPlay: (c) => c.repeat(reverse: true)).fade(duration: 800.ms),
          const SizedBox(width: 4),
          Text(
            AppHelper.translate("live_caps"),
            style: const TextStyle(color: AppTheme.red, fontSize: 9, fontWeight: FontWeight.w700, letterSpacing: 0.5),
          ),
        ],
      ),
    );
  }

  Widget _buildMonitorStatsBoard(bool isDesktop) {
    final activeFilter = controller.activeFilter.value;
    final cards = [
      _buildStatCard('Total', controller.totalParticipants, Remix.group_line, _primaryColor, activeFilter),
      _buildStatCard('Playing', controller.playingParticipants, Remix.gamepad_line, AppTheme.green, activeFilter),
      _buildStatCard('Submitted', controller.submittedParticipants, Remix.check_double_line, AppTheme.blue, activeFilter),
      _buildStatCard('Pending', controller.pendingParticipants, Remix.time_line, _textSub, activeFilter),
      _buildStatCard('Issues', controller.suspiciousParticipants + controller.suspendedParticipants, Remix.alert_line, AppTheme.red, activeFilter),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 660) {
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: cards
                  .map(
                    (c) => Expanded(
                      child: Padding(padding: const EdgeInsets.only(right: 8), child: c),
                    ),
                  )
                  .toList(),
            ),
          );
        } else {
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: cards
                  .map(
                    (c) => Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: SizedBox(width: 130, child: c),
                    ),
                  )
                  .toList(),
            ),
          );
        }
      },
    );
  }

  Widget _buildStatCard(String label, int count, IconData icon, Color color, String activeFilter) {
    bool isSelected = activeFilter == label;
    return GestureDetector(
      onTap: () => controller.setFilter(label),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? color.withOpacity(0.1) : (_isDark ? const Color(0xFF27272A) : const Color(0xFFF9FAFB)),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: isSelected ? color.withOpacity(0.4) : _borderColor, width: 1),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
              child: Icon(icon, size: 14, color: color),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    style: TextStyle(fontSize: 10, color: _textSub, fontWeight: FontWeight.w500),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    count.toString(),
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: _textMain),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSortDropdown() {
    return Container(
      height: 34,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: _isDark ? const Color(0xFF27272A) : _scaffoldBg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _borderColor),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: controller.sortBy.value,
          icon: Icon(Remix.arrow_down_s_line, size: 16, color: _textSub),
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: _textMain),
          dropdownColor: _cardBg,
          onChanged: (val) {
            if (val != null) controller.changeSorting(val);
          },
          items: [
            DropdownMenuItem(value: 'start_time', child: Text(AppHelper.translate("sort_new_started"))),
            DropdownMenuItem(value: 'score', child: Text(AppHelper.translate("sort_highest_score"))),
          ],
        ),
      ),
    );
  }

  Widget _buildModernViewModeToggle() {
    final stage = controller.stage.value;
    if (stage == null) return const SizedBox.shrink();
    if (stage.isTeamBased != true && stage.isMultiplayer != true) return const SizedBox.shrink();

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        children: [
          _buildModernPill('individual', 'Individu', Remix.user_line),
          if (stage.isTeamBased == true) ...[const SizedBox(width: 8), _buildModernPill('team', 'Per Regu', Remix.team_line)],
          if (stage.isMultiplayer == true) ...[const SizedBox(width: 8), _buildModernPill('room', 'Per Arena', Remix.sword_line)],
        ],
      ),
    );
  }

  Widget _buildModernPill(String mode, String label, IconData icon) {
    bool isSelected = controller.viewMode.value == mode;
    return GestureDetector(
      onTap: () => controller.setViewMode(mode),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? _primaryColor.withOpacity(0.1) : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: isSelected ? _primaryColor.withOpacity(0.5) : _borderColor),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 12, color: isSelected ? _primaryColor : _textSub),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(fontSize: 11, fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500, color: isSelected ? _primaryColor : _textSub),
            ),
          ],
        ),
      ),
    );
  }
}

// =========================================================================
// WIDGET KARTU INDIVIDU (MODERN & FLAT PROGRESS BAR)
// =========================================================================
class _ModernMonitoringCard extends StatelessWidget {
  final MonitoringData data;
  final CompetitionMonitoringController controller;

  const _ModernMonitoringCard({required this.data, required this.controller});

  @override
  Widget build(BuildContext context) {
    final bool _isDark = Theme.of(context).brightness == Brightness.dark;
    final Color _primaryColor = Theme.of(context).primaryColor;
    final Color _textMain = Theme.of(context).colorScheme.onSurface;
    final Color _textSub = Theme.of(context).colorScheme.onSurface.withOpacity(0.5);
    final Color _borderColor = _isDark ? Colors.white.withOpacity(0.08) : Theme.of(context).dividerColor.withOpacity(0.1);
    final Color _trackBgColor = _isDark ? const Color(0xFF27272A) : Colors.grey.shade200;
    final Color _successColor = AppTheme.green;

    final p = data.participant;
    final r = data.result;

    bool isCompleted = r?.status == StageResultStatus.submitted || r?.status == StageResultStatus.auto_submitted;
    Color statusColor = isCompleted ? _successColor : _primaryColor;
    if (r?.status == StageResultStatus.paused) statusColor = AppTheme.orange;
    if (r?.status == StageResultStatus.suspended) statusColor = AppTheme.red;

    Color rankColor = _textSub.withOpacity(0.5);
    if (data.rank == 1)
      rankColor = const Color(0xFFD4AF37);
    else if (data.rank == 2)
      rankColor = const Color(0xFFC0C0C0);
    else if (data.rank == 3)
      rankColor = const Color(0xFFCD7F32);
    else if (data.rank <= 10)
      rankColor = _textMain;

    final int time = data.timeSpentSeconds;
    final String timeStr = '${(time ~/ 60).toString().padLeft(2, '0')}:${(time % 60).toString().padLeft(2, '0')}';

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(12, 16, 16, 16),
      decoration: BoxDecoration(
        color: _isDark ? const Color(0xFF27272A).withOpacity(0.5) : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
        boxShadow: [if (!_isDark) BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(
                width: 44,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.center,
                  child: Text(
                    data.rank.toString().padLeft(2, '0'),
                    style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, fontStyle: FontStyle.italic, color: rankColor, letterSpacing: -1.0),
                  ),
                ),
              ),
              CircleAvatar(
                radius: 16,
                backgroundColor: _borderColor,
                backgroundImage: (p.avatarUrl != null && p.avatarUrl!.isNotEmpty) ? NetworkImage(p.avatarUrl!) : null,
                child: (p.avatarUrl == null || p.avatarUrl!.isEmpty) ? Icon(Remix.user_line, size: 14, color: _textSub) : null,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      p.name ?? 'Anonim',
                      style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: _textMain),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(Remix.timer_line, size: 10, color: _textSub),
                        const SizedBox(width: 4),
                        Text(
                          timeStr,
                          style: TextStyle(fontSize: 10, fontWeight: FontWeight.w500, color: _textSub, fontFamily: 'monospace'),
                        ),
                        const SizedBox(width: 12),
                        Icon(Remix.file_list_2_line, size: 10, color: _textSub),
                        const SizedBox(width: 4),
                        Text(
                          '${data.answeredCount}/${data.totalCount}',
                          style: TextStyle(fontSize: 10, fontWeight: FontWeight.w500, color: _textSub),
                        ),
                        if (data.warningCount > 0) ...[
                          const SizedBox(width: 12),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppTheme.red.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(color: AppTheme.red.withOpacity(0.3)),
                            ),
                            child: Row(
                              children: [
                                Icon(Remix.alarm_warning_fill, size: 10, color: AppTheme.red).animate(onPlay: (c) => c.repeat(reverse: true)).fade(duration: 500.ms),
                                const SizedBox(width: 4),
                                Text(
                                  '${data.warningCount}',
                                  style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: AppTheme.red),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    data.score.toStringAsFixed(1),
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: _textMain, letterSpacing: -0.5),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    AppHelper.translate("pts_caps"),
                    style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: _textSub, letterSpacing: 0.5),
                  ),
                ],
              ),
              const SizedBox(width: 12),
              InkWell(
                onTap: () {
                  if (r == null) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppHelper.translate("operative_not_started"))));
                    return;
                  }
                  CompetitionActionMenuBottomSheet.show(context, p, r, controller);
                },
                child: Padding(
                  padding: const EdgeInsets.all(4.0),
                  child: Icon(Remix.more_2_fill, color: _textSub, size: 18),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _AnimatedTelemetryBar(
                  currentProgress: data.progress,
                  previousProgress: data.previousProgress,
                  activeColor: statusColor,
                  trackBgColor: _trackBgColor,
                ),
              ),
              const SizedBox(width: 14),
              SizedBox(
                width: 38,
                child: Text(
                  '${(data.progress * 100).toStringAsFixed(0)}%',
                  textAlign: TextAlign.right,
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: statusColor),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// =========================================================================
// WIDGET KARTU REGU (EXPANDABLE TEAM CARD)
// =========================================================================
class _ExpandableTeamMonitoringCard extends StatefulWidget {
  final MonitoringGroup group;
  final CompetitionMonitoringController controller;

  const _ExpandableTeamMonitoringCard({required this.group, required this.controller});

  @override
  State<_ExpandableTeamMonitoringCard> createState() => _ExpandableTeamMonitoringCardState();
}

class _ExpandableTeamMonitoringCardState extends State<_ExpandableTeamMonitoringCard> {
  bool _isExpanded = false;

  @override
  Widget build(BuildContext context) {
    final bool _isDark = Theme.of(context).brightness == Brightness.dark;
    final Color _primaryColor = Theme.of(context).primaryColor;
    final Color _textMain = Theme.of(context).colorScheme.onSurface;
    final Color _textSub = Theme.of(context).colorScheme.onSurface.withOpacity(0.5);
    final Color _borderColor = _isDark ? Colors.white.withOpacity(0.08) : Theme.of(context).dividerColor.withOpacity(0.1);
    final Color _trackBgColor = _isDark ? const Color(0xFF27272A) : Colors.grey.shade200;

    final data = widget.group;
    final statusColor = _primaryColor;

    Color rankColor = _textSub.withOpacity(0.5);
    if (data.rank == 1)
      rankColor = const Color(0xFFD4AF37);
    else if (data.rank == 2)
      rankColor = const Color(0xFFC0C0C0);
    else if (data.rank == 3)
      rankColor = const Color(0xFFCD7F32);
    else if (data.rank <= 10)
      rankColor = _textMain;

    String scoreLabel = 'PTS';
    if (data.scoringMethod == TeamScoringMethod.sum)
      scoreLabel = 'PTS (SUM)';
    else if (data.scoringMethod == TeamScoringMethod.highest)
      scoreLabel = 'PTS (MAX)';
    else
      scoreLabel = 'PTS (AVG)';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: _isDark ? const Color(0xFF27272A).withOpacity(0.5) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor),
        boxShadow: [if (!_isDark) BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Column(
        children: [
          InkWell(
            onTap: () => setState(() => _isExpanded = !_isExpanded),
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
              child: Column(
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 44,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.center,
                          child: Text(
                            data.rank.toString().padLeft(2, '0'),
                            style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, fontStyle: FontStyle.italic, color: rankColor, letterSpacing: -1.0),
                          ),
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              data.title,
                              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: _textMain),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Icon(Remix.group_line, size: 12, color: _textSub),
                                const SizedBox(width: 4),
                                Text(
                                  '${data.members.length} Anggota',
                                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: _textSub),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            data.calculatedScore.toStringAsFixed(1),
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: _textMain, letterSpacing: -0.5),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            scoreLabel,
                            style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: _textSub, letterSpacing: 0.5),
                          ),
                        ],
                      ),
                      const SizedBox(width: 12),
                      Icon(_isExpanded ? Remix.arrow_up_s_line : Remix.arrow_down_s_line, color: _textSub, size: 20),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: _AnimatedTelemetryBar(
                          currentProgress: data.calculatedProgress,
                          previousProgress: data.previousProgress,
                          activeColor: statusColor,
                          trackBgColor: _trackBgColor,
                        ),
                      ),
                      const SizedBox(width: 14),
                      SizedBox(
                        width: 38,
                        child: Text(
                          '${(data.calculatedProgress * 100).toStringAsFixed(0)}%',
                          textAlign: TextAlign.right,
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: statusColor),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          AnimatedSize(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeInOutCubic,
            child: (!_isExpanded || data.members.isEmpty)
                ? const SizedBox.shrink()
                : Container(
                    decoration: BoxDecoration(
                      color: _isDark ? Colors.white.withOpacity(0.02) : Colors.black.withOpacity(0.01),
                      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(12)),
                    ),
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: Column(
                      children: [
                        Divider(height: 16, color: _borderColor),
                        ...data.members.map((m) {
                          final p = m.participant;
                          final r = m.result;
                          final int mTime = m.timeSpentSeconds;
                          final String mTimeStr = '${(mTime ~/ 60).toString().padLeft(2, '0')}:${(mTime % 60).toString().padLeft(2, '0')}';
                          final Color mStatusCol = m.progress >= 1.0 ? AppTheme.green : _primaryColor;

                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8.0),
                            child: Row(
                              children: [
                                CircleAvatar(
                                  radius: 12,
                                  backgroundColor: _borderColor,
                                  backgroundImage: (p.avatarUrl != null && p.avatarUrl!.isNotEmpty) ? NetworkImage(p.avatarUrl!) : null,
                                  child: (p.avatarUrl == null || p.avatarUrl!.isEmpty) ? Icon(Remix.user_line, size: 10, color: _textSub) : null,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  flex: 2,
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        p.name ?? 'Anonim',
                                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: _textMain),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const SizedBox(height: 2),
                                      Row(
                                        children: [
                                          Icon(Remix.timer_line, size: 9, color: _textSub),
                                          const SizedBox(width: 4),
                                          Text(
                                            mTimeStr,
                                            style: TextStyle(fontSize: 9, color: _textSub, fontFamily: 'monospace'),
                                          ),
                                          const SizedBox(width: 8),
                                          Icon(Remix.file_list_2_line, size: 9, color: _textSub),
                                          const SizedBox(width: 4),
                                          Text(
                                            AppHelper.translate("answered_total_count", args: [m.answeredCount.toString(), m.totalCount.toString()]),
                                            style: TextStyle(fontSize: 9, color: _textSub),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                Expanded(
                                  flex: 2,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 16),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: ClipRRect(
                                            borderRadius: BorderRadius.circular(2),
                                            child: LinearProgressIndicator(
                                              value: m.progress,
                                              backgroundColor: _trackBgColor,
                                              valueColor: AlwaysStoppedAnimation<Color>(mStatusCol),
                                              minHeight: 4,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        SizedBox(
                                          width: 32,
                                          child: Text(
                                            '${(m.progress * 100).toStringAsFixed(0)}%',
                                            textAlign: TextAlign.right,
                                            style: TextStyle(fontSize: 9, fontWeight: FontWeight.w600, color: mStatusCol),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                SizedBox(
                                  width: 40,
                                  child: Text(
                                    m.score.toStringAsFixed(1),
                                    textAlign: TextAlign.right,
                                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: _textMain),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                InkWell(
                                  onTap: () {
                                    if (r == null) {
                                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppHelper.translate("operative_not_started"))));
                                      return;
                                    }
                                    CompetitionActionMenuBottomSheet.show(context, p, r, widget.controller);
                                  },
                                  child: Padding(
                                    padding: const EdgeInsets.all(4.0),
                                    child: Icon(Remix.more_2_fill, color: _textSub, size: 16),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

// =========================================================================
// CUSTOM PAINTER: BINGKAI KARTU ARENA FUTURISTIK
// =========================================================================
class _FuturisticArenaPainter extends CustomPainter {
  final Color color;
  final Color bgColor;

  _FuturisticArenaPainter({required this.color, required this.bgColor});

  @override
  void paint(Canvas canvas, Size size) {
    const double cut = 12.0;

    final Path bgPath = Path();
    bgPath.moveTo(0, cut);
    bgPath.lineTo(cut, 0);
    bgPath.lineTo(size.width, 0);
    bgPath.lineTo(size.width, size.height - cut);
    bgPath.lineTo(size.width - cut, size.height);
    bgPath.lineTo(0, size.height);
    bgPath.close();

    canvas.drawPath(
      bgPath,
      Paint()
        ..color = bgColor
        ..style = PaintingStyle.fill,
    );
    canvas.drawPath(
      bgPath,
      Paint()
        ..color = color.withOpacity(0.15)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );

    final Paint bracketPaint = Paint()
      ..color = color.withOpacity(0.7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;
    const double bLen = 16.0;

    canvas.drawLine(Offset(0, cut + bLen), Offset(0, cut), bracketPaint);
    canvas.drawLine(Offset(0, cut), Offset(cut, 0), bracketPaint);
    canvas.drawLine(Offset(cut, 0), Offset(cut + bLen, 0), bracketPaint);

    canvas.drawLine(Offset(size.width, size.height - cut - bLen), Offset(size.width, size.height - cut), bracketPaint);
    canvas.drawLine(Offset(size.width, size.height - cut), Offset(size.width - cut, size.height), bracketPaint);
    canvas.drawLine(Offset(size.width - cut, size.height), Offset(size.width - cut - bLen, size.height), bracketPaint);
  }

  @override
  bool shouldRepaint(_FuturisticArenaPainter oldDelegate) => false;
}

// =========================================================================
// STATEFUL PROGRESS BAR (SANGAT TIPIS 4PX)
// =========================================================================
class _AnimatedTelemetryBar extends StatelessWidget {
  final double currentProgress;
  final double previousProgress;
  final Color activeColor;
  final Color trackBgColor;

  const _AnimatedTelemetryBar({
    Key? key,
    required this.currentProgress,
    required this.previousProgress,
    required this.activeColor,
    required this.trackBgColor,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: previousProgress, end: currentProgress),
      duration: const Duration(milliseconds: 800),
      curve: Curves.easeOutCubic,
      builder: (context, animatedProgress, child) {
        return CustomPaint(
          painter: _ProfessionalTrackPainter(
            progress: animatedProgress,
            activeColor: activeColor,
            trackColor: trackBgColor,
          ),
          size: const Size(double.infinity, 4),
        );
      },
    );
  }
}

class _ProfessionalTrackPainter extends CustomPainter {
  final double progress;
  final Color activeColor;
  final Color trackColor;

  _ProfessionalTrackPainter({required this.progress, required this.activeColor, required this.trackColor});

  @override
  void paint(Canvas canvas, Size size) {
    final double radius = size.height / 2;
    final RRect rrect = RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, size.width, size.height), Radius.circular(radius));

    canvas.drawRRect(rrect, Paint()..color = trackColor);

    if (progress <= 0) return;

    double currentX = (size.width * progress).clamp(0.0, size.width);
    final RRect progRRect = RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, currentX, size.height), Radius.circular(radius));
    canvas.drawRRect(progRRect, Paint()..color = activeColor);

    if (currentX > 2) {
      canvas.drawRect(Rect.fromLTWH(currentX - 2, -2, 4, size.height + 4), Paint()..color = activeColor.withOpacity(0.8));
      canvas.drawRect(Rect.fromLTWH(currentX - 1, -1, 2, size.height + 2), Paint()..color = Colors.white);
    }
  }

  @override
  bool shouldRepaint(_ProfessionalTrackPainter old) => old.progress != progress;
}

// =========================================================================
// WIDGET WRAPPER: EFEK MENGGESER SAAT PERUBAHAN PERINGKAT
// =========================================================================
class SmoothRankShift extends StatefulWidget {
  final int currentRank;
  final int previousRank;
  final Widget child;

  const SmoothRankShift({
    Key? key,
    required this.currentRank,
    required this.previousRank,
    required this.child,
  }) : super(key: key);

  @override
  State<SmoothRankShift> createState() => _SmoothRankShiftState();
}

class _SmoothRankShiftState extends State<SmoothRankShift> with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _anim;
  double _dy = 0.0;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 600));
    _anim = CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic);

    if (widget.previousRank != widget.currentRank && widget.previousRank != 0) {
      _dy = (widget.previousRank - widget.currentRank) * 110.0;
      _ctrl.forward(from: 0.0);
    } else {
      _ctrl.value = 1.0;
    }
  }

  @override
  void didUpdateWidget(SmoothRankShift oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.previousRank != widget.currentRank) {
      _dy = (widget.previousRank - widget.currentRank) * 110.0;
      _ctrl.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _anim,
      builder: (context, child) {
        final currentDy = _dy * (1.0 - _anim.value);
        return Transform.translate(
          offset: Offset(0, currentDy),
          child: child,
        );
      },
      child: widget.child,
    );
  }
}

// =========================================================================
// BOTTOM SHEETS & MANAJEMEN AKSI
// =========================================================================
class CompetitionActionMenuBottomSheet {
  static void show(
    BuildContext context,
    CompetitionParticipantModel student,
    CompetitionStageResultModel liveData,
    CompetitionMonitoringController controller,
  ) {
    final isFinished = liveData.status == StageResultStatus.submitted || liveData.status == StageResultStatus.auto_submitted || liveData.status == StageResultStatus.suspended;

    final bool showTech = liveData.status == StageResultStatus.playing || liveData.status == StageResultStatus.paused;

    final bool showReactivate = isFinished;
    final bool showResetDelete = true;

    // 🔹 Cek apakah ada device terdaftar di histori log perangkat
    final bool hasDeviceLogs = liveData.deviceLogs.isNotEmpty;

    // 🔹 Cek apakah stage membutuhkan verifikasi wajah
    final bool needsFaceVerification = controller.stage.value?.needsFaceVerification ?? false;

    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).cardColor,
      isScrollControlled: true,
      constraints: const BoxConstraints(maxWidth: 500),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (bottomContext) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 20),
                    decoration: BoxDecoration(color: Theme.of(context).dividerColor.withOpacity(0.2), borderRadius: BorderRadius.circular(10)),
                  ),
                ),
                Text(
                  AppHelper.translate("manage_participants_id"),
                  style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6), fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                Text(
                  student.name ?? 'Anonim',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 20),

                // =====================================
                // 🔹 LOG PERANGKAT (DEVICE LOGS)
                // =====================================
                if (hasDeviceLogs) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Theme.of(context).cardColor,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.blue.withOpacity(0.3)),
                    ),
                    child: Row(
                      children: [
                        const Icon(EvaIcons.smartphoneOutline, size: 20, color: Colors.blue),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                "Histori Perangkat",
                                style: TextStyle(fontSize: 10, color: Colors.grey, fontWeight: FontWeight.w600),
                              ),
                              Text(liveData.deviceLogs.last.deviceInfo, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                            ],
                          ),
                        ),
                        TextButton(
                          style: TextButton.styleFrom(
                            backgroundColor: Colors.blue.withOpacity(0.1),
                            visualDensity: VisualDensity.compact,
                          ),
                          onPressed: () {
                            Navigator.pop(bottomContext);
                            _showDeviceLogsDialog(context, student, liveData, controller);
                          },
                          child: const Text("Lihat Log", style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                ],

                // =====================================
                // 🔹 KREDENSIAL TOKEN
                // =====================================
                _buildActionCard(
                  context,
                  icon: Icons.key,
                  color: AppTheme.purple,
                  title: "Kredensial Token",
                  subtitle: "Lihat Start & End Token Stage",
                  onTap: () {
                    Navigator.pop(bottomContext);
                    _showTokenCredentialsDialog(context, controller);
                  },
                ),
                const SizedBox(height: 10),

                // =====================================
                // 🔹 LOG PELANGGARAN
                // =====================================
                if (liveData.violationLogs.isNotEmpty) ...[
                  _buildActionCard(
                    context,
                    icon: Remix.vidicon_line,
                    color: AppTheme.red,
                    title: "Log Pelanggaran (${liveData.violationLogs.length})",
                    subtitle: "Tinjau riwayat anomali & foto",
                    onTap: () {
                      Navigator.pop(bottomContext);
                      _showViolationLogs(context, student, liveData);
                    },
                  ),
                  const SizedBox(height: 10),
                ],

                // =====================================
                // 🔹 LOG VERIFIKASI WAJAH
                // =====================================
                if (needsFaceVerification && liveData.faceVerificationUrls.isNotEmpty) ...[
                  _buildActionCard(
                    context,
                    icon: EvaIcons.personDoneOutline,
                    color: Colors.teal,
                    title: "Verifikasi Wajah (${liveData.faceVerificationUrls.length})",
                    subtitle: "Lihat foto histori wajah peserta",
                    onTap: () {
                      Navigator.pop(bottomContext);
                      _showFaceVerificationLogs(context, student, liveData);
                    },
                  ),
                  const SizedBox(height: 10),
                ],

                _buildActionCard(
                  context,
                  icon: Remix.message_2_line,
                  color: Theme.of(context).primaryColor,
                  title: "Kirim Pesan",
                  subtitle: "Kirim pesan ke layar peserta",
                  onTap: () {
                    Navigator.pop(bottomContext);
                    _showDirectMessageDialog(context, liveData, controller, student.userId ?? '');
                  },
                ),
                const SizedBox(height: 10),

                if (!isFinished && showTech) ...[
                  _buildActionCard(
                    context,
                    icon: liveData.isPaused ? Remix.play_circle_line : Remix.pause_circle_line,
                    color: AppTheme.orange,
                    title: liveData.isPaused ? "Lanjutkan Operasi" : "Jeda Operasi",
                    subtitle: liveData.isPaused ? "Lanjutkan waktu & ujian" : "Bekukan aktivitas peserta",
                    onTap: () {
                      Navigator.pop(bottomContext);
                      if (liveData.isPaused) {
                        controller.toggleParticipantPause(context, liveData);
                      } else {
                        _showPauseDialog(context, liveData, controller);
                      }
                    },
                  ),
                  const SizedBox(height: 10),
                  _buildActionCard(
                    context,
                    icon: Remix.check_double_line,
                    color: AppTheme.green,
                    title: "Selesaikan Paksa",
                    subtitle: "Tarik data jawaban sekarang",
                    onTap: () {
                      Navigator.pop(bottomContext);
                      _confirmAction(context, "Selesaikan Misi", "Sistem akan menarik data jawaban yang ada dan menutup akses. Yakin?", AppTheme.green, () => controller.markParticipantAsDone(context, student.userId!));
                    },
                  ),
                  const SizedBox(height: 10),
                  _buildActionCard(
                    context,
                    icon: Remix.stop_circle_line,
                    color: AppTheme.red,
                    title: "Suspend Peserta",
                    subtitle: "Diskualifikasi peserta",
                    isDestructive: true,
                    onTap: () {
                      Navigator.pop(bottomContext);
                      _confirmAction(context, "Suspend Peserta", "Peserta akan didiskualifikasi dari terminal ini. Lanjutkan?", AppTheme.red, () => controller.suspendParticipant(context, student.userId!));
                    },
                  ),
                ],

                if (showReactivate) ...[
                  _buildActionCard(
                    context,
                    icon: Remix.lock_unlock_line,
                    color: AppTheme.green,
                    title: "Buka Akses Kembali",
                    subtitle: "Lanjutkan tanpa reset waktu",
                    onTap: () {
                      Navigator.pop(bottomContext);
                      _confirmAction(context, "Buka Akses", "Peserta dapat melanjutkan pekerjaannya. Yakin?", AppTheme.green, () => controller.reactivateParticipant(context, student.userId!));
                    },
                  ),
                  const SizedBox(height: 10),
                ],

                if (showResetDelete) ...[
                  const SizedBox(height: 10),
                  _buildActionCard(
                    context,
                    icon: Remix.refresh_line,
                    color: AppTheme.purple,
                    title: "Reset Total",
                    subtitle: "Hapus jawaban & ulang dari awal",
                    isDestructive: true,
                    onTap: () {
                      Navigator.pop(bottomContext);
                      _confirmAction(context, "Wipe Data", "Seluruh jawaban akan terhapus dan waktu diulang dari awal. Lanjutkan?", AppTheme.purple, () => controller.resetParticipant(context, student.userId!));
                    },
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  static Widget _buildActionCard(BuildContext context, {required IconData icon, required Color color, required String title, required String subtitle, required VoidCallback onTap, bool isDestructive = false}) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.1)),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: color.withOpacity(0.1), shape: BoxShape.circle),
                child: Icon(icon, color: color, size: 16),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: isDestructive ? AppTheme.red : Theme.of(context).colorScheme.onSurface),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6), fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
              ),
              Icon(Remix.arrow_right_s_line, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4), size: 18),
            ],
          ),
        ),
      ),
    );
  }

  static void _confirmAction(BuildContext context, String title, String msg, Color color, VoidCallback onConfirm) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        backgroundColor: Theme.of(context).cardColor,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                const SizedBox(height: 12),
                Text(msg, style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6), height: 1.5)),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: Text(
                        AppHelper.translate("cancel_id"),
                        style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: color,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      onPressed: () {
                        Navigator.pop(ctx);
                        onConfirm();
                      },
                      child: Text(AppHelper.translate("continue_id"), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static void _showPauseDialog(BuildContext context, CompetitionStageResultModel liveData, CompetitionMonitoringController controller) {
    final txtCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        backgroundColor: Theme.of(context).cardColor,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(AppHelper.translate("pause_operation"), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                const SizedBox(height: 16),
                TextField(
                  controller: txtCtrl,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                  decoration: InputDecoration(
                    hintText: "Alasan jeda...",
                    hintStyle: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                    filled: true,
                    fillColor: Theme.of(context).scaffoldBackgroundColor,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.1)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.1)),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: Text(
                        AppHelper.translate("cancel_id"),
                        style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6), fontWeight: FontWeight.w600, fontSize: 12),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppTheme.orange,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      onPressed: () {
                        Navigator.pop(ctx);
                        controller.toggleParticipantPause(context, liveData, pauseMessage: txtCtrl.text);
                      },
                      child: Text(AppHelper.translate("pause_id"), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static void _showDirectMessageDialog(BuildContext context, CompetitionStageResultModel liveData, CompetitionMonitoringController controller, String participantId) {
    String existingText = liveData.proctorMessage.contains(']: ') ? liveData.proctorMessage.split(']: ').last : liveData.proctorMessage;
    final txtCtrl = TextEditingController(text: existingText);

    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        backgroundColor: Theme.of(context).cardColor,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(AppHelper.translate("send_message_id"), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                const SizedBox(height: 16),
                TextField(
                  controller: txtCtrl,
                  maxLines: 3,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                  decoration: InputDecoration(
                    hintText: "Tulis instruksi atau teguran...",
                    hintStyle: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                    filled: true,
                    fillColor: Theme.of(context).scaffoldBackgroundColor,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.1)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.1)),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TextButton(
                      onPressed: () {
                        Navigator.pop(ctx);
                        controller.sendParticipantMessage(context, participantId, '');
                      },
                      child: Text(
                        AppHelper.translate("delete_message"),
                        style: const TextStyle(color: AppTheme.red, fontWeight: FontWeight.w600, fontSize: 12),
                      ),
                    ),
                    Row(
                      children: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: Text(
                            AppHelper.translate("cancel_id"),
                            style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6), fontWeight: FontWeight.w600, fontSize: 12),
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: Theme.of(context).primaryColor,
                            elevation: 0,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                          onPressed: () {
                            Navigator.pop(ctx);
                            controller.sendParticipantMessage(context, participantId, txtCtrl.text);
                          },
                          child: Text(AppHelper.translate("send_id"), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // 🔹 DIALOG TAMPILKAN LOG PERANGKAT (DEVICE LOGS)
  static void _showDeviceLogsDialog(BuildContext context, CompetitionParticipantModel student, CompetitionStageResultModel liveData, CompetitionMonitoringController controller) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        backgroundColor: Theme.of(context).cardColor,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 450, maxHeight: 500),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(color: Colors.blue.withOpacity(0.1), shape: BoxShape.circle),
                      child: const Icon(EvaIcons.smartphoneOutline, color: Colors.blue, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text("Histori Perangkat", style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                          Text(student.name ?? 'Anonim', style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6), fontSize: 12)),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(EvaIcons.close, size: 20),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Expanded(
                  child: ListView.separated(
                    itemCount: liveData.deviceLogs.length,
                    separatorBuilder: (_, __) => const Divider(),
                    itemBuilder: (ctx, idx) {
                      final log = liveData.deviceLogs[idx];
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(EvaIcons.monitorOutline, size: 20, color: Colors.grey),
                        title: Text(log.deviceInfo, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                        subtitle: Text('Device ID: ${log.deviceId}', style: TextStyle(fontSize: 11, color: Theme.of(context).disabledColor)),
                        trailing: Text(
                          DateFormat('dd MMM HH:mm').format(log.timestamp.toDate()),
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8)),
                        ),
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
  }

  // 🔹 DIALOG TAMPILKAN KREDENSIAL TOKEN
  static void _showTokenCredentialsDialog(BuildContext context, CompetitionMonitoringController controller) {
    final stage = controller.stage.value;
    if (stage == null) return;

    final String startToken = stage.startToken ?? 'NOT SET';
    final String endToken = stage.endToken ?? 'NOT SET';

    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        backgroundColor: Theme.of(context).cardColor,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(color: AppTheme.purple.withOpacity(0.1), shape: BoxShape.circle),
                      child: const Icon(Icons.key, color: AppTheme.purple, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text("Kredensial Token", style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                          Text(stage.title ?? 'Stage Ujian', style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6), fontSize: 12)),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(EvaIcons.close, size: 20),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                _buildTokenBox(context, 'START TOKEN', startToken),
                const SizedBox(height: 16),
                _buildTokenBox(context, 'END TOKEN', endToken),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static Widget _buildTokenBox(BuildContext context, String label, String token) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 10, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5), fontWeight: FontWeight.w700, letterSpacing: 1.0),
          ),
          const SizedBox(height: 4),
          Text(
            token,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              letterSpacing: 2.0,
              color: token == 'NOT SET' ? AppTheme.red : Theme.of(context).colorScheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }

  static void _showViolationLogs(BuildContext context, CompetitionParticipantModel student, CompetitionStageResultModel liveData) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      constraints: const BoxConstraints(maxWidth: 500),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.8,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        expand: false,
        builder: (ctx, scrollCtrl) => Column(
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.symmetric(vertical: 16),
                decoration: BoxDecoration(color: Theme.of(context).dividerColor.withOpacity(0.2), borderRadius: BorderRadius.circular(10)),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(color: AppTheme.red.withOpacity(0.1), shape: BoxShape.circle),
                    child: const Icon(Remix.vidicon_line, color: AppTheme.red, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(AppHelper.translate("violation_log"), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 2),
                        Text(
                          student.name ?? 'Student',
                          style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6), fontSize: 12, fontWeight: FontWeight.w500),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: liveData.violationLogs.isEmpty
                  ? Center(
                      child: Text(AppHelper.translate("no_anomaly_records"), style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6), fontSize: 12)),
                    )
                  : ListView.separated(
                      controller: scrollCtrl,
                      padding: const EdgeInsets.all(24),
                      itemCount: liveData.violationLogs.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (ctx, idx) {
                        final log = liveData.violationLogs[idx];
                        return Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Theme.of(context).cardColor,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppTheme.red.withOpacity(0.2)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                                    decoration: BoxDecoration(color: AppTheme.red.withOpacity(0.1), borderRadius: BorderRadius.circular(6)),
                                    child: Text(
                                      log.type.toUpperCase(),
                                      style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: AppTheme.red),
                                    ),
                                  ),
                                  Text(
                                    DateFormat('HH:mm:ss').format(log.timestamp.toDate()),
                                    style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6), fontWeight: FontWeight.w600),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Text(log.message, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500, height: 1.5)),
                              if (log.photoUrl != null && log.photoUrl!.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 12),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: Image.network(
                                      log.photoUrl!,
                                      fit: BoxFit.cover,
                                      width: double.infinity,
                                      height: 180,
                                      loadingBuilder: (ctx, child, progress) {
                                        if (progress == null) return child;
                                        return const SizedBox(height: 180, child: LoadingAnimationWidget());
                                      },
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  // 🔹 MENAMPILKAN LOG FOTO VERIFIKASI WAJAH
  static void _showFaceVerificationLogs(BuildContext context, CompetitionParticipantModel student, CompetitionStageResultModel liveData) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.8,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        expand: false,
        builder: (ctx, scrollCtrl) => Column(
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.symmetric(vertical: 16),
                decoration: BoxDecoration(color: Theme.of(context).dividerColor.withOpacity(0.2), borderRadius: BorderRadius.circular(10)),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(color: Colors.teal.withOpacity(0.08), shape: BoxShape.circle),
                    child: const Icon(EvaIcons.personDoneOutline, color: Colors.teal, size: 20),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text("Log Verifikasi Wajah", style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                        Text(student.name ?? AppHelper.translate("unknown_student"), style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 12)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: liveData.faceVerificationUrls.isEmpty
                  ? Center(
                      child: Text("Siswa belum melakukan verifikasi wajah.", style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 13)),
                    )
                  : GridView.builder(
                      controller: scrollCtrl,
                      padding: const EdgeInsets.all(20),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        crossAxisSpacing: 16,
                        mainAxisSpacing: 16,
                        childAspectRatio: 0.75,
                      ),
                      itemCount: liveData.faceVerificationUrls.length,
                      itemBuilder: (ctx, idx) {
                        final String url = liveData.faceVerificationUrls[idx];
                        return Container(
                          decoration: BoxDecoration(
                            color: Theme.of(context).cardColor,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.teal.withOpacity(0.1)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(vertical: 8),
                                decoration: BoxDecoration(
                                  color: Colors.teal.withOpacity(0.1),
                                  borderRadius: const BorderRadius.vertical(top: Radius.circular(11)),
                                ),
                                child: Text(
                                  "Verifikasi #${idx + 1}",
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.teal),
                                ),
                              ),
                              Expanded(
                                child: ClipRRect(
                                  borderRadius: const BorderRadius.vertical(bottom: Radius.circular(11)),
                                  child: Image.network(
                                    url,
                                    fit: BoxFit.cover,
                                    loadingBuilder: (ctx, child, progress) {
                                      if (progress == null) return child;
                                      return const LoadingAnimationWidget();
                                    },
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
