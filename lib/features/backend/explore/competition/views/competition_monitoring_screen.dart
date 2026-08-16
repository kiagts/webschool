import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:intl/intl.dart';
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

  final Color _primaryColor = const Color(0xFF6A82FB);
  final Color _successColor = const Color(0xFF10B981);
  final Color _dangerColor = const Color(0xFFE56A63);
  final Color _warningColor = const Color(0xFFF59E0B);

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => _isDark ? const Color(0xFF262837) : Colors.white;
  Color get _scaffoldBg => _isDark ? const Color(0xFF1A1C28) : const Color(0xFFF4F7FC);
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.05) : Theme.of(context).dividerColor.withOpacity(0.08);
  Color get _textMain => Theme.of(context).colorScheme.onSurface;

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
    final isMobile = MediaQuery.of(context).size.width < 600;

    showDialog(
      context: context,
      builder: (ctx) {
        return Center(
          child: Material(
            color: Colors.transparent,
            child: Container(
              width: 340,
              padding: EdgeInsets.all(isMobile ? 16 : 24),
              decoration: BoxDecoration(
                color: _cardBg,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: _primaryColor.withOpacity(0.3)),
                boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.2), blurRadius: 20)],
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
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: _textMain),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(isTeamBased ? 'Squad Performance' : 'Solo Operative', style: TextStyle(fontSize: 11, color: Theme.of(context).disabledColor)),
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
                      child: const Text('DISMISS', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, letterSpacing: 1.0)),
                    ),
                  ),
                ],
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
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Calculation Formula', style: TextStyle(fontSize: 12, color: Theme.of(context).disabledColor)),
            Text(
              methodStr,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: _primaryColor),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Final Squad Score', style: TextStyle(fontSize: 12, color: Theme.of(context).disabledColor)),
            Text(
              '${finalScore.toStringAsFixed(finalScore.truncateToDouble() == finalScore ? 0 : 1)} %',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: _textMain),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Total Squad Time', style: TextStyle(fontSize: 12, color: Theme.of(context).disabledColor)),
            Text(
              totalTimeStr,
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: _textMain),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: _borderColor.withOpacity(0.5), borderRadius: BorderRadius.circular(12)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Operative Contributions:',
                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Theme.of(context).disabledColor, letterSpacing: 0.5),
              ),
              const SizedBox(height: 12),
              if (members.isEmpty)
                Text(
                  'Menunggu data dari anggota...',
                  style: TextStyle(fontSize: 11, fontStyle: FontStyle.italic, color: Theme.of(context).disabledColor),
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
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _textMain),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '${mScore.toStringAsFixed(mScore.truncateToDouble() == mScore ? 0 : 1)} %',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: _primaryColor),
                          ),
                          Text(
                            '⏱ $mTimeStr',
                            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Theme.of(context).disabledColor),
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

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(fontSize: 12, color: Theme.of(context).disabledColor)),
          Text(
            value,
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: _textMain),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = ResponsiveBuilder.isMobile(context);

    // 🔹 Memastikan Horizontal Margin diatur ke 10 pada mobile
    final double paddingH = isMobile ? 10.0 : 24.0;

    return Scaffold(
      // 🔹 Pada Mobile, Scaffold menggunakan warna cardColor untuk mendukung desain Flat Modern
      backgroundColor: isMobile ? _cardBg : _scaffoldBg,
      appBar: AppBar(
        backgroundColor: Theme.of(context).cardColor,
        elevation: isMobile ? 0.5 : 0,
        centerTitle: false,
        iconTheme: IconThemeData(color: _textMain),
        leading: IconButton(
          icon: const Icon(Remix.arrow_left_s_line, size: 22),
          onPressed: () => context.pop(),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  'LIVE TELEMETRY',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, letterSpacing: 1.0, color: _textMain),
                ),
                const SizedBox(width: 8),
                _buildLiveIndicator(),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              'Real-time operative monitoring',
              style: TextStyle(fontSize: 11, color: Theme.of(context).disabledColor, fontWeight: FontWeight.w500),
            ),
          ],
        ),
      ),
      body: Obx(() {
        if (controller.isLoading.value) {
          return const Center(child: LoadingAnimationWidget());
        }

        final viewMode = controller.viewMode.value;

        return CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(paddingH, 24, paddingH, 8),
                child: _buildMonitorStatsBoard(isMobile),
              ),
            ),

            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: paddingH, vertical: 12),
                child: _buildModernViewModeToggle(),
              ),
            ),

            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: paddingH, vertical: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Operatives Detail',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: _textMain),
                    ),
                    _buildSortDropdown(),
                  ],
                ),
              ),
            ),

            // 🔹 IMPLEMENTASI LAZY LIST DENGAN SLIVER_LIST
            if (viewMode == 'individual') ...[
              if (controller.processedData.isEmpty)
                _buildEmptyState()
              else
                SliverPadding(
                  padding: EdgeInsets.symmetric(horizontal: paddingH, vertical: 8),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) => Padding(
                        // 🔹 Merapatkan vertical margin antar kartu
                        padding: const EdgeInsets.only(bottom: 10.0),
                        child: _buildMonitoringCard(controller.processedData[index]),
                      ),
                      childCount: controller.processedData.length,
                    ),
                  ),
                ),
            ] else ...[
              if (controller.groupedProcessedData.isEmpty || controller.groupedProcessedData.every((g) => g.members.isEmpty))
                _buildEmptyState()
              else
                SliverPadding(
                  padding: EdgeInsets.symmetric(horizontal: paddingH, vertical: 8),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final group = controller.groupedProcessedData[index];
                        if (group.members.isEmpty) return const SizedBox.shrink();
                        return Padding(
                          // 🔹 Merapatkan vertical margin antar grup
                          padding: const EdgeInsets.only(bottom: 10.0),
                          child: _buildGroupCard(group),
                        );
                      },
                      childCount: controller.groupedProcessedData.length,
                    ),
                  ),
                ),
            ],

            const SliverPadding(padding: EdgeInsets.only(bottom: 40)),
          ],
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
            Icon(Remix.search_line, size: 48, color: Theme.of(context).disabledColor.withOpacity(0.3)),
            const SizedBox(height: 16),
            Text(
              'No operatives match this filter.',
              style: TextStyle(color: Theme.of(context).disabledColor, fontWeight: FontWeight.w500),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLiveIndicator() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(color: const Color(0xFFEF4444).withOpacity(0.1), borderRadius: BorderRadius.circular(4)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: const BoxDecoration(color: Color(0xFFEF4444), shape: BoxShape.circle),
          ).animate(onPlay: (c) => c.repeat(reverse: true)).fade(duration: 800.ms),
          const SizedBox(width: 4),
          const Text(
            "LIVE",
            style: TextStyle(color: Color(0xFFEF4444), fontSize: 9, fontWeight: FontWeight.w800, letterSpacing: 0.5),
          ),
        ],
      ),
    );
  }

  Widget _buildMonitorStatsBoard(bool isMobile) {
    final activeFilter = controller.activeFilter.value;

    final cards = [
      _buildStatCard('Total', controller.totalParticipants, Remix.group_line, _primaryColor, activeFilter),
      _buildStatCard('Playing', controller.playingParticipants, Remix.gamepad_line, _successColor, activeFilter),
      _buildStatCard('Submitted', controller.submittedParticipants, Remix.check_double_line, Colors.blue, activeFilter),
      _buildStatCard('Pending', controller.pendingParticipants, Remix.time_line, Colors.grey.shade500, activeFilter),
      _buildStatCard('Issues', controller.suspiciousParticipants + controller.suspendedParticipants, Remix.alert_line, _dangerColor, activeFilter),
    ];

    if (isMobile) {
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        child: Row(
          children: cards
              .map(
                (c) => Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: SizedBox(width: 120, child: c),
                ),
              )
              .toList(),
        ),
      );
    } else {
      return Row(
        children: cards
            .map(
              (c) => Expanded(
                child: Padding(padding: const EdgeInsets.only(right: 12), child: c),
              ),
            )
            .toList(),
      );
    }
  }

  Widget _buildStatCard(String label, int count, IconData icon, Color color, String activeFilter) {
    bool isSelected = activeFilter == label;
    return GestureDetector(
      onTap: () => controller.setFilter(label),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: isSelected ? color.withOpacity(0.08) : _cardBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: isSelected ? color.withOpacity(0.5) : _borderColor, width: isSelected ? 1.5 : 1),
          boxShadow: isSelected ? [] : [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10, offset: const Offset(0, 4))],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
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
            const SizedBox(height: 10),
            Text(
              count.toString(),
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: color),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSortDropdown() {
    return Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _borderColor),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: controller.sortBy.value,
          icon: Icon(Remix.arrow_down_s_line, size: 16, color: Theme.of(context).disabledColor),
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _textMain),
          dropdownColor: _cardBg,
          onChanged: (val) {
            if (val != null) controller.changeSorting(val);
          },
          items: const [
            DropdownMenuItem(value: 'start_time', child: Text('Sort: Recent Start')),
            DropdownMenuItem(value: 'score', child: Text('Sort: Highest Score')),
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
          _buildModernPill('individual', 'All Operatives', Remix.user_line),
          if (stage.isTeamBased == true) ...[
            const SizedBox(width: 10),
            _buildModernPill('team', 'By Squads', Remix.team_line),
          ],
          if (stage.isMultiplayer == true) ...[
            const SizedBox(width: 10),
            _buildModernPill('room', 'By Arenas', Remix.sword_line),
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
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? _primaryColor.withOpacity(0.1) : Colors.transparent,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: isSelected ? _primaryColor.withOpacity(0.5) : _borderColor),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: isSelected ? _primaryColor : Theme.of(context).disabledColor),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                color: isSelected ? _primaryColor : Theme.of(context).disabledColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // 🔹 WIDGET KARTU GRUP
  Widget _buildGroupCard(MonitoringGroup group) {
    bool isUnassigned = group.id == 'unassigned';

    String scoreLabel = 'AVG SCORE';
    if (group.scoringMethod == TeamScoringMethod.sum) scoreLabel = 'TOTAL SCORE';
    if (group.scoringMethod == TeamScoringMethod.highest) scoreLabel = 'TOP SCORE';
    if (isUnassigned || controller.viewMode.value == 'room') scoreLabel = 'AVG SCORE';

    return Container(
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: isUnassigned ? _borderColor : _primaryColor.withOpacity(0.3), width: isUnassigned ? 1 : 1.5),
        boxShadow: [if (!_isDark) BoxShadow(color: isUnassigned ? Colors.black.withOpacity(0.02) : _primaryColor.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(12), // 🔹 Padding internal diperkecil
            decoration: BoxDecoration(
              color: isUnassigned ? Theme.of(context).dividerColor.withOpacity(0.05) : _primaryColor.withOpacity(0.08),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(15)),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: isUnassigned ? Theme.of(context).cardColor : _primaryColor,
                    shape: BoxShape.circle,
                    boxShadow: [if (!isUnassigned) BoxShadow(color: _primaryColor.withOpacity(0.4), blurRadius: 8)],
                  ),
                  child: Icon(isUnassigned ? Remix.user_unfollow_line : (controller.viewMode.value == 'team' ? Remix.shield_star_fill : Remix.sword_fill), size: 16, color: isUnassigned ? Theme.of(context).disabledColor : Colors.white),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 🔹 UKURAN TEKS JUDUL GRUP DIRAMPINGKAN MENJADI w700 / 14px
                      Text(
                        group.title,
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: _textMain, letterSpacing: -0.2),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Icon(Remix.group_line, size: 12, color: Theme.of(context).disabledColor),
                          const SizedBox(width: 4),
                          Text(
                            '${group.members.length} Members',
                            style: TextStyle(fontSize: 11, color: Theme.of(context).disabledColor, fontWeight: FontWeight.w600),
                          ),

                          if (!isUnassigned && controller.viewMode.value == 'team') ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(color: _primaryColor.withOpacity(0.2), borderRadius: BorderRadius.circular(4)),
                              child: Text(
                                'Method: ${group.scoringMethod.name.toUpperCase()}',
                                style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: _primaryColor),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                if (!isUnassigned)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: _cardBg,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: _primaryColor.withOpacity(0.2)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          scoreLabel,
                          style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: Theme.of(context).disabledColor, letterSpacing: 0.5),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${group.calculatedScore.toStringAsFixed(1)} PTS',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: _primaryColor),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),

          Divider(height: 1, color: _borderColor),

          if (group.members.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4.0),
              child: Column(
                // 🔹 PENGHAPUSAN DIVIDER PADA ITEM TERAKHIR MELALUI PARAMETER isLast
                children: group.members.asMap().entries.map((entry) {
                  bool isLast = entry.key == group.members.length - 1;
                  return _buildMiniMonitoringRow(entry.value, isLast);
                }).toList(),
              ),
            ),
          ] else ...[
            Padding(
              padding: const EdgeInsets.all(24.0),
              child: Center(
                child: Text("Data Kosong", style: TextStyle(color: Theme.of(context).disabledColor)),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // 🔹 WIDGET BARIS INDIVIDU DI DALAM GRUP
  Widget _buildMiniMonitoringRow(MonitoringData data, bool isLast) {
    final p = data.participant;
    final r = data.result;

    Color statusColor = Theme.of(context).disabledColor;
    String statusText = 'PENDING';
    IconData statusIcon = Remix.time_line;

    if (data.status == StageResultStatus.playing) {
      statusColor = _successColor;
      statusText = 'PLAYING';
      statusIcon = Remix.gamepad_line;
    } else if (data.status == StageResultStatus.paused) {
      statusColor = _warningColor;
      statusText = 'PAUSED';
      statusIcon = Remix.pause_circle_line;
    } else if (data.status == StageResultStatus.submitted || data.status == StageResultStatus.auto_submitted) {
      statusColor = Colors.blue;
      statusText = 'SUBMITTED';
      statusIcon = Remix.check_double_line;
    } else if (data.status == StageResultStatus.suspended) {
      statusColor = _dangerColor;
      statusText = 'SUSPENDED';
      statusIcon = Remix.stop_circle_line;
    }

    final int timeSpent = data.timeSpentSeconds;
    final String timeStr = '${(timeSpent ~/ 60).toString().padLeft(2, '0')}:${(timeSpent % 60).toString().padLeft(2, '0')}';
    int warningCount = r?.violationLogs.length ?? 0;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      // 🔹 HANYA TAMBAHKAN BOTTOM BORDER JIKA BUKAN ELEMEN TERAKHIR
      decoration: BoxDecoration(
        border: isLast ? null : Border(bottom: BorderSide(color: _borderColor.withOpacity(0.5))),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 16,
            backgroundColor: statusColor.withOpacity(0.08),
            backgroundImage: (p.avatarUrl != null && p.avatarUrl!.isNotEmpty) ? NetworkImage(p.avatarUrl!) : null,
            child: (p.avatarUrl == null || p.avatarUrl!.isEmpty) ? Icon(statusIcon, color: statusColor, size: 16) : null,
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
                        p.name ?? 'Unknown',
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (warningCount > 0) ...[
                      const SizedBox(width: 6),
                      Icon(Remix.alarm_warning_fill, size: 12, color: _dangerColor).animate(onPlay: (c) => c.repeat(reverse: true)).fade(duration: 500.ms),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                      decoration: BoxDecoration(color: statusColor.withOpacity(0.1), borderRadius: BorderRadius.circular(4)),
                      child: Text(
                        statusText,
                        style: TextStyle(fontSize: 8, fontWeight: FontWeight.w800, color: statusColor),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      timeStr,
                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Theme.of(context).disabledColor),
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
                '${data.score.toStringAsFixed(data.score.truncateToDouble() == data.score ? 0 : 1)} PTS',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: _textMain),
              ),
            ],
          ),
          const SizedBox(width: 12),
          InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () {
              if (r == null) return;
              CompetitionActionMenuBottomSheet.show(context, p, r, controller);
            },
            child: Padding(
              padding: const EdgeInsets.all(4.0),
              child: Icon(Remix.more_2_fill, color: Theme.of(context).disabledColor, size: 18),
            ),
          ),
        ],
      ),
    );
  }

  // 🔹 WIDGET KARTU INDIVIDU
  Widget _buildMonitoringCard(MonitoringData data) {
    final p = data.participant;
    final r = data.result;

    Color statusColor = Theme.of(context).disabledColor;
    String statusText = 'PENDING';
    IconData statusIcon = Remix.time_line;

    if (data.status == StageResultStatus.playing) {
      statusColor = _successColor;
      statusText = 'PLAYING';
      statusIcon = Remix.gamepad_line;
    } else if (data.status == StageResultStatus.paused) {
      statusColor = _warningColor;
      statusText = 'PAUSED';
      statusIcon = Remix.pause_circle_line;
    } else if (data.status == StageResultStatus.submitted || data.status == StageResultStatus.auto_submitted) {
      statusColor = Colors.blue;
      statusText = 'SUBMITTED';
      statusIcon = Remix.check_double_line;
    } else if (data.status == StageResultStatus.suspended) {
      statusColor = _dangerColor;
      statusText = 'SUSPENDED';
      statusIcon = Remix.stop_circle_line;
    }

    final int timeSpent = data.timeSpentSeconds;
    final String timeStr = '${(timeSpent ~/ 60).toString().padLeft(2, '0')}:${(timeSpent % 60).toString().padLeft(2, '0')}';

    int answeredCount = r?.answers.length ?? 0;
    int totalCount = r?.questionIds.length ?? 1;
    double progress = (answeredCount / totalCount).clamp(0.0, 1.0);
    int warningCount = r?.violationLogs.length ?? 0;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: data.status == StageResultStatus.paused ? _warningColor.withOpacity(0.3) : _borderColor),
        boxShadow: [if (!_isDark) BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: statusColor.withOpacity(0.08),
            backgroundImage: (p.avatarUrl != null && p.avatarUrl!.isNotEmpty) ? NetworkImage(p.avatarUrl!) : null,
            child: (p.avatarUrl == null || p.avatarUrl!.isEmpty) ? Icon(statusIcon, color: statusColor, size: 18) : null,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        p.name ?? 'Unknown',
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: () {
                        if (r == null) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: const Text("Operative belum memulai misi", style: TextStyle(fontWeight: FontWeight.w500)),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              behavior: SnackBarBehavior.floating,
                              backgroundColor: Theme.of(context).disabledColor,
                            ),
                          );
                          return;
                        }
                        CompetitionActionMenuBottomSheet.show(context, p, r, controller);
                      },
                      child: Padding(
                        padding: const EdgeInsets.only(left: 8.0, bottom: 4.0),
                        child: Icon(Remix.more_2_fill, color: Theme.of(context).disabledColor, size: 18),
                      ),
                    ),
                  ],
                ),

                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(color: statusColor.withOpacity(0.1), borderRadius: BorderRadius.circular(4)),
                      child: Text(
                        statusText,
                        style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: statusColor, letterSpacing: 0.5),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(color: _primaryColor.withOpacity(0.1), borderRadius: BorderRadius.circular(4)),
                      child: Text(
                        '${data.score.toStringAsFixed(data.score.truncateToDouble() == data.score ? 0 : 1)} PTS',
                        style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: _primaryColor),
                      ),
                    ),
                    const Spacer(),
                    Icon(Remix.timer_line, size: 10, color: Theme.of(context).disabledColor),
                    const SizedBox(width: 4),
                    Text(
                      timeStr,
                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: _textMain),
                    ),
                  ],
                ),

                const SizedBox(height: 8),

                Row(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 4,
                          backgroundColor: Theme.of(context).dividerColor.withOpacity(0.1),
                          valueColor: AlwaysStoppedAnimation<Color>(statusColor),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '$answeredCount/$totalCount',
                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Theme.of(context).disabledColor),
                    ),
                  ],
                ),

                if (warningCount > 0 || (r?.proctorMessage.isNotEmpty ?? false)) const SizedBox(height: 8),

                if (warningCount > 0)
                  Container(
                    margin: const EdgeInsets.only(bottom: 4),
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                    decoration: BoxDecoration(color: _dangerColor.withOpacity(0.1), borderRadius: BorderRadius.circular(4)),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Remix.alarm_warning_fill, size: 10, color: _dangerColor),
                        const SizedBox(width: 4),
                        Text(
                          "Anomali Terdeteksi: $warningCount",
                          style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: _dangerColor),
                        ),
                      ],
                    ),
                  ).animate(onPlay: (c) => c.repeat(reverse: true)).fade(duration: 500.ms),

                if (r?.proctorMessage != null && r!.proctorMessage.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    decoration: BoxDecoration(
                      color: _warningColor.withOpacity(0.05),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: _warningColor.withOpacity(0.2)),
                    ),
                    child: Row(
                      children: [
                        Icon(Remix.message_3_line, size: 12, color: _warningColor),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            r.proctorMessage,
                            style: TextStyle(fontSize: 10, color: _warningColor, fontWeight: FontWeight.w600),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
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

// ===========================================================================
// 🔹 BOTTOM SHEET KONTROL OPERATIVE (ACTION MENU)
// ===========================================================================
class CompetitionActionMenuBottomSheet {
  static void show(BuildContext context, CompetitionParticipantModel student, CompetitionStageResultModel liveData, CompetitionMonitoringController controller) {
    final isFinished = liveData.status == StageResultStatus.submitted || liveData.status == StageResultStatus.auto_submitted || liveData.status == StageResultStatus.suspended;
    final isWorking = liveData.status == StageResultStatus.playing;

    final bool showTech = isWorking;
    final bool showReactivate = isFinished;
    final bool showResetDelete = true;

    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (bottomContext) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 24),
                    decoration: BoxDecoration(color: Theme.of(context).dividerColor.withOpacity(0.2), borderRadius: BorderRadius.circular(10)),
                  ),
                ),
                Text(
                  "MANAGE OPERATIVE",
                  style: TextStyle(fontSize: 10, color: Theme.of(context).disabledColor, fontWeight: FontWeight.w800, letterSpacing: 1.5),
                ),
                const SizedBox(height: 6),
                Text(
                  student.name ?? 'Unknown',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),

                if (liveData.violationLogs.isNotEmpty) ...[
                  _buildActionCard(
                    context,
                    icon: Remix.vidicon_line,
                    color: const Color(0xFFE56A63),
                    title: "Log Pelanggaran (${liveData.violationLogs.length})",
                    subtitle: "Tinjau riwayat anomali & foto kecurangan",
                    onTap: () {
                      Navigator.pop(bottomContext);
                      _showViolationLogs(context, student, liveData);
                    },
                  ),
                  const SizedBox(height: 12),
                ],

                _buildActionCard(
                  context,
                  icon: Remix.message_2_line,
                  color: const Color(0xFF6A82FB),
                  title: "Direct Command",
                  subtitle: "Kirim pesan peringatan ke layar operative",
                  onTap: () {
                    Navigator.pop(bottomContext);
                    _showDirectMessageDialog(context, liveData, controller, student.userId ?? '');
                  },
                ),
                const SizedBox(height: 12),

                if (!isFinished && showTech) ...[
                  _buildActionCard(
                    context,
                    icon: liveData.isPaused ? Remix.play_circle_line : Remix.pause_circle_line,
                    color: const Color(0xFFF59E0B),
                    title: liveData.isPaused ? "Resume Operation" : "Pause Operation",
                    subtitle: liveData.isPaused ? "Lanjutkan operasi dan waktu" : "Bekukan aktivitas operative",
                    onTap: () {
                      Navigator.pop(bottomContext);
                      if (liveData.isPaused) {
                        controller.toggleParticipantPause(context, liveData);
                      } else {
                        _showPauseDialog(context, liveData, controller);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  _buildActionCard(
                    context,
                    icon: Remix.check_double_line,
                    color: const Color(0xFF10B981),
                    title: "Force Complete",
                    subtitle: "Tarik data paksa dan selesaikan",
                    onTap: () {
                      Navigator.pop(bottomContext);
                      _confirmAction(context, "Selesaikan Misi", "Sistem akan menarik data jawaban yang ada dan menutup akses. Yakin?", const Color(0xFF10B981), () => controller.markParticipantAsDone(context, student.userId!));
                    },
                  ),
                  const SizedBox(height: 12),
                  _buildActionCard(
                    context,
                    icon: Remix.stop_circle_line,
                    color: const Color(0xFFE56A63),
                    title: "Suspend Operative",
                    subtitle: "Hentikan paksa karena kecurangan",
                    isDestructive: true,
                    onTap: () {
                      Navigator.pop(bottomContext);
                      _confirmAction(context, "Suspend Operative", "Operative akan didiskualifikasi dari terminal ini. Lanjutkan?", const Color(0xFFE56A63), () => controller.suspendParticipant(context, student.userId!));
                    },
                  ),
                ],

                if (showReactivate) ...[
                  _buildActionCard(
                    context,
                    icon: Remix.lock_unlock_line,
                    color: const Color(0xFF10B981),
                    title: "Reactivate Access",
                    subtitle: "Buka kembali akses operasi (Tanpa reset waktu)",
                    onTap: () {
                      Navigator.pop(bottomContext);
                      _confirmAction(context, "Buka Akses", "Operative dapat melanjutkan pekerjaannya. Yakin?", const Color(0xFF10B981), () => controller.reactivateParticipant(context, student.userId!));
                    },
                  ),
                  const SizedBox(height: 12),
                ],

                if (showResetDelete) ...[
                  const SizedBox(height: 12),
                  _buildActionCard(
                    context,
                    icon: Remix.refresh_line,
                    color: const Color(0xFFA17AF2),
                    title: "Wipe & Reset",
                    subtitle: "Hapus seluruh hasil dan ulang dari 0",
                    isDestructive: true,
                    onTap: () {
                      Navigator.pop(bottomContext);
                      _confirmAction(context, "Wipe Data", "Seluruh jawaban akan terhapus dan waktu diulang dari awal. Lanjutkan?", const Color(0xFFA17AF2), () => controller.resetParticipant(context, student.userId!));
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
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.04)),
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.01), blurRadius: 10, offset: const Offset(0, 4))],
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: color.withOpacity(0.08), shape: BoxShape.circle),
                child: Icon(icon, color: color, size: 20),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: isDestructive ? const Color(0xFFE56A63) : Theme.of(context).colorScheme.onSurface),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(fontSize: 11, color: Theme.of(context).disabledColor, fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
              ),
              Icon(Remix.arrow_right_s_line, color: Theme.of(context).disabledColor.withOpacity(0.3), size: 20),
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
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        backgroundColor: Theme.of(context).cardColor,
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              const SizedBox(height: 12),
              Text(msg, style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8), height: 1.5)),
              const SizedBox(height: 28),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: Text(
                      "Batal",
                      style: TextStyle(fontWeight: FontWeight.w700, color: Theme.of(context).disabledColor),
                    ),
                  ),
                  const SizedBox(width: 12),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: color,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    onPressed: () {
                      Navigator.pop(ctx);
                      onConfirm();
                    },
                    child: const Text("Lanjutkan", style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                  ),
                ],
              ),
            ],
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
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        backgroundColor: Theme.of(context).cardColor,
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text("Pause Operation", style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              const SizedBox(height: 16),
              TextField(
                controller: txtCtrl,
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                decoration: InputDecoration(
                  hintText: "Alasan pembekuan misi...",
                  hintStyle: TextStyle(fontSize: 13, color: Theme.of(context).disabledColor, fontWeight: FontWeight.w500),
                  filled: true,
                  fillColor: Theme.of(context).scaffoldBackgroundColor,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                ),
              ),
              const SizedBox(height: 28),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: Text(
                      "Batal",
                      style: TextStyle(color: Theme.of(context).disabledColor, fontWeight: FontWeight.w700),
                    ),
                  ),
                  const SizedBox(width: 12),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFF59E0B),
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    onPressed: () {
                      Navigator.pop(ctx);
                      controller.toggleParticipantPause(context, liveData, pauseMessage: txtCtrl.text);
                    },
                    child: const Text("Pause", style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                  ),
                ],
              ),
            ],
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
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        backgroundColor: Theme.of(context).cardColor,
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text("Kirim Pesan Komando", style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              const SizedBox(height: 16),
              TextField(
                controller: txtCtrl,
                maxLines: 3,
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                decoration: InputDecoration(
                  hintText: "Tulis instruksi...",
                  hintStyle: TextStyle(fontSize: 13, color: Theme.of(context).disabledColor, fontWeight: FontWeight.w500),
                  filled: true,
                  fillColor: Theme.of(context).scaffoldBackgroundColor,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                ),
              ),
              const SizedBox(height: 28),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton(
                    onPressed: () {
                      Navigator.pop(ctx);
                      controller.sendParticipantMessage(context, participantId, '');
                    },
                    child: const Text(
                      "Hapus",
                      style: TextStyle(color: Color(0xFFE56A63), fontWeight: FontWeight.w700, fontSize: 12),
                    ),
                  ),
                  Row(
                    children: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: Text(
                          "Batal",
                          style: TextStyle(color: Theme.of(context).disabledColor, fontWeight: FontWeight.w700, fontSize: 12),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF6A82FB),
                          elevation: 0,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        onPressed: () {
                          Navigator.pop(ctx);
                          controller.sendParticipantMessage(context, participantId, txtCtrl.text);
                        },
                        child: const Text("Kirim", style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                      ),
                    ],
                  ),
                ],
              ),
            ],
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
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(color: const Color(0xFFE56A63).withOpacity(0.1), shape: BoxShape.circle),
                    child: const Icon(Remix.vidicon_line, color: Color(0xFFE56A63), size: 24),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text("Log Pelanggaran", style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                        Text(
                          student.name ?? 'Student',
                          style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 13, fontWeight: FontWeight.w600),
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
                      child: Text("Tidak ada catatan pelanggaran detail.", style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 13)),
                    )
                  : ListView.separated(
                      controller: scrollCtrl,
                      padding: const EdgeInsets.all(24),
                      itemCount: liveData.violationLogs.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 16),
                      itemBuilder: (ctx, idx) {
                        final log = liveData.violationLogs[idx];
                        return Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Theme.of(context).cardColor,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: const Color(0xFFE56A63).withOpacity(0.2)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(color: const Color(0xFFE56A63).withOpacity(0.1), borderRadius: BorderRadius.circular(6)),
                                    child: Text(
                                      log.type.toUpperCase(),
                                      style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Color(0xFFE56A63), letterSpacing: 0.5),
                                    ),
                                  ),
                                  Text(
                                    DateFormat('HH:mm:ss').format(log.timestamp.toDate()),
                                    style: TextStyle(fontSize: 11, color: Theme.of(context).disabledColor, fontWeight: FontWeight.w700),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Text(log.message, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500, height: 1.5)),

                              if (log.photoUrl != null && log.photoUrl!.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 16),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(12),
                                    child: Image.network(
                                      log.photoUrl!,
                                      fit: BoxFit.cover,
                                      width: double.infinity,
                                      height: 200,
                                      loadingBuilder: (ctx, child, progress) {
                                        if (progress == null) return child;
                                        return const SizedBox(height: 200, child: Center(child: CircularProgressIndicator()));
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
