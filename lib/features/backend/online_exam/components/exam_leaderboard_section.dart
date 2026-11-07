import 'dart:math' as math;

import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../controllers/online_exam_detail_controller.dart';
import '../views/exam_result_statistic_screen.dart';

class ExamLeaderboardSection extends StatefulWidget {
  final OnlineExamDetailController controller;

  const ExamLeaderboardSection({super.key, required this.controller});

  @override
  State<ExamLeaderboardSection> createState() => _ExamLeaderboardSectionState();
}

class _ExamLeaderboardSectionState extends State<ExamLeaderboardSection> with SingleTickerProviderStateMixin {
  late final AnimationController _podiumAnimController;
  final TextEditingController _searchController = TextEditingController();

  // Interactive 3D Podium tilt state
  double _podiumTiltX = -0.08;
  double _podiumTiltY = 0.08;

  // Interactive 3D Champion Swipe Deck state
  double _championDragOffset = 0.0;
  bool _show3DPodiumShowcase = true;

  @override
  void initState() {
    super.initState();
    _podiumAnimController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 10),
    )..repeat();
  }

  @override
  void dispose() {
    _podiumAnimController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  // Menghindari BoxShadow untuk mencegah bug shader CanvasKit di Web
  BoxDecoration _cardDecoration(
    BuildContext context, {
    Color? borderColor,
    Color? fillColor,
    double radius = 20,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return BoxDecoration(
      color: fillColor ?? (isDark ? const Color(0xFF1E293B) : const Color(0xFFFFFFFF)),
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(
        color: borderColor ?? (isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
        width: 1,
      ),
    );
  }

  Color _rankAccentColor(int rank) {
    if (rank == 1) return const Color(0xFFD97706); // Soft Amber Gold
    if (rank == 2) return const Color(0xFF64748B); // Soft Slate Silver
    if (rank == 3) return const Color(0xFFB45309); // Soft Warm Bronze
    return const Color(0xFF4F46E5); // Soft Indigo
  }

  Color _smartBadgeColor(String badgeKey) {
    switch (badgeKey) {
      case 'badge_champion':
        return const Color(0xFFD97706);
      case 'badge_podium_elite':
        return const Color(0xFF4F46E5);
      case 'badge_speed_master':
        return const Color(0xFF0284C7);
      case 'badge_clean_integrity':
        return const Color(0xFF0D9488);
      case 'passed':
        return const Color(0xFF16A34A);
      default:
        return const Color(0xFF64748B);
    }
  }

  IconData _smartBadgeIcon(String badgeKey) {
    switch (badgeKey) {
      case 'badge_champion':
        return Remix.vip_crown_line;
      case 'badge_podium_elite':
        return Remix.medal_line;
      case 'badge_speed_master':
        return Remix.flashlight_line;
      case 'badge_clean_integrity':
        return Remix.shield_check_line;
      case 'passed':
        return Remix.checkbox_circle_line;
      default:
        return Remix.award_line;
    }
  }

  String _formatDuration(int totalSeconds) {
    if (totalSeconds <= 0) return '0m 0s';
    final mins = (totalSeconds / 60).floor();
    final secs = totalSeconds % 60;
    return '${mins}m ${secs}s';
  }

  void _handleChampionSwipeEnd(DragEndDetails details, int totalChampions) {
    if (totalChampions <= 1) {
      setState(() => _championDragOffset = 0.0);
      return;
    }
    final velocity = details.primaryVelocity ?? 0.0;
    if (_championDragOffset < -55 || velocity < -280) {
      widget.controller.setChampionCardIndex(
        widget.controller.activeChampionCardIndex.value + 1,
        totalChampions,
      );
    } else if (_championDragOffset > 55 || velocity > 280) {
      widget.controller.setChampionCardIndex(
        widget.controller.activeChampionCardIndex.value - 1,
        totalChampions,
      );
    }
    setState(() => _championDragOffset = 0.0);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary = isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final textSecondary = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final borderColor = isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);

    return Obx(() {
      if (widget.controller.isLeaderboardLoading.value) {
        return Container(
          decoration: _cardDecoration(context, radius: 24),
          padding: const EdgeInsets.all(28),
          child: const Center(
            child: SizedBox(
              height: 22,
              width: 22,
              child: LoadingAnimationWidget(),
            ),
          ),
        );
      }

      final allItems = widget.controller.leaderboard;
      if (allItems.isEmpty) {
        return Container(
          decoration: _cardDecoration(context, radius: 24),
          padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 20),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF64748B).withOpacity(0.08),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Remix.bar_chart_box_line,
                    size: 24,
                    color: textSecondary,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  AppHelper.translate("no_leaderboard_data"),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: textPrimary,
                  ),
                ),
              ],
            ),
          ),
        );
      }

      final currentUser = widget.controller.userController.userData.value;
      final isAdmin = currentUser?.role == 'admin';
      final podiumItems = allItems.take(3).toList();
      final filteredItems = widget.controller.filteredLeaderboard;
      final displayItems = filteredItems.take(12).toList();

      final myItem = widget.controller.myLeaderboardItem;

      return Container(
            decoration: _cardDecoration(context, radius: 24),
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ==========================================
                // 1. HEADER SECTION & QUICK CONTROLS
                // ==========================================
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFD97706).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        EvaIcons.awardOutline,
                        size: 20,
                        color: Color(0xFFD97706),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppHelper.translate("hall_of_fame"),
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.2,
                              color: textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${allItems.length} ${AppHelper.translate("participants_label")}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Toggle 3D Podium Showcase
                    IconButton(
                      tooltip: AppHelper.translate("toggle_3d_view"),
                      onPressed: () => setState(() => _show3DPodiumShowcase = !_show3DPodiumShowcase),
                      style: IconButton.styleFrom(
                        backgroundColor: _show3DPodiumShowcase ? const Color(0xFF4F46E5).withOpacity(0.1) : Colors.transparent,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                          side: BorderSide(
                            color: _show3DPodiumShowcase ? const Color(0xFF4F46E5).withOpacity(0.3) : borderColor,
                          ),
                        ),
                      ),
                      icon: Icon(
                        Remix.box_2_line,
                        size: 17,
                        color: _show3DPodiumShowcase ? const Color(0xFF4F46E5) : textSecondary,
                      ),
                    ),
                    const SizedBox(width: 8),
                    // Toggle List / Grid Mode
                    IconButton(
                      tooltip: widget.controller.leaderboardLayoutMode.value == 'list' ? AppHelper.translate("grid_view_mode") : AppHelper.translate("list_view_mode"),
                      onPressed: () {
                        widget.controller.leaderboardLayoutMode.value = widget.controller.leaderboardLayoutMode.value == 'list' ? 'grid' : 'list';
                      },
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.transparent,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                          side: BorderSide(color: borderColor),
                        ),
                      ),
                      icon: Icon(
                        widget.controller.leaderboardLayoutMode.value == 'list' ? Remix.grid_line : Remix.list_check_2,
                        size: 17,
                        color: textSecondary,
                      ),
                    ),
                    if (isAdmin && allItems.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      IconButton(
                        tooltip: AppHelper.translate("print_leaderboard_pdf"),
                        onPressed: () {
                          final title = widget.controller.exam.value?.title ?? AppHelper.translate("exam_ranking");
                          widget.controller.printLeaderboardPdf(context, title, allItems);
                        },
                        style: IconButton.styleFrom(
                          backgroundColor: const Color(0xFF4F46E5).withOpacity(0.08),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                            side: BorderSide(
                              color: const Color(0xFF4F46E5).withOpacity(0.22),
                            ),
                          ),
                        ),
                        icon: const Icon(
                          Remix.printer_line,
                          size: 17,
                          color: Color(0xFF4F46E5),
                        ),
                      ),
                    ],
                  ],
                ),

                const SizedBox(height: 18),

                // ==========================================
                // 2. SMART LEADERBOARD INSIGHTS KPI STRIP
                // ==========================================
                _buildSmartAnalyticsStrip(context, textPrimary, textSecondary, borderColor),

                // ==========================================
                // 3. STUDENT PERSONAL SMART STANDING BANNER
                // ==========================================
                if (widget.controller.isStudent && myItem != null) ...[
                  const SizedBox(height: 16),
                  _buildMyStandingBanner(context, myItem, textPrimary, textSecondary),
                ],

                // ==========================================
                // 4. INTERACTIVE 3D PODIUM & 3D CHAMPION SWIPE DECK
                // ==========================================
                if (_show3DPodiumShowcase && podiumItems.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  _buildInteractive3DPodiumSection(
                    context,
                    podiumItems,
                    textPrimary,
                    textSecondary,
                    borderColor,
                    isDark,
                  ),
                  const SizedBox(height: 18),
                  _build3DChampionSwipeDeck(
                    context,
                    podiumItems,
                    textPrimary,
                    textSecondary,
                    borderColor,
                    isDark,
                  ),
                ],

                const SizedBox(height: 20),
                Divider(height: 1, color: borderColor),
                const SizedBox(height: 16),

                // ==========================================
                // 5. SMART FILTER, CLASS & SORT TOOLBAR
                // ==========================================
                _buildSmartFilterToolbar(context, textPrimary, textSecondary, borderColor, isDark),

                const SizedBox(height: 14),

                // ==========================================
                // 6. LEADERBOARD LIST OR MINIMALIST GRID
                // ==========================================
                if (displayItems.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 28),
                    child: Center(
                      child: Text(
                        AppHelper.translate("no_matching_participants"),
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: textSecondary,
                        ),
                      ),
                    ),
                  )
                else if (widget.controller.leaderboardLayoutMode.value == 'grid')
                  _buildMinimalistLeaderboardGrid(
                    context,
                    displayItems,
                    textPrimary,
                    textSecondary,
                    borderColor,
                  )
                else
                  ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: displayItems.length,
                    padding: EdgeInsets.zero,
                    separatorBuilder: (_, __) => const SizedBox(height: 6),
                    itemBuilder: (context, index) => _buildSleekLeaderboardRow(
                      context,
                      displayItems[index],
                      textPrimary,
                      textSecondary,
                      borderColor,
                    ),
                  ),

                // View Full Rankings Button if more items exist
                if (filteredItems.length > 12 || (!widget.controller.isStudent && allItems.length > 10)) ...[
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 44,
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF4F46E5),
                        side: BorderSide(
                          color: const Color(0xFF4F46E5).withOpacity(0.25),
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () => _showFullLeaderboardBottomSheet(context, filteredItems),
                      icon: const Icon(Remix.list_ordered, size: 16),
                      label: Text(
                        AppHelper.translate("view_full_rankings"),
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          )
          .animate()
          .fade(duration: 350.ms)
          .slideY(
            begin: 0.03,
            curve: Curves.easeOutCubic,
          );
    });
  }

  // ============================================================================
  // SMART ANALYTICS KPI STRIP
  // ============================================================================

  Widget _buildSmartAnalyticsStrip(
    BuildContext context,
    Color textPrimary,
    Color textSecondary,
    Color borderColor,
  ) {
    final avgScore = widget.controller.leaderboardAverageScore;
    final passRate = widget.controller.leaderboardPassRate;
    final cleanCount = widget.controller.leaderboardCleanIntegrityCount;
    final totalCount = widget.controller.leaderboard.length;
    final avgSecs = widget.controller.leaderboardAverageDurationSeconds;

    final metrics = [
      (
        label: AppHelper.translate("average_score"),
        value: '${avgScore.toStringAsFixed(1)}%',
        icon: Remix.bar_chart_2_line,
        accent: const Color(0xFF4F46E5),
      ),
      (
        label: AppHelper.translate("pass_rate_label"),
        value: '${passRate.toStringAsFixed(0)}%',
        icon: Remix.checkbox_circle_line,
        accent: const Color(0xFF0D9488),
      ),
      (
        label: AppHelper.translate("clean_integrity_label"),
        value: '$cleanCount/$totalCount',
        icon: Remix.shield_check_line,
        accent: const Color(0xFF0284C7),
      ),
      (
        label: AppHelper.translate("avg_working_time"),
        value: _formatDuration(avgSecs),
        icon: Remix.timer_line,
        accent: const Color(0xFFD97706),
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 560;
        final itemWidth = isWide ? (constraints.maxWidth - 30) / 4 : (constraints.maxWidth - 10) / 2;

        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: metrics.map((m) {
            return Container(
              width: itemWidth,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              decoration: BoxDecoration(
                color: m.accent.withOpacity(0.05),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: m.accent.withOpacity(0.16)),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: m.accent.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Icon(m.icon, size: 15, color: m.accent),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          m.value,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: textPrimary,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 1),
                        Text(
                          m.label,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: textSecondary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
        );
      },
    );
  }

  // ============================================================================
  // PERSONAL SMART STANDING BANNER (STUDENT)
  // ============================================================================

  Widget _buildMyStandingBanner(
    BuildContext context,
    LeaderboardItem myItem,
    Color textPrimary,
    Color textSecondary,
  ) {
    final percentile = widget.controller.myTopPercentile;
    final badgeKey = widget.controller.getSmartBadgeKey(myItem);
    final accent = const Color(0xFF4F46E5);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: accent.withOpacity(0.06),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accent.withOpacity(0.22)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: accent,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '#${myItem.rank}',
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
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
                        AppHelper.translate("your_standing_label"),
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: textPrimary,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0D9488).withOpacity(0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '${AppHelper.translate("top_percentile_badge")} ${percentile.toStringAsFixed(0)}%',
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF0D9488),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  '${myItem.result.markPercentage.toStringAsFixed(1)}% • ${_formatDuration(myItem.result.timeSpentSeconds)}',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: textSecondary,
                  ),
                ),
              ],
            ),
          ),
          if (badgeKey.isNotEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              decoration: BoxDecoration(
                color: _smartBadgeColor(badgeKey).withOpacity(0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    _smartBadgeIcon(badgeKey),
                    size: 13,
                    color: _smartBadgeColor(badgeKey),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    AppHelper.translate(badgeKey),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: _smartBadgeColor(badgeKey),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  // ============================================================================
  // INTERACTIVE 3D ISOMETRIC PODIUM SECTION
  // ============================================================================

  Widget _buildInteractive3DPodiumSection(
    BuildContext context,
    List<LeaderboardItem> podiumItems,
    Color textPrimary,
    Color textSecondary,
    Color borderColor,
    bool isDark,
  ) {
    final LeaderboardItem? rank1 = podiumItems.isNotEmpty ? podiumItems[0] : null;
    final LeaderboardItem? rank2 = podiumItems.length > 1 ? podiumItems[1] : null;
    final LeaderboardItem? rank3 = podiumItems.length > 2 ? podiumItems[2] : null;

    return GestureDetector(
      onPanUpdate: (details) {
        setState(() {
          _podiumTiltY = (_podiumTiltY + details.delta.dx * 0.005).clamp(-0.35, 0.35);
          _podiumTiltX = (_podiumTiltX - details.delta.dy * 0.005).clamp(-0.28, 0.25);
        });
      },
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(12, 20, 12, 16),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: borderColor),
        ),
        child: AnimatedBuilder(
          animation: _podiumAnimController,
          builder: (context, _) {
            final floatOffset = math.sin(_podiumAnimController.value * 2 * math.pi) * 3.0;
            return Stack(
              alignment: Alignment.bottomCenter,
              children: [
                // Subtle 3D Isometric Grid Floor
                Positioned.fill(
                  child: CustomPaint(
                    painter: _Minimalist3DPodiumStagePainter(
                      progress: _podiumAnimController.value,
                      tiltX: _podiumTiltX,
                      tiltY: _podiumTiltY,
                      isDark: isDark,
                    ),
                  ),
                ),
                // 3D Pillars Row
                Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.identity()
                    ..setEntry(3, 2, 0.001)
                    ..rotateX(_podiumTiltX * 0.35)
                    ..rotateY(_podiumTiltY * 0.35),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (rank2 != null)
                        Flexible(
                          child: _build3DPillarItem(
                            context,
                            rank2,
                            2,
                            const Color(0xFF64748B),
                            108 + floatOffset * 0.5,
                            textPrimary,
                            textSecondary,
                            isDark,
                          ),
                        ),
                      if (rank2 != null) const SizedBox(width: 10),
                      if (rank1 != null)
                        Flexible(
                          child: _build3DPillarItem(
                            context,
                            rank1,
                            1,
                            const Color(0xFFD97706),
                            142 + floatOffset,
                            textPrimary,
                            textSecondary,
                            isDark,
                          ),
                        ),
                      if (rank3 != null) const SizedBox(width: 10),
                      if (rank3 != null)
                        Flexible(
                          child: _build3DPillarItem(
                            context,
                            rank3,
                            3,
                            const Color(0xFFB45309),
                            86 - floatOffset * 0.4,
                            textPrimary,
                            textSecondary,
                            isDark,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _build3DPillarItem(
    BuildContext context,
    LeaderboardItem item,
    int rank,
    Color color,
    double pillarHeight,
    Color textPrimary,
    Color textSecondary,
    bool isDark,
  ) {
    final currentUser = widget.controller.userController.userData.value;
    final bool isMe = item.result.studentId == currentUser?.id;
    final String primaryName = isMe ? AppHelper.translate("you") : (item.result.studentName.isNotEmpty ? item.result.studentName : AppHelper.translate("unknown_label"));

    final double pillarWidth = rank == 1 ? 104.0 : 88.0;
    final double avatarSize = rank == 1 ? 60.0 : 50.0;

    return GestureDetector(
      onTap: () {
        widget.controller.setChampionCardIndex(rank - 1, 3);
        if (!widget.controller.isStudent) {
          _showTeacherActionForStudent(context, item);
        }
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          if (rank == 1)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Icon(
                Remix.vip_crown_fill,
                color: color,
                size: 26,
              ),
            ),
          Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.bottomCenter,
            children: [
              Container(
                width: avatarSize,
                height: avatarSize,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Theme.of(context).cardColor,
                  border: Border.all(color: color.withOpacity(0.85), width: 2.5),
                ),
                padding: const EdgeInsets.all(2),
                child: ImageWidget(
                  width: avatarSize - 4,
                  height: avatarSize - 4,
                  imageUrl: item.result.studentImage,
                  borderRadius: avatarSize / 2,
                  bgColor: AppHelper.getBgImageColor(item.result.studentId),
                  initial: AppHelper.getInitials(primaryName),
                  initialFontSize: rank == 1 ? 20 : 16,
                ),
              ),
              Positioned(
                bottom: -7,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '#$rank',
                    style: const TextStyle(
                      fontSize: 10,
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: pillarWidth,
            child: Column(
              children: [
                Text(
                  primaryName.split(' ').first,
                  style: TextStyle(
                    fontSize: rank == 1 ? 13 : 12,
                    fontWeight: FontWeight.w700,
                    color: textPrimary,
                  ),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  '${item.result.markPercentage.toStringAsFixed(1)}%',
                  style: TextStyle(
                    fontSize: rank == 1 ? 13 : 11,
                    fontWeight: FontWeight.w800,
                    color: color,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: pillarWidth,
            height: pillarHeight,
            child: Stack(
              alignment: Alignment.center,
              children: [
                CustomPaint(
                  size: Size(pillarWidth, pillarHeight),
                  painter: _Minimalist3DIsoPillarPainter(
                    color: color,
                    isDark: isDark,
                    tiltY: _podiumTiltY,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Text(
                    '$rank',
                    style: TextStyle(
                      fontSize: rank == 1 ? 38 : 30,
                      fontWeight: FontWeight.w900,
                      color: color.withOpacity(isDark ? 0.55 : 0.45),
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

  // ============================================================================
  // 3D TOP-3 CHAMPION CARD-STACK SWIPE DECK
  // ============================================================================

  Widget _build3DChampionSwipeDeck(
    BuildContext context,
    List<LeaderboardItem> podiumItems,
    Color textPrimary,
    Color textSecondary,
    Color borderColor,
    bool isDark,
  ) {
    final count = podiumItems.length;
    if (count == 0) return const SizedBox.shrink();

    final activeIdx = widget.controller.activeChampionCardIndex.value.clamp(0, count - 1);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: List.generate(count, (idx) {
                final selected = idx == activeIdx;
                final rank = idx + 1;
                final accent = _rankAccentColor(rank);
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => widget.controller.setChampionCardIndex(idx, count),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: selected ? accent.withOpacity(0.14) : Colors.transparent,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: selected ? accent : borderColor,
                        ),
                      ),
                      child: Text(
                        '#$rank',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: selected ? accent : textSecondary,
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
            if (count > 1)
              Row(
                children: [
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: () => widget.controller.setChampionCardIndex(activeIdx - 1, count),
                    icon: Icon(Remix.arrow_left_s_line, size: 18, color: textSecondary),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: () => widget.controller.setChampionCardIndex(activeIdx + 1, count),
                    icon: Icon(Remix.arrow_right_s_line, size: 18, color: textSecondary),
                  ),
                ],
              ),
          ],
        ),
        const SizedBox(height: 8),
        GestureDetector(
          onHorizontalDragUpdate: (details) {
            setState(() {
              _championDragOffset = (_championDragOffset + details.delta.dx).clamp(-150.0, 150.0);
            });
          },
          onHorizontalDragEnd: (details) => _handleChampionSwipeEnd(details, count),
          child: SizedBox(
            height: 138,
            child: Stack(
              clipBehavior: Clip.none,
              children: List.generate(math.min(count, 3), (layerIndex) {
                final reversedLayer = math.min(count, 3) - 1 - layerIndex;
                final itemIdx = (activeIdx + reversedLayer) % count;
                final item = podiumItems[itemIdx];
                final isFront = reversedLayer == 0;

                final double dragFraction = (_championDragOffset / 150.0).clamp(-1.0, 1.0);
                final double scale = isFront ? 1.0 - (dragFraction.abs() * 0.03) : 1.0 - (reversedLayer * 0.045);
                final double translateY = reversedLayer * 8.0;
                final double translateX = isFront ? _championDragOffset : reversedLayer * 6.0;
                final double rotateY = isFront ? dragFraction * 0.16 : 0.0;

                return AnimatedPositioned(
                  duration: _championDragOffset == 0 ? const Duration(milliseconds: 260) : Duration.zero,
                  curve: Curves.easeOutCubic,
                  left: 0,
                  right: 0,
                  top: translateY,
                  bottom: -translateY,
                  child: Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.identity()
                      ..setEntry(3, 2, 0.0012)
                      ..translate(translateX, 0.0, 0.0)
                      ..scale(scale)
                      ..rotateY(rotateY),
                    child: Opacity(
                      opacity: (1.0 - reversedLayer * 0.25).clamp(0.3, 1.0),
                      child: _buildChampionDeckCard(
                        context,
                        item,
                        textPrimary,
                        textSecondary,
                        borderColor,
                        isDark,
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildChampionDeckCard(
    BuildContext context,
    LeaderboardItem item,
    Color textPrimary,
    Color textSecondary,
    Color borderColor,
    bool isDark,
  ) {
    final currentUser = widget.controller.userController.userData.value;
    final bool isMe = item.result.studentId == currentUser?.id;
    final String actualName = item.result.studentName.isNotEmpty ? item.result.studentName : AppHelper.translate("unknown_label");
    final String displayName = isMe ? AppHelper.translate("you_label") : actualName;
    final String className = item.result.classroomName.isNotEmpty ? item.result.classroomName : widget.controller.getClassName(item.result.classroomId);
    final Color rankColor = _rankAccentColor(item.rank);
    final String badgeKey = widget.controller.getSmartBadgeKey(item);
    final double efficiency = widget.controller.getEfficiencyScore(item);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: widget.controller.isStudent ? null : () => _showTeacherActionForStudent(context, item),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E293B) : Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: rankColor.withOpacity(0.35),
              width: 1.2,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  ImageWidget(
                    width: 44,
                    height: 44,
                    imageUrl: item.result.studentImage,
                    borderRadius: 22,
                    bgColor: AppHelper.getBgImageColor(item.result.studentId),
                    initial: AppHelper.getInitials(displayName),
                    initialFontSize: 15,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: rankColor.withOpacity(0.14),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                '#${item.rank}',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: rankColor,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                displayName,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: textPrimary,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          className,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: textSecondary,
                          ),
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
                        '${item.result.markPercentage.toStringAsFixed(1)}%',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          color: rankColor,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      if (badgeKey.isNotEmpty)
                        Text(
                          AppHelper.translate(badgeKey),
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: _smartBadgeColor(badgeKey),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
              Divider(height: 1, color: borderColor),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _buildMiniStatPill(
                    icon: Remix.time_line,
                    label: _formatDuration(item.result.timeSpentSeconds),
                    color: textSecondary,
                  ),
                  _buildMiniStatPill(
                    icon: Remix.flashlight_line,
                    label: '${efficiency.toStringAsFixed(1)} ${AppHelper.translate("pts_per_min")}',
                    color: const Color(0xFF0284C7),
                  ),
                  _buildMiniStatPill(
                    icon: Remix.shield_check_line,
                    label: (item.result.suspiciousAttempts + item.result.aiSuspiciousAttempts) == 0 ? AppHelper.translate("badge_clean_integrity") : '${item.result.suspiciousAttempts + item.result.aiSuspiciousAttempts} ${AppHelper.translate("violations_short")}',
                    color: (item.result.suspiciousAttempts + item.result.aiSuspiciousAttempts) == 0 ? const Color(0xFF0D9488) : const Color(0xFFE11D48),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMiniStatPill({
    required IconData icon,
    required String label,
    required Color color,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: color),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: color,
          ),
        ),
      ],
    );
  }

  // ============================================================================
  // SMART FILTER, SEARCH & SORT TOOLBAR
  // ============================================================================

  Widget _buildSmartFilterToolbar(
    BuildContext context,
    Color textPrimary,
    Color textSecondary,
    Color borderColor,
    bool isDark,
  ) {
    final classIds = widget.controller.leaderboardAvailableClassIds;

    final tiers = [
      ('all', AppHelper.translate("tier_all")),
      ('top10', AppHelper.translate("top_10")),
      ('passed', AppHelper.translate("passed")),
      ('clean', AppHelper.translate("tier_clean_integrity")),
    ];

    final sorts = [
      ('rank', AppHelper.translate("sort_by_rank"), Remix.trophy_line),
      ('speed', AppHelper.translate("sort_by_speed"), Remix.timer_flash_line),
      ('efficiency', AppHelper.translate("sort_by_efficiency"), Remix.flashlight_line),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Search Input
        TextField(
          controller: _searchController,
          onChanged: (val) => widget.controller.leaderboardSearchQuery.value = val,
          style: TextStyle(fontSize: 13, color: textPrimary),
          decoration: InputDecoration(
            isDense: true,
            hintText: AppHelper.translate("search_student_or_class"),
            hintStyle: TextStyle(fontSize: 12, color: textSecondary),
            prefixIcon: Icon(Remix.search_line, size: 17, color: textSecondary),
            suffixIcon: widget.controller.leaderboardSearchQuery.value.isNotEmpty
                ? IconButton(
                    icon: Icon(Remix.close_circle_line, size: 16, color: textSecondary),
                    onPressed: () {
                      _searchController.clear();
                      widget.controller.leaderboardSearchQuery.value = '';
                    },
                  )
                : null,
            filled: true,
            fillColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: borderColor),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: borderColor),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Color(0xFF4F46E5)),
            ),
          ),
        ),
        const SizedBox(height: 10),

        // Tier Filter & Sort Chips Row
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              ...tiers.map((t) {
                final isSelected = widget.controller.selectedLeaderboardTier.value == t.$1;
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => widget.controller.selectedLeaderboardTier.value = t.$1,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: isSelected ? const Color(0xFF4F46E5).withOpacity(0.12) : Colors.transparent,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: isSelected ? const Color(0xFF4F46E5) : borderColor,
                        ),
                      ),
                      child: Text(
                        t.$2,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                          color: isSelected ? const Color(0xFF4F46E5) : textSecondary,
                        ),
                      ),
                    ),
                  ),
                );
              }),
              Container(
                width: 1,
                height: 18,
                margin: const EdgeInsets.symmetric(horizontal: 6),
                color: borderColor,
              ),
              ...sorts.map((s) {
                final isSelected = widget.controller.leaderboardSortMode.value == s.$1;
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => widget.controller.leaderboardSortMode.value = s.$1,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: isSelected ? const Color(0xFF0D9488).withOpacity(0.12) : Colors.transparent,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: isSelected ? const Color(0xFF0D9488) : borderColor,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            s.$3,
                            size: 12,
                            color: isSelected ? const Color(0xFF0D9488) : textSecondary,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            s.$2,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                              color: isSelected ? const Color(0xFF0D9488) : textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ],
          ),
        ),

        // Classroom Filter Row (if multiple classrooms exist)
        if (classIds.length > 1) ...[
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildClassFilterChip(
                  id: 'all',
                  label: AppHelper.translate("all_classes"),
                  borderColor: borderColor,
                  textSecondary: textSecondary,
                ),
                ...classIds.map(
                  (cId) => _buildClassFilterChip(
                    id: cId,
                    label: widget.controller.getClassName(cId),
                    borderColor: borderColor,
                    textSecondary: textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildClassFilterChip({
    required String id,
    required String label,
    required Color borderColor,
    required Color textSecondary,
  }) {
    final isSelected = widget.controller.selectedLeaderboardClassId.value == id;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: InkWell(
        borderRadius: BorderRadius.circular(9),
        onTap: () => widget.controller.selectedLeaderboardClassId.value = id,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: isSelected ? const Color(0xFF0284C7).withOpacity(0.1) : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(
              color: isSelected ? const Color(0xFF0284C7) : borderColor,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
              color: isSelected ? const Color(0xFF0284C7) : textSecondary,
            ),
          ),
        ),
      ),
    );
  }

  // ============================================================================
  // MINIMALIST LIST ROW & MODERN MINIMALIST GRID CARDS
  // ============================================================================

  Widget _buildSleekLeaderboardRow(
    BuildContext context,
    LeaderboardItem item,
    Color textPrimary,
    Color textSecondary,
    Color borderColor,
  ) {
    final currentUser = widget.controller.userController.userData.value;
    final bool isMe = item.result.studentId == currentUser?.id;

    final String actualName = item.result.studentName.isNotEmpty ? item.result.studentName : AppHelper.translate("unknown_label");
    final String actualClass = item.result.classroomName.isNotEmpty ? item.result.classroomName : widget.controller.getClassName(item.result.classroomId);
    final String displayName = isMe ? AppHelper.translate("you_label") : actualName;
    final String badgeKey = widget.controller.getSmartBadgeKey(item);
    final Color rankColor = _rankAccentColor(item.rank);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: widget.controller.isStudent ? null : () => _showTeacherActionForStudent(context, item),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 12),
          decoration: BoxDecoration(
            color: isMe ? const Color(0xFF4F46E5).withOpacity(0.06) : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isMe ? const Color(0xFF4F46E5).withOpacity(0.25) : borderColor.withOpacity(0.6),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 32,
                height: 26,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: item.rank <= 3 ? rankColor.withOpacity(0.12) : Colors.transparent,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '#${item.rank}',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: item.rank <= 3 ? rankColor : (isMe ? const Color(0xFF4F46E5) : textSecondary),
                    fontSize: 12,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              ImageWidget(
                width: 34,
                height: 34,
                imageUrl: item.result.studentImage,
                borderRadius: 17,
                bgColor: AppHelper.getBgImageColor(item.result.studentId),
                initial: AppHelper.getInitials(displayName),
                initialFontSize: 12,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            displayName,
                            style: TextStyle(
                              fontWeight: isMe ? FontWeight.w700 : FontWeight.w600,
                              fontSize: 13,
                              color: textPrimary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (badgeKey.isNotEmpty) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: _smartBadgeColor(badgeKey).withOpacity(0.1),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              AppHelper.translate(badgeKey),
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w700,
                                color: _smartBadgeColor(badgeKey),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$actualClass • ${_formatDuration(item.result.timeSpentSeconds)}',
                      style: TextStyle(
                        fontSize: 11,
                        color: textSecondary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${item.result.markPercentage.toStringAsFixed(1)}%',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                      color: isMe ? const Color(0xFF4F46E5) : textPrimary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  if (!widget.controller.isStudent) ...[
                    const SizedBox(width: 4),
                    Icon(
                      EvaIcons.chevronRight,
                      size: 16,
                      color: textSecondary,
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMinimalistLeaderboardGrid(
    BuildContext context,
    List<LeaderboardItem> items,
    Color textPrimary,
    Color textSecondary,
    Color borderColor,
  ) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final int columns = constraints.maxWidth >= 720 ? 3 : (constraints.maxWidth >= 440 ? 2 : 1);
        final double spacing = 10.0;
        final double cardWidth = (constraints.maxWidth - (spacing * (columns - 1))) / columns;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: items.map((item) {
            final currentUser = widget.controller.userController.userData.value;
            final bool isMe = item.result.studentId == currentUser?.id;
            final String actualName = item.result.studentName.isNotEmpty ? item.result.studentName : AppHelper.translate("unknown_label");
            final String displayName = isMe ? AppHelper.translate("you_label") : actualName;
            final String actualClass = item.result.classroomName.isNotEmpty ? item.result.classroomName : widget.controller.getClassName(item.result.classroomId);
            final Color accent = _rankAccentColor(item.rank);
            final String badgeKey = widget.controller.getSmartBadgeKey(item);

            return SizedBox(
              width: cardWidth,
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: widget.controller.isStudent ? null : () => _showTeacherActionForStudent(context, item),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: isMe ? const Color(0xFF4F46E5).withOpacity(0.05) : Colors.transparent,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isMe ? const Color(0xFF4F46E5).withOpacity(0.3) : borderColor,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: accent.withOpacity(0.12),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                '#${item.rank}',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: accent,
                                ),
                              ),
                            ),
                            const Spacer(),
                            Text(
                              '${item.result.markPercentage.toStringAsFixed(1)}%',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w900,
                                color: accent,
                                fontFeatures: const [FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            ImageWidget(
                              width: 36,
                              height: 36,
                              imageUrl: item.result.studentImage,
                              borderRadius: 18,
                              bgColor: AppHelper.getBgImageColor(item.result.studentId),
                              initial: AppHelper.getInitials(displayName),
                              initialFontSize: 12,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    displayName,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: textPrimary,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    actualClass,
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: textSecondary,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              _formatDuration(item.result.timeSpentSeconds),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: textSecondary,
                              ),
                            ),
                            if (badgeKey.isNotEmpty)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(
                                  color: _smartBadgeColor(badgeKey).withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  AppHelper.translate(badgeKey),
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: _smartBadgeColor(badgeKey),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }

  // ============================================================================
  // TEACHER / ADMIN STUDENT DETAIL BOTTOM SHEET & FULL RANKINGS SHEET
  // ============================================================================

  void _showTeacherActionForStudent(BuildContext context, LeaderboardItem item) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary = isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final textSecondary = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final borderColor = isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);

    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        final totalViolations = item.result.suspiciousAttempts + item.result.aiSuspiciousAttempts;
        final hasViolations = totalViolations > 0;
        final String actualName = item.result.studentName.isNotEmpty ? item.result.studentName : AppHelper.translate("unknown_label");
        final double efficiency = widget.controller.getEfficiencyScore(item);

        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 20),
                    decoration: BoxDecoration(
                      color: borderColor,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                Row(
                  children: [
                    ImageWidget(
                      width: 44,
                      height: 44,
                      imageUrl: item.result.studentImage,
                      borderRadius: 22,
                      bgColor: AppHelper.getBgImageColor(item.result.studentId),
                      initial: AppHelper.getInitials(actualName),
                      initialFontSize: 15,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            actualName,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${AppHelper.translate("rank_label")} #${item.rank}',
                            style: const TextStyle(
                              color: Color(0xFF4F46E5),
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Text(
                  AppHelper.translate("performance_summary"),
                  style: TextStyle(
                    color: textSecondary,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                    letterSpacing: 0.4,
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: borderColor),
                  ),
                  child: Column(
                    children: [
                      _buildDetailRow(
                        context,
                        AppHelper.translate("exam_score_label"),
                        '${item.result.markPercentage.toStringAsFixed(1)}%',
                        EvaIcons.percentOutline,
                        const Color(0xFF4F46E5),
                        textSecondary,
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Divider(height: 1, color: borderColor),
                      ),
                      _buildDetailRow(
                        context,
                        AppHelper.translate("working_duration"),
                        _formatDuration(item.result.timeSpentSeconds),
                        EvaIcons.clockOutline,
                        const Color(0xFFD97706),
                        textSecondary,
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Divider(height: 1, color: borderColor),
                      ),
                      _buildDetailRow(
                        context,
                        AppHelper.translate("efficiency_index_label"),
                        '${efficiency.toStringAsFixed(1)} ${AppHelper.translate("pts_per_min")}',
                        Remix.flashlight_line,
                        const Color(0xFF0284C7),
                        textSecondary,
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Divider(height: 1, color: borderColor),
                      ),
                      _buildDetailRow(
                        context,
                        AppHelper.translate("cheating_indication_label"),
                        '$totalViolations ${AppHelper.translate("times_label")}',
                        EvaIcons.shieldOffOutline,
                        hasViolations ? const Color(0xFFE11D48) : const Color(0xFF0D9488),
                        textSecondary,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF4F46E5),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      elevation: 0,
                    ),
                    icon: const Icon(EvaIcons.pieChartOutline, size: 18),
                    label: Text(
                      AppHelper.translate("complete_statistical_analysis"),
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                    onPressed: () {
                      Navigator.pop(ctx);
                      final dummyStudent = UserModel(
                        id: item.result.studentId,
                        name: item.result.studentName,
                        image: item.result.studentImage,
                      );
                      AppRoutes.pushGlobalScreen(
                        child: ExamResultStatisticScreen(
                          result: item.result,
                          student: dummyStudent,
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildDetailRow(
    BuildContext context,
    String label,
    String value,
    IconData icon,
    Color color,
    Color textSecondary,
  ) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 17, color: color),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: textSecondary,
            ),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w800,
            color: color,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }

  void _showFullLeaderboardBottomSheet(BuildContext context, List<LeaderboardItem> items) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary = isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final textSecondary = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final borderColor = isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);

    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return DraggableScrollableSheet(
          initialChildSize: 0.78,
          minChildSize: 0.5,
          maxChildSize: 0.95,
          expand: false,
          builder: (context, scrollController) {
            return Column(
              children: [
                Container(
                  margin: const EdgeInsets.only(top: 14, bottom: 10),
                  height: 4,
                  width: 40,
                  decoration: BoxDecoration(
                    color: borderColor,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                  child: Row(
                    children: [
                      Text(
                        AppHelper.translate("exam_ranking"),
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: textPrimary,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '${items.length} ${AppHelper.translate("participants_label")}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: borderColor),
                Expanded(
                  child: ListView.separated(
                    controller: scrollController,
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                    itemCount: items.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 6),
                    itemBuilder: (context, index) => _buildSleekLeaderboardRow(
                      context,
                      items[index],
                      textPrimary,
                      textSecondary,
                      borderColor,
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

// ============================================================================
// CUSTOM PAINTERS FOR MINIMALIST 3D ISOMETRIC PODIUM & STAGE
// ============================================================================

class _Minimalist3DPodiumStagePainter extends CustomPainter {
  final double progress;
  final double tiltX;
  final double tiltY;
  final bool isDark;

  _Minimalist3DPodiumStagePainter({
    required this.progress,
    required this.tiltX,
    required this.tiltY,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height * 0.78);
    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..color = (isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)).withOpacity(0.7);

    // Draw subtle perspective rings on stage floor
    for (int i = 1; i <= 3; i++) {
      final rx = size.width * (0.18 * i);
      final ry = rx * 0.22;
      canvas.drawOval(
        Rect.fromCenter(
          center: center.translate(tiltY * 14, tiltX * 10),
          width: rx * 2,
          height: ry * 2,
        ),
        ringPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _Minimalist3DPodiumStagePainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.tiltX != tiltX || oldDelegate.tiltY != tiltY || oldDelegate.isDark != isDark;
  }
}

class _Minimalist3DIsoPillarPainter extends CustomPainter {
  final Color color;
  final bool isDark;
  final double tiltY;

  _Minimalist3DIsoPillarPainter({
    required this.color,
    required this.isDark,
    required this.tiltY,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    final double topBevel = 16.0;
    final double inset = 12.0 + (tiltY * 6.0);

    // Front face
    final frontPath = Path()
      ..moveTo(0, topBevel)
      ..lineTo(w, topBevel)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();

    final frontPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          color.withOpacity(isDark ? 0.26 : 0.20),
          color.withOpacity(0.03),
        ],
      ).createShader(Rect.fromLTWH(0, topBevel, w, h - topBevel));

    canvas.drawPath(frontPath, frontPaint);

    // Isometric top face
    final topPath = Path()
      ..moveTo(inset.clamp(4.0, w - 4.0), 0)
      ..lineTo((w - inset).clamp(4.0, w - 4.0), 0)
      ..lineTo(w, topBevel)
      ..lineTo(0, topBevel)
      ..close();

    final topPaint = Paint()..color = color.withOpacity(isDark ? 0.42 : 0.34);
    canvas.drawPath(topPath, topPaint);

    // Crisp minimalist 1px edges
    final borderPaint = Paint()
      ..color = color.withOpacity(0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    canvas.drawPath(frontPath, borderPaint);
    canvas.drawPath(topPath, borderPaint);
  }

  @override
  bool shouldRepaint(covariant _Minimalist3DIsoPillarPainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.isDark != isDark || oldDelegate.tiltY != tiltY;
  }
}
