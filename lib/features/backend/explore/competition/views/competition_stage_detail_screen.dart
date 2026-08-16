import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/features/backend/explore/competition/views/competition_participant_management_screen.dart';
import 'package:skulhub/models/marketplace/competition/competition_participant_model.dart';
import 'package:skulhub/models/marketplace/competition/competition_stage_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import '../controllers/competition_stage_detail_controller.dart';
import 'competition_monitoring_screen.dart';
import 'team_lobby_bottom_sheet.dart';
import 'room_lobby_bottom_sheet.dart';

// 🔹 IMPORT KEDUA SCREEN MANAGEMENT BARU
import 'competition_team_management_screen.dart';
import 'competition_room_management_screen.dart';

class CompetitionStageDetailScreen extends StatefulWidget {
  final String competitionId;
  final String stageId;

  const CompetitionStageDetailScreen({super.key, required this.competitionId, required this.stageId});

  @override
  State<CompetitionStageDetailScreen> createState() => _CompetitionStageDetailScreenState();
}

class _CompetitionStageDetailScreenState extends State<CompetitionStageDetailScreen> with SingleTickerProviderStateMixin {
  late final CompetitionStageDetailController controller;
  late TabController _tabController;
  Timer? _countdownTimer;

  final Color _primaryColor = const Color(0xFF6A82FB);
  final Color _secondaryColor = const Color(0xFFFC5C7D);
  final Color _tealColor = const Color(0xFF11998e);
  final Color _cyanColor = const Color(0xFF00B4DB);
  final Color _purpleColor = const Color(0xFFA17AF2);
  final Color _accentColor = const Color(0xFFE56A63);
  final Color _warningColor = const Color(0xFFFF9966);

  final Color _rank1Color = const Color(0xFFF9AC53);
  final Color _rank2Color = const Color(0xFF9E9E9E);
  final Color _rank3Color = const Color(0xFFD28F5A);

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => _isDark ? const Color(0xFF262837) : Colors.white;
  Color get _scaffoldBg => _isDark ? const Color(0xFF1A1C28) : const Color(0xFFF4F7FC);
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.05) : Theme.of(context).dividerColor.withOpacity(0.08);
  Color get _textMain => Theme.of(context).colorScheme.onSurface;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    controller = Get.put(
      CompetitionStageDetailController(competitionId: widget.competitionId, stageId: widget.stageId),
      tag: widget.stageId,
    );

    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _tabController.dispose();
    Get.delete<CompetitionStageDetailController>(tag: widget.stageId);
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

  void _showFuturisticInfoDialog(String title, String content, IconData icon, Color neonColor) {
    final isMobile = MediaQuery.of(context).size.width < 600;

    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Dismiss',
      transitionDuration: const Duration(milliseconds: 350),
      pageBuilder: (context, animation, secondaryAnimation) {
        return Center(
          child: Material(
            color: Colors.transparent,
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
              child: Container(
                width: 340,
                padding: EdgeInsets.all(isMobile ? 20 : 28),
                decoration: BoxDecoration(
                  color: _isDark ? const Color(0xFF1A1C28).withOpacity(0.75) : Colors.white.withOpacity(0.85),
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(color: neonColor.withOpacity(0.3), width: 1.5),
                  boxShadow: [BoxShadow(color: neonColor.withOpacity(0.15), blurRadius: 40, spreadRadius: 5)],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: neonColor.withOpacity(0.1),
                        boxShadow: [BoxShadow(color: neonColor.withOpacity(0.2), blurRadius: 20)],
                      ),
                      child: Icon(icon, color: neonColor, size: 36),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: _isDark ? Colors.white : Colors.black87, letterSpacing: 1.0),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      content,
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12, color: _isDark ? Colors.white70 : Colors.grey.shade700, height: 1.6),
                    ),
                    const SizedBox(height: 32),
                    SizedBox(
                      width: double.infinity,
                      height: 44,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: neonColor,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shadowColor: neonColor.withOpacity(0.4),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        onPressed: () => Navigator.pop(context),
                        child: const Text('ACKNOWLEDGE', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 11, letterSpacing: 1.0)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
      transitionBuilder: (context, animation, secondaryAnimation, child) {
        return FadeTransition(
          opacity: animation,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.9, end: 1.0).animate(CurvedAnimation(parent: animation, curve: Curves.easeOutQuart)),
            child: child,
          ),
        );
      },
    );
  }

  Widget _buildLabelWithFuturisticInfo(String label, String infoTitle, String infoDesc, IconData icon, Color neonColor) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: 0.5, color: Colors.grey),
        ),
        const SizedBox(width: 8),
        InkWell(
          onTap: () => _showFuturisticInfoDialog(infoTitle, infoDesc, icon, neonColor),
          borderRadius: BorderRadius.circular(50),
          child: Icon(Remix.information_line, size: 14, color: _primaryColor.withOpacity(0.8)),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = ResponsiveBuilder.isDesktop(context);

    return Scaffold(
      backgroundColor: _scaffoldBg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        iconTheme: IconThemeData(color: _isDark ? Colors.white : Colors.black87),
        leading: IconButton(
          icon: const Icon(Remix.arrow_left_s_line, size: 22),
          onPressed: () => context.pop(),
        ),
        title: Text(
          'MISSION HUB',
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 1.5, color: _isDark ? Colors.white : Colors.black87),
        ),
      ),
      body: Obx(() {
        if (controller.isLoading.value) return const Center(child: LoadingAnimationWidget());
        if (controller.stage.value == null) return const Center(child: Text('Stage data corrupted.', style: TextStyle(fontSize: 13)));

        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1000),
            child: Container(
              margin: EdgeInsets.symmetric(horizontal: isDesktop ? 24 : 0),
              decoration: BoxDecoration(
                color: _cardBg,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                boxShadow: [if (isDesktop && !_isDark) BoxShadow(color: _primaryColor.withOpacity(0.05), blurRadius: 30, offset: const Offset(0, 10))],
              ),
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                child: CustomScrollView(
                  physics: const BouncingScrollPhysics(),
                  slivers: [
                    SliverToBoxAdapter(
                      child: _buildStageHeaderTop(),
                    ),
                    SliverPersistentHeader(
                      pinned: true,
                      delegate: _SliverAppBarDelegate(
                        TabBar(
                          controller: _tabController,
                          labelColor: _primaryColor,
                          unselectedLabelColor: Theme.of(context).disabledColor,
                          indicatorColor: _primaryColor,
                          dividerColor: _borderColor,
                          labelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                          unselectedLabelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
                          tabs: const [
                            Tab(text: 'Briefing'),
                            Tab(text: 'Live Leaderboard'),
                          ],
                        ),
                        _cardBg,
                      ),
                    ),
                    SliverFillRemaining(
                      child: TabBarView(
                        controller: _tabController,
                        physics: const NeverScrollableScrollPhysics(),
                        children: [
                          _buildBriefingTab(),
                          _buildLeaderboardTab(),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }),
    );
  }

  Widget _buildStageHeaderTop() {
    final stage = controller.stage.value!;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 32.0),
      child: Column(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: _primaryColor.withOpacity(0.1),
              border: Border.all(color: _primaryColor.withOpacity(0.2), width: 1.5),
              boxShadow: [BoxShadow(color: _primaryColor.withOpacity(0.15), blurRadius: 20, spreadRadius: 2)],
              image: (stage.imageUrl != null && stage.imageUrl!.isNotEmpty) ? DecorationImage(image: NetworkImage(stage.imageUrl!), fit: BoxFit.cover) : null,
            ),
            child: (stage.imageUrl == null || stage.imageUrl!.isEmpty) ? Icon(Remix.radar_line, color: _primaryColor.withOpacity(0.8), size: 28) : null,
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(color: _primaryColor.withOpacity(0.1), borderRadius: BorderRadius.circular(4)),
            child: Text(
              'STAGE 0${stage.stageOrder}',
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: _primaryColor, letterSpacing: 0.5),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            stage.title ?? 'Unknown Stage',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600, letterSpacing: -0.3),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildBriefingTab() {
    final stage = controller.stage.value!;
    final isMobile = MediaQuery.of(context).size.width < 600;

    return SingleChildScrollView(
      padding: EdgeInsets.symmetric(horizontal: isMobile ? 16 : 24, vertical: isMobile ? 24 : 32),
      physics: const BouncingScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSquadCardWrapper(),
          _buildArenaCardWrapper(),
          _buildArenaVSPanel(),

          const Text(
            'MISSION OBJECTIVE',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: 1.0, color: Colors.grey),
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: EdgeInsets.all(isMobile ? 16 : 20),
            decoration: BoxDecoration(
              color: _isDark ? const Color(0xFF1E1E1E) : Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: _borderColor),
              boxShadow: [if (!_isDark) BoxShadow(color: _primaryColor.withOpacity(0.03), blurRadius: 20, offset: const Offset(0, 8))],
            ),
            child: Text(
              stage.description ?? 'Awaiting protocol assignment. Standby.',
              style: TextStyle(fontSize: 13, color: _isDark ? Colors.white70 : Colors.black87, height: 1.6),
            ),
          ),

          const SizedBox(height: 32),
          _buildQuickParameterMenu(),

          const SizedBox(height: 48),
          Center(child: _buildMissionStatusPanel()),

          // 🔹 PANEL ADMINISTRASI & MONITORING DITAMBAHKAN DI SINI
          const SizedBox(height: 48),
          Text(
            'ADMINISTRATION & MONITORING',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: 1.0, color: Theme.of(context).disabledColor),
          ),
          const SizedBox(height: 16),

          Column(
            children: [
              DynamicButton(
                onTap: () => AppRoutes.pushScreen(
                  context: context,
                  child: CompetitionMonitoringScreen(
                    stageId: widget.stageId,
                    competitionId: widget.competitionId,
                  ),
                ),
                builder: (isHovered) {
                  return const Text('Monitor Stage', style: TextStyle(fontSize: 13, color: Colors.white));
                },
              ),
              const SizedBox(height: 12),
              DynamicButton(
                onTap: () => AppRoutes.pushScreen(
                  context: context,
                  child: CompetitionParticipantManagementScreen(
                    stageId: widget.stageId,
                    competitionId: widget.competitionId,
                  ),
                ),
                builder: (isHovered) {
                  return const Text('Manage Participant', style: TextStyle(fontSize: 13, color: Colors.white));
                },
              ),

              // 🔹 DIBUKA SEMENTARA UNTUK TESTING (BISA DI-UNCOMMENT NANTINYA: if (stage.isTeamBased == true))
              const SizedBox(height: 12),
              DynamicButton(
                onTap: () => AppRoutes.pushScreen(
                  context: context,
                  child: CompetitionTeamManagementScreen(
                    stageId: widget.stageId,
                    competitionId: widget.competitionId,
                  ),
                ),
                builder: (isHovered) {
                  return const Text('Manage Team', style: TextStyle(fontSize: 13, color: Colors.white));
                },
              ),

              // 🔹 DIBUKA SEMENTARA UNTUK TESTING (BISA DI-UNCOMMENT NANTINYA: if (stage.isMultiplayer == true))
              const SizedBox(height: 12),
              DynamicButton(
                onTap: () => AppRoutes.pushScreen(
                  context: context,
                  child: CompetitionRoomManagementScreen(
                    stageId: widget.stageId,
                    competitionId: widget.competitionId,
                  ),
                ),
                builder: (isHovered) {
                  return const Text('Manage Arena', style: TextStyle(fontSize: 13, color: Colors.white));
                },
              ),
            ],
          ),
          const SizedBox(height: 40),
        ],
      ),
    );
  }

  Widget _buildArenaCardWrapper() {
    final stage = controller.stage.value!;
    final isMultiplayer = stage.isMultiplayer ?? false;
    final roomAssignment = stage.roomAssignmentMethod;
    final isMobile = MediaQuery.of(context).size.width < 600;

    if (!isMultiplayer || roomAssignment != RoomAssignmentMethod.self_select) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildLabelWithFuturisticInfo(
          'ARENA STATUS',
          'Arena Deployment Protocol',
          'Tahapan operasi ini mewajibkan Anda untuk memasuki ruang pertempuran (Arena). Anda dapat membuat arena baru atau bergabung ke arena yang sudah ada menggunakan kode.',
          Remix.sword_line,
          _accentColor,
        ),
        const SizedBox(height: 12),
        Obx(() {
          final participant = controller.currentParticipant.value;
          final log = controller.userStageLog;

          final hasRoom = log != null && log.roomId != null && log.roomId!.isNotEmpty;
          final canInteract = controller.canInteractWithStage;

          if (!hasRoom) {
            return Container(
              width: double.infinity,
              padding: EdgeInsets.all(isMobile ? 12 : 16),
              decoration: BoxDecoration(
                color: _isDark ? const Color(0xFF1E1E1E) : Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: _borderColor),
                boxShadow: [if (!_isDark) BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10, offset: const Offset(0, 4))],
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Theme.of(context).disabledColor.withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Remix.radar_line, color: Theme.of(context).disabledColor, size: 18),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'STANDBY',
                          style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Theme.of(context).disabledColor, letterSpacing: 0.5),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Awaiting Arena Assignment',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _textMain),
                        ),
                      ],
                    ),
                  ),
                  if (canInteract)
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _accentColor,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 0),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      onPressed: () async {
                        final currentParticipantId = participant?.id;
                        if (currentParticipantId == null) return;

                        await showModalBottomSheet(
                          context: context,
                          isScrollControlled: true,
                          backgroundColor: Colors.transparent,
                          builder: (ctx) => RoomLobbyBottomSheet(
                            competitionId: widget.competitionId,
                            stageId: widget.stageId,
                            participantId: currentParticipantId,
                          ),
                        );

                        await controller.fetchCurrentParticipant();
                        await controller.fetchLeaderboard();
                      },
                      child: const Text('DEPLOY', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600)),
                    )
                  else
                    Icon(Remix.lock_2_fill, color: Theme.of(context).disabledColor, size: 20),
                ],
              ),
            );
          }

          return Container(
            padding: EdgeInsets.all(isMobile ? 12 : 16),
            decoration: BoxDecoration(
              color: _accentColor.withOpacity(0.05),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _accentColor.withOpacity(0.3)),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: _accentColor.withOpacity(0.2),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Remix.sword_fill, color: _accentColor, size: 18),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'ARENA DEPLOYED',
                        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: _accentColor, letterSpacing: 0.5),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Room Code: ${log.roomId}',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: _textMain),
                      ),
                    ],
                  ),
                ),
                InkWell(
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: log.roomId!));
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Room Code Copied!'), behavior: SnackBarBehavior.floating));
                  },
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(color: _accentColor, borderRadius: BorderRadius.circular(8)),
                    child: const Icon(Remix.file_copy_line, color: Colors.white, size: 16),
                  ),
                ),
              ],
            ),
          );
        }),
        const SizedBox(height: 32),
      ],
    );
  }

  Widget _buildArenaVSPanel() {
    final stage = controller.stage.value!;
    if (stage.isMultiplayer != true) return const SizedBox.shrink();
    final isMobile = MediaQuery.of(context).size.width < 600;

    return Obx(() {
      final isTeamBased = stage.isTeamBased ?? false;
      final myTeamId = controller.currentStageTeam?.teamId;
      final myUserId = controller.userId;

      double myScore = 0.0;
      String myName = isTeamBased ? (controller.fullCurrentTeam.value?.name ?? 'MY SQUAD') : (controller.currentParticipant.value?.name ?? 'ME');

      double oppScore = 0.0;
      String oppName = 'SCANNING...';

      final lbMe = controller.leaderboard.firstWhereOrNull((p) => isTeamBased ? p.id == myTeamId : p.userId == myUserId);
      if (lbMe != null) myScore = lbMe.accumulativeScore ?? 0.0;

      final opps = controller.leaderboard.where((p) => isTeamBased ? p.id != myTeamId : p.userId != myUserId).toList();
      if (opps.isNotEmpty) {
        final topOpp = opps.first;
        oppScore = topOpp.accumulativeScore ?? 0.0;
        oppName = topOpp.name ?? (isTeamBased ? 'ENEMY SQUAD' : 'ENEMY OP');
      }

      Color statusColor = const Color(0xFFF59E0B);
      String statusText = "STANDBY / TIE";

      if (myScore > oppScore) {
        statusColor = const Color(0xFF10B981);
        statusText = "DOMINATING";
      } else if (myScore < oppScore) {
        statusColor = const Color(0xFFE56A63);
        statusText = "CRITICAL";
      }

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildLabelWithFuturisticInfo(
            'LIVE COMBAT TELEMETRY',
            'Arena Heads-Up Display',
            'Menampilkan perbandingan langsung antara akumulasi skor Anda/Regu Anda dengan lawan terkuat di arena. Indikator Hijau (Unggul), Merah (Tertinggal), Kuning (Seri/Standby).',
            Remix.radar_line,
            statusColor,
          ),
          const SizedBox(height: 12),
          CustomPaint(
            painter: _ArenaVSPainter(color: statusColor, isDark: _isDark),
            child: Container(
              width: double.infinity,
              padding: EdgeInsets.symmetric(horizontal: isMobile ? 16 : 20, vertical: isMobile ? 20 : 24),
              child: Column(
                children: [
                  Text(
                    'ARENA STATUS: $statusText',
                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: statusColor, letterSpacing: 2.0),
                  ),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Text(
                              myName.toUpperCase(),
                              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: _textMain),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              myScore.toStringAsFixed(myScore.truncateToDouble() == myScore ? 0 : 1),
                              style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: _isDark ? Colors.white : Colors.black87),
                            ),
                            Text(
                              'PTS',
                              style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: Theme.of(context).disabledColor),
                            ),
                          ],
                        ),
                      ),

                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: _cardBg,
                          shape: BoxShape.circle,
                          border: Border.all(color: statusColor.withOpacity(0.5), width: 2),
                          boxShadow: [BoxShadow(color: statusColor.withOpacity(0.3), blurRadius: 12)],
                        ),
                        child: Center(
                          child: Text(
                            'VS',
                            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: statusColor, fontStyle: FontStyle.italic),
                          ),
                        ),
                      ),

                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Text(
                              oppName.toUpperCase(),
                              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: _textMain),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              oppScore.toStringAsFixed(oppScore.truncateToDouble() == oppScore ? 0 : 1),
                              style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: _isDark ? Colors.white : Colors.black87),
                            ),
                            Text(
                              'PTS',
                              style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: Theme.of(context).disabledColor),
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
          const SizedBox(height: 32),
        ],
      );
    });
  }

  Widget _buildSquadCardWrapper() {
    final stage = controller.stage.value!;
    final isTeamBased = stage.isTeamBased ?? false;
    final teamAssignment = stage.teamAssignmentMethod;
    final isMobile = MediaQuery.of(context).size.width < 600;

    if (!isTeamBased || teamAssignment != TeamAssignmentMethod.self_select) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildLabelWithFuturisticInfo(
          'SQUAD STATUS',
          'Squad Deployment Protocol',
          'Tahapan operasi ini mewajibkan Anda untuk bergabung dalam sebuah formasi regu tempur (Maksimal ${stage.teamSize ?? 'tak terbatas'} anggota). Anda dapat men-generate kode referensi arena Anda sendiri, atau menyusup menggunakan kode rujukan dari rekan Anda.',
          Remix.team_line,
          _primaryColor,
        ),
        const SizedBox(height: 12),
        Obx(() {
          final participant = controller.currentParticipant.value;
          final currentTeam = controller.currentStageTeam;
          final fullTeam = controller.fullCurrentTeam.value;
          final members = controller.myTeamMembers.toList();

          final hasSquad = participant != null && currentTeam != null && currentTeam.teamId != null;
          final canInteract = controller.canInteractWithStage;
          final bool isLeader = fullTeam?.leaderId == participant?.id;

          if (!hasSquad) {
            return Container(
              width: double.infinity,
              padding: EdgeInsets.all(isMobile ? 12 : 16),
              decoration: BoxDecoration(
                color: _isDark ? const Color(0xFF1E1E1E) : Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: _borderColor),
                boxShadow: [if (!_isDark) BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10, offset: const Offset(0, 4))],
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Theme.of(context).disabledColor.withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Remix.shield_star_fill, color: Theme.of(context).disabledColor, size: 18),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'LONE WOLF',
                          style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Theme.of(context).disabledColor, letterSpacing: 0.5),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Awaiting Squad Assignment',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _textMain),
                        ),
                      ],
                    ),
                  ),
                  if (canInteract)
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _primaryColor,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 0),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      onPressed: () async {
                        final currentParticipantId = participant?.id;
                        if (currentParticipantId == null) return;

                        await showModalBottomSheet(
                          context: context,
                          isScrollControlled: true,
                          backgroundColor: Colors.transparent,
                          builder: (ctx) => TeamLobbyBottomSheet(
                            competitionId: widget.competitionId,
                            stageId: widget.stageId,
                            participantId: currentParticipantId,
                          ),
                        );

                        await controller.fetchCurrentParticipant();
                        await controller.fetchFullTeamData();
                        await controller.fetchLeaderboard();
                      },
                      child: const Text('JOIN / CREATE', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600)),
                    )
                  else
                    Icon(Remix.lock_2_fill, color: Theme.of(context).disabledColor, size: 20),
                ],
              ),
            );
          }

          return Container(
            decoration: BoxDecoration(
              color: _cardBg,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: _borderColor),
              boxShadow: [if (!_isDark) BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10, offset: const Offset(0, 4))],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: EdgeInsets.all(isMobile ? 16 : 20),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: _accentColor.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(Remix.team_fill, color: _accentColor, size: 24),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              fullTeam?.name ?? currentTeam.teamName ?? 'Unnamed Squad',
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: _textMain, letterSpacing: -0.2),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Active for this operation',
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _primaryColor),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                if (isLeader && fullTeam?.joinCode != null && fullTeam!.joinCode!.isNotEmpty)
                  Container(
                    margin: EdgeInsets.symmetric(horizontal: isMobile ? 16 : 20),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      color: _primaryColor.withOpacity(0.05),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: _primaryColor.withOpacity(0.2)),
                    ),
                    child: Row(
                      children: [
                        Icon(Remix.vip_crown_fill, color: _warningColor, size: 16),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Squad Join Code (Leader Access)',
                                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: _primaryColor),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                fullTeam.joinCode!,
                                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, letterSpacing: 4.0, color: _textMain),
                              ),
                            ],
                          ),
                        ),
                        InkWell(
                          onTap: () {
                            Clipboard.setData(ClipboardData(text: fullTeam.joinCode!));
                            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Join Code Copied!'), behavior: SnackBarBehavior.floating));
                          },
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(color: _primaryColor, borderRadius: BorderRadius.circular(8)),
                            child: const Icon(Remix.file_copy_line, color: Colors.white, size: 16),
                          ),
                        ),
                      ],
                    ),
                  ),

                if (isLeader && fullTeam?.joinCode != null) const SizedBox(height: 16),

                Divider(height: 1, color: _borderColor),

                Padding(
                  padding: EdgeInsets.all(isMobile ? 16 : 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Members',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Theme.of(context).disabledColor),
                          ),
                          Text(
                            '${members.length}/${fullTeam?.maxMembers ?? stage.teamSize ?? 5}',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: _textMain),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: members.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 12),
                        itemBuilder: (ctx, i) {
                          final member = members[i];
                          final isMemberLeader = member.id == fullTeam?.leaderId;

                          return Row(
                            children: [
                              CircleAvatar(
                                radius: 16,
                                backgroundColor: _borderColor,
                                backgroundImage: (member.avatarUrl != null && member.avatarUrl!.isNotEmpty) ? NetworkImage(member.avatarUrl!) : null,
                                child: (member.avatarUrl == null || member.avatarUrl!.isEmpty) ? Icon(Remix.user_line, size: 16, color: Theme.of(context).disabledColor) : null,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  member.name ?? 'Unknown Warrior',
                                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _textMain),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (isMemberLeader)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                                  decoration: BoxDecoration(color: _warningColor.withOpacity(0.15), borderRadius: BorderRadius.circular(4)),
                                  child: Row(
                                    children: [
                                      Icon(Remix.vip_crown_fill, size: 10, color: _warningColor),
                                      const SizedBox(width: 4),
                                      Text(
                                        'LEADER',
                                        style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: _warningColor),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        }),
        const SizedBox(height: 32),
      ],
    );
  }

  Widget _buildQuickParameterMenu() {
    final stage = controller.stage.value!;

    String requirementText = 'Score Based';
    String requirementDesc = 'Misi ini menggunakan sistem evaluasi absolut. Anda harus berhasil mengumpulkan nilai untuk memenuhi standar kualifikasi.';
    final criteria = stage.passingCriteriaType;
    final minScore = stage.minimumScore ?? 0;
    final quota = stage.passingQuota ?? 0;

    switch (criteria) {
      case PassingCriteriaType.global_score:
        requirementText = 'Min. Score: $minScore';
        requirementDesc = 'Sistem kelulusan mutlak. Anda diwajibkan untuk mengumpulkan minimal $minScore poin dari total evaluasi agar dianggap berhasil melewati operasi ini.';
        break;
      case PassingCriteriaType.global_quota:
        requirementText = 'Top $quota Global';
        requirementDesc = 'Misi ini sangat kompetitif dan bersistem kuota. Hanya $quota Operative dengan akumulasi nilai tertinggi secara global yang akan mendapatkan izin untuk melanjutkan.';
        break;
      case PassingCriteriaType.global_quota_time_sorted:
        requirementText = 'Top $quota (Time)';
        requirementDesc = 'Kecepatan adalah kunci. Sistem akan memprioritaskan $quota Operative dengan nilai tertinggi. Jika ada nilai seri, Operative dengan waktu penyelesaian tercepat akan keluar sebagai pemenang.';
        break;
      case PassingCriteriaType.room_winner:
        requirementText = 'Arena Winner';
        requirementDesc = 'Mode Battle Royale ketat. Anda akan diterjunkan ke dalam sebuah arena. Hanya 1 Operative yang berhasil meraih peringkat puncak di arena tersebut yang akan bertahan hidup.';
        break;
      case PassingCriteriaType.room_quota:
        requirementText = 'Top $quota in Arena';
        requirementDesc = 'Di dalam arena pertempuran Anda, sistem akan mengeksekusi peserta dengan performa terendah dan hanya menyisakan $quota Operative terbaik di ruangan tersebut.';
        break;
      case PassingCriteriaType.final_winner:
        requirementText = 'Champion Only';
        requirementDesc = 'Tahap akhir dari rentetan kompetisi. Kerahkan seluruh kemampuan Anda, karena misi ini didesain khusus untuk menobatkan 1 Juara Utama (Ultimate Champion).';
        break;
      default:
        break;
    }

    final String modeText = stage.isTeamBased == true ? 'Squad (Max ${stage.teamSize ?? '?'})' : 'Solo Operative';
    final String modeDesc = stage.isTeamBased == true
        ? 'Nilai evaluasi Anda akan digabungkan secara sistem dengan rekan satu regu Anda. Metode perhitungan regu yang digunakan pada terminal ini adalah: ${stage.teamScoringMethod?.name.toTitleCase() ?? 'Unknown'}.'
        : 'Ujian operasi bersifat individu. Anda dilarang bekerja sama dan harus mengandalkan kemampuan Anda sendiri.';

    final String combatText = stage.isMultiplayer == true ? 'Arena (Cap: ${stage.roomCapacity ?? '?'})' : 'Standard Exam';
    final String combatDesc = stage.isMultiplayer == true
        ? 'Sistem Live Matchmaking akan mengumpulkan Anda ke dalam sebuah arena tempur virtual bersama maksimal ${stage.roomCapacity} kombatan lain secara real-time.'
        : 'Ujian standar tertutup (Offline-like environment). Evaluasi dan perankingan baru akan dilakukan setelah Anda menyelesaikan sesi.';

    final String questionText = '${stage.numberOfQuestion ?? stage.questionIds?.length ?? 0} Datapoints';

    final bool isProctoring = stage.enableAiObjectDetection == true || stage.disableScreenshot == true || stage.enableSuspiciousActivity == true;
    final String proctorText = isProctoring ? 'Overwatch Active' : 'Standard Security';
    final String proctorDesc = isProctoring
        ? 'Terminal ini diawasi secara ketat oleh sistem. Segala bentuk kecurangan (seperti tangkapan layar, berpindah aplikasi, atau anomali yang terdeteksi AI Kamera) akan memicu peringatan berujung eliminasi otomatis.'
        : 'Sistem pengawasan berjalan di tingkat standar tanpa pengawasan Kamera AI.';

    String timeStatusText = "Open 24/7";
    Color timeStatusColor = _primaryColor;
    if (stage.startDate != null || stage.endDate != null) {
      final now = controller.currentTime.value ?? DateTime.now();
      final start = stage.startDate?.toDate();
      final end = stage.endDate?.toDate();

      if (end != null && now.isAfter(end)) {
        timeStatusText = "Expired";
        timeStatusColor = Colors.grey;
      } else if (start != null && now.isBefore(start)) {
        final diff = start.difference(now);
        timeStatusText = "T-${diff.inHours}h ${diff.inMinutes % 60}m";
        timeStatusColor = const Color(0xFFF59E0B);
      } else if (end != null) {
        timeStatusText = "Until ${DateFormat('dd MMM HH:mm').format(end)}";
        timeStatusColor = const Color(0xFF10B981);
      }
    }
    final String timeDesc =
        "Sinkronisasi Waktu Terminal: Operasi ini mulai dapat diakses pada ${stage.startDate != null ? DateFormat('dd MMM yyyy, HH:mm').format(stage.startDate!.toDate()) : 'kapan saja'}, dan akan ditutup secara permanen pada ${stage.endDate != null ? DateFormat('dd MMM yyyy, HH:mm').format(stage.endDate!.toDate()) : 'kapan saja'}.";

    final menuItems = [
      _QuickMenuData(title: modeText, icon: Remix.team_line, color: _cyanColor, infoTitle: 'Deployment Mode', infoDesc: modeDesc),
      _QuickMenuData(title: combatText, icon: Remix.sword_line, color: const Color(0xFFE56A63), infoTitle: 'Combat Protocol', infoDesc: combatDesc),
      _QuickMenuData(title: requirementText, icon: Remix.medal_line, color: _purpleColor, infoTitle: 'Passing Rule', infoDesc: requirementDesc),
      _QuickMenuData(title: questionText, icon: Remix.database_2_line, color: _primaryColor, infoTitle: 'Data Extraction', infoDesc: 'Terdapat ${stage.numberOfQuestion ?? stage.questionIds?.length ?? 0} data atau permasalahan taktis yang harus Anda pecahkan untuk menyelesaikan operasi ini.'),
      _QuickMenuData(title: proctorText, icon: Remix.shield_check_line, color: _tealColor, infoTitle: 'Security Protocol', infoDesc: proctorDesc),
      _QuickMenuData(title: timeStatusText, icon: Remix.time_line, color: timeStatusColor, infoTitle: 'Server Sync Timeline', infoDesc: timeDesc),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          "TACTICAL PARAMETERS",
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Theme.of(context).disabledColor, letterSpacing: 0.5),
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final double itemWidth = (constraints.maxWidth - 12) / 2;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: menuItems.map((item) {
                return _buildQuickMenuCard(
                  title: item.title,
                  icon: item.icon,
                  color: item.color,
                  width: itemWidth,
                  onTap: () => _showFuturisticInfoDialog(item.infoTitle, item.infoDesc, item.icon, item.color),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }

  Widget _buildQuickMenuCard({required String title, required IconData icon, required Color color, required double width, required VoidCallback onTap}) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: width,
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
          decoration: BoxDecoration(
            color: color.withOpacity(0.06),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color.withOpacity(0.12), width: 1.0),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: _cardBg,
                  borderRadius: BorderRadius.circular(8),
                  boxShadow: [BoxShadow(color: color.withOpacity(0.15), blurRadius: 4, offset: const Offset(0, 2))],
                ),
                child: Icon(icon, color: color, size: 14),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(fontWeight: FontWeight.w500, fontSize: 11, color: _textMain),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMissionStatusPanel() {
    return Obx(() {
      final participant = controller.currentParticipant.value;
      final survivalStatus = participant?.survivalStatus ?? SurvivalStatus.alive;
      final stageLog = controller.userStageLog;
      final logStatus = stageLog?.status;
      final isLocked = controller.isLockedByPrerequisite;
      final currentStage = controller.stage.value;
      final currentTeam = controller.currentStageTeam;

      if (controller.isStarting.value) {
        return const Center(child: CircularProgressIndicator(color: Color(0xFF6A82FB), strokeWidth: 3));
      }

      List<Widget> panelItems = [];

      if (survivalStatus == SurvivalStatus.eliminated) {
        panelItems.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: _buildWarningCard(
              title: 'GLOBAL STATUS: ELIMINATED',
              message: 'Status tempur Anda telah dicabut secara keseluruhan. Akses terminal telah ditutup.',
              color: Theme.of(context).disabledColor,
              icon: Remix.prohibited_line,
            ),
          ),
        );
      }

      if (stageLog != null && (logStatus == ParticipantStageStatus.passed || logStatus == ParticipantStageStatus.failed || logStatus == ParticipantStageStatus.eliminated || logStatus == ParticipantStageStatus.waiting)) {
        panelItems.add(_buildResultCard(stageLog));
      } else if (isLocked) {
        panelItems.add(
          _buildWarningCard(
            title: 'MISSION LOCKED',
            message: 'Otorisasi ditolak. Capai target kelulusan pada misi sebelumnya untuk membuka terminal ini.',
            color: Colors.grey.shade600,
            icon: Remix.lock_2_fill,
          ),
        );
      } else if (survivalStatus != SurvivalStatus.eliminated) {
        final now = controller.currentTime.value ?? DateTime.now();
        final start = currentStage?.startDate?.toDate();
        final end = currentStage?.endDate?.toDate();

        bool isTimeValid = true;
        if (end != null && now.isAfter(end)) {
          isTimeValid = false;
          panelItems.add(_buildWarningCard(title: 'MISSION EXPIRED', message: 'Jendela waktu pengerjaan telah ditutup.', color: Colors.grey.shade600, icon: Remix.time_line));
        } else if (start != null && now.isBefore(start)) {
          isTimeValid = false;
          panelItems.add(_buildWarningCard(title: 'MISSION RESTRICTED', message: 'Terminal misi ini belum diotorisasi untuk dibuka.', color: const Color(0xFFF59E0B), icon: Remix.calendar_check_line));
        }

        if (isTimeValid) {
          bool needsSquad = currentStage?.isTeamBased == true && currentStage?.teamAssignmentMethod == TeamAssignmentMethod.self_select;
          bool hasNoSquad = currentTeam == null || currentTeam.teamId == null || currentTeam.teamId!.isEmpty;

          bool needsRoom = currentStage?.isMultiplayer == true && currentStage?.roomAssignmentMethod == RoomAssignmentMethod.self_select;
          bool hasNoRoom = stageLog == null || stageLog.roomId == null || stageLog.roomId!.isEmpty;

          if (needsSquad && hasNoSquad) {
            panelItems.add(
              _buildWarningCard(
                title: 'DEPLOYMENT BLOCKED: SQUAD REQUIRED',
                message: 'Operasi ini diwajibkan dalam bentuk regu. Silakan bergabung atau buat tim melalui panel SQUAD STATUS di atas.',
                color: const Color(0xFFE56A63),
                icon: Remix.team_fill,
              ),
            );
          } else if (needsRoom && hasNoRoom) {
            panelItems.add(
              _buildWarningCard(
                title: 'DEPLOYMENT BLOCKED: ARENA REQUIRED',
                message: 'Operasi ini mewajibkan Anda untuk memasuki Arena pertempuran. Silakan bergabung atau buat arena melalui panel ARENA STATUS di atas.',
                color: const Color(0xFFE56A63),
                icon: Remix.sword_fill,
              ),
            );
          } else if (logStatus == ParticipantStageStatus.ready) {
            panelItems.add(
              InkWell(
                onTap: () => controller.startExecution(context),
                borderRadius: BorderRadius.circular(16),
                child: _buildWarningCard(
                  title: 'DEPLOYMENT PENDING',
                  message: 'Anda sudah bersiap. Menunggu kesiapan regu atau ketersediaan lawan di arena. Tap untuk kembali ke Waiting Room.',
                  color: const Color(0xFFF59E0B),
                  icon: Remix.loader_4_line,
                ),
              ),
            );
          } else {
            panelItems.add(_buildActionDeploymentButton(logStatus));
          }
        }
      }

      return Column(children: panelItems);
    });
  }

  Widget _buildResultCard(ParticipantStageLogModel log) {
    final status = log.status;
    final score = log.score ?? 0.0;
    final timeSeconds = log.completionTimeSeconds ?? 0;
    final String timeStr = '${(timeSeconds ~/ 60).toString().padLeft(2, '0')}:${(timeSeconds % 60).toString().padLeft(2, '0')}';
    final isMobile = MediaQuery.of(context).size.width < 600;

    Color cardColor;
    IconData cardIcon;
    String statusTitle;
    String statusSubtitle;

    if (status == ParticipantStageStatus.passed) {
      cardColor = const Color(0xFF10B981);
      cardIcon = Remix.medal_fill;
      statusTitle = 'MISSION PASSED';
      statusSubtitle = 'Kriteria terpenuhi. Laporan diekstraksi ke server.';
    } else if (status == ParticipantStageStatus.failed) {
      cardColor = const Color(0xFFE56A63);
      cardIcon = Remix.close_circle_fill;
      statusTitle = 'MISSION FAILED';
      statusSubtitle = 'Target gagal dicapai. Operasi dihentikan.';
    } else if (status == ParticipantStageStatus.eliminated) {
      cardColor = Theme.of(context).disabledColor;
      cardIcon = Remix.skull_2_fill;
      statusTitle = 'STAGE ELIMINATED';
      statusSubtitle = 'Anda tereliminasi pada fase operasi ini.';
    } else {
      cardColor = const Color(0xFFF59E0B);
      cardIcon = Remix.time_fill;
      statusTitle = 'AWAITING EVALUATION';
      statusSubtitle = 'Data disubmit. Menunggu perankingan kuota global dari pusat.';
    }

    return CustomPaint(
      painter: _ResultCardBackgroundPainter(color: cardColor, isDark: _isDark),
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.all(isMobile ? 20 : 28),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(cardIcon, color: cardColor, size: 24),
                const SizedBox(width: 8),
                Text(
                  statusTitle,
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: cardColor, letterSpacing: 1.5),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              statusSubtitle,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11, color: Theme.of(context).disabledColor),
            ),
            const SizedBox(height: 32),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                Column(
                  children: [
                    Text(
                      'COMBAT SCORE',
                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Theme.of(context).disabledColor, letterSpacing: 0.5),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          score.toStringAsFixed(score.truncateToDouble() == score ? 0 : 1),
                          style: TextStyle(fontSize: 32, fontWeight: FontWeight.w800, color: _isDark ? Colors.white : Colors.black87),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '%',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: cardColor),
                        ),
                      ],
                    ),
                  ],
                ),
                Column(
                  children: [
                    Text(
                      'TIME LOG',
                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Theme.of(context).disabledColor, letterSpacing: 0.5),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Icon(Remix.timer_line, size: 16, color: _textMain.withOpacity(0.7)),
                        const SizedBox(width: 6),
                        Text(
                          timeStr,
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: _isDark ? Colors.white : Colors.black87),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
            if (controller.stage.value?.isTeamBased == true && controller.myTeamMembers.isNotEmpty) ...[
              const SizedBox(height: 24),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'SQUAD PERFORMANCE STATS',
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Theme.of(context).disabledColor, letterSpacing: 0.5),
                ),
              ),
              const SizedBox(height: 12),
              ...controller.myTeamMembers.map((member) => _buildMiniParticipantRow(member)),
            ],
            if (controller.stage.value?.isMultiplayer == true && controller.myRoomOpponents.isNotEmpty) ...[
              const SizedBox(height: 24),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'ARENA COMBATANTS',
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Theme.of(context).disabledColor, letterSpacing: 0.5),
                ),
              ),
              const SizedBox(height: 12),
              ...controller.myRoomOpponents.map((opponent) => _buildMiniParticipantRow(opponent)),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildMiniParticipantRow(CompetitionParticipantModel p) {
    final isMe = p.userId == controller.userId;
    final score = p.accumulativeScore ?? 0.0;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: isMe ? _primaryColor.withOpacity(0.05) : _borderColor.withOpacity(0.5),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: isMe ? _primaryColor.withOpacity(0.2) : Colors.transparent),
      ),
      child: Row(
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: _cardBg,
              border: Border.all(color: isMe ? _primaryColor : _borderColor),
              image: (p.avatarUrl != null && p.avatarUrl!.isNotEmpty) ? DecorationImage(image: NetworkImage(p.avatarUrl!), fit: BoxFit.cover) : null,
            ),
            child: (p.avatarUrl == null || p.avatarUrl!.isEmpty) ? Icon(Remix.user_smile_line, size: 12, color: Theme.of(context).disabledColor) : null,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    p.name ?? 'Unknown Operative',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: isMe ? _primaryColor : _textMain),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (isMe) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(color: _primaryColor, borderRadius: BorderRadius.circular(4)),
                    child: const Text(
                      'YOU',
                      style: TextStyle(fontSize: 8, fontWeight: FontWeight.w600, color: Colors.white, letterSpacing: 0.5),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(
            '${score.toStringAsFixed(score.truncateToDouble() == score ? 0 : 1)} %',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: isMe ? _primaryColor : _textMain),
          ),
        ],
      ),
    );
  }

  Widget _buildWarningCard({required String title, required String message, required Color color, required IconData icon}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withOpacity(0.05),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: color),
                ),
                const SizedBox(height: 2),
                Text(message, style: TextStyle(fontSize: 10, color: Theme.of(context).disabledColor)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionDeploymentButton(ParticipantStageStatus? logStatus) {
    final bool isResume = logStatus == ParticipantStageStatus.in_progress;

    return Container(
      width: double.infinity,
      height: 56,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: _primaryColor.withOpacity(0.4), blurRadius: 20, offset: const Offset(0, 8))],
      ),
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: _primaryColor,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
        onPressed: () => controller.startExecution(context),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(isResume ? Remix.play_circle_fill : Remix.play_fill, color: Colors.white, size: 24),
            const SizedBox(width: 10),
            Text(isResume ? 'RESUME MISSION' : 'START DEPLOYMENT', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, letterSpacing: 2.0)),
          ],
        ),
      ),
    );
  }

  Widget _buildLeaderboardTab() {
    return Obx(() {
      final allParticipants = controller.leaderboard.toList();

      if (allParticipants.isEmpty) {
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Remix.bar_chart_grouped_line, size: 40, color: Theme.of(context).disabledColor.withOpacity(0.5)),
              const SizedBox(height: 16),
              Text('No data from the battlefield yet.', style: TextStyle(fontSize: 11, color: Theme.of(context).disabledColor)),
            ],
          ),
        );
      }

      final isTeamBased = controller.stage.value?.isTeamBased ?? false;
      final topParticipants = allParticipants.take(3).toList();

      return CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          if (topParticipants.isNotEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(top: 40, bottom: 20),
                child: _buildModernPodium(topParticipants, isTeamBased),
              ),
            ),

          if (allParticipants.isNotEmpty)
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              sliver: SliverToBoxAdapter(
                child: Container(
                  decoration: BoxDecoration(
                    color: _cardBg,
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
                    border: Border.all(color: _borderColor, width: 2),
                  ),
                  child: Column(
                    children: [
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          margin: const EdgeInsets.only(top: 16, bottom: 16),
                          decoration: BoxDecoration(
                            color: Theme.of(context).dividerColor.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                      ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: allParticipants.length,
                        itemBuilder: (context, index) {
                          final p = allParticipants[index];
                          final isMe = !isTeamBased && p.userId == controller.userId;
                          final actualRank = index + 1;

                          return Padding(
                            padding: const EdgeInsets.only(bottom: 12.0),
                            child: _buildLeaderboardRow(p, actualRank, isMe, isTeamBased),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
          const SliverToBoxAdapter(child: SizedBox(height: 40)),
        ],
      );
    });
  }

  Widget _buildModernPodium(List<CompetitionParticipantModel> topParticipants, bool isTeamBased) {
    CompetitionParticipantModel? rank1 = topParticipants.isNotEmpty ? topParticipants[0] : null;
    CompetitionParticipantModel? rank2 = topParticipants.length > 1 ? topParticipants[1] : null;
    CompetitionParticipantModel? rank3 = topParticipants.length > 2 ? topParticipants[2] : null;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (rank2 != null) _build3DPodiumPillar(rank2, 2, _rank2Color, 100, isTeamBased),
        if (rank2 != null) const SizedBox(width: 8),
        if (rank1 != null) _build3DPodiumPillar(rank1, 1, _rank1Color, 130, isTeamBased),
        if (rank3 != null) const SizedBox(width: 8),
        if (rank3 != null) _build3DPodiumPillar(rank3, 3, _rank3Color, 80, isTeamBased),
      ],
    );
  }

  Widget _build3DPodiumPillar(CompetitionParticipantModel p, int rank, Color color, double height, bool isTeamBased) {
    final primaryName = isTeamBased ? (p.schoolName ?? 'Squad Unknown') : (p.name ?? 'Operative');
    final double fixedWidth = rank == 1 ? 100.0 : 85.0;

    final Color baseBlockColor = color.withOpacity(_isDark ? 0.8 : 1.0);
    final Color depthColor = Color.lerp(color, Colors.black, _isDark ? 0.4 : 0.2)!;

    return GestureDetector(
      onTap: () => _showLeaderboardDetailDialog(p, rank, isTeamBased),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          if (rank == 1)
            Padding(
              padding: const EdgeInsets.only(bottom: 8.0),
              child: Icon(Remix.vip_crown_fill, color: color, size: 28),
            ),
          Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.bottomCenter,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _cardBg,
                  border: Border.all(color: color, width: 1.5),
                  boxShadow: [BoxShadow(color: color.withOpacity(0.3), blurRadius: 12)],
                  image: (p.avatarUrl != null && p.avatarUrl!.isNotEmpty) ? DecorationImage(image: NetworkImage(p.avatarUrl!), fit: BoxFit.cover) : null,
                ),
                child: (p.avatarUrl == null || p.avatarUrl!.isEmpty) ? Icon(isTeamBased ? Remix.shield_star_line : Remix.user_smile_line, size: 24, color: color) : null,
              ),
              Positioned(
                bottom: -6,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(10)),
                  child: Text(
                    '$rank',
                    style: const TextStyle(fontSize: 10, color: Colors.white, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4.0),
            child: Text(
              primaryName.split(' ').first,
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: _textMain),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            height: height,
            width: fixedWidth,
            decoration: BoxDecoration(
              color: baseBlockColor,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(20), bottom: Radius.circular(8)),
              border: Border(bottom: BorderSide(color: depthColor, width: 10)),
            ),
            child: Center(
              child: Text(
                '$rank',
                style: TextStyle(fontSize: rank == 1 ? 56 : 42, fontWeight: FontWeight.w900, color: Colors.white.withOpacity(0.4)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLeaderboardRow(CompetitionParticipantModel p, int rank, bool isMe, bool isTeamBased) {
    final primaryName = isTeamBased ? (p.schoolName ?? 'Squad Unknown') : (p.name ?? 'Operative');
    final score = p.accumulativeScore ?? 0.0;

    final int timeSecs = p.stageLogs?.firstWhereOrNull((l) => l.stageId == widget.stageId)?.completionTimeSeconds ?? 0;
    final String timeStr = '${(timeSecs ~/ 60).toString().padLeft(2, '0')}:${(timeSecs % 60).toString().padLeft(2, '0')}';

    Widget rankWidget;
    if (rank == 1) {
      rankWidget = const Text('🥇', style: TextStyle(fontSize: 18));
    } else if (rank == 2) {
      rankWidget = const Text('🥈', style: TextStyle(fontSize: 18));
    } else if (rank == 3) {
      rankWidget = const Text('🥉', style: TextStyle(fontSize: 18));
    } else {
      rankWidget = Text(
        '$rank',
        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Theme.of(context).disabledColor),
      );
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _showLeaderboardDetailDialog(p, rank, isTeamBased),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: isMe ? _primaryColor.withOpacity(0.05) : _cardBg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: isMe ? _primaryColor.withOpacity(0.3) : _borderColor),
          ),
          child: Row(
            children: [
              SizedBox(width: 32, child: Center(child: rankWidget)),
              const SizedBox(width: 8),
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _borderColor,
                  border: Border.all(color: isMe ? _primaryColor : Colors.transparent, width: 1.5),
                  image: (p.avatarUrl != null && p.avatarUrl!.isNotEmpty) ? DecorationImage(image: NetworkImage(p.avatarUrl!), fit: BoxFit.cover) : null,
                ),
                child: (p.avatarUrl == null || p.avatarUrl!.isEmpty) ? Icon(isTeamBased ? Remix.shield_star_line : Remix.user_smile_line, size: 16, color: Theme.of(context).disabledColor) : null,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        primaryName,
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: isMe ? _primaryColor : _textMain),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (isMe) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(color: _primaryColor, borderRadius: BorderRadius.circular(4)),
                        child: const Text(
                          'YOU',
                          style: TextStyle(fontSize: 8, fontWeight: FontWeight.w600, color: Colors.white, letterSpacing: 0.5),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    '${score.toStringAsFixed(score.truncateToDouble() == score ? 0 : 1)} pts',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: isMe ? _primaryColor : _textMain),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Icon(Remix.timer_line, size: 10, color: Theme.of(context).disabledColor),
                      const SizedBox(width: 2),
                      Text(
                        timeStr,
                        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Theme.of(context).disabledColor),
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
}

class _SliverAppBarDelegate extends SliverPersistentHeaderDelegate {
  _SliverAppBarDelegate(this._tabBar, this.backgroundColor);
  final TabBar _tabBar;
  final Color backgroundColor;

  @override
  double get minExtent => _tabBar.preferredSize.height;
  @override
  double get maxExtent => _tabBar.preferredSize.height;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return Container(color: backgroundColor, child: _tabBar);
  }

  @override
  bool shouldRebuild(_SliverAppBarDelegate oldDelegate) => false;
}

class _QuickMenuData {
  final String title;
  final IconData icon;
  final Color color;
  final String infoTitle;
  final String infoDesc;
  _QuickMenuData({required this.title, required this.icon, required this.color, required this.infoTitle, required this.infoDesc});
}

class _ArenaVSPainter extends CustomPainter {
  final Color color;
  final bool isDark;

  _ArenaVSPainter({required this.color, required this.isDark});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color.withOpacity(0.05)
      ..style = PaintingStyle.fill;

    final path = Path();
    final double cut = 20.0;

    path.moveTo(cut, 0);
    path.lineTo(size.width, 0);
    path.lineTo(size.width, size.height - cut);
    path.lineTo(size.width - cut, size.height);
    path.lineTo(0, size.height);
    path.lineTo(0, cut);
    path.close();

    canvas.drawPath(path, paint);

    final borderPaint = Paint()
      ..color = color.withOpacity(0.4)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    canvas.drawPath(path, borderPaint);

    final accentPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0;

    canvas.drawLine(Offset(cut, 0), Offset(cut + 40, 0), accentPaint);
    canvas.drawLine(Offset(size.width - cut, size.height), Offset(size.width - cut - 40, size.height), accentPaint);

    canvas.save();
    canvas.clipPath(path);
    final linePaint = Paint()
      ..color = color.withOpacity(0.05)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    for (double i = -size.height; i < size.width; i += 15) {
      canvas.drawLine(Offset(i, 0), Offset(i + size.height, size.height), linePaint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _ResultCardBackgroundPainter extends CustomPainter {
  final Color color;
  final bool isDark;
  _ResultCardBackgroundPainter({required this.color, required this.isDark});

  @override
  void paint(Canvas canvas, Size size) {
    final Paint basePaint = Paint()
      ..color = isDark ? const Color(0xFF1E1E1E) : Colors.white
      ..style = PaintingStyle.fill;
    final RRect rrect = RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, size.width, size.height), const Radius.circular(24));
    canvas.drawRRect(rrect, basePaint);
    final Paint fillPaint = Paint()
      ..color = color.withOpacity(0.05)
      ..style = PaintingStyle.fill;
    canvas.drawRRect(rrect, fillPaint);
    canvas.save();
    canvas.clipRRect(rrect);
    final linePaint = Paint()
      ..color = color.withOpacity(0.06)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;
    for (double i = -size.height; i < size.width; i += 24) {
      canvas.drawLine(Offset(i, 0), Offset(i + size.height, size.height), linePaint);
    }
    canvas.restore();
    final borderPaint = Paint()
      ..color = color.withOpacity(0.3)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawRRect(rrect, borderPaint);
    final bracketPaint = Paint()
      ..color = color.withOpacity(0.7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.0
      ..strokeCap = StrokeCap.round;
    final double cornerOffset = 24.0;
    final double lineLength = 32.0;
    final Path topLeft = Path()
      ..moveTo(0, cornerOffset + lineLength)
      ..lineTo(0, cornerOffset)
      ..quadraticBezierTo(0, 0, cornerOffset, 0)
      ..lineTo(cornerOffset + lineLength, 0);
    canvas.drawPath(topLeft, bracketPaint);
    final Path bottomRight = Path()
      ..moveTo(size.width, size.height - cornerOffset - lineLength)
      ..lineTo(size.width, size.height - cornerOffset)
      ..quadraticBezierTo(size.width, size.height, size.width - cornerOffset, size.height)
      ..lineTo(size.width - cornerOffset - lineLength, size.height);
    canvas.drawPath(bottomRight, bracketPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
