import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:get/get.dart';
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

class _ExamLeaderboardSectionState extends State<ExamLeaderboardSection> {
  // Dekorasi container utama yang lebih subtle
  BoxDecoration _mainSectionDecoration(BuildContext context) {
    return BoxDecoration(
      color: Theme.of(context).cardColor,
      borderRadius: BorderRadius.circular(24),
      border: Border.all(
        color: Theme.of(context).dividerColor.withOpacity(0.05),
        width: 1,
      ),
      // Shadow lebih lembut agar terlihat melayang (futuristik)
      boxShadow: [
        BoxShadow(
          color: Colors.black.withOpacity(0.02),
          blurRadius: 20,
          offset: const Offset(0, 8),
        ),
      ],
    );
  }

  // Helper warna medali futuristik
  Color _getMedalColor(String rank) {
    switch (rank) {
      case '1':
        return const Color(0xFFFFD700); // Electric Gold
      case '2':
        return const Color(0xFFC0C0C0); // Silver Metallic
      case '3':
        return const Color(0xFFCD7F32); // Bronze Bronze
      default:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      if (widget.controller.isLeaderboardLoading.value) {
        return Container(
          decoration: _mainSectionDecoration(context),
          padding: const EdgeInsets.all(24),
          child: const Center(
            child: SizedBox(
              height: 20,
              width: 20,
              child: LoadingAnimationWidget(),
            ),
          ),
        );
      }

      final allItems = widget.controller.leaderboard;
      if (allItems.isEmpty) return const SizedBox.shrink();

      final currentUser = widget.controller.userController.userData.value;
      final podiumItems = allItems.take(3).toList();
      final restOfTop10 = allItems.skip(3).take(7).toList();

      LeaderboardItem? myItemOutsideTop10;
      if (widget.controller.isStudent) {
        final myIndex = allItems.indexWhere((i) => i.result.studentId == currentUser?.id);
        if (myIndex >= 10) myItemOutsideTop10 = allItems[myIndex];
      }

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header futuristik
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  // Icon dengan background glow
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.orange.withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      EvaIcons.award,
                      size: 18,
                      color: Colors.orange.shade600,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    AppHelper.translate("hall_of_fame"),
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.5,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                ],
              ),
              Text(
                AppHelper.translate("top_10"),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: Theme.of(context).disabledColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 32),

          // Podium Section (Sekarang lebih compact)
          _buildFuturisticPodium(context, podiumItems),

          const SizedBox(height: 24),
          Divider(
            height: 1,
            color: Theme.of(context).dividerColor.withOpacity(0.05),
          ),
          const SizedBox(height: 8),

          // List Section
          if (restOfTop10.isNotEmpty)
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: restOfTop10.length,
              padding: EdgeInsets.zero,
              itemBuilder: (context, index) => _buildSleekLeaderboardRow(context, restOfTop10[index]),
            ),

          if (myItemOutsideTop10 != null) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Center(
                child: Text(
                  '•••',
                  style: TextStyle(
                    color: Theme.of(context).dividerColor,
                    fontSize: 16,
                    letterSpacing: 3,
                  ),
                ),
              ),
            ),
            _buildSleekLeaderboardRow(context, myItemOutsideTop10, isDotted: true),
          ],

          if (!widget.controller.isStudent && allItems.length > 10) ...[
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: TextButton(
                style: TextButton.styleFrom(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  backgroundColor: Theme.of(context).primaryColor.withOpacity(0.08),
                ),
                onPressed: () => _showFullLeaderboardBottomSheet(context, allItems),
                child: Text(
                  AppHelper.translate("view_full_rankings"),
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                    color: Theme.of(context).primaryColor,
                    letterSpacing: 0.3,
                  ),
                ),
              ),
            ),
          ],
        ],
      ).animate().fade(duration: 400.ms).slideY(begin: 0.05, curve: Curves.easeOutCubic);
    });
  }

  // Redesign Podium: Lebih Compact & Floating
  Widget _buildFuturisticPodium(BuildContext context, List<LeaderboardItem> top3) {
    if (top3.isEmpty) return const SizedBox.shrink();

    // Susunan: 2 - 1 - 3
    final List<LeaderboardItem?> orderedItems = [
      top3.length > 1 ? top3[1] : null,
      top3.isNotEmpty ? top3[0] : null,
      top3.length > 2 ? top3[2] : null,
    ];

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: orderedItems.map((item) {
        if (item == null) return const Expanded(child: SizedBox.shrink());

        final String rank = item.rank.toString();
        // Item tengah (Juara 1) dibuat lebih besar
        final bool isFirstQuery = rank == '1';

        return Expanded(
          flex: isFirstQuery ? 13 : 10, // Memberi ruang lebih untuk juara 1
          child: _buildFloatingPodiumItem(context, item, rank),
        );
      }).toList(),
    );
  }

  Widget _buildFloatingPodiumItem(BuildContext context, LeaderboardItem item, String rank) {
    final currentUser = widget.controller.userController.userData.value;
    final bool isMe = item.result.studentId == currentUser?.id;
    final bool hideScore = widget.controller.isStudent && !isMe;

    final bool isFirst = rank == '1';
    final Color medalColor = _getMedalColor(rank);

    final String actualName = item.result.studentName.isNotEmpty ? item.result.studentName : 'Unknown';
    final String displayName = isMe ? AppHelper.translate("you_label") : actualName.split(' ').first;

    // Ukuran disesuaikan agar compact
    final double avatarSize = isFirst ? 56 : 44;
    final double crownSize = isFirst ? 24 : 20;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: widget.controller.isStudent ? null : () => _showTeacherActionForStudent(context, item),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Avatar & Badge Section
              SizedBox(
                height: avatarSize + 20,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    // Neon Glow effect di belakang avatar
                    Container(
                      width: avatarSize + 10,
                      height: avatarSize + 10,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: medalColor.withOpacity(0.15),
                            blurRadius: 15,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                    ),
                    // Avatar dengan Border Gradient
                    Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: medalColor.withOpacity(0.5),
                          width: 1.5,
                        ),
                      ),
                      child: ImageWidget(
                        width: avatarSize,
                        height: avatarSize,
                        imageUrl: item.result.studentImage,
                        borderRadius: avatarSize / 2,
                        bgColor: AppHelper.getBgImageColor(item.result.studentId),
                        initial: AppHelper.getInitials(displayName),
                        initialFontSize: isFirst ? 18 : 14,
                      ),
                    ),
                    // Rank Badge (Melayang di bawah avatar)
                    Positioned(
                      bottom: 0,
                      child: _buildRankBadge(rank, crownSize, medalColor),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // Nama & Skor dalam Floating Card
              Card(
                elevation: isFirst ? 6 : 2,
                shadowColor: isFirst ? medalColor.withOpacity(0.3) : Colors.black12,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: isMe ? BorderSide(color: Theme.of(context).primaryColor.withOpacity(0.5), width: 1) : BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.05)),
                ),
                color: isFirst ? Theme.of(context).cardColor : Theme.of(context).cardColor.withOpacity(0.7),
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
                  child: Column(
                    children: [
                      Text(
                        displayName,
                        style: TextStyle(
                          fontWeight: isMe ? FontWeight.w700 : FontWeight.w600,
                          fontSize: isFirst ? 12 : 11,
                          color: isMe ? Theme.of(context).primaryColor : Theme.of(context).colorScheme.onSurface,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      if (!hideScore)
                        Text(
                          '${item.result.markPercentage.toStringAsFixed(0)}%',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: isFirst ? 14 : 12,
                            color: Theme.of(context).colorScheme.onSurface,
                          ),
                        )
                      else
                        Icon(EvaIcons.lock, size: 12, color: Theme.of(context).disabledColor),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Badge Peringkat Futuristik
  Widget _buildRankBadge(String rank, double size, Color medalColor) {
    IconData icon;
    switch (rank) {
      case '1':
        icon = Icons.star_rounded; // Star untuk juara 1
        break;
      case '2':
        icon = Icons.verified_user_rounded; // Shield untuk juara 2
        break;
      case '3':
        icon = Icons.shield_rounded;
        break;
      default:
        icon = Icons.circle;
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        shape: BoxShape.circle,
        border: Border.all(color: medalColor.withOpacity(0.7), width: 1),
        boxShadow: [
          BoxShadow(
            color: medalColor.withOpacity(0.3),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Icon(
        icon,
        size: size * 0.6,
        color: medalColor,
      ),
    );
  }

  // Redesign Baris List: Lebih Sleek
  Widget _buildSleekLeaderboardRow(BuildContext context, LeaderboardItem item, {bool isDotted = false}) {
    final currentUser = widget.controller.userController.userData.value;
    final bool isMe = item.result.studentId == currentUser?.id;
    final bool hideScore = widget.controller.isStudent && !isMe;

    final String actualName = item.result.studentName.isNotEmpty ? item.result.studentName : 'Unknown';
    final String actualClass = item.result.classroomName.isNotEmpty ? item.result.classroomName : widget.controller.getClassName(item.result.classroomId);
    final String displayName = isMe ? AppHelper.translate("you_label") : actualName;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: widget.controller.isStudent ? null : () => _showTeacherActionForStudent(context, item),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
          margin: const EdgeInsets.symmetric(vertical: 2),
          decoration: isMe
              ? BoxDecoration(
                  color: Theme.of(context).primaryColor.withOpacity(0.06),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Theme.of(context).primaryColor.withOpacity(0.15)),
                )
              : null,
          child: Row(
            children: [
              // Rank dengan padding tetap
              SizedBox(
                width: 30,
                child: Text(
                  '#${item.rank}',
                  style: TextStyle(
                    fontWeight: isMe ? FontWeight.w700 : FontWeight.w600,
                    color: isMe ? Theme.of(context).primaryColor : Theme.of(context).disabledColor,
                    fontSize: 12,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              ImageWidget(width: 32, height: 32, imageUrl: item.result.studentImage, borderRadius: 16, bgColor: AppHelper.getBgImageColor(item.result.studentId), initial: AppHelper.getInitials(displayName), initialFontSize: 12),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      displayName,
                      style: TextStyle(fontWeight: isMe ? FontWeight.w600 : FontWeight.w500, fontSize: 13, color: Theme.of(context).colorScheme.onSurface),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      actualClass,
                      style: TextStyle(fontSize: 11, color: Theme.of(context).disabledColor),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (hideScore)
                Icon(EvaIcons.lock, size: 14, color: Theme.of(context).dividerColor)
              else
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${item.result.markPercentage.toStringAsFixed(0)}%',
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: isMe ? Theme.of(context).primaryColor : Theme.of(context).colorScheme.onSurface),
                    ),
                    if (!widget.controller.isStudent) ...[
                      const SizedBox(width: 4),
                      Icon(EvaIcons.chevronRight, size: 16, color: Theme.of(context).dividerColor),
                    ],
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  // --- Teacher Actions (Tidak Berubah, hanya penyesuaian styling sedikit) ---
  void _showTeacherActionForStudent(BuildContext context, LeaderboardItem item) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      isScrollControlled: true, // Agar safearea bekerja maksimal
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) {
        final timeMins = (item.result.timeSpentSeconds / 60).floor();
        final timeSecs = item.result.timeSpentSeconds % 60;
        final hasViolations = item.result.suspiciousAttempts > 0;
        final String actualName = item.result.studentName.isNotEmpty ? item.result.studentName : 'Unknown';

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
                    height: 5,
                    margin: const EdgeInsets.only(bottom: 24),
                    decoration: BoxDecoration(color: Theme.of(context).dividerColor.withOpacity(0.1), borderRadius: BorderRadius.circular(10)),
                  ),
                ),
                Row(
                  children: [
                    ImageWidget(width: 40, height: 40, imageUrl: item.result.studentImage, borderRadius: 20, bgColor: AppHelper.getBgImageColor(item.result.studentId), initial: AppHelper.getInitials(actualName), initialFontSize: 14),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(actualName, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 2),
                          Text(
                            'Peringkat #${item.rank}',
                            style: TextStyle(color: Theme.of(context).primaryColor, fontWeight: FontWeight.w600, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                Text(
                  AppHelper.translate("performance_summary"),
                  style: TextStyle(color: Theme.of(context).disabledColor, fontWeight: FontWeight.w600, fontSize: 12, letterSpacing: 0.5),
                ),
                const SizedBox(height: 12),

                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceContainerHighest.withOpacity(0.3),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.05)),
                  ),
                  child: Column(
                    children: [
                      _buildDetailRow(context, 'Skor Ujian', '${item.result.markPercentage.toStringAsFixed(1)}%', EvaIcons.percent, Theme.of(context).primaryColor),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Divider(height: 1, color: Theme.of(context).dividerColor.withOpacity(0.05)),
                      ),
                      _buildDetailRow(context, AppHelper.translate("working_duration"), '${timeMins}m ${timeSecs}s', EvaIcons.clock, Colors.orange.shade600),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Divider(height: 1, color: Theme.of(context).dividerColor.withOpacity(0.05)),
                      ),
                      _buildDetailRow(context, 'Indikasi Kecurangan', '${item.result.suspiciousAttempts} Kali', EvaIcons.shieldOff, hasViolations ? Colors.red.shade600 : Colors.green),
                    ],
                  ),
                ),

                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: Theme.of(context).primaryColor.withOpacity(0.1),
                      foregroundColor: Theme.of(context).primaryColor,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      elevation: 0,
                    ),
                    icon: const Icon(EvaIcons.pieChart, size: 18),
                    label: Text(AppHelper.translate("complete_statistical_analysis"), style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                    onPressed: () {
                      Navigator.pop(ctx);
                      final dummyStudent = UserModel(id: item.result.studentId, name: item.result.studentName, image: item.result.studentImage);
                      AppRoutes.pushGlobalScreen(
                        child: ExamResultStatisticScreen(result: item.result, student: dummyStudent),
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

  Widget _buildDetailRow(BuildContext context, String label, String value, IconData icon, Color color) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(color: color.withOpacity(0.08), borderRadius: BorderRadius.circular(10)),
          child: Icon(icon, size: 18, color: color),
        ),
        const SizedBox(width: 16),
        Text(
          label,
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: Theme.of(context).disabledColor),
        ),
        const Spacer(),
        Text(
          value,
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: color, fontFeatures: const [FontFeature.tabularFigures()]),
        ),
      ],
    );
  }

  // --- Full Leaderboard Sheet (Penyesuaian styling) ---
  void _showFullLeaderboardBottomSheet(BuildContext context, List<LeaderboardItem> items) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) {
        return DraggableScrollableSheet(
          initialChildSize: 0.75,
          minChildSize: 0.5,
          maxChildSize: 0.95,
          expand: false,
          builder: (context, scrollController) {
            return Column(
              children: [
                Container(
                  margin: const EdgeInsets.only(top: 16, bottom: 12),
                  height: 5,
                  width: 40,
                  decoration: BoxDecoration(color: Theme.of(context).dividerColor.withOpacity(0.1), borderRadius: BorderRadius.circular(10)),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                  child: Row(
                    children: [
                      Text(
                        AppHelper.translate("exam_ranking"),
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.onSurface),
                      ),
                      const Spacer(),
                      Text(
                        '${items.length} Peserta',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: Theme.of(context).disabledColor),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Divider(
                  height: 1,
                  color: Theme.of(context).dividerColor.withOpacity(0.05),
                ),
                Expanded(
                  child: ListView.separated(
                    controller: scrollController,
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    itemCount: items.length,
                    separatorBuilder: (context, index) => const SizedBox(height: 2), // Spasi antar baris kecil
                    itemBuilder: (context, index) => _buildSleekLeaderboardRow(context, items[index]),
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
