import 'package:material_ui/material_ui.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/themes/app_theme.dart';
import 'package:skulhub/models/marketplace/competition/competition_stage_model.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/models/marketplace/competition/competition_stage_result_model.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/config/routes/app_url.dart';

import '../controllers/competition_stage_stream_controller.dart';

class CompetitionStageStreamScreen extends StatefulWidget {
  final String competitionId;
  final String stageId;

  const CompetitionStageStreamScreen({super.key, required this.competitionId, required this.stageId});

  @override
  State<CompetitionStageStreamScreen> createState() => _CompetitionStageStreamScreenState();
}

class _CompetitionStageStreamScreenState extends State<CompetitionStageStreamScreen> {
  late final CompetitionStageStreamController controller;

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _scaffoldBg => Theme.of(context).scaffoldBackgroundColor;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _primaryColor => Theme.of(context).primaryColor;
  Color get _textMain => Theme.of(context).colorScheme.onSurface;
  Color get _textSub => Theme.of(context).colorScheme.onSurface.withOpacity(0.5);
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.08) : Theme.of(context).dividerColor.withOpacity(0.1);
  Color get _trackBgColor => _isDark ? const Color(0xFF27272A) : Colors.grey.shade200;
  Color get _successColor => AppTheme.green;

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      CompetitionStageStreamController(competitionId: widget.competitionId, stageId: widget.stageId),
      tag: 'stream_${widget.stageId}',
    );
  }

  @override
  void dispose() {
    Get.delete<CompetitionStageStreamController>(tag: 'stream_${widget.stageId}');
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = ResponsiveBuilder.isDesktop(context);

    return Scaffold(
      backgroundColor: _scaffoldBg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        iconTheme: IconThemeData(color: _textMain),
        leading: IconButton(
          onPressed: () => AppRoutes.goBack(
            context: context,
            backRoute: '${AppUrl.explore}/competition-stage?compId=${widget.competitionId}&stageId=${widget.stageId}',
          ),
          icon: const Icon(Remix.arrow_left_s_line, size: 22),
        ),
        title: Obx(() {
          if (controller.isLoading.value) return const SizedBox.shrink();
          return Text(
            controller.stage.value?.title ?? 'LIVE MONITORING',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, letterSpacing: 0.5, color: _textMain),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          );
        }),
        actions: [
          Obx(() {
            if (controller.isLoading.value || controller.stage.value == null) {
              return const SizedBox.shrink();
            }
            if (controller.isSharing.value) {
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Center(
                  child: SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: _primaryColor,
                    ),
                  ),
                ),
              );
            }
            return IconButton(
              onPressed: () => controller.shareStream(context),
              icon: Icon(Remix.share_line, size: 20, color: _textMain),
              tooltip: 'Bagikan Live Stream',
            );
          }),
          const SizedBox(width: 8),
        ],
      ),
      body: Obx(() {
        if (controller.isLoading.value) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const LoadingAnimationWidget(),
                const SizedBox(height: 16),
                Text(
                  AppHelper.translate("satellite_data_sync"),
                  style: TextStyle(color: _textSub, fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: 1.0),
                ),
              ],
            ),
          );
        }

        final arenaGroups = controller.arenaGroups;
        final stageData = controller.stage.value;
        final isTeam = stageData?.isTeamBased == true;
        final isMultiplayer = stageData?.isMultiplayer == true;

        String dynamicScoreLabel = 'PTS';
        if (isTeam) {
          final scoringMethod = stageData?.teamScoringMethod;
          if (scoringMethod == TeamScoringMethod.sum) {
            dynamicScoreLabel = 'PTS (SUM)';
          } else if (scoringMethod == TeamScoringMethod.highest) {
            dynamicScoreLabel = 'PTS (MAX)';
          } else {
            dynamicScoreLabel = 'PTS (AVG)';
          }
        }

        Widget contentSliver;

        if (controller.totalActiveRacers == 0) {
          contentSliver = SliverFillRemaining(
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Remix.bar_chart_box_line, size: 40, color: _textSub.withOpacity(0.3)),
                  const SizedBox(height: 12),
                  Text(
                    'Belum ada data analitik yang tersedia.',
                    style: TextStyle(fontSize: 12, color: _textSub, fontWeight: FontWeight.w500),
                  ),
                ],
              ),
            ),
          );
        } else if (isMultiplayer) {
          contentSliver = SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            sliver: SliverList.builder(
              itemCount: arenaGroups.length,
              itemBuilder: (context, index) {
                final group = arenaGroups[index];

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
                                      group.roomName.toUpperCase(),
                                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: _textMain, letterSpacing: 0.5),
                                    ),
                                    Text(
                                      '${group.racers.length} KOMBATAN AKTIF',
                                      style: TextStyle(fontSize: 9, fontWeight: FontWeight.w600, color: _textSub, letterSpacing: 1.0),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),

                          if (group.racers.isEmpty)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              child: Center(
                                child: Text(AppHelper.translate("combatant_not_entered"), style: TextStyle(color: _textSub, fontSize: 12)),
                              ),
                            )
                          else
                            ...group.racers.map((racer) {
                              return SmoothRankShift(
                                key: ValueKey('${group.roomId}_${racer.id}'),
                                currentRank: racer.rank,
                                previousRank: racer.previousRank,
                                child: _ExpandableStreamCard(
                                  racer: racer,
                                  isTeam: isTeam,
                                  scoreLabel: dynamicScoreLabel,
                                ),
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
        } else {
          final racers = arenaGroups.isNotEmpty ? arenaGroups.first.racers : [];

          contentSliver = SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            sliver: SliverList.builder(
              itemCount: racers.length,
              itemBuilder: (context, index) {
                final racer = racers[index];
                return SmoothRankShift(
                  key: ValueKey(racer.id),
                  currentRank: racer.rank,
                  previousRank: racer.previousRank,
                  child: _ExpandableStreamCard(
                    racer: racer,
                    isTeam: isTeam,
                    scoreLabel: dynamicScoreLabel,
                  ),
                );
              },
            ),
          );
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
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                _buildMinimalistLiveBadge(),
                                const SizedBox(width: 8),
                                Text(
                                  AppHelper.translate("live_telemetry"),
                                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _textSub),
                                ),
                              ],
                            ),
                            Text(
                              '${controller.totalActiveRacers} ${isTeam ? "Regu" : "Peserta"}',
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _textMain),
                            ),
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

  Widget _buildMinimalistLiveBadge() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: const BoxDecoration(color: AppTheme.red, shape: BoxShape.circle),
        ).animate(onPlay: (c) => c.repeat(reverse: true)).fade(duration: 800.ms),
        const SizedBox(width: 6),
        const Text(
          'Active',
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppTheme.red, fontStyle: FontStyle.italic),
        ),
      ],
    );
  }
}

// =========================================================================
// WIDGET CARD EXPANDABLE (MENAMPILKAN ANGGOTA JIKA REGU)
// =========================================================================
class _ExpandableStreamCard extends StatefulWidget {
  final StreamRacer racer;
  final bool isTeam;
  final String scoreLabel;

  const _ExpandableStreamCard({
    Key? key,
    required this.racer,
    required this.isTeam,
    required this.scoreLabel,
  }) : super(key: key);

  @override
  State<_ExpandableStreamCard> createState() => _ExpandableStreamCardState();
}

class _ExpandableStreamCardState extends State<_ExpandableStreamCard> {
  bool _isExpanded = false;

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _scaffoldBg => Theme.of(context).scaffoldBackgroundColor;
  Color get _primaryColor => Theme.of(context).primaryColor;
  Color get _textMain => Theme.of(context).colorScheme.onSurface;
  Color get _textSub => Theme.of(context).colorScheme.onSurface.withOpacity(0.5);
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.08) : Theme.of(context).dividerColor.withOpacity(0.1);
  Color get _trackBgColor => _isDark ? const Color(0xFF27272A) : Colors.grey.shade200;
  Color get _successColor => AppTheme.green;

  @override
  Widget build(BuildContext context) {
    final data = widget.racer;
    final bool isCompleted = data.status == StageResultStatus.submitted || data.status == StageResultStatus.auto_submitted;
    final Color statusColor = isCompleted ? _successColor : _primaryColor;

    Color rankColor = _textSub.withOpacity(0.5);
    if (data.rank == 1) {
      rankColor = const Color(0xFFD4AF37);
    } else if (data.rank == 2) {
      rankColor = const Color(0xFFC0C0C0);
    } else if (data.rank == 3) {
      rankColor = const Color(0xFFCD7F32);
    } else if (data.rank <= 10) {
      rankColor = _textMain;
    }

    final int time = data.timeSpentSeconds;
    final String timeStr = '${(time ~/ 60).toString().padLeft(2, '0')}:${(time % 60).toString().padLeft(2, '0')}';

    final isDesktop = ResponsiveBuilder.isDesktop(context);
    final Color itemCardBg = isDesktop ? _scaffoldBg : (_isDark ? const Color(0xFF27272A) : Colors.white);

    final bool hasMembers = widget.isTeam && data.members != null && data.members!.isNotEmpty;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: itemCardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor),
        boxShadow: [if (!_isDark) BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Column(
        children: [
          InkWell(
            onTap: hasMembers ? () => setState(() => _isExpanded = !_isExpanded) : null,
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
                      if (!widget.isTeam) ...[
                        CircleAvatar(
                          radius: 18,
                          backgroundColor: _borderColor,
                          backgroundImage: (data.avatarUrl.isNotEmpty) ? NetworkImage(data.avatarUrl) : null,
                          child: (data.avatarUrl.isEmpty) ? Icon(Remix.user_line, size: 16, color: _textSub) : null,
                        ),
                        const SizedBox(width: 14),
                      ],
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              data.name,
                              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: _textMain),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Icon(Remix.timer_line, size: 12, color: _textSub),
                                const SizedBox(width: 4),
                                Text(
                                  timeStr,
                                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: _textSub, fontFamily: 'monospace'),
                                ),
                                const SizedBox(width: 12),
                                Icon(Remix.file_list_2_line, size: 12, color: _textSub),
                                const SizedBox(width: 4),
                                Text(
                                  '${data.answeredCount}/${data.totalCount}',
                                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: _textSub),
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
                      const SizedBox(width: 16),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            data.score.toStringAsFixed(1),
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: _textMain, letterSpacing: -0.5),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            widget.scoreLabel,
                            style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: _textSub, letterSpacing: 0.5),
                          ),
                        ],
                      ),
                      if (hasMembers) ...[
                        const SizedBox(width: 12),
                        Icon(_isExpanded ? Remix.arrow_up_s_line : Remix.arrow_down_s_line, color: _textSub, size: 20),
                      ],
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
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
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeInOutCubic,
            child: (!_isExpanded || !hasMembers)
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
                        ...data.members!.map((m) {
                          final int mTime = m.timeSpentSeconds;
                          final String mTimeStr = '${(mTime ~/ 60).toString().padLeft(2, '0')}:${(mTime % 60).toString().padLeft(2, '0')}';
                          final Color mStatusCol = m.progress >= 1.0 ? _successColor : _primaryColor;

                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8.0),
                            child: Row(
                              children: [
                                CircleAvatar(
                                  radius: 12,
                                  backgroundColor: _borderColor,
                                  backgroundImage: (m.avatarUrl.isNotEmpty) ? NetworkImage(m.avatarUrl) : null,
                                  child: (m.avatarUrl.isEmpty) ? Icon(Remix.user_line, size: 10, color: _textSub) : null,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  flex: 2,
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        m.name,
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
// STATEFUL PROGRESS BAR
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

// =========================================================================
// CUSTOM PAINTER: PROFESSIONAL ANALYTICAL TRACK
// =========================================================================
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
