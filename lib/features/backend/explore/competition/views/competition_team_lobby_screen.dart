import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/models/marketplace/competition/competition_team_model.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';

import '../controllers/competition_team_lobby_controller.dart';

class CompetitionTeamLobbyScreen extends StatefulWidget {
  final String competitionId;
  final String stageId;
  final String participantId;

  const CompetitionTeamLobbyScreen({
    super.key,
    required this.competitionId,
    required this.stageId,
    required this.participantId,
  });

  @override
  State<CompetitionTeamLobbyScreen> createState() => _CompetitionTeamLobbyScreenState();
}

class _CompetitionTeamLobbyScreenState extends State<CompetitionTeamLobbyScreen> {
  late final CompetitionTeamLobbyController controller;
  late final String controllerTag;

  final Color _primaryColor = const Color(0xFF6A82FB); // Warna tema Tim (Biru)

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => _isDark ? const Color(0xFF262837) : Colors.white;
  Color get _scaffoldBg => _isDark ? const Color(0xFF1A1C28) : const Color(0xFFF4F7FC);
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.05) : Theme.of(context).dividerColor.withOpacity(0.08);
  Color get _textMain => Theme.of(context).colorScheme.onSurface;

  @override
  void initState() {
    super.initState();
    controllerTag = 'team_lobby_${widget.stageId}_${widget.participantId}';
    controller = Get.put(
      CompetitionTeamLobbyController(
        competitionId: widget.competitionId,
        stageId: widget.stageId,
        participantId: widget.participantId,
      ),
      tag: controllerTag,
    );
  }

  @override
  void dispose() {
    Get.delete<CompetitionTeamLobbyController>(tag: controllerTag);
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
          'SQUAD DEPLOYMENT',
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 1.5, color: _isDark ? Colors.white : Colors.black87),
        ),
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000),
          child: Container(
            height: double.infinity,
            margin: EdgeInsets.symmetric(horizontal: isDesktop ? 24 : 0),
            decoration: BoxDecoration(
              color: _cardBg,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              boxShadow: [if (isDesktop && !_isDark) BoxShadow(color: _primaryColor.withOpacity(0.05), blurRadius: 30, offset: const Offset(0, 10))],
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildHeader(),
                    const SizedBox(height: 32),
                    _buildJoinCodeSection(),
                    const SizedBox(height: 32),
                    Text(
                      'AVAILABLE SQUADS',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Theme.of(context).disabledColor, letterSpacing: 1.0),
                    ),
                    const SizedBox(height: 12),
                    _buildTeamListSection(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Column(
      children: [
        Container(
          width: 72,
          height: 72,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: _primaryColor.withOpacity(0.1),
            border: Border.all(color: _primaryColor.withOpacity(0.2), width: 1.5),
            boxShadow: [BoxShadow(color: _primaryColor.withOpacity(0.15), blurRadius: 20, spreadRadius: 2)],
          ),
          child: Icon(Remix.team_line, color: _primaryColor.withOpacity(0.8), size: 28),
        ),
        const SizedBox(height: 16),
        const Text(
          'SQUAD SELECTION',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, letterSpacing: -0.3),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        Text(
          'Pilih Regu yang memiliki slot kosong di bawah ini, atau masukkan 6-Digit Kode Join secara manual untuk bergabung ke regu teman Anda.',
          style: TextStyle(fontSize: 12, color: Theme.of(context).disabledColor, height: 1.5),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Widget _buildJoinCodeSection() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _isDark ? const Color(0xFF1E1E1E) : const Color(0xFFF9FAFB),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'JOIN VIA CODE',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              color: _primaryColor,
              letterSpacing: 1.0,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: controller.joinCodeController,
                  textCapitalization: TextCapitalization.characters,
                  maxLength: 6,
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16, letterSpacing: 2.0),
                  decoration: InputDecoration(
                    counterText: "",
                    hintText: "XXXXXX",
                    hintStyle: TextStyle(fontSize: 14, color: Theme.of(context).disabledColor, fontWeight: FontWeight.w500, letterSpacing: 1.0),
                    filled: true,
                    fillColor: _cardBg,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: _borderColor),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: _borderColor),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: _primaryColor.withOpacity(0.5)),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Obx(
                () => ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _primaryColor,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: controller.isLoading.value ? null : () => controller.joinTeam(context),
                  child: controller.isLoading.value ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) : const Icon(Remix.arrow_right_line, size: 20),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTeamListSection() {
    return StreamBuilder<List<CompetitionTeamModel>>(
      stream: controller.getAvailableTeamsStream(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: Padding(padding: EdgeInsets.all(24.0), child: LoadingAnimationWidget()),
          );
        }

        if (snapshot.hasError) {
          return Center(
            child: Text('Gagal memuat daftar regu.', style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 12)),
          );
        }

        final teams = snapshot.data ?? [];

        if (teams.isEmpty) {
          return Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
            decoration: BoxDecoration(
              color: _isDark ? const Color(0xFF1E1E1E) : const Color(0xFFF9FAFB),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _borderColor),
            ),
            child: Column(
              children: [
                Icon(Remix.team_line, size: 48, color: Theme.of(context).disabledColor.withOpacity(0.5)),
                const SizedBox(height: 16),
                Text(
                  'TIDAK ADA REGU TERBUKA',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Theme.of(context).disabledColor, letterSpacing: 0.5),
                ),
                const SizedBox(height: 8),
                Text(
                  'Saat ini tidak ada regu yang membutuhkan anggota. Masukkan kode manual jika Anda diundang secara privat.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11, color: Theme.of(context).disabledColor, height: 1.5),
                ),
              ],
            ),
          );
        }

        return ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: teams.length,
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            final team = teams[index];
            final capacity = team.maxMembers ?? 5;
            final currentCount = team.memberIds?.length ?? 0;
            final isFull = currentCount >= capacity;

            return Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: _isDark ? const Color(0xFF1E1E1E) : Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: _borderColor),
                boxShadow: [if (!_isDark) BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10, offset: const Offset(0, 4))],
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: _primaryColor.withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Remix.shield_star_fill, color: _primaryColor, size: 20),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          team.name ?? 'Squad',
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: _textMain),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Icon(Remix.group_line, size: 12, color: Theme.of(context).disabledColor),
                            const SizedBox(width: 4),
                            Text(
                              '$currentCount / $capacity Personnel',
                              style: TextStyle(fontSize: 11, color: Theme.of(context).disabledColor, fontWeight: FontWeight.w500),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Obx(
                    () => ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isFull ? Theme.of(context).disabledColor.withOpacity(0.2) : _primaryColor,
                        foregroundColor: isFull ? Theme.of(context).disabledColor : Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 0),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      onPressed: (isFull || controller.isLoading.value) ? null : () => controller.joinTeam(context, targetTeamCode: team.joinCode),
                      child: Text(isFull ? 'FULL' : 'JOIN', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.5)),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
