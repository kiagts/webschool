import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import '../controllers/competition_stage_detail_controller.dart';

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

  final Color _primaryColor = const Color(0xFF6A82FB);
  final Color _secondaryColor = const Color(0xFFFC5C7D);
  final Color _successColor = const Color(0xFF38ef7d);
  final Color _warningColor = const Color(0xFFFF9966);

  final Color _rank1Color = const Color(0xFFFFD700);
  final Color _rank2Color = const Color(0xFFC0C0C0);
  final Color _rank3Color = const Color(0xFFCD7F32);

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
  }

  @override
  void dispose() {
    _tabController.dispose();
    Get.delete<CompetitionStageDetailController>(tag: widget.stageId);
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
        centerTitle: true,
        iconTheme: IconThemeData(color: _isDark ? Colors.white : Colors.black87),
        leading: IconButton(
          icon: const Icon(Remix.arrow_left_s_line, size: 22),
          onPressed: () => context.pop(),
        ),
        title: Text(
          'MISSION HUB',
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1.5, color: _isDark ? Colors.white : Colors.black87),
        ),
      ),
      body: Obx(() {
        if (controller.isLoading.value) return const Center(child: LoadingAnimationWidget());
        if (controller.stage.value == null) return const Center(child: Text('Stage data corrupted.', style: TextStyle(fontSize: 13)));

        final stage = controller.stage.value!;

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
                      child: Padding(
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
                                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: _primaryColor, letterSpacing: 0.5),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              stage.title ?? 'Unknown Stage',
                              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, letterSpacing: -0.3),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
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
                          _buildBriefingTab(isDesktop),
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

  Widget _buildBriefingTab(bool isDesktop) {
    final stage = controller.stage.value!;
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
      physics: const BouncingScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'MISSION OBJECTIVE',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.0, color: Colors.grey),
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _isDark ? Colors.black.withOpacity(0.2) : _primaryColor.withOpacity(0.03),
              borderRadius: const BorderRadius.only(topRight: Radius.circular(12), bottomRight: Radius.circular(12), bottomLeft: Radius.circular(12)),
              border: Border(left: BorderSide(color: _primaryColor.withOpacity(0.6), width: 4)),
            ),
            child: Text(stage.description ?? 'Awaiting protocol assignment. Standby.', style: TextStyle(fontSize: 12, color: _isDark ? Colors.white70 : Colors.black87, height: 1.6)),
          ),

          const SizedBox(height: 40),
          const Text(
            'TACTICAL PARAMETERS',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.0, color: Colors.grey),
          ),
          const SizedBox(height: 16),

          Wrap(
            spacing: 16,
            runSpacing: 16,
            children: [
              _buildParameterCard(Remix.team_line, 'Mode', stage.isTeamBased == true ? 'Squad Deployment' : 'Solo Operative', isDesktop),
              _buildParameterCard(Remix.sword_line, 'Combat Type', stage.isMultiplayer == true ? 'Live Arena Matchmaking' : 'Standard Assessment', isDesktop),
              _buildParameterCard(Remix.shield_check_line, 'Proctoring', (stage.enableAiObjectDetection == true) ? 'AI Overwatch Active' : 'Standard Security', isDesktop),
              _buildParameterCard(Remix.medal_line, 'Passing Rule', stage.passingCriteriaType?.replaceAll('_', ' ').toTitleCase() ?? 'Score Based', isDesktop),
            ],
          ),

          const SizedBox(height: 48),

          Center(child: _buildDeploymentButton()),

          const SizedBox(height: 40),
        ],
      ),
    );
  }

  Widget _buildParameterCard(IconData icon, String title, String value, bool isDesktop) {
    return Container(
      width: isDesktop ? 280 : double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _isDark ? const Color(0xFF1E1E1E) : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
        boxShadow: [if (!_isDark) BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: _primaryColor.withOpacity(0.08), borderRadius: BorderRadius.circular(8)),
            child: Icon(icon, size: 16, color: _primaryColor.withOpacity(0.8)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: TextStyle(fontSize: 10, color: Theme.of(context).disabledColor)),
                const SizedBox(height: 2),
                Text(value, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLeaderboardTab() {
    return Obx(() {
      if (controller.leaderboard.isEmpty) {
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Remix.bar_chart_grouped_line, size: 40, color: Theme.of(context).disabledColor.withOpacity(0.5)),
              const SizedBox(height: 16),
              Text('No data from the battlefield yet.', style: TextStyle(fontSize: 12, color: Theme.of(context).disabledColor)),
            ],
          ),
        );
      }

      return ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        physics: const BouncingScrollPhysics(),
        itemCount: controller.leaderboard.length,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final p = controller.leaderboard[index];
          final isMe = p.userId == controller.userId;

          Color rankColor;
          if (index == 0)
            rankColor = _rank1Color;
          else if (index == 1)
            rankColor = _rank2Color;
          else if (index == 2)
            rankColor = _rank3Color;
          else
            rankColor = Theme.of(context).disabledColor;

          return Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: isMe ? _primaryColor.withOpacity(0.08) : _cardBg,
              borderRadius: BorderRadius.circular(12),
              border: Border(
                left: BorderSide(color: isMe ? _primaryColor : rankColor.withOpacity(0.5), width: 4),
                top: BorderSide(color: _borderColor),
                right: BorderSide(color: _borderColor),
                bottom: BorderSide(color: _borderColor),
              ),
              boxShadow: [if (isMe) BoxShadow(color: _primaryColor.withOpacity(0.1), blurRadius: 10)],
            ),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: index < 3 ? _warningColor.withOpacity(0.1) : Theme.of(context).dividerColor.withOpacity(0.05),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: index < 3 ? _warningColor.withOpacity(0.5) : _borderColor),
                  ),
                  child: Text(
                    '${index + 1}'.padLeft(2, '0'),
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: index < 3 ? _warningColor : Theme.of(context).disabledColor),
                  ),
                ),
                const SizedBox(width: 14),

                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _borderColor,
                    border: Border.all(color: isMe ? _primaryColor : Colors.transparent, width: 1.5),
                    image: (p.avatarUrl != null && p.avatarUrl!.isNotEmpty) ? DecorationImage(image: NetworkImage(p.avatarUrl!), fit: BoxFit.cover) : null,
                  ),
                  child: (p.avatarUrl == null || p.avatarUrl!.isEmpty) ? Icon(Remix.user_smile_line, size: 18, color: Theme.of(context).disabledColor) : null,
                ),
                const SizedBox(width: 14),

                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              (p.name != null && p.name!.isNotEmpty) ? p.name! : 'Unknown Operative',
                              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: isMe ? _primaryColor : _textMain),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (isMe) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                              decoration: BoxDecoration(color: _primaryColor, borderRadius: BorderRadius.circular(4)),
                              child: const Text(
                                'YOU',
                                style: TextStyle(fontSize: 8, fontWeight: FontWeight.w700, color: Colors.white, letterSpacing: 0.5),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        (p.schoolName != null && p.schoolName!.isNotEmpty) ? p.schoolName! : 'Unknown Affiliation',
                        style: TextStyle(fontSize: 10, color: Theme.of(context).disabledColor),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),

                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${p.accumulativeScore?.toInt() ?? 0}',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: isMe ? _primaryColor : _textMain),
                    ),
                    const Text(
                      'PTS',
                      style: TextStyle(fontSize: 8, fontWeight: FontWeight.w700, letterSpacing: 1.0, color: Colors.grey),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      );
    });
  }

  // ===========================================================================
  // 🔹 DEPLOYMENT BUTTON DENGAN INDIKATOR LOADING
  // ===========================================================================
  Widget _buildDeploymentButton() {
    return Obx(() {
      final status = controller.currentParticipant.value?.survivalStatus ?? 'unknown';
      final logStatus = controller.userStageLog?.status;

      List<Color> btnGradient = [_primaryColor, _secondaryColor];
      String btnText = 'EXECUTE DEPLOYMENT';
      IconData btnIcon = Remix.terminal_box_fill;
      bool isDisabled = false;

      if (status == 'eliminated') {
        btnGradient = [Theme.of(context).disabledColor, Colors.grey];
        btnText = 'ELIMINATED';
        btnIcon = Remix.prohibited_line;
        isDisabled = true;
      } else if (logStatus == 'passed' || logStatus == 'failed' || logStatus == 'submitted') {
        btnGradient = [_successColor, const Color(0xFF11998e)];
        btnText = 'MISSION COMPLETED';
        btnIcon = Remix.check_double_fill;
        isDisabled = true;
      }

      // Jika controller sedang memproses navigasi
      if (controller.isStarting.value) {
        btnText = 'INITIALIZING...';
        isDisabled = true;
      }

      return ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 320),
        child: Container(
          width: double.infinity,
          height: 48,
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: btnGradient, begin: Alignment.topLeft, end: Alignment.bottomRight),
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              if (!isDisabled && !controller.isStarting.value) BoxShadow(color: btnGradient.first.withOpacity(0.3), blurRadius: 15, offset: const Offset(0, 6)),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: isDisabled ? null : () => controller.startExecution(context),
              borderRadius: BorderRadius.circular(12),
              child: Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (controller.isStarting.value) const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) else Icon(btnIcon, color: Colors.white, size: 16),

                    const SizedBox(width: 10),
                    Text(
                      btnText,
                      style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1.0),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    });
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
