import 'dart:ui';

import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/models/marketplace/competition/competition_participant_model.dart';
import 'package:skulhub/models/marketplace/competition/competition_stage_model.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import 'stage_leaderboard_controller.dart';

class StageLeaderboardComponent extends StatefulWidget {
  final String competitionId;
  final String stageId;

  const StageLeaderboardComponent({super.key, required this.competitionId, required this.stageId});

  @override
  State<StageLeaderboardComponent> createState() => _StageLeaderboardComponentState();
}

class _StageLeaderboardComponentState extends State<StageLeaderboardComponent> {
  late final StageLeaderboardController controller;

  Color get _primaryColor => Theme.of(context).primaryColor;
  final Color _rank1Color = const Color(0xFFF4C430);
  final Color _rank2Color = const Color(0xFF9E9E9E);
  final Color _rank3Color = const Color(0xFFCD7F32);

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _scaffoldBg => Theme.of(context).scaffoldBackgroundColor;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.05) : Theme.of(context).dividerColor.withOpacity(0.08);
  Color get _textMain => Theme.of(context).colorScheme.onSurface;
  Color get _textSub => Theme.of(context).colorScheme.onSurface.withOpacity(0.6);

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      StageLeaderboardController(competitionId: widget.competitionId, stageId: widget.stageId),
      tag: 'lb_${widget.stageId}',
    );
  }

  @override
  void dispose() {
    Get.delete<StageLeaderboardController>(tag: 'lb_${widget.stageId}');
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      if (controller.isLoading.value) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(40),
            child: CircularProgressIndicator(color: _primaryColor),
          ),
        );
      }

      final allParticipants = controller.leaderboard.toList();

      if (allParticipants.isEmpty) {
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(shape: BoxShape.circle, color: _primaryColor.withOpacity(0.05)),
                child: Icon(Remix.radar_line, size: 48, color: _primaryColor.withOpacity(0.5)),
              ),
              const SizedBox(height: 20),
              Text(
                AppHelper.translate("awaiting_combat_data"),
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: _textSub, letterSpacing: 1.0),
              ),
              const SizedBox(height: 8),
              Text(AppHelper.translate("no_battlefield_data"), style: TextStyle(fontSize: 12, color: _textSub)),
            ],
          ),
        );
      }

      final isTeamBased = controller.stage.value?.isTeamBased ?? false;
      final isMultiplayer = controller.stage.value?.isMultiplayer ?? false;
      final topParticipants = allParticipants.take(3).toList();

      return CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          if (topParticipants.isNotEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(top: 48, bottom: 24),
                child: _buildGlassyPodium(topParticipants, isTeamBased, isMultiplayer),
              ),
            ),

          if (allParticipants.isNotEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
                child: Row(
                  children: [
                    Icon(Remix.bar_chart_box_line, color: _primaryColor, size: 18),
                    const SizedBox(width: 8),
                    Text(
                      AppHelper.translate("global_rankings"),
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 1.0, color: _textMain),
                    ),
                    const SizedBox(width: 16),
                    Expanded(child: Container(height: 1, color: _borderColor)),
                  ],
                ),
              ),
            ),

          if (allParticipants.isNotEmpty)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final p = allParticipants[index];
                    final isMe = !isTeamBased && p.userId == controller.userId;
                    final actualRank = index + 1;

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10.0),
                      child: _buildLeaderboardRow(p, actualRank, isMe, isTeamBased, isMultiplayer),
                    );
                  },
                  childCount: allParticipants.length,
                ),
              ),
            ),
        ],
      );
    });
  }

  Widget _buildGlassyPodium(List<CompetitionParticipantModel> topParticipants, bool isTeamBased, bool isMultiplayer) {
    CompetitionParticipantModel? rank1 = topParticipants.isNotEmpty ? topParticipants[0] : null;
    CompetitionParticipantModel? rank2 = topParticipants.length > 1 ? topParticipants[1] : null;
    CompetitionParticipantModel? rank3 = topParticipants.length > 2 ? topParticipants[2] : null;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (rank2 != null) _build3DPillar(rank2, 2, _rank2Color, 120, isTeamBased, isMultiplayer),
        if (rank2 != null) const SizedBox(width: 8),
        if (rank1 != null) _build3DPillar(rank1, 1, _rank1Color, 160, isTeamBased, isMultiplayer),
        if (rank3 != null) const SizedBox(width: 8),
        if (rank3 != null) _build3DPillar(rank3, 3, _rank3Color, 90, isTeamBased, isMultiplayer),
      ],
    );
  }

  Widget _build3DPillar(CompetitionParticipantModel p, int rank, Color color, double height, bool isTeamBased, bool isMultiplayer) {
    final primaryName = isTeamBased ? (p.schoolName ?? 'Squad Unknown') : (p.name ?? 'Operative');
    final double fixedWidth = rank == 1 ? 110.0 : 90.0;

    IconData modeIcon = Remix.user_4_fill;
    if (isTeamBased)
      modeIcon = Remix.shield_star_fill;
    else if (isMultiplayer)
      modeIcon = Remix.sword_fill;

    return GestureDetector(
      onTap: () => _showLeaderboardDetailDialog(p, rank, isTeamBased, isMultiplayer),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          if (rank == 1)
            Padding(
              padding: const EdgeInsets.only(bottom: 12.0),
              child: Icon(Remix.vip_crown_fill, color: color, size: 36),
            ),

          Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.bottomCenter,
            children: [
              Container(
                width: rank == 1 ? 68 : 56,
                height: rank == 1 ? 68 : 56,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _cardBg,
                  border: Border.all(color: color.withOpacity(0.5), width: 2),
                  boxShadow: [BoxShadow(color: color.withOpacity(0.15), blurRadius: 15, spreadRadius: 2)],
                  image: (p.avatarUrl != null && p.avatarUrl!.isNotEmpty) ? DecorationImage(image: NetworkImage(p.avatarUrl!), fit: BoxFit.cover) : null,
                ),
                child: (p.avatarUrl == null || p.avatarUrl!.isEmpty) ? Icon(modeIcon, size: rank == 1 ? 32 : 24, color: color.withOpacity(0.8)) : null,
              ),
              Positioned(
                bottom: -8,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [BoxShadow(color: color.withOpacity(0.3), blurRadius: 8, offset: const Offset(0, 4))],
                  ),
                  child: Text(
                    '$rank',
                    style: const TextStyle(fontSize: 11, color: Colors.white, fontWeight: FontWeight.w900),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4.0),
            child: SizedBox(
              width: fixedWidth,
              child: Text(
                primaryName.split(' ').first,
                style: TextStyle(fontSize: rank == 1 ? 12 : 11, fontWeight: FontWeight.w700, color: _textMain),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
          const SizedBox(height: 10),

          SizedBox(
            width: fixedWidth,
            height: height,
            child: Stack(
              children: [
                ClipPath(
                  clipper: _PodiumClipper(),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                    child: CustomPaint(
                      size: Size(fixedWidth, height),
                      painter: _SoftPodiumPainter(color: color, isDark: _isDark),
                    ),
                  ),
                ),
                Center(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 20),
                    child: Text(
                      '$rank',
                      style: TextStyle(
                        fontSize: rank == 1 ? 56 : 42,
                        fontWeight: FontWeight.w900,
                        color: Colors.white.withOpacity(0.9),
                        shadows: [Shadow(color: Colors.black.withOpacity(0.1), blurRadius: 10, offset: const Offset(0, 2))],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLeaderboardRow(CompetitionParticipantModel p, int rank, bool isMe, bool isTeamBased, bool isMultiplayer) {
    final primaryName = isTeamBased ? (p.schoolName ?? 'Squad Unknown') : (p.name ?? 'Operative');
    final score = p.accumulativeScore ?? 0.0;

    final int timeSecs = p.stageLogs?.firstWhereOrNull((l) => l.stageId == widget.stageId)?.completionTimeSeconds ?? 0;
    final String timeStr = '${(timeSecs ~/ 60).toString().padLeft(2, '0')}:${(timeSecs % 60).toString().padLeft(2, '0')}';

    Color rankColor = _borderColor;
    if (rank == 1)
      rankColor = _rank1Color;
    else if (rank == 2)
      rankColor = _rank2Color;
    else if (rank == 3)
      rankColor = _rank3Color;
    else if (isMe)
      rankColor = _primaryColor;

    String modeLabel = "Solo Operative";
    IconData modeIcon = Remix.user_smile_line;
    if (isTeamBased) {
      modeLabel = "Squad";
      modeIcon = Remix.shield_star_line;
    } else if (isMultiplayer) {
      modeLabel = "Combatant";
      modeIcon = Remix.sword_line;
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _showLeaderboardDetailDialog(p, rank, isTeamBased, isMultiplayer),
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: isMe ? _primaryColor.withOpacity(0.05) : _cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: isMe ? _primaryColor.withOpacity(0.3) : _borderColor),
            boxShadow: [if (!_isDark && !isMe) BoxShadow(color: Colors.black.withOpacity(0.01), blurRadius: 10, offset: const Offset(0, 4))],
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: rank <= 3 ? rankColor.withOpacity(0.1) : _scaffoldBg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: rank <= 3 ? rankColor.withOpacity(0.3) : _borderColor),
                ),
                child: Center(
                  child: Text(
                    rank < 10 ? '0$rank' : '$rank',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: rank <= 3 ? rankColor : _textSub,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 14),

              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _scaffoldBg,
                  border: Border.all(color: isMe ? _primaryColor.withOpacity(0.5) : _borderColor, width: 1.5),
                  image: (p.avatarUrl != null && p.avatarUrl!.isNotEmpty) ? DecorationImage(image: NetworkImage(p.avatarUrl!), fit: BoxFit.cover) : null,
                ),
                child: (p.avatarUrl == null || p.avatarUrl!.isEmpty) ? Icon(modeIcon, size: 20, color: _textSub) : null,
              ),
              const SizedBox(width: 14),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            primaryName,
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: isMe ? _primaryColor : _textMain),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (isMe) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(color: _primaryColor, borderRadius: BorderRadius.circular(4)),
                            child: Text(
                              AppHelper.translate("you_caps"),
                              style: TextStyle(fontSize: 8, fontWeight: FontWeight.w800, color: Colors.white, letterSpacing: 0.5),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(modeIcon, size: 10, color: _textSub),
                        const SizedBox(width: 4),
                        Text(
                          modeLabel,
                          style: TextStyle(fontSize: 10, fontWeight: FontWeight.w500, color: _textSub),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),

              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: isMe ? _primaryColor.withOpacity(0.1) : _scaffoldBg,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: isMe ? _primaryColor.withOpacity(0.2) : _borderColor),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          score.toStringAsFixed(score.truncateToDouble() == score ? 0 : 1),
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: isMe ? _primaryColor : _textMain),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          AppHelper.translate("pts_caps"),
                          style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: isMe ? _primaryColor : _textSub),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Icon(Remix.timer_line, size: 10, color: _textSub),
                      const SizedBox(width: 4),
                      Text(
                        timeStr,
                        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w500, color: _textSub),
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

  void _showLeaderboardDetailDialog(CompetitionParticipantModel p, int rank, bool isTeamBased, bool isMultiplayer) {
    final primaryName = isTeamBased ? (p.schoolName ?? 'Squad Unknown') : (p.name ?? 'Operative');
    final score = p.accumulativeScore ?? 0.0;
    final stage = controller.stage.value!;
    final isMobile = MediaQuery.of(context).size.width < 600;

    String modeLabel = "Solo Operative";
    if (isTeamBased)
      modeLabel = "Squad Performance";
    else if (isMultiplayer)
      modeLabel = AppHelper.translate("arena_combatant");

    showDialog(
      context: context,
      builder: (ctx) {
        return Center(
          child: Material(
            color: Colors.transparent,
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
              child: Container(
                width: 340,
                padding: EdgeInsets.all(isMobile ? 20 : 28),
                decoration: BoxDecoration(
                  color: _cardBg,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: _primaryColor.withOpacity(0.3), width: 1.5),
                  boxShadow: [BoxShadow(color: _primaryColor.withOpacity(0.1), blurRadius: 40, spreadRadius: 5)],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: _primaryColor.withOpacity(0.1),
                            border: Border.all(color: _primaryColor.withOpacity(0.2)),
                          ),
                          child: Center(
                            child: Text(
                              '#$rank',
                              style: TextStyle(fontWeight: FontWeight.w900, color: _primaryColor, fontSize: 18),
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                primaryName,
                                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: _textMain, letterSpacing: -0.2),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                modeLabel,
                                style: TextStyle(fontSize: 11, color: _textSub, fontWeight: FontWeight.w500),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    Divider(height: 32, color: _borderColor),

                    if (!isTeamBased) ...[
                      _buildDetailRow(AppHelper.translate("combat_score"), '${score.toStringAsFixed(score.truncateToDouble() == score ? 0 : 1)} %'),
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
                        child: Text(AppHelper.translate("dismiss"), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, letterSpacing: 1.0)),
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
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(AppHelper.translate("calculation_formula"), style: TextStyle(fontSize: 12, color: _textSub)),
            Text(
              methodStr,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: _primaryColor),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(AppHelper.translate("final_squad_score"), style: TextStyle(fontSize: 12, color: _textSub)),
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
            Text(AppHelper.translate("total_squad_time"), style: TextStyle(fontSize: 12, color: _textSub)),
            Text(
              totalTimeStr,
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: _textMain),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: _borderColor.withOpacity(0.05), borderRadius: BorderRadius.circular(12)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Operative Contributions:',
                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: _textSub, letterSpacing: 0.5),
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

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(fontSize: 12, color: _textSub)),
          Text(
            value,
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: _textMain),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// CUSTOM PAINTERS & CLIPPERS FOR SOFT 3D GLASSY PODIUM
// ============================================================================

class _PodiumClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final path = Path();
    final double w = size.width;
    final double h = size.height;
    final double yOffset = 20.0;
    final double inset = 15.0;

    path.moveTo(inset, 0);
    path.lineTo(w - inset, 0);
    path.lineTo(w, yOffset);
    path.lineTo(w, h);
    path.lineTo(0, h);
    path.lineTo(0, yOffset);
    path.close();
    return path;
  }

  @override
  bool shouldReclip(CustomClipper<Path> oldClipper) => false;
}

class _SoftPodiumPainter extends CustomPainter {
  final Color color;
  final bool isDark;

  _SoftPodiumPainter({required this.color, required this.isDark});

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    final double yOffset = 20.0;
    final double inset = 15.0;

    // 1. Draw Background Body (Front Face)
    final frontPath = Path()
      ..moveTo(0, yOffset)
      ..lineTo(w, yOffset)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          color.withOpacity(0.3),
          color.withOpacity(0.02),
        ],
      ).createShader(Rect.fromLTWH(0, yOffset, w, h));

    canvas.drawPath(frontPath, fillPaint);

    // 2. Draw Top Isometric Face
    final topPath = Path()
      ..moveTo(inset, 0)
      ..lineTo(w - inset, 0)
      ..lineTo(w, yOffset)
      ..lineTo(0, yOffset)
      ..close();

    final topPaint = Paint()..color = color.withOpacity(0.6);
    canvas.drawPath(topPath, topPaint);

    // 3. Soft Borders
    final solidBorderPaint = Paint()
      ..color = color.withOpacity(0.5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    canvas.drawPath(frontPath, solidBorderPaint);
    canvas.drawPath(topPath, solidBorderPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
