import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/config/themes/app_theme.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../controllers/online_exam_detail_controller.dart';
import '../views/exam_result_statistic_screen.dart';

class ExamLeaderboardSection extends StatefulWidget {
  final OnlineExamDetailController controller;

  const ExamLeaderboardSection({super.key, required this.controller});

  @override
  State<ExamLeaderboardSection> createState() => _ExamLeaderboardSectionState();
}

class _ExamLeaderboardSectionState extends State<ExamLeaderboardSection> {
  final TextEditingController _searchCtrl = TextEditingController();

  Color get _brandBlue => AppTheme.primary(context);
  Color get _ongoingGreen => AppTheme.successColor;
  Color get _goldColor => AppTheme.warningColor;

  bool get _isDark => AppTheme.isDark(context);
  Color get _cardBg => AppTheme.cardBg(context);
  Color get _subtleBg => AppTheme.subtleBg(context);
  Color get _borderColor => AppTheme.borderColor(context);
  Color get _textMain => AppTheme.textMain(context);
  Color get _textSub => AppTheme.textSub(context);

  @override
  void initState() {
    super.initState();
    _searchCtrl.text = widget.controller.leaderboardSearchQuery.value;
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  String _formatDuration(int totalSecs) {
    if (totalSecs <= 0) return '-';
    final m = totalSecs ~/ 60;
    final s = totalSecs % 60;
    if (m > 0) return '${m}m ${s}s';
    return '${s}s';
  }

  void _showTeacherActionForStudent(
    BuildContext context,
    LeaderboardItem item,
  ) {
    final result = item.result;
    final student = UserModel(
      id: result.studentId,
      name: result.studentName.isNotEmpty ? result.studentName : AppHelper.translate("unknown_student"),
      image: result.studentImage,
      role: 'student',
    );
    AppRoutes.pushGlobalScreen(
      child: ExamResultStatisticScreen(result: result, student: student),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = ResponsiveBuilder.isDesktop(context);

    return Obx(() {
      if (widget.controller.isLeaderboardLoading.value) {
        return Container(
          padding: const EdgeInsets.all(32),
          alignment: Alignment.center,
          child: const SizedBox(
            height: 22,
            width: 22,
            child: LoadingAnimationWidget(),
          ),
        );
      }

      final allItems = widget.controller.leaderboard;
      if (allItems.isEmpty) {
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
          decoration: BoxDecoration(
            color: _subtleBg,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: _borderColor, width: 0.8),
          ),
          child: Column(
            children: [
              Icon(
                EvaIcons.awardOutline,
                size: 26,
                color: _textSub.withOpacity(0.45),
              ),
              const SizedBox(height: 8),
              Text(
                AppHelper.translate("no_leaderboard_data"),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: _textSub,
                ),
              ),
            ],
          ),
        );
      }

      final filteredItems = widget.controller.filteredLeaderboard;
      final podiumItems = allItems.take(3).toList();
      final myStanding = widget.controller.myLeaderboardItem;
      final currentUser = widget.controller.userController.userData.value;
      final canPrint = currentUser?.role == 'admin' || currentUser?.role == 'teacher' || currentUser?.role == 'principal';

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Header Row with Print & Refresh
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: _brandBlue.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Icon(
                  EvaIcons.awardOutline,
                  size: 14.5,
                  color: _brandBlue,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  AppHelper.translate("hall_of_fame"),
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: _textMain,
                  ),
                ),
              ),
              InkWell(
                onTap: widget.controller.refreshLeaderboard,
                borderRadius: BorderRadius.circular(7),
                child: Container(
                  height: 32,
                  padding: const EdgeInsets.symmetric(horizontal: 9),
                  decoration: BoxDecoration(
                    color: _subtleBg,
                    borderRadius: BorderRadius.circular(7),
                    border: Border.all(color: _borderColor, width: 0.8),
                  ),
                  child: Icon(
                    Remix.refresh_line,
                    size: 13.5,
                    color: _textSub,
                  ),
                ),
              ),
              if (canPrint) ...[
                const SizedBox(width: 6),
                InkWell(
                  onTap: () {
                    final title = widget.controller.exam.value?.title ?? AppHelper.translate("exam_ranking");
                    widget.controller.printLeaderboardPdf(
                      context,
                      title,
                      filteredItems.isNotEmpty ? filteredItems : allItems,
                    );
                  },
                  borderRadius: BorderRadius.circular(7),
                  child: Container(
                    height: 32,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      color: _brandBlue.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(7),
                      border: Border.all(
                        color: _brandBlue.withOpacity(0.4),
                        width: 0.8,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Remix.printer_line,
                          size: 13.5,
                          color: _brandBlue,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          AppHelper.translate("print_pdf"),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: _brandBlue,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),

          // 2. Architectural Flat 4-KPI Analytics Strip
          _buildAnalyticsSummaryRow(isDesktop: isDesktop),
          const SizedBox(height: 12),

          // 3. Student's Personal Standing Banner
          if (widget.controller.isStudent && myStanding != null) ...[
            _buildMyStandingBanner(myStanding, allItems.length),
            const SizedBox(height: 12),
          ],

          // 4. Flat Architectural Top-3 Podium Cards
          if (podiumItems.isNotEmpty) ...[
            _buildCleanTop3Podium(podiumItems, isDesktop: isDesktop),
            const SizedBox(height: 14),
          ],

          // 5. Filter & Search Toolbar
          _buildFilterToolbar(isDesktop: isDesktop),
          const SizedBox(height: 10),

          // 6. Rankings List / Grid
          if (filteredItems.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
              decoration: BoxDecoration(
                color: _subtleBg,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _borderColor, width: 0.7),
              ),
              child: Center(
                child: Text(
                  AppHelper.translate("no_matching_participants"),
                  style: TextStyle(fontSize: 11.5, color: _textSub),
                ),
              ),
            )
          else if (isDesktop && widget.controller.leaderboardLayoutMode.value == 'grid')
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: filteredItems.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisExtent: 62,
                crossAxisSpacing: 8,
                mainAxisSpacing: 8,
              ),
              itemBuilder: (context, index) => _buildLeaderboardRow(
                context,
                filteredItems[index],
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: filteredItems.length,
              separatorBuilder: (_, __) => const SizedBox(height: 6),
              itemBuilder: (context, index) => _buildLeaderboardRow(
                context,
                filteredItems[index],
              ),
            ),
        ],
      );
    });
  }

  Widget _buildAnalyticsSummaryRow({required bool isDesktop}) {
    final avg = widget.controller.leaderboardAverageScore.toStringAsFixed(1);
    final high = widget.controller.leaderboardHighestScore.toStringAsFixed(1);
    final pass = widget.controller.leaderboardPassRate.toStringAsFixed(0);
    final clean = widget.controller.leaderboardCleanIntegrityCount;
    final total = widget.controller.leaderboard.length;

    final cards = [
      _buildFlatStatCard(
        label: AppHelper.translate("average_score"),
        value: '$avg%',
        accentBarColor: _brandBlue,
      ),
      _buildFlatStatCard(
        label: AppHelper.translate("highest_score"),
        value: '$high%',
        accentBarColor: _goldColor,
      ),
      _buildFlatStatCard(
        label: AppHelper.translate("pass_rate"),
        value: '$pass%',
        accentBarColor: _ongoingGreen,
      ),
      _buildFlatStatCard(
        label: AppHelper.translate("clean_integrity_label"),
        value: '$clean/$total',
        accentBarColor: AppTheme.neutralColor,
      ),
    ];

    if (!isDesktop) {
      return Column(
        children: [
          Row(
            children: [
              Expanded(child: cards[0]),
              const SizedBox(width: 8),
              Expanded(child: cards[1]),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: cards[2]),
              const SizedBox(width: 8),
              Expanded(child: cards[3]),
            ],
          ),
        ],
      );
    }

    return Row(
      children: [
        Expanded(child: cards[0]),
        const SizedBox(width: 8),
        Expanded(child: cards[1]),
        const SizedBox(width: 8),
        Expanded(child: cards[2]),
        const SizedBox(width: 8),
        Expanded(child: cards[3]),
      ],
    );
  }

  Widget _buildFlatStatCard({
    required String label,
    required String value,
    required Color accentBarColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 11,
        vertical: 8,
      ),
      decoration: BoxDecoration(
        color: _subtleBg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _borderColor, width: 0.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 4.5,
                height: 4.5,
                decoration: BoxDecoration(
                  color: accentBarColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w400,
                    color: _textSub,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2.5),
          Text(
            value,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: _textMain,
              height: 1.1,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMyStandingBanner(LeaderboardItem myItem, int totalCount) {
    final pct = widget.controller.myTopPercentile.toStringAsFixed(0);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: _subtleBg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _borderColor, width: 0.8),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(
              color: _brandBlue.withOpacity(0.1),
              borderRadius: BorderRadius.circular(5),
            ),
            child: Text(
              '#${myItem.rank}',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: _brandBlue,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '${AppHelper.translate("your_standing_label")} • ${AppHelper.translate("top_percentile_badge")} $pct% ($totalCount ${AppHelper.translate("participants")})',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                color: _textMain,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '${myItem.result.markPercentage.toStringAsFixed(1)}%',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: _textMain,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCleanTop3Podium(
    List<LeaderboardItem> topItems, {
    required bool isDesktop,
  }) {
    if (!isDesktop) {
      return Column(
        children: topItems
            .map(
              (item) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: _buildPodiumCard(item),
              ),
            )
            .toList(),
      );
    }

    return Row(
      children: [
        for (int i = 0; i < topItems.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(child: _buildPodiumCard(topItems[i])),
        ],
      ],
    );
  }

  Widget _buildPodiumCard(LeaderboardItem item) {
    final rank = item.rank;
    final Color barColor = rank == 1
        ? AppTheme.warningColor
        : rank == 2
        ? AppTheme.neutralColor
        : const Color(0xFFB45309);

    final rankBadge = AppTheme.softBadge(
      context,
      rank == 1 ? AppStatusTone.warning : AppStatusTone.neutral,
    );
    final Color rankBg = rankBadge.bg;
    final Color rankText = rankBadge.text;

    final currentUser = widget.controller.userController.userData.value;
    final bool isMe = item.result.studentId == currentUser?.id;
    final name = item.result.studentName.isNotEmpty ? item.result.studentName : AppHelper.translate("unknown_student");
    final className = item.result.classroomName.isNotEmpty ? item.result.classroomName : widget.controller.getClassName(item.result.classroomId);
    final scoreStr = item.result.markPercentage % 1 == 0 ? item.result.markPercentage.toInt().toString() : item.result.markPercentage.toStringAsFixed(1);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: widget.controller.isStudent ? null : () => _showTeacherActionForStudent(context, item),
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 11,
            vertical: 9,
          ),
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: _borderColor, width: 0.8),
          ),
          child: Row(
            children: [
              ImageWidget(
                width: 32,
                height: 32,
                imageUrl: item.result.studentImage,
                borderRadius: 16,
                bgColor: AppHelper.getBgImageColor(
                  item.result.studentId,
                ),
                initial: AppHelper.getInitials(name),
                initialFontSize: 11.5,
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: rankBg,
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(
                              color: _borderColor,
                              width: 0.5,
                            ),
                          ),
                          child: Text(
                            '#$rank',
                            style: TextStyle(
                              fontSize: 8.5,
                              fontWeight: FontWeight.w600,
                              color: rankText,
                            ),
                          ),
                        ),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            isMe ? '$name (${AppHelper.translate("you")})' : name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: _textMain,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$className • ${_formatDuration(item.result.timeSpentSeconds)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10,
                        color: _textSub,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '$scoreStr%',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: _textMain,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFilterToolbar({required bool isDesktop}) {
    final classIds = widget.controller.leaderboardAvailableClassIds;
    final currentClass = widget.controller.selectedLeaderboardClassId.value;
    final currentTier = widget.controller.selectedLeaderboardTier.value;
    final currentSort = widget.controller.leaderboardSortMode.value;
    final currentLayout = widget.controller.leaderboardLayoutMode.value;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 34,
                child: ValueListenableBuilder<TextEditingValue>(
                  valueListenable: _searchCtrl,
                  builder: (context, val, _) {
                    return TextField(
                      controller: _searchCtrl,
                      onChanged: (v) => widget.controller.leaderboardSearchQuery.value = v,
                      style: TextStyle(fontSize: 11.5, color: _textMain),
                      decoration: InputDecoration(
                        hintText: AppHelper.translate("search_student_or_class"),
                        hintStyle: TextStyle(fontSize: 11, color: _textSub),
                        prefixIcon: Icon(
                          Remix.search_line,
                          size: 13.5,
                          color: _textSub,
                        ),
                        suffixIcon: val.text.isNotEmpty
                            ? IconButton(
                                padding: EdgeInsets.zero,
                                icon: Icon(
                                  Remix.close_circle_fill,
                                  size: 13.5,
                                  color: _textSub,
                                ),
                                onPressed: () {
                                  _searchCtrl.clear();
                                  widget.controller.leaderboardSearchQuery.value = '';
                                },
                              )
                            : null,
                        filled: true,
                        fillColor: _subtleBg,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 0,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(7),
                          borderSide: BorderSide(color: _borderColor, width: 0.8),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(7),
                          borderSide: BorderSide(color: _brandBlue, width: 1.0),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            if (isDesktop) ...[
              const SizedBox(width: 8),
              InkWell(
                onTap: () {
                  widget.controller.leaderboardLayoutMode.value = currentLayout == 'list' ? 'grid' : 'list';
                },
                borderRadius: BorderRadius.circular(7),
                child: Container(
                  height: 34,
                  padding: const EdgeInsets.symmetric(horizontal: 9),
                  decoration: BoxDecoration(
                    color: _subtleBg,
                    borderRadius: BorderRadius.circular(7),
                    border: Border.all(color: _borderColor, width: 0.8),
                  ),
                  child: Icon(
                    currentLayout == 'grid' ? Remix.list_check_2 : Remix.grid_line,
                    size: 14,
                    color: _textSub,
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          child: Row(
            children: [
              _buildFilterChip(
                label: AppHelper.translate("tier_all"),
                isSelected: currentTier == 'all',
                onTap: () => widget.controller.selectedLeaderboardTier.value = 'all',
              ),
              const SizedBox(width: 5),
              _buildFilterChip(
                label: AppHelper.translate("top_10"),
                isSelected: currentTier == 'top10',
                onTap: () => widget.controller.selectedLeaderboardTier.value = 'top10',
              ),
              const SizedBox(width: 5),
              _buildFilterChip(
                label: AppHelper.translate("passed_kkm"),
                isSelected: currentTier == 'passed',
                onTap: () => widget.controller.selectedLeaderboardTier.value = 'passed',
              ),
              const SizedBox(width: 5),
              _buildFilterChip(
                label: AppHelper.translate("tier_clean_integrity"),
                isSelected: currentTier == 'clean',
                onTap: () => widget.controller.selectedLeaderboardTier.value = 'clean',
              ),
              const SizedBox(width: 10),
              _buildFilterChip(
                label: AppHelper.translate("sort_by_rank"),
                isSelected: currentSort == 'rank',
                onTap: () => widget.controller.leaderboardSortMode.value = 'rank',
              ),
              const SizedBox(width: 5),
              _buildFilterChip(
                label: AppHelper.translate("sort_by_speed"),
                isSelected: currentSort == 'speed',
                onTap: () => widget.controller.leaderboardSortMode.value = 'speed',
              ),
              if (classIds.length > 1) ...[
                const SizedBox(width: 10),
                _buildFilterChip(
                  label: AppHelper.translate("all_classes"),
                  isSelected: currentClass == 'all',
                  onTap: () => widget.controller.selectedLeaderboardClassId.value = 'all',
                ),
                ...classIds.map(
                  (cid) => Padding(
                    padding: const EdgeInsets.only(left: 5),
                    child: _buildFilterChip(
                      label: widget.controller.getClassName(cid),
                      isSelected: currentClass == cid,
                      onTap: () => widget.controller.selectedLeaderboardClassId.value = cid,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFilterChip({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: isSelected ? _brandBlue.withOpacity(0.08) : _subtleBg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected ? _brandBlue : _borderColor,
            width: isSelected ? 0.9 : 0.7,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
            color: isSelected ? _brandBlue : _textSub,
          ),
        ),
      ),
    );
  }

  Widget _buildLeaderboardRow(BuildContext context, LeaderboardItem item) {
    final currentUser = widget.controller.userController.userData.value;
    final bool isMe = item.result.studentId == currentUser?.id;
    final name = item.result.studentName.isNotEmpty ? item.result.studentName : AppHelper.translate("unknown_student");
    final className = item.result.classroomName.isNotEmpty ? item.result.classroomName : widget.controller.getClassName(item.result.classroomId);

    final int violations = item.result.suspiciousAttempts + item.result.aiSuspiciousAttempts;
    final kkm = (widget.controller.exam.value?.passingGrade ?? 75).toDouble();
    final isPassed = item.result.markPercentage >= kkm;

    final scoreBadge = AppTheme.softBadge(
      context,
      isPassed ? AppStatusTone.success : AppStatusTone.danger,
    );
    final Color scoreBg = scoreBadge.bg;
    final Color scoreText = scoreBadge.text;
    final dangerBadge = AppTheme.softBadge(context, AppStatusTone.danger);

    final scoreStr = item.result.markPercentage % 1 == 0 ? item.result.markPercentage.toInt().toString() : item.result.markPercentage.toStringAsFixed(1);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: widget.controller.isStudent ? null : () => _showTeacherActionForStudent(context, item),
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: _subtleBg,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isMe ? _brandBlue : _borderColor,
              width: isMe ? 1.0 : 0.6,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 26,
                height: 26,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: _cardBg,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: _borderColor, width: 0.6),
                ),
                child: Text(
                  '${item.rank}',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: _textSub,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              ImageWidget(
                width: 30,
                height: 30,
                imageUrl: item.result.studentImage,
                borderRadius: 15,
                bgColor: AppHelper.getBgImageColor(item.result.studentId),
                initial: AppHelper.getInitials(name),
                initialFontSize: 11,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      isMe ? '$name (${AppHelper.translate("you")})' : name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: _textMain,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      '$className • ${_formatDuration(item.result.timeSpentSeconds)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10,
                        color: _textSub,
                      ),
                    ),
                  ],
                ),
              ),
              if (violations > 0) ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5.5,
                    vertical: 1.5,
                  ),
                  decoration: BoxDecoration(
                    color: dangerBadge.bg,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    '$violations ${AppHelper.translate("violations_short")}',
                    style: TextStyle(
                      fontSize: 8.5,
                      fontWeight: FontWeight.w500,
                      color: dangerBadge.text,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
              ],
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                decoration: BoxDecoration(
                  color: scoreBg,
                  borderRadius: BorderRadius.circular(5),
                ),
                child: Text(
                  '$scoreStr%',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: scoreText,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
