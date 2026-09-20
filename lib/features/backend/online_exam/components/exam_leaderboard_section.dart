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

class _ExamLeaderboardSectionState extends State<ExamLeaderboardSection> {
  // 🔹 Menghapus BoxShadow untuk mencegah bug shader CanvasKit di Web
  BoxDecoration _mainSectionDecoration(BuildContext context) {
    return BoxDecoration(
      color: Theme.of(context).cardColor,
      borderRadius: BorderRadius.circular(24),
      border: Border.all(
        color: Theme.of(context).dividerColor.withOpacity(0.05),
        width: 1,
      ),
    );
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
      final isAdmin = currentUser?.role == 'admin'; // Cek apakah role adalah admin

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
          // ==========================================
          // HEADER SECTION DENGAN TOMBOL PRINT
          // ==========================================
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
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

              // Kumpulan Tombol Kanan & Label Top 10
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    AppHelper.translate("top_10"),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: Theme.of(context).disabledColor,
                    ),
                  ),
                  // TOMBOL CETAK PDF (Hanya tampil untuk ADMIN)
                  if (isAdmin && allItems.isNotEmpty) ...[
                    const SizedBox(width: 12),
                    SizedBox(
                      height: 36,
                      width: 36,
                      child: IconButton(
                        tooltip: "Cetak Leaderboard ke PDF",
                        icon: const Icon(Remix.printer_line, size: 18),
                        color: Theme.of(context).primaryColor,
                        style: IconButton.styleFrom(
                          backgroundColor: Theme.of(context).primaryColor.withOpacity(0.1),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          padding: EdgeInsets.zero,
                        ),
                        onPressed: () {
                          final title = widget.controller.exam.value?.title ?? 'Peringkat Ujian';
                          widget.controller.printLeaderboardPdf(context, title, allItems);
                        },
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
          const SizedBox(height: 48),

          // Podium 3D Glassy Section
          _buildGlassyPodium(podiumItems),

          const SizedBox(height: 32),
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

  // ==========================================
  // GLASSY 3D PODIUM COMPONENTS
  // ==========================================

  Widget _buildGlassyPodium(List<LeaderboardItem> topParticipants) {
    if (topParticipants.isEmpty) return const SizedBox.shrink();

    LeaderboardItem? rank1 = topParticipants.isNotEmpty ? topParticipants[0] : null;
    LeaderboardItem? rank2 = topParticipants.length > 1 ? topParticipants[1] : null;
    LeaderboardItem? rank3 = topParticipants.length > 2 ? topParticipants[2] : null;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (rank2 != null) _build3DPillar(rank2, 2, const Color(0xFF9E9E9E), 120),
        if (rank2 != null) const SizedBox(width: 8),
        if (rank1 != null) _build3DPillar(rank1, 1, const Color(0xFFF4C430), 160),
        if (rank3 != null) const SizedBox(width: 8),
        if (rank3 != null) _build3DPillar(rank3, 3, const Color(0xFFCD7F32), 90),
      ],
    );
  }

  Widget _build3DPillar(LeaderboardItem item, int rank, Color color, double height) {
    final currentUser = widget.controller.userController.userData.value;
    final bool isMe = item.result.studentId == currentUser?.id;

    final primaryName = isMe ? AppHelper.translate("you") : (item.result.studentName.isNotEmpty ? item.result.studentName : 'Unknown');
    final double fixedWidth = rank == 1 ? 110.0 : 90.0;
    final double avatarSize = rank == 1 ? 68 : 56;

    return GestureDetector(
      onTap: widget.controller.isStudent ? null : () => _showTeacherActionForStudent(context, item),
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
                width: avatarSize,
                height: avatarSize,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Theme.of(context).cardColor,
                  border: Border.all(color: color.withOpacity(0.8), width: 3),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(2.0),
                  child: ImageWidget(
                    width: avatarSize - 6,
                    height: avatarSize - 6,
                    imageUrl: item.result.studentImage,
                    borderRadius: avatarSize / 2,
                    bgColor: AppHelper.getBgImageColor(item.result.studentId),
                    initial: AppHelper.getInitials(primaryName),
                    initialFontSize: rank == 1 ? 24 : 18,
                  ),
                ),
              ),
              Positioned(
                bottom: -8,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(12),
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
              child: Column(
                children: [
                  Text(
                    primaryName.split(' ').first,
                    style: TextStyle(fontSize: rank == 1 ? 13 : 11, fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.onSurface),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${item.result.markPercentage.toStringAsFixed(0)}%',
                    style: TextStyle(fontSize: rank == 1 ? 14 : 12, fontWeight: FontWeight.w900, color: color),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),

          SizedBox(
            width: fixedWidth,
            height: height,
            child: Stack(
              children: [
                CustomPaint(
                  size: Size(fixedWidth, height),
                  painter: _SoftPodiumPainter(color: color, isDark: Theme.of(context).brightness == Brightness.dark),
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

  // ==========================================
  // LIST ROWS & OTHERS
  // ==========================================

  Widget _buildSleekLeaderboardRow(BuildContext context, LeaderboardItem item, {bool isDotted = false}) {
    final currentUser = widget.controller.userController.userData.value;
    final bool isMe = item.result.studentId == currentUser?.id;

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

  void _showTeacherActionForStudent(BuildContext context, LeaderboardItem item) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      isScrollControlled: true,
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
                    separatorBuilder: (context, index) => const SizedBox(height: 2),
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

// ============================================================================
// CUSTOM PAINTERS FOR SOFT 3D PODIUM
// ============================================================================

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

    final topPath = Path()
      ..moveTo(inset, 0)
      ..lineTo(w - inset, 0)
      ..lineTo(w, yOffset)
      ..lineTo(0, yOffset)
      ..close();

    final topPaint = Paint()..color = color.withOpacity(0.6);
    canvas.drawPath(topPath, topPaint);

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
