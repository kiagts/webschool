import 'package:flutter/material.dart';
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

  // Dynamic Theme Colors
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

  void _showLeaderboardDetailDialog(CompetitionParticipantModel p, int rank, bool isTeamBased) {
    final primaryName = isTeamBased ? (p.schoolName ?? 'Squad Unknown') : (p.name ?? 'Operative');
    final score = p.accumulativeScore ?? 0.0;
    final stage = controller.stage.value!;
    final isDesktop = ResponsiveBuilder.isDesktop(context);

    showDialog(
      context: context,
      builder: (ctx) {
        return Center(
          child: Material(
            color: Colors.transparent,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 500),
              child: Container(
                width: isDesktop ? 400 : MediaQuery.of(context).size.width * 0.9,
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: _cardBg,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: _borderColor),
                  boxShadow: [if (!_isDark) BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 20, offset: const Offset(0, 4))],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(shape: BoxShape.circle, color: _primaryColor.withOpacity(0.1)),
                          child: Center(
                            child: Text(
                              '#$rank',
                              style: TextStyle(fontWeight: FontWeight.w900, color: _primaryColor, fontSize: 16),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                primaryName,
                                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: _textMain),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                isTeamBased ? 'Squad Performance' : 'Solo Operative',
                                style: TextStyle(fontSize: 11, color: _textSub),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    Divider(height: 32, color: _borderColor),

                    if (!isTeamBased) ...[
                      _buildDetailRow('Combat Score', '${score.toStringAsFixed(score.truncateToDouble() == score ? 0 : 1)} %'),
                      _buildDetailRow('Time Log', _formatTimeLog(p)),
                    ] else ...[
                      _buildTeamDetailContent(p, score, stage),
                    ],

                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      height: 44,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _primaryColor,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('TUTUP', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, letterSpacing: 0.5)),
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

  String _formatTimeLog(CompetitionParticipantModel p) {
    final log = p.stageLogs?.firstWhereOrNull((l) => l.stageId == widget.stageId);
    final secs = log?.completionTimeSeconds ?? 0;
    if (secs == 0) return '00:00';
    return '${(secs ~/ 60).toString().padLeft(2, '0')}:${(secs % 60).toString().padLeft(2, '0')}';
  }

  Widget _buildTeamDetailContent(CompetitionParticipantModel teamData, double finalScore, CompetitionStageModel stage) {
    final members = controller.allStageParticipants.where((p) {
      final t = p.assignedTeams?.firstWhereOrNull((at) => at.stageId == widget.stageId);
      return t?.teamId == teamData.id;
    }).toList();

    final scoringMethod = stage.teamScoringMethod ?? TeamScoringMethod.average;
    String methodStr = 'AVERAGE';
    if (scoringMethod == TeamScoringMethod.sum) methodStr = 'SUM (TOTAL)';
    if (scoringMethod == TeamScoringMethod.highest) methodStr = 'HIGHEST (TOP MARK)';

    final teamLog = teamData.stageLogs?.firstWhereOrNull((l) => l.stageId == widget.stageId);
    final totalTimeSecs = teamLog?.completionTimeSeconds ?? 0;
    final totalTimeStr = '${(totalTimeSecs ~/ 60).toString().padLeft(2, '0')}:${(totalTimeSecs % 60).toString().padLeft(2, '0')}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildDetailRow('Calculation Formula', methodStr, isValueHighlight: true),
        _buildDetailRow('Final Squad Score', '${finalScore.toStringAsFixed(finalScore.truncateToDouble() == finalScore ? 0 : 1)} %'),
        _buildDetailRow('Total Squad Time', totalTimeStr),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: _borderColor.withOpacity(0.5), borderRadius: BorderRadius.circular(12)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Operative Contributions:',
                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: _textSub, letterSpacing: 0.5),
              ),
              const SizedBox(height: 12),
              if (members.isEmpty)
                Text(
                  'Menunggu data dari anggota...',
                  style: TextStyle(fontSize: 11, fontStyle: FontStyle.italic, color: _textSub),
                ),
              ...members.map((m) {
                final log = m.stageLogs?.firstWhereOrNull((l) => l.stageId == widget.stageId);
                final mScore = log?.score ?? 0.0;
                final mSecs = log?.completionTimeSeconds ?? 0;
                final mTimeStr = '${(mSecs ~/ 60).toString().padLeft(2, '0')}:${(mSecs % 60).toString().padLeft(2, '0')}';

                return Padding(
                  padding: const EdgeInsets.only(bottom: 8.0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          '- ${m.name}',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: _textMain),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '${mScore.toStringAsFixed(mScore.truncateToDouble() == mScore ? 0 : 1)} %',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: _primaryColor),
                          ),
                          Text(
                            '⏱ $mTimeStr',
                            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w500, color: _textSub),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              }).toList(),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDetailRow(String label, String value, {bool isValueHighlight = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(fontSize: 12, color: _textSub)),
          Text(
            value,
            style: TextStyle(fontSize: 13, fontWeight: isValueHighlight ? FontWeight.w800 : FontWeight.w600, color: isValueHighlight ? _primaryColor : _textMain),
          ),
        ],
      ),
    );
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
              'LIVE MONITORING',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 1.0, color: _textMain),
            ),
            const SizedBox(width: 8),
            _buildLiveIndicator(),
          ],
        ),
      ),
      body: Obx(() {
        if (controller.isLoading.value) {
          return const Center(child: LoadingAnimationWidget());
        }

        final viewMode = controller.viewMode.value;

        Widget contentSliver;

        if (viewMode == 'individual') {
          if (controller.processedData.isEmpty) {
            contentSliver = _buildEmptyState();
          } else {
            contentSliver = SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final isLast = index == controller.processedData.length - 1;
                    return _buildMonitoringCard(controller.processedData[index], isDesktop, isLast);
                  },
                  childCount: controller.processedData.length,
                ),
              ),
            );
          }
        } else {
          if (controller.groupedProcessedData.isEmpty || controller.groupedProcessedData.every((g) => g.members.isEmpty)) {
            contentSliver = _buildEmptyState();
          } else {
            contentSliver = SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final group = controller.groupedProcessedData[index];
                    if (group.members.isEmpty) return const SizedBox.shrink();
                    return _buildGroupCard(group, isDesktop);
                  },
                  childCount: controller.groupedProcessedData.length,
                ),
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
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(child: _buildModernViewModeToggle()),
                            const SizedBox(width: 12),
                            FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: AppTheme.successColor,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                              onPressed: () => controller.finalizeStage(context),
                              icon: const Icon(Remix.check_line, size: 16),
                              label: const Text('Finalize', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
                            ),
                          ],
                        ),
                      ),
                    ),

                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Daftar Operative',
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
              'Tidak ada operative sesuai filter.',
              style: TextStyle(color: _textSub, fontWeight: FontWeight.w500, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLiveIndicator() {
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
          const Text(
            "LIVE",
            style: TextStyle(color: AppTheme.red, fontSize: 9, fontWeight: FontWeight.w700, letterSpacing: 0.5),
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
          items: const [
            DropdownMenuItem(value: 'start_time', child: Text('Urutkan: Baru Mulai')),
            DropdownMenuItem(value: 'score', child: Text('Urutkan: Skor Tertinggi')),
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
          if (stage.isTeamBased == true) ...[
            const SizedBox(width: 8),
            _buildModernPill('team', 'Per Regu', Remix.team_line),
          ],
          if (stage.isMultiplayer == true) ...[
            const SizedBox(width: 8),
            _buildModernPill('room', 'Per Arena', Remix.sword_line),
          ],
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
              style: TextStyle(
                fontSize: 11,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                color: isSelected ? _primaryColor : _textSub,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGroupCard(MonitoringGroup group, bool isDesktop) {
    bool isUnassigned = group.id == 'unassigned';

    String scoreLabel = 'RATA-RATA';
    if (group.scoringMethod == TeamScoringMethod.sum) scoreLabel = 'SKOR TOTAL';
    if (group.scoringMethod == TeamScoringMethod.highest) scoreLabel = 'SKOR TOP';
    if (isUnassigned || controller.viewMode.value == 'room') scoreLabel = 'RATA-RATA';

    final Color itemCardBg = isDesktop ? _scaffoldBg : (_isDark ? const Color(0xFF27272A) : const Color(0xFFF9FAFB));

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: itemCardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: isUnassigned ? _borderColor : _primaryColor.withOpacity(0.3), width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: isUnassigned ? _borderColor.withOpacity(0.2) : _primaryColor.withOpacity(0.05),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(11)),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: isUnassigned ? _cardBg : _primaryColor,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(isUnassigned ? Remix.user_unfollow_line : (controller.viewMode.value == 'team' ? Remix.team_fill : Remix.sword_fill), size: 14, color: isUnassigned ? _textSub : Colors.white),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        group.title,
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _textMain),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Icon(Remix.group_line, size: 12, color: _textSub),
                          const SizedBox(width: 4),
                          Text(
                            '${group.members.length} Anggota',
                            style: TextStyle(fontSize: 11, color: _textSub, fontWeight: FontWeight.w500),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (!isUnassigned)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        scoreLabel,
                        style: TextStyle(fontSize: 9, fontWeight: FontWeight.w600, color: _textSub),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${group.calculatedScore.toStringAsFixed(1)} %',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: _primaryColor),
                      ),
                    ],
                  ),
              ],
            ),
          ),

          if (group.members.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4.0),
              child: Column(
                children: group.members.asMap().entries.map((entry) {
                  bool isLast = entry.key == group.members.length - 1;
                  return _buildMiniMonitoringRow(entry.value, isLast);
                }).toList(),
              ),
            ),
          ] else ...[
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Center(
                child: Text("Belum ada data anggota", style: TextStyle(color: _textSub, fontSize: 11)),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMiniMonitoringRow(MonitoringData data, bool isLast) {
    final p = data.participant;
    final r = data.result;

    Color statusColor = _textSub;
    String statusText = 'Pending';
    IconData statusIcon = Remix.time_line;

    if (data.status == StageResultStatus.playing) {
      statusColor = AppTheme.green;
      statusText = 'Playing';
      statusIcon = Remix.gamepad_line;
    } else if (data.status == StageResultStatus.paused) {
      statusColor = AppTheme.orange;
      statusText = 'Paused';
      statusIcon = Remix.pause_circle_line;
    } else if (data.status == StageResultStatus.submitted || data.status == StageResultStatus.auto_submitted) {
      statusColor = AppTheme.blue;
      statusText = 'Submitted';
      statusIcon = Remix.check_double_line;
    } else if (data.status == StageResultStatus.suspended) {
      statusColor = AppTheme.red;
      statusText = 'Suspended';
      statusIcon = Remix.stop_circle_line;
    }

    final int timeSpent = data.timeSpentSeconds;
    final String timeStr = '${(timeSpent ~/ 60).toString().padLeft(2, '0')}:${(timeSpent % 60).toString().padLeft(2, '0')}';
    int warningCount = r?.violationLogs.length ?? 0;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        border: isLast ? null : Border(bottom: BorderSide(color: _borderColor)),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 14,
            backgroundColor: statusColor.withOpacity(0.1),
            backgroundImage: (p.avatarUrl != null && p.avatarUrl!.isNotEmpty) ? NetworkImage(p.avatarUrl!) : null,
            child: (p.avatarUrl == null || p.avatarUrl!.isEmpty) ? Icon(statusIcon, color: statusColor, size: 14) : null,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        p.name ?? 'Anonim',
                        style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: _textMain),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (warningCount > 0) ...[
                      const SizedBox(width: 6),
                      Icon(Remix.alarm_warning_fill, size: 12, color: AppTheme.red).animate(onPlay: (c) => c.repeat(reverse: true)).fade(duration: 500.ms),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Text(
                      statusText,
                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: statusColor),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      width: 3,
                      height: 3,
                      decoration: BoxDecoration(color: _textSub.withOpacity(0.5), shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      timeStr,
                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.w500, color: _textSub),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Text(
            '${data.score.toStringAsFixed(data.score.truncateToDouble() == data.score ? 0 : 1)} %',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: _textMain),
          ),
          const SizedBox(width: 6),
          IconButton(
            icon: Icon(Remix.more_2_fill, color: _textSub, size: 18),
            constraints: const BoxConstraints(),
            padding: EdgeInsets.zero,
            onPressed: () {
              if (r == null) return;
              CompetitionActionMenuBottomSheet.show(context, p, r, controller);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildMonitoringCard(MonitoringData data, bool isDesktop, bool isLast) {
    final p = data.participant;
    final r = data.result;

    Color statusColor = _textSub;
    String statusText = 'Pending';
    IconData statusIcon = Remix.time_line;

    if (data.status == StageResultStatus.playing) {
      statusColor = AppTheme.green;
      statusText = 'Playing';
      statusIcon = Remix.gamepad_line;
    } else if (data.status == StageResultStatus.paused) {
      statusColor = AppTheme.orange;
      statusText = 'Paused';
      statusIcon = Remix.pause_circle_line;
    } else if (data.status == StageResultStatus.submitted || data.status == StageResultStatus.auto_submitted) {
      statusColor = AppTheme.blue;
      statusText = 'Submitted';
      statusIcon = Remix.check_double_line;
    } else if (data.status == StageResultStatus.suspended) {
      statusColor = AppTheme.red;
      statusText = 'Suspended';
      statusIcon = Remix.stop_circle_line;
    }

    final int timeSpent = data.timeSpentSeconds;
    final String timeStr = '${(timeSpent ~/ 60).toString().padLeft(2, '0')}:${(timeSpent % 60).toString().padLeft(2, '0')}';

    int answeredCount = r?.answers.length ?? 0;
    int totalCount = r?.questionIds.length ?? 1;
    double progress = (answeredCount / totalCount).clamp(0.0, 1.0);
    int warningCount = r?.violationLogs.length ?? 0;

    final Color itemCardBg = isDesktop ? _scaffoldBg : (_isDark ? const Color(0xFF27272A) : const Color(0xFFF9FAFB));

    return Container(
      padding: const EdgeInsets.all(16),
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: itemCardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: data.status == StageResultStatus.paused ? AppTheme.orange.withOpacity(0.3) : _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: statusColor.withOpacity(0.1),
                backgroundImage: (p.avatarUrl != null && p.avatarUrl!.isNotEmpty) ? NetworkImage(p.avatarUrl!) : null,
                child: (p.avatarUrl == null || p.avatarUrl!.isEmpty) ? Icon(statusIcon, color: statusColor, size: 16) : null,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p.name ?? 'Anonim',
                      style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: _textMain),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Text(
                          statusText,
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: statusColor),
                        ),
                        const SizedBox(width: 8),
                        Icon(Remix.timer_line, size: 10, color: _textSub),
                        const SizedBox(width: 4),
                        Text(
                          timeStr,
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: _textSub),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${data.score.toStringAsFixed(data.score.truncateToDouble() == data.score ? 0 : 1)} %',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: _primaryColor),
                  ),
                  const SizedBox(height: 4),
                  InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () {
                      if (r == null) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: const Text("Operative belum memulai misi"), backgroundColor: _textSub),
                        );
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
            ],
          ),

          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 4,
                    backgroundColor: _borderColor,
                    valueColor: AlwaysStoppedAnimation<Color>(statusColor),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                '$answeredCount/$totalCount Selesai',
                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w500, color: _textSub),
              ),
            ],
          ),

          if (warningCount > 0 || (r?.proctorMessage.isNotEmpty ?? false)) const SizedBox(height: 10),

          if (warningCount > 0)
            Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              decoration: BoxDecoration(color: AppTheme.red.withOpacity(0.05), borderRadius: BorderRadius.circular(8)),
              child: Row(
                children: [
                  const Icon(Remix.alarm_warning_fill, size: 12, color: AppTheme.red),
                  const SizedBox(width: 6),
                  Text(
                    "Anomali Terdeteksi: $warningCount kali",
                    style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: AppTheme.red),
                  ),
                ],
              ),
            ).animate(onPlay: (c) => c.repeat(reverse: true)).fade(duration: 500.ms),

          if (r?.proctorMessage != null && r!.proctorMessage.isNotEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              decoration: BoxDecoration(
                color: AppTheme.orange.withOpacity(0.05),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppTheme.orange.withOpacity(0.2)),
              ),
              child: Row(
                children: [
                  const Icon(Remix.message_3_line, size: 12, color: AppTheme.orange),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      r.proctorMessage,
                      style: const TextStyle(fontSize: 10, color: AppTheme.orange, fontWeight: FontWeight.w500),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class CompetitionActionMenuBottomSheet {
  static void show(BuildContext context, CompetitionParticipantModel student, CompetitionStageResultModel liveData, CompetitionMonitoringController controller) {
    final isFinished = liveData.status == StageResultStatus.submitted || liveData.status == StageResultStatus.auto_submitted || liveData.status == StageResultStatus.suspended;
    final isWorking = liveData.status == StageResultStatus.playing;

    final bool showTech = isWorking;
    final bool showReactivate = isFinished;
    final bool showResetDelete = true;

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
                  "Kelola Peserta",
                  style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6), fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                Text(
                  student.name ?? 'Anonim',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 20),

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
                        "Batal",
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
                      child: const Text("Lanjutkan", style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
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
                const Text("Jeda Operasi", style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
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
                        "Batal",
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
                      child: const Text("Jeda", style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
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
                const Text("Kirim Pesan", style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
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
                      child: const Text(
                        "Hapus Pesan",
                        style: TextStyle(color: AppTheme.red, fontWeight: FontWeight.w600, fontSize: 12),
                      ),
                    ),
                    Row(
                      children: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: Text(
                            "Batal",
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
                          child: const Text("Kirim", style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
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
                        const Text("Log Pelanggaran", style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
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
                      child: Text("Tidak ada catatan anomali.", style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6), fontSize: 12)),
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
}
