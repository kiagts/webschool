import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../controllers/online_exam_detail_controller.dart';
import '../views/exam_result_statistic_screen.dart';

class ExamLeaderboardSection extends StatelessWidget {
  final OnlineExamDetailController controller;

  const ExamLeaderboardSection({super.key, required this.controller});

  BoxDecoration _softCardDecoration(BuildContext context) {
    return BoxDecoration(
      color: Theme.of(context).cardColor,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.05), width: 1),
      boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.015), blurRadius: 15, offset: const Offset(0, 4))],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      if (controller.isLeaderboardLoading.value) {
        return Container(
          decoration: _softCardDecoration(context),
          padding: const EdgeInsets.all(24),
          child: const Center(child: SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))),
        );
      }

      final allItems = controller.leaderboard;
      if (allItems.isEmpty) return const SizedBox.shrink();

      final currentUser = controller.userController.userData.value;
      final podiumItems = allItems.take(3).toList();
      final restOfTop10 = allItems.skip(3).take(7).toList();

      LeaderboardItem? myItemOutsideTop10;
      if (controller.isStudent) {
        final myIndex = allItems.indexWhere((i) => i.result.studentId == currentUser?.id);
        if (myIndex >= 10) myItemOutsideTop10 = allItems[myIndex];
      }

      return Container(
        decoration: _softCardDecoration(context),
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(EvaIcons.awardOutline, size: 18, color: Colors.orange.shade500),
                const SizedBox(width: 8),
                Text(
                  'Top Performers',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurface),
                ),
              ],
            ),
            const SizedBox(height: 20),

            _buildPodium(context, podiumItems),
            const SizedBox(height: 16),

            if (restOfTop10.isNotEmpty)
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: restOfTop10.length,
                separatorBuilder: (context, index) => Divider(color: Theme.of(context).dividerColor.withOpacity(0.05), height: 1),
                itemBuilder: (context, index) => _buildLeaderboardRow(context, restOfTop10[index]),
              ),

            if (myItemOutsideTop10 != null) ...[
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Center(
                  child: Text('• • •', style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 18, letterSpacing: 2)),
                ),
              ),
              _buildLeaderboardRow(context, myItemOutsideTop10),
            ],

            if (!controller.isStudent && allItems.length > 10) ...[
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 45, // TINGGI 45
                child: TextButton(
                  style: TextButton.styleFrom(
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    backgroundColor: Theme.of(context).primaryColor.withOpacity(0.05),
                  ),
                  onPressed: () => _showFullLeaderboardBottomSheet(context, allItems),
                  child: Text(
                    'Tampilkan Semua',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: Theme.of(context).primaryColor),
                  ),
                ),
              ),
            ],
          ],
        ),
      ).animate().fade(delay: 400.ms).slideY(begin: 0.05);
    });
  }

  Widget _buildPodium(BuildContext context, List<LeaderboardItem> top3) {
    if (top3.isEmpty) return const SizedBox.shrink();
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (top3.length > 1) Expanded(child: _buildPodiumStep(context, top3[1], 80, Colors.grey.shade400, '2')),
        if (top3.isNotEmpty) Expanded(child: _buildPodiumStep(context, top3[0], 110, Colors.amber.shade400, '1')),
        if (top3.length > 2) Expanded(child: _buildPodiumStep(context, top3[2], 60, Colors.brown.shade400, '3')),
      ],
    );
  }

  Widget _buildPodiumStep(BuildContext context, LeaderboardItem item, double height, Color medalColor, String rankText) {
    final currentUser = controller.userController.userData.value;
    final bool isMe = item.result.studentId == currentUser?.id;
    final bool hideScore = controller.isStudent && !isMe;

    final String actualName = item.result.studentName.isNotEmpty ? item.result.studentName : 'Unknown';
    final String actualClass = item.result.classroomName.isNotEmpty ? item.result.classroomName : controller.getClassName(item.result.classroomId);
    final String displayName = isMe ? "You" : actualName.split(' ').first;
    final double avatarSize = rankText == '1' ? 42 : 36;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: controller.isStudent ? null : () => _showTeacherActionForStudent(context, item),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              ImageWidget(
                width: avatarSize,
                height: avatarSize,
                imageUrl: item.result.studentImage,
                borderRadius: avatarSize / 2,
                bgColor: AppHelper.getBgImageColor(item.result.studentId),
                initial: AppHelper.getInitials(displayName),
                initialFontSize: rankText == '1' ? 14 : 12,
              ),
              const SizedBox(height: 6),
              Text(
                displayName,
                style: TextStyle(fontWeight: isMe ? FontWeight.w700 : FontWeight.w600, fontSize: 11),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                actualClass,
                style: TextStyle(fontSize: 9, color: Theme.of(context).disabledColor),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 4),

              if (!hideScore)
                Text(
                  item.result.markPercentage.toStringAsFixed(0),
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 11, color: Theme.of(context).primaryColor),
                )
              else
                Icon(EvaIcons.lockOutline, size: 10, color: Theme.of(context).disabledColor),

              const SizedBox(height: 6),
              Container(
                height: height,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: medalColor.withOpacity(0.1),
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
                  border: Border(top: BorderSide(color: medalColor.withOpacity(0.5), width: 1.5)),
                ),
                child: Center(
                  child: Text(
                    rankText,
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: medalColor.withOpacity(0.7)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLeaderboardRow(BuildContext context, LeaderboardItem item) {
    final currentUser = controller.userController.userData.value;
    final bool isMe = item.result.studentId == currentUser?.id;
    final bool hideScore = controller.isStudent && !isMe;

    final String actualName = item.result.studentName.isNotEmpty ? item.result.studentName : 'Unknown';
    final String actualClass = item.result.classroomName.isNotEmpty ? item.result.classroomName : controller.getClassName(item.result.classroomId);
    final String displayName = isMe ? "You" : actualName;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: controller.isStudent ? null : () => _showTeacherActionForStudent(context, item),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
          decoration: isMe
              ? BoxDecoration(
                  color: Theme.of(context).primaryColor.withOpacity(0.05),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Theme.of(context).primaryColor.withOpacity(0.2)),
                )
              : null,
          child: Row(
            children: [
              SizedBox(
                width: 28,
                child: Center(
                  child: Text(
                    '${item.rank}',
                    style: TextStyle(fontWeight: FontWeight.w600, color: Theme.of(context).disabledColor, fontSize: 12),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              ImageWidget(width: 28, height: 28, imageUrl: item.result.studentImage, borderRadius: 14, bgColor: AppHelper.getBgImageColor(item.result.studentId), initial: AppHelper.getInitials(displayName), initialFontSize: 11),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      displayName,
                      style: TextStyle(fontWeight: isMe ? FontWeight.w600 : FontWeight.w500, fontSize: 12, color: isMe ? Theme.of(context).primaryColor : null),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      actualClass,
                      style: TextStyle(fontSize: 10, color: Theme.of(context).disabledColor),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              if (hideScore)
                Row(
                  children: [
                    Icon(EvaIcons.lockOutline, size: 12, color: Theme.of(context).disabledColor),
                    const SizedBox(width: 4),
                    Text(
                      'Hidden',
                      style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 11, fontWeight: FontWeight.w500),
                    ),
                  ],
                )
              else
                Row(
                  children: [
                    Text(
                      item.result.markPercentage.toStringAsFixed(0),
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: isMe ? Theme.of(context).primaryColor : null),
                    ),
                    if (!controller.isStudent) ...[
                      const SizedBox(width: 6),
                      Icon(EvaIcons.arrowIosForwardOutline, size: 14, color: Theme.of(context).disabledColor.withOpacity(0.5)),
                    ],
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _showTeacherActionForStudent(BuildContext context, LeaderboardItem item) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) {
        final timeMins = (item.result.timeSpentSeconds / 60).floor();
        final timeSecs = item.result.timeSpentSeconds % 60;
        final hasViolations = item.result.suspiciousAttempts > 0;
        final String actualName = item.result.studentName.isNotEmpty ? item.result.studentName : 'Unknown';

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 20),
                    decoration: BoxDecoration(color: Theme.of(context).dividerColor.withOpacity(0.1), borderRadius: BorderRadius.circular(10)),
                  ),
                ),
                Text(actualName, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                Text(
                  'Detail Peforma',
                  style: TextStyle(color: Theme.of(context).disabledColor, fontWeight: FontWeight.w500, fontSize: 12),
                ),
                const SizedBox(height: 20),

                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceContainerHighest.withOpacity(0.3),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.05)),
                  ),
                  child: Column(
                    children: [
                      _buildDetailRow(context, 'Skor Akhir', '${item.result.markPercentage.toStringAsFixed(1)}', EvaIcons.percentOutline, Theme.of(context).primaryColor),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Divider(height: 1, color: Theme.of(context).dividerColor.withOpacity(0.05)),
                      ),
                      _buildDetailRow(context, 'Waktu', '${timeMins}m ${timeSecs}s', EvaIcons.clockOutline, Colors.orange.shade600),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Divider(height: 1, color: Theme.of(context).dividerColor.withOpacity(0.05)),
                      ),
                      _buildDetailRow(context, 'Pelanggaran', '${item.result.suspiciousAttempts}', EvaIcons.shieldOutline, hasViolations ? Colors.red.shade600 : Colors.green),
                    ],
                  ),
                ),

                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  height: 45, // TINGGI 45
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: Theme.of(context).primaryColor.withOpacity(0.1),
                      foregroundColor: Theme.of(context).primaryColor,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      elevation: 0,
                    ),
                    icon: const Icon(EvaIcons.pieChartOutline, size: 18),
                    label: const Text('Lihat Statistik Lengkap', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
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
          decoration: BoxDecoration(color: color.withOpacity(0.08), borderRadius: BorderRadius.circular(8)),
          child: Icon(icon, size: 16, color: color),
        ),
        const SizedBox(width: 12),
        Text(
          label,
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: Theme.of(context).disabledColor),
        ),
        const Spacer(),
        Text(
          value,
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: color),
        ),
      ],
    );
  }

  void _showFullLeaderboardBottomSheet(BuildContext context, List<LeaderboardItem> items) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) {
        return DraggableScrollableSheet(
          initialChildSize: 0.7,
          minChildSize: 0.5,
          maxChildSize: 0.95,
          expand: false,
          builder: (context, scrollController) {
            return Column(
              children: [
                Container(
                  margin: const EdgeInsets.only(top: 12, bottom: 12),
                  height: 4,
                  width: 36,
                  decoration: BoxDecoration(color: Theme.of(context).dividerColor.withOpacity(0.1), borderRadius: BorderRadius.circular(10)),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                  child: Text(
                    "Leaderboard",
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurface),
                  ),
                ),
                Expanded(
                  child: ListView.separated(
                    controller: scrollController,
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                    itemCount: items.length,
                    separatorBuilder: (context, index) => Divider(color: Theme.of(context).dividerColor.withOpacity(0.05), height: 1),
                    itemBuilder: (context, index) => _buildLeaderboardRow(context, items[index]),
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
