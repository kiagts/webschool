import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/models/marketplace/competition/competition_participant_model.dart';
import 'package:skulhub/models/marketplace/competition/competition_stage_model.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import '../controllers/competition_stage_detail_controller.dart';
// import 'team_lobby_bottom_sheet.dart';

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

  // 🔹 Palet Warna Harmoni (Soft & Pastel)
  final Color _primaryColor = const Color(0xFF6A82FB);
  final Color _secondaryColor = const Color(0xFFFC5C7D);
  final Color _tealColor = const Color(0xFF11998e);
  final Color _cyanColor = const Color(0xFF00B4DB);
  final Color _purpleColor = const Color(0xFFA17AF2);

  // 🔹 Warna Podium 3D (Solid)
  final Color _rank1Color = const Color(0xFFF9AC53); // Soft Gold
  final Color _rank2Color = const Color(0xFF9E9E9E); // Soft Silver
  final Color _rank3Color = const Color(0xFFD28F5A); // Soft Bronze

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

  // ===========================================================================
  // 🔹 FUTURISTIC DIALOG & LABELS
  // ===========================================================================
  void _showFuturisticInfoDialog(String title, String content, IconData icon, Color neonColor) {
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
                padding: const EdgeInsets.all(28),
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

  // ===========================================================================
  // 🔹 MAIN BUILD & CUSTOM SCROLL VIEW (Sticky TabBar)
  // ===========================================================================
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

  // ===========================================================================
  // 🔹 BRIEFING TAB
  // ===========================================================================
  Widget _buildBriefingTab() {
    final stage = controller.stage.value!;
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
      physics: const BouncingScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSquadCardWrapper(),

          const Text(
            'MISSION OBJECTIVE',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: 1.0, color: Colors.grey),
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: _isDark ? const Color(0xFF1E1E1E) : Colors.white,
              borderRadius: BorderRadius.circular(20),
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
          const SizedBox(height: 40),
        ],
      ),
    );
  }

  Widget _buildSquadCardWrapper() {
    final stage = controller.stage.value!;
    final isTeamBased = stage.isTeamBased ?? false;
    final teamAssignment = stage.teamAssignmentMethod;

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
          final hasSquad = participant != null && participant.schoolId != null && participant.schoolId!.isNotEmpty;
          final squadName = participant?.schoolName ?? 'No Affiliation';

          return Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: hasSquad
                  ? _primaryColor.withOpacity(0.05)
                  : _isDark
                  ? const Color(0xFF1E1E1E)
                  : Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: hasSquad ? _primaryColor.withOpacity(0.2) : _borderColor),
              boxShadow: [if (!_isDark && !hasSquad) BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10, offset: const Offset(0, 4))],
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: hasSquad ? _primaryColor.withOpacity(0.15) : Theme.of(context).disabledColor.withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Remix.shield_star_fill, color: hasSquad ? _primaryColor : Theme.of(context).disabledColor, size: 18),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        hasSquad ? 'ACTIVE SQUAD' : 'LONE WOLF',
                        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Theme.of(context).disabledColor, letterSpacing: 0.5),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        hasSquad ? squadName : 'Awaiting Squad Assignment',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: hasSquad ? _primaryColor : _textMain),
                      ),
                    ],
                  ),
                ),
                if (!hasSquad)
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _primaryColor,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 0),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    onPressed: () {},
                    child: const Text('JOIN / CREATE', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600)),
                  )
                else
                  Icon(Remix.check_double_line, color: _primaryColor, size: 20),
              ],
            ),
          );
        }),
        const SizedBox(height: 32),
      ],
    );
  }

  // 🔹 QUICK PARAMETER MENU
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
            final double itemWidth = (constraints.maxWidth - 12) / 2; // Membagi 2 kolom dengan jarak 12px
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

  // ===========================================================================
  // 🔹 MISSION STATUS PANEL
  // ===========================================================================
  Widget _buildMissionStatusPanel() {
    return Obx(() {
      final participant = controller.currentParticipant.value;
      final survivalStatus = participant?.survivalStatus ?? SurvivalStatus.alive;
      final stageLog = controller.userStageLog;
      final logStatus = stageLog?.status;
      final isLocked = controller.isLockedByPrerequisite;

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

      if (stageLog != null && logStatus != ParticipantStageStatus.not_found) {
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
        final currentStage = controller.stage.value;
        final now = controller.currentTime.value ?? DateTime.now();
        final start = currentStage?.startDate?.toDate();
        final end = currentStage?.endDate?.toDate();

        if (end != null && now.isAfter(end)) {
          panelItems.add(_buildWarningCard(title: 'MISSION EXPIRED', message: 'Jendela waktu pengerjaan telah ditutup.', color: Colors.grey.shade600, icon: Remix.time_line));
        } else if (start != null && now.isBefore(start)) {
          panelItems.add(_buildWarningCard(title: 'MISSION RESTRICTED', message: 'Terminal misi ini belum diotorisasi untuk dibuka.', color: const Color(0xFFF59E0B), icon: Remix.calendar_check_line));
        } else {
          panelItems.add(_buildActionDeploymentButton());
        }
      }

      return Column(children: panelItems);
    });
  }

  // 🔹 WIDGET: RESULT CARD DENGAN CUSTOM PAINTER SCI-FI / GAME STYLE
  Widget _buildResultCard(ParticipantStageLogModel log) {
    final status = log.status;
    final score = log.score ?? 0.0;

    final timeSeconds = log.completionTimeSeconds ?? 0;
    final String timeStr = '${(timeSeconds ~/ 60).toString().padLeft(2, '0')}:${(timeSeconds % 60).toString().padLeft(2, '0')}';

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
      painter: _ResultCardBackgroundPainter(
        color: cardColor,
        isDark: _isDark,
      ),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(28),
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

  // 🔹 WIDGET: TOMBOL START MISSION ALA GAME
  Widget _buildActionDeploymentButton() {
    return Container(
      width: double.infinity,
      height: 56, // Tombol sedikit lebih besar untuk kesan "Play"
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(color: _primaryColor.withOpacity(0.4), blurRadius: 20, offset: const Offset(0, 8)),
        ],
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
            const Icon(Remix.play_fill, color: Colors.white, size: 24),
            const SizedBox(width: 10),
            const Text(
              'START',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, letterSpacing: 2.0),
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // 🔹 LEADERBOARD TAB (PODIUM SOLID EXTRUSION / 3D DARI GAMBAR)
  // ===========================================================================
  Widget _buildLeaderboardTab() {
    return Obx(() {
      // Kita menampilkan SELURUH peserta di list, bukan cuma yang sisa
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
                      // 🔹 Indikator Tab / Drag Handle (seperti di gambar)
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

  // 🔹 MENGGUNAKAN FIXED LAYOUT & BLOK 3D SOLID (Gaya Gamifikasi)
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
    final isMe = !isTeamBased && p.userId == controller.userId;
    final primaryName = isTeamBased ? (p.schoolName ?? 'Squad Unknown') : (p.name ?? 'Operative');

    final double fixedWidth = rank == 1 ? 100.0 : 85.0;

    // Warna dasar untuk blok (menyesuaikan tema gelap/terang)
    final Color baseBlockColor = color.withOpacity(_isDark ? 0.8 : 1.0);
    // Warna bayangan solid untuk memberi efek ketebalan/ekstrusi 3D
    final Color depthColor = Color.lerp(color, Colors.black, _isDark ? 0.4 : 0.2)!;

    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        if (rank == 1)
          Padding(
            padding: const EdgeInsets.only(bottom: 8.0),
            child: Icon(Remix.vip_crown_fill, color: color, size: 28),
          ),

        // 🔹 Avatar section (Lebih tipis, menumpuk, seperti di gambar)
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
                border: Border.all(color: color, width: 1.5), // Border tipis sesuai request
                boxShadow: [BoxShadow(color: color.withOpacity(0.3), blurRadius: 12)],
                image: (p.avatarUrl != null && p.avatarUrl!.isNotEmpty) ? DecorationImage(image: NetworkImage(p.avatarUrl!), fit: BoxFit.cover) : null,
              ),
              child: (p.avatarUrl == null || p.avatarUrl!.isEmpty) ? Icon(isTeamBased ? Remix.shield_star_line : Remix.user_smile_line, size: 24, color: color) : null,
            ),

            // Badge Ranking (Nempel di bawah Avatar)
            Positioned(
              bottom: -6,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '$rank',
                  style: const TextStyle(fontSize: 10, color: Colors.white, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 12),
        // 🔹 Nama (di bawah avatar, di atas podium)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4.0),
          child: Text(
            primaryName.split(' ').first, // Ambil nama depan agar rapi
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: _textMain),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(height: 8),

        // 🔹 Solid 3D Extrusion Block (Menggunakan trick BoxShadow tanpa blur)
        Container(
          height: height,
          width: fixedWidth,
          decoration: BoxDecoration(
            color: baseBlockColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20), bottom: Radius.circular(8)),
            border: Border(
              bottom: BorderSide(color: depthColor, width: 10), // Ketebalan ilusi 3D
            ),
          ),
          child: Center(
            child: Text(
              '$rank',
              style: TextStyle(
                fontSize: rank == 1 ? 56 : 42,
                fontWeight: FontWeight.w900,
                color: Colors.white.withOpacity(0.4),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // 🔹 Modifikasi agar mendukung Medali untuk Rank 1, 2, 3 di dalam daftar
  Widget _buildLeaderboardRow(CompetitionParticipantModel p, int rank, bool isMe, bool isTeamBased) {
    final primaryName = isTeamBased ? (p.schoolName ?? 'Squad Unknown') : (p.name ?? 'Operative');
    final score = p.accumulativeScore ?? 0.0;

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

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isMe ? _primaryColor.withOpacity(0.05) : _cardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: isMe ? _primaryColor.withOpacity(0.3) : _borderColor),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 32,
            child: Center(child: rankWidget),
          ),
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
          Text(
            '${score.toStringAsFixed(score.truncateToDouble() == score ? 0 : 1)} pts',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: isMe ? _primaryColor : _textMain),
          ),
        ],
      ),
    );
  }
}

// ===========================================================================
// 🔹 DELEGATE & CLASSES
// ===========================================================================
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

// ===========================================================================
// 🔹 CUSTOM RESULT CARD PAINTER (SCI-FI / GAME STYLE)
// ===========================================================================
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
      canvas.drawLine(
        Offset(i, 0),
        Offset(i + size.height, size.height),
        linePaint,
      );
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
