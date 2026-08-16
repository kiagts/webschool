import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/models/marketplace/competition/competition_team_model.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';

import '../controllers/competition_team_management_controller.dart';

class CompetitionTeamManagementScreen extends StatefulWidget {
  final String competitionId;
  final String stageId;

  const CompetitionTeamManagementScreen({
    super.key,
    required this.competitionId,
    required this.stageId,
  });

  @override
  State<CompetitionTeamManagementScreen> createState() => _CompetitionTeamManagementScreenState();
}

class _CompetitionTeamManagementScreenState extends State<CompetitionTeamManagementScreen> {
  late final CompetitionTeamManagementController controller;

  final Color _primaryColor = const Color(0xFF6A82FB);
  final Color _accentColor = const Color(0xFFE56A63);

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      CompetitionTeamManagementController(competitionId: widget.competitionId, stageId: widget.stageId),
      tag: 'team_mgmt_${widget.stageId}',
    );
  }

  @override
  void dispose() {
    Get.delete<CompetitionTeamManagementController>(tag: 'team_mgmt_${widget.stageId}');
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF18181B) : const Color(0xFFF9FAFB);

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        iconTheme: IconThemeData(color: isDark ? Colors.white : Colors.black87),
        title: Text(
          'TEAM MANAGEMENT',
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, letterSpacing: 1.5, color: isDark ? Colors.white : Colors.black87),
        ),
      ),
      body: StreamBuilder<List<CompetitionTeamModel>>(
        stream: controller.getTeamsStream(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: LoadingAnimationWidget());
          }

          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }

          final teams = snapshot.data ?? [];

          if (teams.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Remix.team_line, size: 48, color: Theme.of(context).disabledColor.withOpacity(0.5)),
                  const SizedBox(height: 16),
                  Text('Belum ada regu yang terbentuk.', style: TextStyle(color: Theme.of(context).disabledColor)),
                ],
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: teams.length,
            itemBuilder: (context, index) {
              final team = teams[index];
              return _buildTeamCard(team, isDark);
            },
          );
        },
      ),
    );
  }

  Widget _buildTeamCard(CompetitionTeamModel team, bool isDark) {
    final memberCount = team.memberIds?.length ?? 0;
    final maxMembers = team.maxMembers ?? 5;
    final status = team.registrationStatus ?? TeamRegistrationStatus.open;

    Color statusColor;
    String statusText;

    switch (status) {
      case TeamRegistrationStatus.open:
        statusColor = const Color(0xFF10B981); // Green
        statusText = 'OPEN';
        break;
      case TeamRegistrationStatus.locked:
        statusColor = const Color(0xFFF59E0B); // Amber
        statusText = 'LOCKED';
        break;
      case TeamRegistrationStatus.approved:
        statusColor = _primaryColor; // Blue
        statusText = 'APPROVED';
        break;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF27272A) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: isDark ? Colors.white12 : Colors.black12),
        boxShadow: [
          if (!isDark) BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 10, offset: const Offset(0, 4)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: statusColor.withOpacity(0.1), shape: BoxShape.circle),
                  child: Icon(Remix.shield_star_fill, color: statusColor, size: 20),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        team.name ?? 'Unknown Squad',
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Join Code: ${team.joinCode ?? '-'}',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Theme.of(context).disabledColor),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(color: statusColor.withOpacity(0.15), borderRadius: BorderRadius.circular(8)),
                      child: Text(
                        statusText,
                        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: statusColor),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '$memberCount / $maxMembers Members',
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Divider(height: 1, color: isDark ? Colors.white12 : Colors.black12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: isDark ? Colors.black12 : const Color(0xFFF9FAFB),
              borderRadius: const BorderRadius.vertical(bottom: Radius.circular(16)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                _buildActionBtn('OPEN', TeamRegistrationStatus.open, status, team.id!),
                const SizedBox(width: 8),
                _buildActionBtn('LOCK', TeamRegistrationStatus.locked, status, team.id!),
                const SizedBox(width: 8),
                _buildActionBtn('APPROVE', TeamRegistrationStatus.approved, status, team.id!, isPrimary: true),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionBtn(String label, TeamRegistrationStatus targetStatus, TeamRegistrationStatus currentStatus, String teamId, {bool isPrimary = false}) {
    final isActive = currentStatus == targetStatus;

    return Obx(() {
      final isProcessing = controller.isLoading.value;

      return InkWell(
        onTap: (isActive || isProcessing) ? null : () => _confirmStatusUpdate(teamId, targetStatus),
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: isActive ? (isPrimary ? _primaryColor : Colors.grey.shade400) : Colors.transparent,
            border: Border.all(color: isActive ? Colors.transparent : (isPrimary ? _primaryColor : Theme.of(context).dividerColor)),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: isActive ? Colors.white : (isPrimary ? _primaryColor : Theme.of(context).colorScheme.onSurface),
            ),
          ),
        ),
      );
    });
  }

  void _confirmStatusUpdate(String teamId, TeamRegistrationStatus newStatus) {
    // 🔹 Meneruskan context Screen secara murni
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Update Status', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        content: Text('Apakah Anda yakin ingin mengubah status regu ini menjadi ${newStatus.name.toUpperCase()}?', style: const TextStyle(fontSize: 13)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: _primaryColor, elevation: 0),
            onPressed: () {
              Navigator.pop(ctx);
              // 🔹 Memanggil menggunakan "context" layar (bukan ctx dari dialog)
              controller.updateTeamRegistrationStatus(context, teamId, newStatus);
            },
            child: const Text('Konfirmasi', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }
}
